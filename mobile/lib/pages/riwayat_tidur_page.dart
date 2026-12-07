import 'package:flutter/material.dart';
import 'package:mobile/widgets/shimmer_skeleton.dart';
import 'package:mobile/widgets/custom_toast.dart';
import 'package:intl/intl.dart';
import 'package:mobile/models/sleep_history_item.dart';
import 'package:mobile/pages/beranda/widgets/dashboard_style.dart';
import 'package:mobile/pages/catat_tidur_page.dart';
import 'package:mobile/pages/sleep/widgets/hasil_skor_tidur_dialog.dart';
import 'package:mobile/services/api_cache_manager.dart';
import 'package:mobile/services/prefetch_service.dart';
import 'package:mobile/services/sleep_service.dart';
import 'package:mobile/theme/app_colors.dart';
import 'package:mobile/widgets/app_page_background.dart';

const _danger = Color(0xFFD64545);

enum _Period { week, month }

/// Kondisi bangun, sama seperti pilihan di halaman Catat Tidur.
const _moods = <String, (String, String)>{
  'sangat_baik': ('Segar', '🥰'),
  'baik': ('Baik', '😊'),
  'netral': ('Cukup', '😐'),
  'buruk': ('Lelah', '🥱'),
  'sangat_buruk': ('Drop', '😫'),
};

class RiwayatTidurPage extends StatefulWidget {
  const RiwayatTidurPage({super.key});

  @override
  State<RiwayatTidurPage> createState() => _RiwayatTidurPageState();
}

class _RiwayatTidurPageState extends State<RiwayatTidurPage> {
  final _sleepService = SleepService();

  List<SleepHistoryItem> _items = [];
  bool _loading = true;
  String? _error;
  _Period _period = _Period.week;
  String? _moodFilter;
  bool _deleteMode = false;
  int? _deletingId;

  @override
  void initState() {
    super.initState();
    final cached = ApiCacheManager.instance.getCachedSync(
      Prefetch.sleepHistoryWeekKey,
    );
    var hasCache = false;
    if (cached is List && cached.isNotEmpty) {
      _items = List<SleepHistoryItem>.from(cached);
      _loading = false;
      hasCache = true;
    }
    _loadHistory(silent: hasCache);
  }

  Future<void> _loadHistory({bool silent = false}) async {
    if (!silent) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }

    try {
      final items = await _sleepService.fetchHistory(
        period: _period == _Period.week ? 'weekly' : 'all',
      );
      if (_period == _Period.week) {
        ApiCacheManager.instance.set(Prefetch.sleepHistoryWeekKey, items);
      }
      if (!mounted) return;
      setState(() {
        _items = items;
        _loading = false;
      });
    } on SleepServiceException catch (e) {
      if (!mounted || (silent && _items.isNotEmpty)) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    } catch (_) {
      if (!mounted || (silent && _items.isNotEmpty)) return;
      setState(() {
        _error = 'Gagal memuat riwayat tidur';
        _loading = false;
      });
    }
  }

  void _setPeriod(_Period period) {
    if (_period == period) return;
    setState(() => _period = period);
    _loadHistory();
  }

  /// Item setelah filter "Bulan Ini" (sisi klien) dan kategori mood.
  List<SleepHistoryItem> get _visibleItems {
    final now = DateTime.now();
    return _items.where((item) {
      if (_period == _Period.month) {
        final d = DateTime.tryParse(item.dateIso);
        if (d == null || d.year != now.year || d.month != now.month) {
          return false;
        }
      }
      if (_moodFilter != null && item.mood != _moodFilter) return false;
      return true;
    }).toList();
  }

  /// Kelompokkan per minggu kalender (Senin–Minggu).
  List<(String, List<SleepHistoryItem>)> _groups(List<SleepHistoryItem> items) {
    final today = DateUtils.dateOnly(DateTime.now());
    final thisMonday = today.subtract(Duration(days: today.weekday - 1));
    final lastMonday = thisMonday.subtract(const Duration(days: 7));

    final thisWeek = <SleepHistoryItem>[];
    final lastWeek = <SleepHistoryItem>[];
    final older = <SleepHistoryItem>[];
    for (final item in items) {
      final d = DateTime.tryParse(item.dateIso);
      if (d != null && !d.isBefore(thisMonday)) {
        thisWeek.add(item);
      } else if (d != null && !d.isBefore(lastMonday)) {
        lastWeek.add(item);
      } else {
        older.add(item);
      }
    }
    return [
      if (thisWeek.isNotEmpty) ('MINGGU INI', thisWeek),
      if (lastWeek.isNotEmpty) ('MINGGU LALU', lastWeek),
      if (older.isNotEmpty) ('SEBELUMNYA', older),
    ];
  }

  void _toggleDeleteMode() {
    setState(() => _deleteMode = !_deleteMode);
    CustomToast.show(
      context,
      _deleteMode ? 'Ketuk riwayat untuk menghapus' : 'Mode hapus dimatikan',
      duration: const Duration(seconds: 2),
    );
  }

  Future<void> _pickMood() async {
    final s = DashboardStyle.of(context);
    final picked = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        decoration: BoxDecoration(
          color: s.card,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        ),
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: s.hairline,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Kategori Mood Bangun',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: s.ink,
              ),
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _MoodChoice(
                  label: 'Semua Mood',
                  selected: _moodFilter == null,
                  onTap: () => Navigator.pop(ctx, ''),
                ),
                for (final e in _moods.entries)
                  _MoodChoice(
                    label: '${e.value.$2}  ${e.value.$1}',
                    selected: _moodFilter == e.key,
                    onTap: () => Navigator.pop(ctx, e.key),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
    if (picked == null || !mounted) return;
    setState(() => _moodFilter = picked.isEmpty ? null : picked);
  }

  Future<void> _openNewLog() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const CatatTidurPage()),
    );
    if (mounted) _loadHistory();
  }

  Future<void> _confirmAndDelete(SleepHistoryItem item) async {
    final s = DashboardStyle.of(context);

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: s.card,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Hapus riwayat?',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: s.ink,
          ),
        ),
        content: Text(
          'Riwayat tidur ${item.date} (${item.sleepDuration}) akan dihapus permanen.',
          style: TextStyle(fontSize: 14, color: s.muted, height: 1.45),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(
              'Batal',
              style: TextStyle(fontWeight: FontWeight.w600, color: s.muted),
            ),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: _danger,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: const Text(
              'Hapus',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _deletingId = item.id);

    try {
      await _sleepService.deleteSleepLog(item.id);
      if (!mounted) return;
      setState(() {
        _items.removeWhere((i) => i.id == item.id);
        _deletingId = null;
        _deleteMode = false;
      });
      CustomToast.show(context, 'Riwayat tidur dihapus');
    } on SleepServiceException catch (e) {
      if (!mounted) return;
      setState(() => _deletingId = null);
      CustomToast.show(context, e.message, isError: true);
    } catch (_) {
      if (!mounted) return;
      setState(() => _deletingId = null);
      CustomToast.show(context, 'Gagal menghapus riwayat tidur', isError: true);
    }
  }

  void _onCardTap(SleepHistoryItem item) {
    if (_deleteMode) {
      _confirmAndDelete(item);
    } else {
      _openDetail(item.id);
    }
  }

  Future<void> _openDetail(int logId) async {
    if (logId <= 0) {
      CustomToast.show(context, 'Data riwayat tidak valid', isError: true);
      return;
    }

    BuildContext? loadingContext;

    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        loadingContext = dialogContext;
        return const PopScope(
          canPop: false,
          child: Center(
            child: CircularProgressIndicator(color: AppPalette.rose),
          ),
        );
      },
    );

    await Future<void>.delayed(Duration.zero);

    try {
      final result = await _sleepService.fetchSleepLogDetail(logId);
      if (loadingContext?.mounted ?? false) {
        Navigator.of(loadingContext!).pop();
      }
      if (!mounted) return;
      await showHasilSkorTidurDialog(context, result.toDataMap());
    } on SleepServiceException catch (e) {
      if (loadingContext?.mounted ?? false) {
        Navigator.of(loadingContext!).pop();
      }
      if (!mounted) return;
      CustomToast.show(context, e.message, isError: true);
    } catch (e, st) {
      debugPrint('RiwayatTidurPage._openDetail: $e\n$st');
      if (loadingContext?.mounted ?? false) {
        Navigator.of(loadingContext!).pop();
      }
      if (!mounted) return;
      CustomToast.show(context, 'Gagal memuat detail tidur', isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = DashboardStyle.of(context);
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return AppPageBackground(
      soft: true,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          bottom: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: Row(
                  children: [
                    _CircleButton(
                      icon: Icons.arrow_back_ios_new_rounded,
                      iconSize: 17,
                      tooltip: 'Kembali',
                      onTap: () => Navigator.pop(context),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Riwayat Tidur',
                            style: TextStyle(
                              fontSize: 21,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.4,
                              color: s.ink,
                            ),
                          ),
                          const SizedBox(height: 1),
                          Text(
                            'Pemulihan & Pola Istirahat Ibu',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 12.5, color: s.muted),
                          ),
                        ],
                      ),
                    ),
                    _CircleButton(
                      icon: _deleteMode
                          ? Icons.delete_rounded
                          : Icons.delete_outline_rounded,
                      tooltip: 'Mode hapus',
                      color: _deleteMode ? _danger : null,
                      active: _deleteMode,
                      onTap: (_items.isEmpty || _loading)
                          ? null
                          : _toggleDeleteMode,
                    ),
                    const SizedBox(width: 8),
                    _CircleButton(
                      icon: Icons.tune_rounded,
                      tooltip: 'Filter mood',
                      color: _moodFilter != null ? AppPalette.rose : null,
                      onTap: _pickMood,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                height: 38,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  children: [
                    _FilterChip(
                      label: '7 Hari Terakhir',
                      selected: _period == _Period.week,
                      onTap: () => _setPeriod(_Period.week),
                    ),
                    const SizedBox(width: 8),
                    _FilterChip(
                      label: 'Bulan Ini',
                      selected: _period == _Period.month,
                      onTap: () => _setPeriod(_Period.month),
                    ),
                    const SizedBox(width: 8),
                    _FilterChip(
                      label: _moodFilter == null
                          ? 'Kategori Mood'
                          : 'Mood: ${_moods[_moodFilter]!.$1}',
                      selected: _moodFilter != null,
                      trailing: Icons.keyboard_arrow_down_rounded,
                      onTap: _pickMood,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              Expanded(child: _buildBody(s)),
              Padding(
                padding: EdgeInsets.fromLTRB(20, 8, 20, bottomInset + 16),
                child: _GradientButton(
                  label: 'Catat Sesi Tidur Baru',
                  onTap: _openNewLog,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBody(DashboardStyle s) {
    if (_loading) {
      return const SingleChildScrollView(
        physics: NeverScrollableScrollPhysics(),
        child: SkeletonList(itemCount: 6, itemHeight: 88),
      );
    }

    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.cloud_off_outlined, size: 48, color: s.muted),
              const SizedBox(height: 12),
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: TextStyle(fontWeight: FontWeight.w600, color: s.muted),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: _loadHistory,
                style: FilledButton.styleFrom(backgroundColor: AppPalette.rose),
                child: const Text('Coba Lagi'),
              ),
            ],
          ),
        ),
      );
    }

    final items = _visibleItems;
    if (items.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: s.isDark
                      ? AppPalette.lavender.withValues(alpha: 0.2)
                      : AppPalette.lavenderSoft,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Icon(
                  Icons.bedtime_outlined,
                  size: 30,
                  color: AppPalette.lavender,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                _items.isEmpty
                    ? 'Belum ada riwayat tidur'
                    : 'Tidak ada sesi yang cocok dengan filter',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: s.ink,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Catat tidur Bunda untuk melihat pola istirahat di sini.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: s.muted, height: 1.4),
              ),
            ],
          ),
        ),
      );
    }

    final groups = _groups(items);
    return RefreshIndicator(
      color: AppPalette.rose,
      onRefresh: _loadHistory,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 12),
        children: [
          for (final (title, list) in groups) ...[
            _GroupHeader(title: title, count: list.length),
            for (final item in list) ...[
              _HistoryCard(
                item: item,
                isDeleting: _deletingId == item.id,
                deleteMode: _deleteMode,
                onTap: () => _onCardTap(item),
              ),
              const SizedBox(height: 10),
            ],
            const SizedBox(height: 10),
          ],
        ],
      ),
    );
  }
}

// ── Komponen ──────────────────────────────────────────────────

/// Warna aksen menurut skor (sama dengan ambang label status di server).
Color _scoreColor(int score) {
  if (score >= 85) return AppPalette.green;
  if (score >= 70) return AppPalette.sky;
  if (score >= 55) return AppPalette.amber;
  return AppPalette.rose;
}

Color _scoreSoft(int score) {
  if (score >= 85) return AppPalette.greenSoft;
  if (score >= 70) return AppPalette.skySoft;
  if (score >= 55) return AppPalette.amberSoft;
  return AppPalette.roseSoft;
}

Color _scoreInk(int score) {
  if (score >= 85) return AppPalette.greenDeep;
  if (score >= 70) return AppPalette.skyStrong;
  if (score >= 55) return AppPalette.amberDeep;
  return AppPalette.roseDeep;
}

class _CircleButton extends StatelessWidget {
  const _CircleButton({
    required this.icon,
    required this.tooltip,
    this.onTap,
    this.color,
    this.iconSize = 20,
    this.active = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;
  final Color? color;
  final double iconSize;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final s = DashboardStyle.of(context);
    return Tooltip(
      message: tooltip,
      child: Material(
        color: active
            ? (s.isDark
                  ? _danger.withValues(alpha: 0.18)
                  : const Color(0xFFFFF1F2))
            : s.card,
        shape: CircleBorder(
          side: BorderSide(
            color: active
                ? _danger.withValues(alpha: 0.4)
                : (s.isDark ? s.hairline : AppPalette.cardBorder),
          ),
        ),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: 42,
            height: 42,
            child: Icon(
              icon,
              size: iconSize,
              color: onTap == null ? s.faint : (color ?? s.ink),
            ),
          ),
        ),
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.trailing,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? trailing;

  @override
  Widget build(BuildContext context) {
    final s = DashboardStyle.of(context);
    final fg = selected ? Colors.white : s.ink;
    return Material(
      color: selected ? AppPalette.rose : s.card,
      shape: StadiumBorder(
        side: BorderSide(
          color: selected
              ? AppPalette.rose
              : (s.isDark ? s.hairline : AppPalette.cardBorder),
        ),
      ),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.fromLTRB(16, 0, trailing == null ? 16 : 10, 0),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                  color: fg,
                ),
              ),
              if (trailing != null) ...[
                const SizedBox(width: 2),
                Icon(trailing, size: 18, color: fg),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _MoodChoice extends StatelessWidget {
  const _MoodChoice({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = DashboardStyle.of(context);
    return Material(
      color: selected
          ? (s.isDark
                ? AppPalette.rose.withValues(alpha: 0.2)
                : AppPalette.roseSoft)
          : (s.isDark ? s.track : const Color(0xFFF6F7FB)),
      shape: StadiumBorder(
        side: BorderSide(
          color: selected ? AppPalette.rose : Colors.transparent,
        ),
      ),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
              color: selected ? AppPalette.rose : s.ink,
            ),
          ),
        ),
      ),
    );
  }
}

class _GroupHeader extends StatelessWidget {
  const _GroupHeader({required this.title, required this.count});

  final String title;
  final int count;

  @override
  Widget build(BuildContext context) {
    final s = DashboardStyle.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 0, 0, 10),
      child: Row(
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              letterSpacing: 1,
              color: s.muted,
            ),
          ),
          const Spacer(),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: s.isDark
                  ? AppPalette.rose.withValues(alpha: 0.18)
                  : AppPalette.roseSoft,
              borderRadius: BorderRadius.circular(99),
            ),
            child: Text(
              '$count Sesi Dicatat',
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                color: AppPalette.rose,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HistoryCard extends StatelessWidget {
  const _HistoryCard({
    required this.item,
    required this.onTap,
    required this.isDeleting,
    required this.deleteMode,
  });

  final SleepHistoryItem item;
  final VoidCallback onTap;
  final bool isDeleting;
  final bool deleteMode;

  static final _dateFmt = DateFormat('EEE, d MMM', 'id');

  String get _subtitle {
    final d = DateTime.tryParse(item.dateIso);
    final date = d == null ? item.date : _dateFmt.format(d);
    final start = item.sleepTime;
    final end = item.wakeTime;
    if (start == null || end == null) return date;
    return '$date · $start – $end';
  }

  String get _wakeLine {
    if (item.nightWakings <= 0) return 'Tidur lelap tanpa interupsi';
    final notes = item.notes?.trim();
    final extra = (notes != null && notes.isNotEmpty)
        ? ' ($notes)'
        : (item.awakeDuration > 0 ? ' (±${item.awakeDuration} mnt)' : '');
    return 'Terbangun: ${item.nightWakings}x$extra';
  }

  @override
  Widget build(BuildContext context) {
    final s = DashboardStyle.of(context);
    final score = item.score;
    final accent = _scoreColor(score);
    final mood = _moods[item.mood];

    return Opacity(
      opacity: isDeleting ? 0.5 : 1,
      child: Material(
        color: s.card,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          onTap: isDeleting ? null : onTap,
          borderRadius: BorderRadius.circular(20),
          child: Container(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: deleteMode
                    ? _danger.withValues(alpha: 0.55)
                    : (s.isDark ? s.hairline : AppPalette.cardBorder),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: s.isDark
                            ? AppPalette.lavender.withValues(alpha: 0.2)
                            : AppPalette.lavenderSoft,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Icon(
                        Icons.bedtime_rounded,
                        size: 22,
                        color: AppPalette.lavender,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.sleepDuration,
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.3,
                              color: s.ink,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            _subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 12.5, color: s.muted),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    if (deleteMode)
                      isDeleting
                          ? const SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: _danger,
                              ),
                            )
                          : const Icon(
                              Icons.delete_outline_rounded,
                              color: _danger,
                            )
                    else
                      Container(
                        width: 54,
                        padding: const EdgeInsets.symmetric(vertical: 7),
                        decoration: BoxDecoration(
                          color: s.isDark
                              ? accent.withValues(alpha: 0.18)
                              : _scoreSoft(score),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Column(
                          children: [
                            Text(
                              '$score',
                              style: TextStyle(
                                fontSize: 19,
                                height: 1.1,
                                fontWeight: FontWeight.w800,
                                color: _scoreInk(score),
                              ),
                            ),
                            Text(
                              'SKOR',
                              style: TextStyle(
                                fontSize: 9,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.8,
                                color: _scoreInk(score).withValues(alpha: 0.75),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    _Pill(
                      dot: accent,
                      label: item.statusLabel,
                      fg: _scoreInk(score),
                      bg: s.isDark
                          ? accent.withValues(alpha: 0.18)
                          : _scoreSoft(score),
                    ),
                    if (mood != null)
                      _Pill(
                        label: '${mood.$2} ${mood.$1}',
                        fg: s.ink,
                        bg: s.isDark ? s.track : const Color(0xFFF6F7FB),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Icon(
                      item.nightWakings > 0
                          ? Icons.nightlight_outlined
                          : Icons.check_circle_outline_rounded,
                      size: 15,
                      color: item.nightWakings > 0
                          ? AppPalette.amberDeep
                          : AppPalette.green,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        _wakeLine,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12.5, color: s.muted),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({
    required this.label,
    required this.fg,
    required this.bg,
    this.dot,
  });

  final String label;
  final Color fg;
  final Color bg;
  final Color? dot;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (dot != null) ...[
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }
}

class _GradientButton extends StatelessWidget {
  const _GradientButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: AppPalette.buttonGradient,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: AppPalette.rose.withValues(alpha: 0.3),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.add_rounded, color: Colors.white, size: 20),
                const SizedBox(width: 8),
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
