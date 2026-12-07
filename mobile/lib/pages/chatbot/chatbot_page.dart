import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:mobile/services/chatbot/chatbot_router_service.dart';
import 'package:mobile/theme/app_colors.dart';
import 'package:mobile/services/auth_service.dart';
import 'package:mobile/widgets/custom_toast.dart';
import 'package:mobile/widgets/health_gate.dart';
import '../../services/api_service.dart';

class _PromptCategory {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color accent;
  final List<String> prompts;

  const _PromptCategory({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.accent,
    required this.prompts,
  });
}

class ChatbotPage extends StatefulWidget {
  const ChatbotPage({
    super.key,
    this.enableBackgroundMonitor = true,
  });

  final bool enableBackgroundMonitor;

  @override
  State<ChatbotPage> createState() => _ChatbotPageState();
}

class _ChatbotPageState extends State<ChatbotPage> {
  final TextEditingController _controller = TextEditingController();
  final FocusNode _inputFocusNode = FocusNode();
  final ScrollController _scrollController = ScrollController();
  final ChatbotRouterService _router = ChatbotRouterService.instance;
  ApiService get _apiService => _router.apiService;

  final List<Message> _messages = [];
  bool _isLoading = false;

  /// Sesi chat di server. Riwayat & ingatan AI disimpan backend per sesi,
  /// jadi aplikasi cukup mengirim id sesi (null = sesi baru).
  int? _sessionId;

  /// True selama percakapan terakhir sedang dimuat dari server.
  bool _restoring = true;

  /// Sisa kuota chat harian (diisi dari respons backend setelah chat pertama).
  int? _quotaUsed;
  int? _quotaLimit;

  static const Color _brandAccent = AppPalette.rose;
  static const String _chatFontFamily = 'Google Sans Flex';

  static const List<_PromptCategory> _promptCategories = [
    _PromptCategory(
      title: 'Diet & Nutrisi',
      subtitle: 'Menu sehat & kalori',
      icon: Icons.restaurant_menu_rounded,
      accent: AppPalette.green,
      prompts: [
        'Buatkan contoh menu makan harian yang bergizi dan aman untuk ibu menyusui',
        'Berapa kebutuhan kalori harian ibu pasca melahirkan?',
        'Makanan apa saja yang membantu mempercepat pemulihan luka melahirkan?',
        'Rekomendasi camilan sehat rendah gula untuk ibu menyusui',
      ],
    ),
    _PromptCategory(
      title: 'Workout',
      subtitle: 'Pemulihan & gerak aman',
      icon: Icons.fitness_center_rounded,
      accent: AppPalette.purple,
      prompts: [
        'Olahraga ringan apa yang aman dilakukan 6 minggu pasca melahirkan?',
        'Bagaimana cara aman melatih otot perut setelah operasi sesar?',
        'Berikan rutinitas peregangan 10 menit untuk meredakan pegal saat menyusui',
        'Kapan waktu yang aman untuk mulai olahraga kardio pasca persalinan?',
      ],
    ),
    _PromptCategory(
      title: 'Skincare',
      subtitle: 'Perawatan kulit ibu',
      icon: Icons.spa_outlined,
      accent: AppPalette.rose,
      prompts: [
        'Kandungan skincare apa saja yang aman dan sebaiknya dihindari saat menyusui?',
        'Bagaimana cara merawat dan menyamarkan stretch marks secara aman?',
        'Tips mengatasi kulit kering dan kusam pasca melahirkan',
        'Bagaimana cara merawat area bekas luka sesar agar tetap bersih dan nyaman?',
      ],
    ),
    _PromptCategory(
      title: 'Suplemen',
      subtitle: 'Vitamin & jadwal minum',
      icon: Icons.medication_outlined,
      accent: AppPalette.sky,
      prompts: [
        'Vitamin dan suplemen apa saja yang penting untuk ibu menyusui?',
        'Kapan waktu terbaik minum suplemen zat besi dan kalsium agar penyerapannya optimal?',
        'Apakah ibu menyusui perlu mengonsumsi suplemen DHA atau Omega-3?',
        'Bantu saya menyusun jadwal minum suplemen harian yang mudah diingat',
      ],
    ),
  ];

  static const List<String> _popularQuestions = [
    'Bagaimana cara meningkatkan produksi ASI secara alami?',
    'Tips menjaga kualitas tidur ibu baru agar tidak mudah kelelahan',
    'Catat makanan hari ini: nasi merah 150g, dada ayam panggang 100g, sayur bayam',
    'Tanda bahaya pasca melahirkan apa saja yang perlu segera diperiksakan?',
  ];

  @override
  void initState() {
    super.initState();
    _initModeAndRestoreSession();
  }

  Future<void> _initModeAndRestoreSession() async {
    await _router.startMonitoring(
      listenPlatformConnectivity: widget.enableBackgroundMonitor,
      enablePeriodicProbe: widget.enableBackgroundMonitor,
    );
    if (_router.isOfflineMode) {
      if (mounted) setState(() => _restoring = false);
      return;
    }
    await _restoreLatestSession();
  }

  /// Lanjutkan percakapan terakhir pengguna, kalau ada.
  Future<void> _restoreLatestSession() async {
    try {
      final sessions = await _apiService.fetchChatSessions(
        timeout: const Duration(seconds: 4),
      );
      if (sessions.isNotEmpty) {
        await _openSession(sessions.first.id);
      }
    } catch (_) {
      // Gagal memuat riwayat tidak menghalangi chat baru.
    } finally {
      if (mounted) setState(() => _restoring = false);
    }
  }

  /// Muat isi satu sesi ke layar dan jadikan sesi aktif.
  Future<void> _openSession(int sessionId) async {
    final history = await _apiService.fetchChatMessages(sessionId);
    if (!mounted) return;

    setState(() {
      _sessionId = sessionId;
      _messages
        ..clear()
        // Daftar ditampilkan terbalik: indeks 0 = pesan terbaru.
        ..addAll(history.reversed.map(
          (m) => Message(
            text: m.text,
            isAi: m.isAi,
            isEmergency: m.isEmergency,
            timestamp: m.timestamp,
          ),
        ));
    });
  }

  void _startNewChat() {
    if (_isLoading) return;
    setState(() {
      _sessionId = null;
      _messages.clear();
    });
  }

  Future<void> _showCategoryPromptsSheet(_PromptCategory category) async {
    if (_isLoading || _restoring) return;
    _inputFocusNode.unfocus();

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? darkSurface : lightSurface;
    final textPrimary = isDark ? darkTextPrimary : lightTextPrimary;
    final textSecondary = isDark ? darkTextSecondary : lightTextSecondary;
    final hairline = isDark ? darkBorder : AppPalette.cardBorder;

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return DefaultTextStyle.merge(
          style: const TextStyle(fontFamily: _chatFontFamily),
          child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: hairline,
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: category.accent
                            .withValues(alpha: isDark ? 0.18 : 0.10),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        category.icon,
                        color: category.accent,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            category.title,
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              color: textPrimary,
                              letterSpacing: -0.3,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Pilih pertanyaan untuk langsung dikirim',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Container(
                  decoration: BoxDecoration(
                    color: isDark ? darkBackground : AppPalette.sheet,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: hairline),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: ListView.separated(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: category.prompts.length,
                    separatorBuilder: (_, _) => Divider(
                      height: 1,
                      thickness: 1,
                      indent: 16,
                      endIndent: 16,
                      color: hairline,
                    ),
                    itemBuilder: (_, index) {
                      final prompt = category.prompts[index];
                      return Material(
                        color: Colors.transparent,
                        child: InkWell(
                          onTap: () {
                            Navigator.pop(sheetContext);
                            _sendMessage(prompt);
                          },
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 14,
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    prompt,
                                    style: TextStyle(
                                      fontSize: 14,
                                      height: 1.4,
                                      fontWeight: FontWeight.w500,
                                      color: textPrimary,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Icon(
                                  Icons.north_east_rounded,
                                  size: 16,
                                  color: textSecondary,
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
        );
      },
    );
  }

  Future<void> _showHistorySheet() async {
    if (_isLoading) return;
    _inputFocusNode.unfocus();

    if (_router.isOfflineMode) {
      _showSnackBar(
        'Riwayat percakapan server hanya dapat dibuka saat terhubung ke internet.',
        isError: false,
      );
      return;
    }

    final List<ChatSessionSummary> sessions;
    try {
      sessions = await _apiService.fetchChatSessions(
        timeout: const Duration(seconds: 5),
      );
    } catch (e) {
      if (mounted) {
        _showSnackBar(
          e.toString().replaceFirst('Exception: ', ''),
          isError: true,
        );
      }
      return;
    }
    if (!mounted) return;

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? darkSurface : lightSurface;
    final textPrimary = isDark ? darkTextPrimary : lightTextPrimary;
    final textSecondary = isDark ? darkTextSecondary : lightTextSecondary;
    final hairline = isDark ? darkBorder : AppPalette.cardBorder;

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (sheetContext, setSheetState) {
            return DefaultTextStyle.merge(
              style: const TextStyle(fontFamily: _chatFontFamily),
              child: SafeArea(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(sheetContext).size.height * 0.7,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const SizedBox(height: 12),
                    Container(
                      width: 36,
                      height: 4,
                      decoration: BoxDecoration(
                        color: hairline,
                        borderRadius: BorderRadius.circular(99),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 14, 14, 8),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Riwayat Percakapan',
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                                color: textPrimary,
                                letterSpacing: -0.3,
                              ),
                            ),
                          ),
                          TextButton.icon(
                            onPressed: () {
                              Navigator.pop(sheetContext);
                              _startNewChat();
                            },
                            icon: const Icon(Icons.add_rounded, size: 18),
                            label: const Text('Baru'),
                            style: TextButton.styleFrom(
                              foregroundColor: _brandAccent,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Divider(height: 1, thickness: 1, color: hairline),
                    if (sessions.isEmpty)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 28, 20, 36),
                        child: Text(
                          'Belum ada percakapan tersimpan.',
                          style: TextStyle(color: textSecondary, fontSize: 14),
                        ),
                      )
                    else
                      Flexible(
                        child: ListView.separated(
                          shrinkWrap: true,
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          itemCount: sessions.length,
                          separatorBuilder: (_, _) => Divider(
                            height: 1,
                            thickness: 1,
                            indent: 56,
                            endIndent: 16,
                            color: hairline,
                          ),
                          itemBuilder: (_, index) {
                            final session = sessions[index];
                            final isActive = session.id == _sessionId;
                            return ListTile(
                              leading: Icon(
                                Icons.chat_bubble_outline_rounded,
                                color: isActive ? _brandAccent : textSecondary,
                                size: 20,
                              ),
                              title: Text(
                                session.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: textPrimary,
                                  fontSize: 14.5,
                                  fontWeight: isActive
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                ),
                              ),
                              subtitle: session.lastMessageAt == null
                                  ? null
                                  : Text(
                                      _formatSessionTime(
                                        session.lastMessageAt!,
                                      ),
                                      style: TextStyle(
                                        color: textSecondary,
                                        fontSize: 12,
                                      ),
                                    ),
                              trailing: IconButton(
                                tooltip: 'Hapus percakapan',
                                icon: Icon(
                                  Icons.delete_outline_rounded,
                                  color: textSecondary,
                                  size: 20,
                                ),
                                onPressed: () async {
                                  final deleted = await _deleteSession(session);
                                  if (deleted) {
                                    setSheetState(
                                      () => sessions.removeAt(index),
                                    );
                                  }
                                },
                              ),
                              onTap: () async {
                                Navigator.pop(sheetContext);
                                if (isActive) return;
                                try {
                                  await _openSession(session.id);
                                } catch (e) {
                                  if (mounted) {
                                    _showSnackBar(
                                      e
                                          .toString()
                                          .replaceFirst('Exception: ', ''),
                                      isError: true,
                                    );
                                  }
                                }
                              },
                            );
                          },
                        ),
                      ),
                  ],
                ),
              ),
            ),
            );
          },
        );
      },
    );
  }

  Future<bool> _deleteSession(ChatSessionSummary session) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'Hapus percakapan?',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        content: Text(
          '"${session.title}" akan dihapus permanen dan tidak bisa dikembalikan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red.shade600),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (confirmed != true) return false;

    try {
      await _apiService.deleteChatSession(session.id);
    } catch (e) {
      if (mounted) {
        _showSnackBar(
          e.toString().replaceFirst('Exception: ', ''),
          isError: true,
        );
      }
      return false;
    }

    if (mounted && session.id == _sessionId) _startNewChat();
    return true;
  }

  String _formatSessionTime(DateTime time) {
    String two(int n) => n.toString().padLeft(2, '0');
    final now = DateTime.now();
    final clock = '${two(time.hour)}.${two(time.minute)}';
    final sameDay =
        time.year == now.year && time.month == now.month && time.day == now.day;
    return sameDay
        ? 'Hari ini, $clock'
        : '${two(time.day)}/${two(time.month)}/${time.year}, $clock';
  }

  Future<void> _sendMessage(String text) async {
    if (text.trim().isEmpty || _isLoading || _restoring) return;

    final userMessage = Message(
      text: text.trim(),
      isAi: false,
      timestamp: DateTime.now(),
    );

    setState(() {
      _messages.insert(0, userMessage);
      _isLoading = true;
    });
    _controller.clear();
    _scrollToBottom();

    try {
      final result = await _router.sendMessage(
        userMessage.text,
        sessionId: _sessionId,
      );

      if (mounted) {
        setState(() {
          if (!result.answeredOffline && result.sessionId != null) {
            _sessionId = result.sessionId;
          }

          if (result.quotaUsed != null) _quotaUsed = result.quotaUsed;
          if (result.quotaLimit != null) _quotaLimit = result.quotaLimit;

          _messages.insert(
            0,
            Message(
              text: result.reply,
              isAi: true,
              isEmergency: result.isEmergency,
              isOffline: result.answeredOffline,
              timestamp: DateTime.now(),
            ),
          );
        });
        _scrollToBottom();

        // Tampilkan feedback jika ada data yang berhasil/gagal disimpan
        if (result.saved != null) {
          final type = result.saved!['type'];
          final label = type == 'food_log'
              ? 'Makanan berhasil ditambahkan ke catatan harian'
              : 'Suplemen berhasil ditambahkan ke catatan harian';
          _showSnackBar(label, isError: false);
        } else if (result.saveError != null) {
          _showSnackBar(result.saveError!, isError: true);
        }
      }
    } on ChatAccessException catch (e) {
      if (mounted) {
        if (e.quotaUsed != null) _quotaUsed = e.quotaUsed;
        if (e.quotaLimit != null) _quotaLimit = e.quotaLimit;

        if (e.code == 'health_data_required') {
          // Pesan belum terkirim: kembalikan ke input & minta isi data.
          setState(() => _messages.remove(userMessage));
          unawaited(_promptHealthData(pendingText: userMessage.text));
        } else {
          setState(() {
            _messages.insert(
              0,
              Message(
                text: e.message,
                isAi: true,
                isError: true,
                timestamp: DateTime.now(),
              ),
            );
          });
          _scrollToBottom();
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _messages.insert(
            0,
            Message(
              text:
                  'Maaf, terjadi kesalahan: ${e.toString().replaceFirst("Exception: ", "")}',
              isAi: true,
              isError: true,
              timestamp: DateTime.now(),
            ),
          );
        });
        _scrollToBottom();
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  /// Server menolak karena data kesehatan belum lengkap: tampilkan popup
  /// akses fitur → halaman Data Kesehatan. Setelah tersimpan, pesan yang
  /// tadi diketik dikirim ulang.
  Future<void> _promptHealthData({required String pendingText}) async {
    _controller.text = pendingText;
    // Segarkan cache dulu supaya gerbang tidak memakai flag lama.
    await AuthService.instance.syncUserFromApi();
    if (!mounted) return;
    final ok = await HealthGate.ensure(context);
    if (ok && mounted && _controller.text.trim().isNotEmpty) {
      _sendMessage(_controller.text);
    }
  }

  void _showSnackBar(String message, {required bool isError}) {
    CustomToast.show(context, message, isError: isError);
  }

  void _scrollToBottom() {
    if (_scrollController.hasClients) {
      _scrollController.animateTo(
        0.0,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  void dispose() {
    _router.stopMonitoring();
    _controller.dispose();
    _inputFocusNode.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? darkSurface : lightSurface;
    final textPrimary = isDark ? darkTextPrimary : lightTextPrimary;
    final textSecondary = isDark ? darkTextSecondary : lightTextSecondary;
    final hairline = isDark ? darkBorder : AppPalette.cardBorder;

    final showWelcome = _messages.isEmpty && !_isLoading;
    final baseTheme = Theme.of(context);
    final chatTheme = baseTheme.copyWith(
      textTheme: baseTheme.textTheme.apply(fontFamily: _chatFontFamily),
      primaryTextTheme:
          baseTheme.primaryTextTheme.apply(fontFamily: _chatFontFamily),
    );

    // Gunakan viewPaddingOf agar tinggi safe area tidak berubah menjadi 0 saat keyboard terbuka.
    final bottomSafePadding = MediaQuery.viewPaddingOf(context).bottom;

    return Theme(
      data: chatTheme,
      child: DefaultTextStyle.merge(
        style: const TextStyle(fontFamily: _chatFontFamily),
        child: ValueListenableBuilder<bool>(
          valueListenable: _router.isOfflineModeNotifier,
          builder: (context, isOfflineMode, _) {
            return Scaffold(
          resizeToAvoidBottomInset: false,
          backgroundColor: Colors.transparent,
          appBar: AppBar(
            backgroundColor: Colors.transparent,
            surfaceTintColor: Colors.transparent,
            elevation: 0,
            scrolledUnderElevation: 0,
            centerTitle: true,
            leading: IconButton(
              icon: Icon(
                Icons.arrow_back_ios_new_rounded,
                color: textPrimary,
                size: 19,
              ),
              onPressed: () => Navigator.pop(context),
            ),
            title: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: isOfflineMode
                            ? AppPalette.amber
                            : AppPalette.green,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        isOfflineMode ? 'IbuSehat Chatbot' : 'IbuSehat AI',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: textPrimary,
                          fontSize: 16.5,
                          letterSpacing: -0.3,
                          height: 1.15,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 1),
                Text(
                  isOfflineMode
                      ? 'Mode offline · jawaban dari FAQ tersimpan'
                      : 'Didukung oleh Google Gemini',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontWeight: FontWeight.w500,
                    color: isOfflineMode ? AppPalette.amberDeep : textSecondary,
                    fontSize: 11,
                    height: 1.2,
                  ),
                ),
              ],
            ),
            actions: [
              IconButton(
                tooltip: 'Riwayat percakapan',
                icon: Icon(
                  Icons.history_rounded,
                  color: isOfflineMode
                      ? textSecondary.withValues(alpha: 0.5)
                      : textPrimary,
                  size: 22,
                ),
                onPressed: _showHistorySheet,
              ),
              IconButton(
                tooltip: 'Percakapan baru',
                icon: Icon(
                  Icons.edit_square,
                  color: textPrimary,
                  size: 20,
                ),
                onPressed: _startNewChat,
              ),
              const SizedBox(width: 4),
            ],
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(1),
              child: Container(
                color: hairline,
                height: 1,
              ),
            ),
          ),
          body: Stack(
            children: [
              Positioned.fill(
                child: Column(
                  children: [
                    if (isOfflineMode)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: isDark
                              ? const Color(0xFF2B2418)
                              : AppPalette.amberSoft,
                          border: Border(bottom: BorderSide(color: hairline)),
                        ),
                        child: Text(
                          'Kemampuan terbatas saat offline: hanya menjawab dari FAQ tersimpan dan belum bisa mencatat makanan atau suplemen.',
                          style: TextStyle(
                            fontSize: 11.5,
                            color:
                                isDark ? darkTextPrimary : AppPalette.amberDeep,
                            fontWeight: FontWeight.w500,
                            height: 1.3,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      )
                    else if (_quotaLimit != null)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: surface,
                          border: Border(bottom: BorderSide(color: hairline)),
                        ),
                        child: Text(
                          'Sisa chat hari ini: ${(_quotaLimit! - (_quotaUsed ?? 0)).clamp(0, _quotaLimit!)} / $_quotaLimit',
                          style: TextStyle(
                            fontSize: 12,
                            color: textSecondary,
                            fontWeight: FontWeight.w500,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    if (_restoring)
                      const LinearProgressIndicator(
                        minHeight: 2,
                        color: _brandAccent,
                        backgroundColor: Colors.transparent,
                      ),
                    Expanded(
                      child: RepaintBoundary(
                        child: showWelcome
                            ? _buildWelcomeView(
                                isDark: isDark,
                                surface: surface,
                                textPrimary: textPrimary,
                                textSecondary: textSecondary,
                                hairline: hairline,
                                bottomSafePadding: bottomSafePadding,
                              )
                            : ListView.builder(
                                controller: _scrollController,
                                reverse: true,
                                keyboardDismissBehavior:
                                    ScrollViewKeyboardDismissBehavior.onDrag,
                                padding: EdgeInsets.fromLTRB(
                                  20,
                                  18,
                                  20,
                                  16,
                                ),
                                itemCount:
                                    _messages.length + (_isLoading ? 1 : 0),
                                itemBuilder: (context, index) {
                                  if (_isLoading && index == 0) {
                                    return _buildTypingIndicator();
                                  }
                                  final messageIndex =
                                      _isLoading ? index - 1 : index;
                                  return _buildMessageRow(
                                    _messages[messageIndex],
                                    showDisclaimer: !isOfflineMode &&
                                        !_isLoading &&
                                        messageIndex == 0,
                                  );
                                },
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          // Kolom input di slot bawah Scaffold: toast keluar-masuk dari
          // belakangnya (bukan menimpa), dan ikut naik bersama keyboard.
          bottomNavigationBar: _KeyboardFloatingDock(
            backgroundColor: AppPalette.pageBottomColor(isDark),
            child: RepaintBoundary(
              child: _buildInputArea(isOfflineMode: isOfflineMode),
            ),
          ),
        );
          },
        ),
      ),
    );
  }

  Widget _buildWelcomeView({
    required bool isDark,
    required Color surface,
    required Color textPrimary,
    required Color textSecondary,
    required Color hairline,
    required double bottomSafePadding,
  }) {
    final bottomInset = bottomSafePadding + 88;
    return GestureDetector(
      onTap: () => _inputFocusNode.unfocus(),
      behavior: HitTestBehavior.translucent,
      child: LayoutBuilder(
        builder: (context, constraints) {
          return SingleChildScrollView(
            physics: const BouncingScrollPhysics(
              parent: AlwaysScrollableScrollPhysics(),
            ),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: EdgeInsets.fromLTRB(20, 24, 20, bottomInset),
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: 540,
                  minHeight: (constraints.maxHeight - 24 - bottomInset)
                      .clamp(0, double.infinity),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Column(
                      children: [
                        // Hanya logo: tanpa kotak, latar, atau garis tepi.
                        Image.asset(
                          'assets/logo/ibusehat_logo_transparent.webp',
                          width: 72,
                          height: 72,
                          fit: BoxFit.contain,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'Halo, Ibu!',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 26,
                            fontWeight: FontWeight.w700,
                            color: textPrimary,
                            letterSpacing: -0.6,
                            height: 1.15,
                          ),
                        ),
                        const SizedBox(height: 8),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 320),
                          child: Text(
                            'Asisten kesehatan IbuSehat siap membantu seputar pemulihan, nutrisi, olahraga, dan perawatan pasca melahirkan.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 14,
                              height: 1.5,
                              color: textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 28),

                    // 2. 4 Suggested Prompt Categories (2x2 Rounded Cards)
                    Text(
                      'Topik Bantuan',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: textSecondary,
                        letterSpacing: 0.1,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Column(
                      children: [
                        IntrinsicHeight(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Expanded(
                                child: _buildCategoryCard(
                                  category: _promptCategories[0],
                                  isDark: isDark,
                                  surface: surface,
                                  textPrimary: textPrimary,
                                  textSecondary: textSecondary,
                                  hairline: hairline,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _buildCategoryCard(
                                  category: _promptCategories[1],
                                  isDark: isDark,
                                  surface: surface,
                                  textPrimary: textPrimary,
                                  textSecondary: textSecondary,
                                  hairline: hairline,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 10),
                        IntrinsicHeight(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Expanded(
                                child: _buildCategoryCard(
                                  category: _promptCategories[2],
                                  isDark: isDark,
                                  surface: surface,
                                  textPrimary: textPrimary,
                                  textSecondary: textSecondary,
                                  hairline: hairline,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _buildCategoryCard(
                                  category: _promptCategories[3],
                                  isDark: isDark,
                                  surface: surface,
                                  textPrimary: textPrimary,
                                  textSecondary: textSecondary,
                                  hairline: hairline,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 24),

                    // 3. Pertanyaan Populer (Single grouped card, hairline dividers)
                    Text(
                      'Pertanyaan Populer',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: textSecondary,
                        letterSpacing: 0.1,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Container(
                      decoration: BoxDecoration(
                        color: surface,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: hairline),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: ListView.separated(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        padding: EdgeInsets.zero,
                        itemCount: _popularQuestions.length,
                        separatorBuilder: (_, _) => Divider(
                          height: 1,
                          thickness: 1,
                          indent: 16,
                          endIndent: 16,
                          color: hairline,
                        ),
                        itemBuilder: (_, index) {
                          final question = _popularQuestions[index];
                          return Material(
                            color: Colors.transparent,
                            child: InkWell(
                              onTap: () => _sendMessage(question),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 13,
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        question,
                                        style: TextStyle(
                                          fontSize: 13.5,
                                          height: 1.4,
                                          fontWeight: FontWeight.w500,
                                          color: textPrimary,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Icon(
                                      Icons.north_east_rounded,
                                      size: 16,
                                      color: textSecondary.withValues(alpha: 0.7),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildCategoryCard({
    required _PromptCategory category,
    required bool isDark,
    required Color surface,
    required Color textPrimary,
    required Color textSecondary,
    required Color hairline,
  }) {
    return Material(
      color: surface,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: () => _showCategoryPromptsSheet(category),
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: hairline),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: category.accent
                          .withValues(alpha: isDark ? 0.18 : 0.10),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Icon(
                      category.icon,
                      color: category.accent,
                      size: 19,
                    ),
                  ),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 18,
                    color: textSecondary.withValues(alpha: 0.55),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    category.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: textPrimary,
                      letterSpacing: -0.2,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    category.subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      color: textSecondary,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTypingIndicator() {
    return const Padding(
      padding: EdgeInsets.only(bottom: 18, left: 2),
      child: Align(
        alignment: Alignment.centerLeft,
        child: _SparkleLoadingIndicator(),
      ),
    );
  }

  Widget _buildMessageRow(
    Message message, {
    required bool showDisclaimer,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textPrimary = isDark ? darkTextPrimary : lightTextPrimary;
    final textSecondary = isDark ? darkTextSecondary : lightTextSecondary;

    if (message.isAi) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: double.infinity,
              padding: message.isEmergency
                  ? const EdgeInsets.all(14)
                  : EdgeInsets.zero,
              decoration: message.isEmergency
                  ? BoxDecoration(
                      color: isDark
                          ? Colors.red.shade900.withValues(alpha: 0.22)
                          : Colors.red.shade50,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: Colors.red.shade300.withValues(alpha: 0.7),
                      ),
                    )
                  : null,
              child: message.isError
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 3, right: 8),
                          child: Icon(
                            Icons.error_outline_rounded,
                            color: Colors.red.shade500,
                            size: 18,
                          ),
                        ),
                        Expanded(
                          child: Text(
                            message.text,
                            style: TextStyle(
                              fontFamily: _chatFontFamily,
                              color: Colors.red.shade600,
                              fontSize: 17,
                              height: 1.5,
                            ),
                          ),
                        ),
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (message.isEmergency) ...[
                          Row(
                            children: [
                              Icon(
                                Icons.warning_amber_rounded,
                                color: Colors.red.shade600,
                                size: 18,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                'Perlu Penanganan Segera',
                                style: TextStyle(
                                  fontFamily: _chatFontFamily,
                                  color: Colors.red.shade600,
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                        ],
                        MarkdownBody(
                          data: message.text,
                          styleSheet: MarkdownStyleSheet(
                            p: TextStyle(
                              fontFamily: _chatFontFamily,
                              color: textPrimary,
                              fontSize: 17,
                              height: 1.55,
                            ),
                            strong: TextStyle(
                              fontFamily: _chatFontFamily,
                              color: textPrimary,
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                            ),
                            em: TextStyle(
                              fontFamily: _chatFontFamily,
                              color: textPrimary,
                              fontSize: 17,
                              fontStyle: FontStyle.italic,
                            ),
                            h1: TextStyle(
                              fontFamily: _chatFontFamily,
                              color: textPrimary,
                              fontSize: 21,
                              fontWeight: FontWeight.w700,
                              height: 1.4,
                            ),
                            h2: TextStyle(
                              fontFamily: _chatFontFamily,
                              color: textPrimary,
                              fontSize: 19,
                              fontWeight: FontWeight.w700,
                              height: 1.4,
                            ),
                            h3: TextStyle(
                              fontFamily: _chatFontFamily,
                              color: textPrimary,
                              fontSize: 17.5,
                              fontWeight: FontWeight.w600,
                              height: 1.4,
                            ),
                            listBullet: TextStyle(
                              fontFamily: _chatFontFamily,
                              color: textPrimary,
                              fontSize: 17,
                              height: 1.55,
                            ),
                            code: const TextStyle(
                              color: _brandAccent,
                              fontSize: 15,
                              fontFamily: 'monospace',
                            ),
                            codeblockDecoration: BoxDecoration(
                              color: isDark ? darkSurface : AppPalette.roseFaint,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            blockquoteDecoration: const BoxDecoration(
                              border: Border(
                                left: BorderSide(
                                  color: _brandAccent,
                                  width: 3,
                                ),
                              ),
                            ),
                            blockquote: TextStyle(
                              fontFamily: _chatFontFamily,
                              color: textSecondary,
                              fontSize: 17,
                              fontStyle: FontStyle.italic,
                              height: 1.5,
                            ),
                          ),
                        ),
                      ],
                    ),
            ),
            if (showDisclaimer && !message.isError && !message.isOffline) ...[
              const SizedBox(height: 6),
              Text(
                'AI dapat membuat kesalahan. Periksa kembali informasi penting dan konsultasikan dengan tenaga kesehatan.',
                style: TextStyle(
                  fontFamily: _chatFontFamily,
                  fontSize: 11,
                  height: 1.35,
                  color: textSecondary.withValues(alpha: 0.85),
                ),
              ),
            ],
          ],
        ),
      );
    } else {
      final userBubbleBg =
          isDark ? const Color(0xFF3A2347) : AppPalette.roseSoft;
      return Padding(
        padding: const EdgeInsets.only(bottom: 18),
        child: Align(
          alignment: Alignment.centerRight,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: MediaQuery.sizeOf(context).width * 0.84,
            ),
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 10,
              ),
              decoration: BoxDecoration(
                color: userBubbleBg,
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(18),
                  topRight: Radius.circular(18),
                  bottomLeft: Radius.circular(18),
                  bottomRight: Radius.circular(4),
                ),
                border: Border.all(
                  color: isDark ? darkBorder : AppPalette.cardBorder,
                ),
              ),
              child: Text(
                message.text,
                textWidthBasis: TextWidthBasis.longestLine,
                style: TextStyle(
                  fontFamily: _chatFontFamily,
                  color: textPrimary,
                  fontSize: 17,
                  height: 1.45,
                ),
              ),
            ),
          ),
        ),
      );
    }
  }

  Widget _buildInputArea({required bool isOfflineMode}) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    // Kolom input netral (bukan pink); hanya tombol kirim yang berwarna.
    final fieldColor = isDark ? darkSurface : lightSurface;
    final fieldBorder = isDark ? darkBorder : lightBorder;
    final inputText = isDark ? darkTextPrimary : lightTextPrimary;
    final hintColor = isDark ? darkTextSecondary : lightTextSecondary;

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 6, 8, 6),
      decoration: BoxDecoration(
        color: fieldColor,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: fieldBorder, width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.28 : 0.07),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: TextField(
                    controller: _controller,
                    focusNode: _inputFocusNode,
                    minLines: 1,
                    maxLines: 4,
                    textInputAction: TextInputAction.newline,
                    enabled: !_isLoading,
                    cursorColor: inputText,
                    style: TextStyle(
                      fontFamily: _chatFontFamily,
                      fontSize: 15.5,
                      color: inputText,
                      height: 1.4,
                    ),
                    decoration: InputDecoration(
                      filled: false,
                      // Petunjuk dibuat pendek dan satu baris supaya kolom
                      // tidak memanjang ke atas saat offline.
                      hintText: _isLoading
                          ? 'Menunggu respons...'
                          : isOfflineMode
                              ? 'Tanya FAQ kesehatan ibu...'
                              : 'Tanya apa saja pada IbuSehat AI...',
                      hintMaxLines: 1,
                      hintStyle: TextStyle(
                        fontFamily: _chatFontFamily,
                        color: hintColor,
                        fontSize: 15.5,
                        overflow: TextOverflow.ellipsis,
                      ),
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      disabledBorder: InputBorder.none,
                      errorBorder: InputBorder.none,
                      focusedErrorBorder: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 10,
                      ),
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Padding(
                  padding: const EdgeInsets.only(bottom: 3),
                  child: ValueListenableBuilder<TextEditingValue>(
                    valueListenable: _controller,
                    builder: (context, value, child) {
                      final hasText =
                          value.text.trim().isNotEmpty && !_isLoading;
                      return GestureDetector(
                        onTap: hasText
                            ? () => _sendMessage(_controller.text)
                            : null,
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: hasText
                                ? AppPalette.rose
                                : AppPalette.rose.withValues(alpha: 0.35),
                          ),
                          child: const Center(
                            child: Icon(
                              Icons.arrow_upward_rounded,
                              color: Colors.white,
                              size: 18,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          );
  }
}

/// Mengisolasi listener `viewInsets` khusus pada dock input melayang agar
/// daftar pesan dan halaman utama tidak ikut rebuild saat animasi keyboard berjalan.
class _KeyboardFloatingDock extends StatelessWidget {
  const _KeyboardFloatingDock({
    required this.backgroundColor,
    required this.child,
  });

  final Color backgroundColor;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final viewPaddingBottom = MediaQuery.viewPaddingOf(context).bottom;
    final keyboardInset = MediaQuery.viewInsetsOf(context).bottom;
    final lift = keyboardInset > 0
        ? (keyboardInset - viewPaddingBottom).clamp(0.0, double.infinity)
        : 0.0;

    // Naik bersama keyboard lewat Transform: hanya mengubah posisi lukis,
    // tanpa menata ulang halaman di setiap frame animasi keyboard.
    return Transform.translate(
      offset: Offset(0, -lift),
      child: Stack(
        alignment: Alignment.bottomCenter,
        children: [
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      backgroundColor.withValues(alpha: 0.0),
                      backgroundColor.withValues(alpha: 0.72),
                      backgroundColor.withValues(alpha: 0.96),
                    ],
                    stops: const [0.0, 0.52, 1.0],
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(16, 22, 16, viewPaddingBottom + 10),
            child: child,
          ),
        ],
      ),
    );
  }
}

/// Animasi ringan 3 sparkle berbeda ukuran yang membesar dan mengecil
/// bergantian selama jawaban AI sedang dimuat.
class _SparkleLoadingIndicator extends StatefulWidget {
  const _SparkleLoadingIndicator();

  @override
  State<_SparkleLoadingIndicator> createState() =>
      _SparkleLoadingIndicatorState();
}

class _SparkleLoadingIndicatorState extends State<_SparkleLoadingIndicator>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (reduceMotion && _controller.isAnimating) {
      _controller.stop();
      _controller.value = 0.25;
    } else if (!reduceMotion && !_controller.isAnimating) {
      _controller.repeat();
    }

    return RepaintBoundary(
      child: CustomPaint(
        size: const Size(38, 30),
        painter: _ThreeSparklesPainter(animation: _controller),
      ),
    );
  }
}

class _ThreeSparklesPainter extends CustomPainter {
  _ThreeSparklesPainter({required this.animation}) : super(repaint: animation);

  final Animation<double> animation;

  @override
  void paint(Canvas canvas, Size size) {
    final t = animation.value;
    _drawSparkle(
      canvas: canvas,
      center: const Offset(13, 18),
      baseRadius: 10.5,
      phase: 0.0,
      t: t,
      color: AppPalette.rose,
    );
    _drawSparkle(
      canvas: canvas,
      center: const Offset(27, 9),
      baseRadius: 6.2,
      phase: 0.33,
      t: t,
      color: AppPalette.purple,
    );
    _drawSparkle(
      canvas: canvas,
      center: const Offset(29, 23),
      baseRadius: 4.2,
      phase: 0.66,
      t: t,
      color: AppPalette.roseLight,
    );
  }

  void _drawSparkle({
    required Canvas canvas,
    required Offset center,
    required double baseRadius,
    required double phase,
    required double t,
    required Color color,
  }) {
    final wave = 0.5 - 0.5 * math.cos(2 * math.pi * (t + phase));
    final scale = 0.52 + (0.52 * wave);
    final opacity = 0.45 + (0.55 * wave);
    final r = baseRadius * scale;

    final path = Path()
      ..moveTo(center.dx, center.dy - r)
      ..quadraticBezierTo(center.dx, center.dy, center.dx + r, center.dy)
      ..quadraticBezierTo(center.dx, center.dy, center.dx, center.dy + r)
      ..quadraticBezierTo(center.dx, center.dy, center.dx - r, center.dy)
      ..quadraticBezierTo(center.dx, center.dy, center.dx, center.dy - r)
      ..close();

    final paint = Paint()
      ..color = color.withValues(alpha: opacity)
      ..style = PaintingStyle.fill;

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _ThreeSparklesPainter oldDelegate) =>
      oldDelegate.animation != animation;
}

class Message {
  final String text;
  final bool isAi;
  final bool isError;

  /// Balasan yang memuat pesan darurat dari backend (ditampilkan menonjol).
  final bool isEmergency;
  final bool isOffline;
  final DateTime timestamp;

  Message({
    required this.text,
    required this.isAi,
    this.isError = false,
    this.isEmergency = false,
    this.isOffline = false,
    required this.timestamp,
  });
}
