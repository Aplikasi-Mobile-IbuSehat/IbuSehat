import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:mobile/models/sleep_log_result.dart';
import 'package:mobile/pages/beranda/widgets/dashboard_style.dart';
import 'package:mobile/pages/sleep/widgets/hasil_skor_tidur_dialog.dart';
import 'package:mobile/services/sleep_service.dart';
import 'package:mobile/widgets/app_page_background.dart';
import 'package:mobile/theme/app_colors.dart';

const _pink = AppPalette.rose;
const _pinkSoft = AppPalette.roseSoft;

/// Jam tidur yang disarankan (ditampilkan sebagai acuan).
const _targetBedtime = '22:00';

class _MoodOption {
  const _MoodOption({
    required this.value,
    required this.label,
    required this.emoji,
  });

  /// Nilai yang dikirim ke API (lihat SleepLogController).
  final String value;
  final String label;
  final String emoji;
}

const _moodOptions = [
  _MoodOption(value: 'sangat_baik', label: 'Segar', emoji: '🥰'),
  _MoodOption(value: 'baik', label: 'Baik', emoji: '😊'),
  _MoodOption(value: 'netral', label: 'Cukup', emoji: '😐'),
  _MoodOption(value: 'buruk', label: 'Lelah', emoji: '🥱'),
  _MoodOption(value: 'sangat_buruk', label: 'Drop', emoji: '😫'),
];

/// Catat kualitas tidur semalam: jam mulai tidur & bangun, interupsi malam
/// (terbangun & lama terjaga, mis. karena menyusui), dan kondisi saat bangun.
/// Tombol bawah mengirim data lalu menampilkan skor tidur.
class CatatTidurPage extends StatefulWidget {
  const CatatTidurPage({super.key});

  @override
  State<CatatTidurPage> createState() => _CatatTidurPageState();
}

class _CatatTidurPageState extends State<CatatTidurPage> {
  final _sleepService = SleepService();
  final _timeFmt = DateFormat('HH:mm');

  TimeOfDay _jamTidur = const TimeOfDay(hour: 22, minute: 30);
  TimeOfDay _jamBangun = const TimeOfDay(hour: 5, minute: 50);
  int _terbangun = 0;
  int _lamaTerjaga = 0;
  String _mood = 'baik';
  bool _isLoading = false;
  bool _hasSubmitted = false;

  String _formatTime(TimeOfDay time) {
    final dt = DateTime(2026, 1, 1, time.hour, time.minute);
    return _timeFmt.format(dt);
  }

  /// Lama di ranjang (menit), melewati tengah malam bila perlu.
  int get _minutesInBed {
    final start = _jamTidur.hour * 60 + _jamTidur.minute;
    final end = _jamBangun.hour * 60 + _jamBangun.minute;
    final diff = end - start;
    return diff <= 0 ? diff + 24 * 60 : diff;
  }

  String get _durationLabel {
    final h = _minutesInBed ~/ 60;
    final m = _minutesInBed % 60;
    return m == 0 ? '${h}j' : '${h}j ${m}m';
  }

  /// Keterangan singkat jam bangun.
  String get _wakeLabel {
    final h = _jamBangun.hour;
    if (h >= 3 && h < 6) return 'Subuh Segar';
    if (h >= 6 && h < 9) return 'Pagi Cerah';
    if (h >= 9 && h < 12) return 'Bangun Siang';
    return 'Jam Tak Biasa';
  }

  Future<void> _pickTime({required bool isSleep}) async {
    final s = DashboardStyle.of(context);
    final initial = isSleep ? _jamTidur : _jamBangun;

    int tempHour = initial.hour;
    int tempMinute = initial.minute;

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: s.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        final hourController = FixedExtentScrollController(
          initialItem: tempHour,
        );
        final minuteController = FixedExtentScrollController(
          initialItem: tempMinute,
        );

        Widget wheel({
          required FixedExtentScrollController controller,
          required int count,
          required int selected,
          required ValueChanged<int> onChanged,
        }) {
          return SizedBox(
            width: 90,
            child: ListWheelScrollView.useDelegate(
              controller: controller,
              itemExtent: 48,
              perspective: 0.004,
              diameterRatio: 1.4,
              physics: const FixedExtentScrollPhysics(),
              onSelectedItemChanged: onChanged,
              childDelegate: ListWheelChildBuilderDelegate(
                childCount: count,
                builder: (ctx, i) {
                  final isSelected = selected == i;
                  return Center(
                    child: AnimatedDefaultTextStyle(
                      duration: const Duration(milliseconds: 180),
                      style: TextStyle(
                        fontSize: isSelected ? 30 : 22,
                        fontWeight: isSelected
                            ? FontWeight.w800
                            : FontWeight.w400,
                        color: isSelected ? _pink : s.faint,
                      ),
                      child: Text(i.toString().padLeft(2, '0')),
                    ),
                  );
                },
              ),
            ),
          );
        }

        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return SafeArea(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(height: 12),
                  Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: s.hairline,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        TextButton(
                          onPressed: () => Navigator.pop(ctx),
                          child: Text(
                            'Batal',
                            style: TextStyle(
                              color: s.muted,
                              fontWeight: FontWeight.w600,
                              fontSize: 15,
                            ),
                          ),
                        ),
                        Text(
                          isSleep ? 'Mulai Tidur' : 'Bangun Pagi',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: s.ink,
                          ),
                        ),
                        TextButton(
                          onPressed: () {
                            setState(() {
                              final picked = TimeOfDay(
                                hour: tempHour,
                                minute: tempMinute,
                              );
                              if (isSleep) {
                                _jamTidur = picked;
                              } else {
                                _jamBangun = picked;
                              }
                            });
                            Navigator.pop(ctx);
                          },
                          child: const Text(
                            'Simpan',
                            style: TextStyle(
                              color: _pink,
                              fontWeight: FontWeight.w700,
                              fontSize: 15,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Divider(height: 1, color: s.hairline),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 180,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Positioned(
                          left: 40,
                          right: 40,
                          child: Container(
                            height: 48,
                            decoration: BoxDecoration(
                              color: _pink.withValues(
                                alpha: s.isDark ? 0.18 : 0.08,
                              ),
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                        ),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            wheel(
                              controller: hourController,
                              count: 24,
                              selected: tempHour,
                              onChanged: (v) =>
                                  setModalState(() => tempHour = v),
                            ),
                            Text(
                              ':',
                              style: TextStyle(
                                fontSize: 28,
                                fontWeight: FontWeight.w800,
                                color: s.ink,
                              ),
                            ),
                            wheel(
                              controller: minuteController,
                              count: 60,
                              selected: tempMinute,
                              onChanged: (v) =>
                                  setModalState(() => tempMinute = v),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _hitungSkor() async {
    setState(() => _isLoading = true);
    try {
      final result = await _sleepService.submitSleepLog(
        SleepLogRequest(
          sleepTime: _formatTime(_jamTidur),
          wakeTime: _formatTime(_jamBangun),
          nightWakings: _terbangun,
          awakeDuration: _lamaTerjaga,
          mood: _mood,
        ),
      );
      if (!mounted) return;

      setState(() {
        _isLoading = false;
        _hasSubmitted = true;
      });

      try {
        await showHasilSkorTidurDialog(
          context,
          result.toDataMap(),
          showLihatRiwayatButton: true,
        );
      } catch (e, st) {
        debugPrint('CatatTidurPage showHasilSkor: $e\n$st');
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Data tersimpan (skor ${result.score}), tetapi gagal menampilkan hasil.',
            ),
            backgroundColor: Colors.orange.shade800,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } on SleepServiceException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.message),
          backgroundColor: Colors.red.shade700,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e, st) {
      debugPrint('CatatTidurPage._hitungSkor: $e\n$st');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text(
            'Gagal menghitung skor. Periksa koneksi ke server lalu coba lagi.',
          ),
          backgroundColor: Colors.red.shade700,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _showInfo() {
    final s = DashboardStyle.of(context);
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: s.card,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Tentang skor tidur',
                style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  color: s.ink,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Skor dihitung dari lama tidur, seberapa sering Bunda '
                'terbangun (mis. untuk menyusui) beserta lamanya, dan '
                'kondisi saat bangun.\n\n'
                'Tidur ibu menyusui memang sering terputus. Catat apa '
                'adanya agar polanya terpantau dan Bunda bisa mencari '
                'waktu istirahat tambahan, mis. ikut tidur saat si kecil '
                'tidur.',
                style: TextStyle(fontSize: 14, height: 1.5, color: s.muted),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = DashboardStyle.of(context);
    final insets = MediaQuery.paddingOf(context);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_isLoading) Navigator.pop(context, _hasSubmitted);
      },
      child: AppPageBackground(
        soft: true,
        child: Scaffold(
          backgroundColor: Colors.transparent,
          body: Column(
            children: [
              _Header(
                topInset: insets.top,
                onBack: _isLoading
                    ? null
                    : () => Navigator.pop(context, _hasSubmitted),
                onInfo: _showInfo,
              ),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, box) {
                    final padding = EdgeInsets.fromLTRB(
                      20,
                      16,
                      20,
                      20 + insets.bottom,
                    );
                    // Layar cukup tinggi: isi mengisi penuh tanpa ruang
                    // kosong di bawah. Layar pendek: tetap bisa digulir.
                    if (box.maxHeight >= _minContentHeight) {
                      return Padding(
                        padding: padding,
                        child: _content(s, fill: true),
                      );
                    }
                    return ListView(
                      padding: padding,
                      children: [_content(s, fill: false)],
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Tinggi minimum isi (tanpa header) agar mode "isi penuh" tidak meluap.
  static const double _minContentHeight = 660;

  /// Isi halaman. [fill] true: kartu interupsi & pilihan mood membesar
  /// mengisi sisa tinggi layar, tombol tetap langsung di bawah mood.
  Widget _content(DashboardStyle s, {required bool fill}) {
    Widget grow(int flex, Widget child) =>
        fill ? Expanded(flex: flex, child: child) : child;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SleepWindowCard(
          sleepTime: _formatTime(_jamTidur),
          wakeTime: _formatTime(_jamBangun),
          wakeLabel: _wakeLabel,
          duration: _durationLabel,
          onPickSleep: () => _pickTime(isSleep: true),
          onPickWake: () => _pickTime(isSleep: false),
        ),
        const SizedBox(height: 20),
        _SectionTitle(
          title: 'INTERUPSI MALAM',
          trailing: Text(
            'Menyusui & Terjaga',
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: s.muted,
            ),
          ),
        ),
        const SizedBox(height: 10),
        grow(
          3,
          _maybeIntrinsic(
            fill,
            Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _CounterCard(
                    icon: Icons.cloud_outlined,
                    color: _pink,
                    soft: _pinkSoft,
                    title: 'Terbangun',
                    subtitle: 'Frekuensi',
                    value: _terbangun,
                    unit: 'x',
                    step: 1,
                    onChanged: (v) => setState(() => _terbangun = v),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _CounterCard(
                    icon: Icons.schedule_rounded,
                    color: _pink,
                    soft: _pinkSoft,
                    title: 'Lama Terjaga',
                    subtitle: 'Total durasi',
                    value: _lamaTerjaga,
                    unit: 'm',
                    step: 5,
                    onChanged: (v) => setState(() => _lamaTerjaga = v),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
        const _SectionTitle(
          title: 'KONDISI FISIK & MOOD',
          trailing: Text(
            'Wajib diisi',
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: _pink,
            ),
          ),
        ),
        const SizedBox(height: 10),
        grow(
          2,
          Row(
            crossAxisAlignment: fill
                ? CrossAxisAlignment.stretch
                : CrossAxisAlignment.center,
            children: [
              for (var i = 0; i < _moodOptions.length; i++) ...[
                if (i > 0) const SizedBox(width: 8),
                Expanded(
                  child: _MoodChip(
                    option: _moodOptions[i],
                    selected: _mood == _moodOptions[i].value,
                    onTap: () => setState(() => _mood = _moodOptions[i].value),
                  ),
                ),
              ],
            ],
          ),
        ),
        // Tombol langsung di bawah pilihan mood (tanpa ruang
        // kosong); ikut tergulir bila layar pendek.
        const SizedBox(height: 22),
        _SubmitButton(
          loading: _isLoading,
          onTap: _isLoading ? null : _hitungSkor,
        ),
      ],
    );
  }

  /// Saat digulir, tinggi kedua kartu disamakan dengan IntrinsicHeight;
  /// saat mengisi layar, tingginya sudah diatur oleh Expanded.
  Widget _maybeIntrinsic(bool fill, Widget child) =>
      fill ? child : IntrinsicHeight(child: child);
}

// ── Header ────────────────────────────────────────────────────

/// Bilah atas putih yang terpisah dari isi (seperti halaman Streak).
class _Header extends StatelessWidget {
  const _Header({
    required this.topInset,
    required this.onBack,
    required this.onInfo,
  });

  final double topInset;
  final VoidCallback? onBack;
  final VoidCallback onInfo;

  @override
  Widget build(BuildContext context) {
    final s = DashboardStyle.of(context);
    return Container(
      padding: EdgeInsets.fromLTRB(16, topInset + 18, 16, 14),
      decoration: BoxDecoration(
        color: s.card,
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(26)),
        border: s.isDark ? Border(bottom: BorderSide(color: s.hairline)) : null,
        boxShadow: s.isDark
            ? null
            : [
                BoxShadow(
                  color: _pink.withValues(alpha: 0.1),
                  blurRadius: 20,
                  offset: const Offset(0, 6),
                ),
              ],
      ),
      child: Row(
        children: [
          _CircleButton(
            icon: Icons.chevron_left_rounded,
            tooltip: 'Kembali',
            onTap: onBack,
          ),
          Expanded(
            child: Column(
              children: [
                const Text(
                  'IBUSEHAT POSTPARTUM',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.6,
                    color: _pink,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  'Catat Kualitas Tidur',
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -0.4,
                    height: 1.1,
                    color: s.ink,
                  ),
                ),
              ],
            ),
          ),
          _CircleButton(
            icon: Icons.info_outline_rounded,
            tooltip: 'Tentang skor tidur',
            onTap: onInfo,
          ),
        ],
      ),
    );
  }
}

class _CircleButton extends StatelessWidget {
  const _CircleButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final s = DashboardStyle.of(context);
    return Tooltip(
      message: tooltip,
      child: Material(
        color: s.card,
        shape: CircleBorder(
          side: BorderSide(
            color: s.isDark ? s.hairline : const Color(0xFFF1E4EA),
          ),
        ),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: 40,
            height: 40,
            child: Icon(icon, size: 21, color: s.ink),
          ),
        ),
      ),
    );
  }
}

// ── Jendela tidur ─────────────────────────────────────────────

BoxDecoration _whiteCard(DashboardStyle s, {double radius = 22}) =>
    BoxDecoration(
      color: s.card,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(
        color: s.isDark ? s.hairline : const Color(0xFFF3E7ED),
      ),
      boxShadow: s.isDark
          ? null
          : [
              BoxShadow(
                color: _pink.withValues(alpha: 0.06),
                blurRadius: 18,
                offset: const Offset(0, 6),
              ),
            ],
    );

class _SleepWindowCard extends StatelessWidget {
  const _SleepWindowCard({
    required this.sleepTime,
    required this.wakeTime,
    required this.wakeLabel,
    required this.duration,
    required this.onPickSleep,
    required this.onPickWake,
  });

  final String sleepTime;
  final String wakeTime;
  final String wakeLabel;
  final String duration;
  final VoidCallback onPickSleep;
  final VoidCallback onPickWake;

  @override
  Widget build(BuildContext context) {
    final s = DashboardStyle.of(context);
    // Kedua kotak jam netral; warna aksen cukup pink di ikonnya.
    final tileBg = s.isDark ? s.track : const Color(0xFFF7F7FA);
    final tileBorder = s.isDark ? s.hairline : const Color(0xFFEDEDF2);
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      decoration: _whiteCard(s),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 7,
                height: 7,
                decoration: const BoxDecoration(
                  color: _pink,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'JENDELA TIDUR SEMALAM',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.4,
                    color: s.ink,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: s.isDark ? s.track : const Color(0xFFF1F3F7),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  'Tadi Malam',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: s.muted,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _TimeTile(
                    label: 'MULAI TIDUR',
                    icon: Icons.bedtime_outlined,
                    iconColor: _pink,
                    iconBg: _pinkSoft,
                    background: tileBg,
                    border: tileBorder,
                    time: sleepTime,
                    note: 'Target: $_targetBedtime',
                    noteColor: s.muted,
                    onTap: onPickSleep,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _TimeTile(
                    label: 'BANGUN PAGI',
                    icon: Icons.wb_sunny_outlined,
                    iconColor: _pink,
                    iconBg: _pinkSoft,
                    background: tileBg,
                    border: tileBorder,
                    time: wakeTime,
                    note: wakeLabel,
                    noteColor: s.muted,
                    onTap: onPickWake,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
            decoration: BoxDecoration(
              color: s.isDark ? s.track : const Color(0xFFF5F6FA),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                const Icon(Icons.timer_outlined, size: 18, color: _pink),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Total Waktu di Ranjang',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: s.ink,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: s.card,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: s.isDark ? s.hairline : const Color(0xFFE9E6EE),
                    ),
                  ),
                  child: Text(
                    duration,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: s.ink,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TimeTile extends StatelessWidget {
  const _TimeTile({
    required this.label,
    required this.icon,
    required this.iconColor,
    required this.iconBg,
    required this.background,
    required this.border,
    required this.time,
    required this.note,
    required this.noteColor,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final Color iconColor;
  final Color iconBg;
  final Color background;
  final Color border;
  final String time;
  final String note;
  final Color noteColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = DashboardStyle.of(context);
    return Material(
      color: background,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: border),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      label,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.5,
                        color: s.muted,
                      ),
                    ),
                  ),
                  Container(
                    width: 26,
                    height: 26,
                    decoration: BoxDecoration(
                      color: s.isDark
                          ? iconColor.withValues(alpha: 0.22)
                          : iconBg,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(icon, size: 15, color: iconColor),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  color: s.card,
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: s.isDark
                      ? null
                      : [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.04),
                            blurRadius: 6,
                            offset: const Offset(0, 2),
                          ),
                        ],
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      time,
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.5,
                        color: s.ink,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Icon(
                      Icons.edit_calendar_outlined,
                      size: 16,
                      color: s.muted,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Text(
                note,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: noteColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Interupsi malam ───────────────────────────────────────────

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title, required this.trailing});

  final String title;
  final Widget trailing;

  @override
  Widget build(BuildContext context) {
    final s = DashboardStyle.of(context);
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.5,
              color: s.ink,
            ),
          ),
        ),
        trailing,
      ],
    );
  }
}

class _CounterCard extends StatelessWidget {
  const _CounterCard({
    required this.icon,
    required this.color,
    required this.soft,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.unit,
    required this.step,
    required this.onChanged,
  });

  final IconData icon;
  final Color color;
  final Color soft;
  final String title;
  final String subtitle;
  final int value;
  final String unit;
  final int step;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final s = DashboardStyle.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 14, 12, 12),
      decoration: _whiteCard(s, radius: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        // Saat kartu membesar, tombol '- / +' tetap di bawah.
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: s.isDark ? color.withValues(alpha: 0.22) : soft,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 18, color: color),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: s.ink,
                      ),
                    ),
                    Text(
                      subtitle,
                      style: TextStyle(fontSize: 11.5, color: s.muted),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: s.isDark ? s.track : const Color(0xFFF5F6FA),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                _StepButton(
                  icon: Icons.remove_rounded,
                  filled: false,
                  onTap: value > 0
                      ? () => onChanged((value - step).clamp(0, 999))
                      : null,
                ),
                Expanded(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text(
                        '$value',
                        style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                          color: s.ink,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      const SizedBox(width: 2),
                      Text(
                        unit,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: s.muted,
                        ),
                      ),
                    ],
                  ),
                ),
                _StepButton(
                  icon: Icons.add_rounded,
                  filled: true,
                  onTap: value < 999
                      ? () => onChanged((value + step).clamp(0, 999))
                      : null,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StepButton extends StatelessWidget {
  const _StepButton({
    required this.icon,
    required this.filled,
    required this.onTap,
  });

  final IconData icon;
  final bool filled;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final s = DashboardStyle.of(context);
    final enabled = onTap != null;
    return Material(
      color: filled
          ? (enabled ? _pink : _pink.withValues(alpha: 0.35))
          : s.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(11),
        side: filled
            ? BorderSide.none
            : BorderSide(
                color: s.isDark ? s.hairline : const Color(0xFFE9E6EE),
              ),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(11),
        child: SizedBox(
          width: 34,
          height: 34,
          child: Icon(
            icon,
            size: 19,
            color: filled ? Colors.white : (enabled ? s.ink : s.faint),
          ),
        ),
      ),
    );
  }
}

// ── Mood ──────────────────────────────────────────────────────

class _MoodChip extends StatelessWidget {
  const _MoodChip({
    required this.option,
    required this.selected,
    required this.onTap,
  });

  final _MoodOption option;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = DashboardStyle.of(context);
    return Semantics(
      button: true,
      selected: selected,
      label: option.label,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: selected ? _pink : s.card,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: selected
                  ? _pink
                  : (s.isDark ? s.hairline : const Color(0xFFF1E6EC)),
              width: selected ? 2 : 1,
            ),
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: _pink.withValues(alpha: 0.3),
                      blurRadius: 12,
                      offset: const Offset(0, 5),
                    ),
                  ]
                : null,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(option.emoji, style: const TextStyle(fontSize: 22)),
              const SizedBox(height: 6),
              Text(
                option.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: selected ? Colors.white : s.ink,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Tombol bawah ──────────────────────────────────────────────

class _SubmitButton extends StatelessWidget {
  const _SubmitButton({required this.loading, required this.onTap});

  final bool loading;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final s = DashboardStyle.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: onTap == null && !loading
              ? [_pink.withValues(alpha: 0.4), _pink.withValues(alpha: 0.4)]
              : const [Color(0xFFF27BA4), _pink, Color(0xFFD93A72)],
        ),
        borderRadius: BorderRadius.circular(18),
        boxShadow: s.isDark
            ? null
            : [
                BoxShadow(
                  color: _pink.withValues(alpha: 0.32),
                  blurRadius: 16,
                  offset: const Offset(0, 7),
                ),
              ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          child: SizedBox(
            height: 56,
            child: Center(
              child: loading
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        color: Colors.white,
                      ),
                    )
                  : const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.nightlight_round,
                          color: Colors.white,
                          size: 20,
                        ),
                        SizedBox(width: 8),
                        Text(
                          'Hitung Skor Tidur',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
