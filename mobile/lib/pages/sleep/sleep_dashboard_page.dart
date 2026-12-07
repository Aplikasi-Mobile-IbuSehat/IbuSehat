import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:mobile/models/sleep_today_model.dart';
import 'package:mobile/models/sleep_weekly_summary_model.dart';
import 'package:mobile/pages/beranda/widgets/dashboard_style.dart';
import 'package:mobile/pages/catat_tidur_page.dart';
import 'package:mobile/pages/riwayat_tidur_page.dart';
import 'package:mobile/pages/sleep/widgets/hasil_skor_tidur_dialog.dart';
import 'package:mobile/pages/sleep/widgets/sleep_dashboard_skeleton.dart';
import 'package:mobile/services/sleep_service.dart';
import 'package:mobile/theme/app_colors.dart';
import 'package:mobile/widgets/app_action_button.dart';
import 'package:mobile/widgets/custom_toast.dart';

const _rose = AppPalette.rose;
const _green = AppPalette.green;

/// Target tidur per malam (jam) untuk garis target di grafik.
const double _targetHours = 7;

/// Tinggi isi terkecil (skor + tiga kartu + ringkasan mingguan). Di layar
/// yang lebih pendek halaman boleh tergulir agar tidak ada yang terpotong.
const double _minContentHeight = 560;

/// "Pelacakan Tidur": satu layar tanpa gulir — skor, tiga angka ringkas, dan
/// ringkasan durasi mingguan yang mengisi sisa ruang.
class SleepDashboardPage extends StatefulWidget {
  const SleepDashboardPage({super.key});

  @override
  State<SleepDashboardPage> createState() => _SleepDashboardPageState();
}

class _SleepDashboardPageState extends State<SleepDashboardPage> {
  final SleepService _sleepService = SleepService();

  String _selectedPeriod = 'hari';
  SleepTodayModel? _hariIniData;
  SleepWeeklySummaryModel? _mingguIniData;
  bool _isLoading = false;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    _fetchData();
  }

  Future<void> _fetchData() async {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
      _loadError = null;
    });

    try {
      if (_selectedPeriod == 'hari') {
        final results = await Future.wait([
          _sleepService.fetchToday(),
          _sleepService.fetchWeeklySummary(),
        ]);
        if (!mounted) return;
        setState(() {
          _hariIniData = results[0] as SleepTodayModel;
          _mingguIniData = results[1] as SleepWeeklySummaryModel;
        });
      } else {
        final weekly = await _sleepService.fetchWeeklySummary();
        if (!mounted) return;
        setState(() => _mingguIniData = weekly);
      }
    } on SleepServiceException catch (e) {
      if (!mounted) return;
      setState(() => _loadError = e.message);
      CustomToast.show(context, e.message, isError: true);
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadError = 'Gagal memuat data. Coba lagi.');
      CustomToast.show(context, 'Gagal memuat data. Coba lagi.', isError: true);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _openCatatTidur() async {
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (context) => const CatatTidurPage()),
    );
    if (saved == true && mounted) await _fetchData();
  }

  void _openRiwayat() {
    Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (context) => const RiwayatTidurPage()),
    );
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
                'Skor 0–100 dihitung dari durasi tidur, jam tidur dan bangun, '
                'jumlah terbangun di malam hari, serta suasana hati. Target '
                'tidur dewasa sekitar 7–8 jam per malam; selisih dari target '
                'dihitung sebagai utang tidur.',
                style: TextStyle(fontSize: 14, height: 1.5, color: s.muted),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openTodayDetail() async {
    final logId = _hariIniData?.sleepLogId;
    if (logId == null || logId <= 0) {
      await _openCatatTidur();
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
          child: Center(child: CircularProgressIndicator(color: _rose)),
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
      debugPrint('SleepDashboardPage._openTodayDetail: $e\n$st');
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

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _Header(onBack: () => Navigator.pop(context), onInfo: _showInfo),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
              child: _PeriodTabs(
                value: _selectedPeriod,
                onChanged: (value) {
                  if (_selectedPeriod == value) return;
                  setState(() => _selectedPeriod = value);
                  _fetchData();
                },
              ),
            ),
            Expanded(child: _buildBody(s)),
          ],
        ),
      ),
      bottomNavigationBar: StickyActionBar(
        fade: false,
        child: Row(
          children: [
            _AddButton(onTap: _openCatatTidur),
            const SizedBox(width: 12),
            Expanded(
              child: AppActionButton(
                label: 'Lihat Riwayat Tidur Lengkap  ›',
                onPressed: _openRiwayat,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(DashboardStyle s) {
    if (_isLoading) return const SleepDashboardSkeleton();

    if (_loadError != null && _mingguIniData == null && _hariIniData == null) {
      return _ErrorView(message: _loadError!, onRetry: _fetchData);
    }

    final isToday = _selectedPeriod == 'hari';
    final weekly = _mingguIniData;

    // Kartu skor + tiga angka: data hari ini atau rata-rata minggu ini.
    Widget top;
    if (isToday) {
      final today = _hariIniData;
      if (today?.hasData ?? false) {
        top = _ScoreAndStats(
          title: 'SKOR TIDUR HARI INI',
          score: today!.score ?? 0,
          category: today.category,
          durationLabel: 'Durasi Tidur',
          duration: today.sleepDuration,
          sleepTime: today.sleepTime,
          wakeTime: today.wakeTime,
          onTapScore: _openTodayDetail,
        );
      } else {
        top = _EmptyCard(
          message: 'Belum ada data tidur hari ini',
          onCatat: _openCatatTidur,
        );
      }
    } else {
      if (weekly?.hasData ?? false) {
        top = _ScoreAndStats(
          title: 'RATA-RATA SKOR TIDUR',
          score: weekly!.averageScore ?? 0,
          category: weekly.averageCategory,
          durationLabel: 'Rata-rata Durasi',
          duration: weekly.averageDuration,
          sleepTime: weekly.averageSleepTime,
          wakeTime: weekly.averageWakeTime,
        );
      } else {
        top = _EmptyCard(
          message: 'Belum ada data minggu ini',
          onCatat: _openCatatTidur,
        );
      }
    }

    final content = Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          top,
          const SizedBox(height: 12),
          Expanded(child: _WeeklyCard(weekly: weekly)),
        ],
      ),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxHeight >= _minContentHeight) return content;
        // Layar sangat pendek: tergulir daripada terpotong.
        return SingleChildScrollView(
          child: SizedBox(height: _minContentHeight, child: content),
        );
      },
    );
  }
}

// ── Header & tab ──────────────────────────────────────────────

class _Header extends StatelessWidget {
  const _Header({required this.onBack, required this.onInfo});

  final VoidCallback onBack;
  final VoidCallback onInfo;

  @override
  Widget build(BuildContext context) {
    final s = DashboardStyle.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Row(
        children: [
          _CircleButton(icon: Icons.arrow_back_ios_new_rounded, onTap: onBack),
          Expanded(
            child: Column(
              children: [
                Text(
                  'Pelacakan Tidur',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                    color: s.ink,
                  ),
                ),
                const SizedBox(height: 2),
                const Text(
                  'IBUSEHAT WELLNESS',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.1,
                    color: _rose,
                  ),
                ),
              ],
            ),
          ),
          _CircleButton(icon: Icons.info_outline_rounded, onTap: onInfo),
        ],
      ),
    );
  }
}

class _CircleButton extends StatelessWidget {
  const _CircleButton({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = DashboardStyle.of(context);
    return Material(
      color: s.card,
      shape: CircleBorder(
        side: BorderSide(color: s.isDark ? s.hairline : AppPalette.cardBorder),
      ),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: 44,
          height: 44,
          child: Icon(icon, size: 19, color: s.ink),
        ),
      ),
    );
  }
}

class _PeriodTabs extends StatelessWidget {
  const _PeriodTabs({required this.value, required this.onChanged});

  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final s = DashboardStyle.of(context);
    Widget tab(String label, String key) {
      final active = value == key;
      return Expanded(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => onChanged(key),
          // Warna dasar tetap; hanya alfa yang beranimasi (tanpa kedipan).
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOut,
            padding: const EdgeInsets.symmetric(vertical: 11),
            decoration: BoxDecoration(
              color: _rose.withValues(alpha: active ? 1 : 0),
              borderRadius: BorderRadius.circular(16),
            ),
            child: AnimatedDefaultTextStyle(
              duration: const Duration(milliseconds: 180),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: active ? Colors.white : s.muted,
              ),
              child: Text(label),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: s.isDark ? s.track : const Color(0xFFFFE9EF),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [tab('Hari Ini', 'hari'), tab('Minggu Ini', 'minggu')],
      ),
    );
  }
}

// ── Skor + tiga angka ─────────────────────────────────────────

String _qualityText(String? category) {
  final c = (category ?? '').toLowerCase();
  if (c.isEmpty || c == '-') return '-';
  if (c.contains('good') || c.contains('baik')) {
    return c.contains('sangat') ? 'Sangat Baik' : 'Baik';
  }
  if (c.contains('fair') || c.contains('cukup')) return 'Cukup';
  if (c.contains('poor') || c.contains('kurang')) return 'Kurang';
  if (c.contains('bad') || c.contains('buruk')) return 'Buruk';
  return category!;
}

class _ScoreAndStats extends StatelessWidget {
  const _ScoreAndStats({
    required this.title,
    required this.score,
    required this.category,
    required this.durationLabel,
    required this.duration,
    required this.sleepTime,
    required this.wakeTime,
    this.onTapScore,
  });

  final String title;
  final int score;
  final String? category;
  final String durationLabel;
  final String? duration;
  final String? sleepTime;
  final String? wakeTime;
  final VoidCallback? onTapScore;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _ScoreCard(
          title: title,
          score: score,
          category: category,
          onTap: onTapScore,
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _StatCard(
                icon: Icons.bedtime_rounded,
                color: AppPalette.purple,
                label: durationLabel,
                value: duration ?? '-',
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _StatCard(
                icon: Icons.schedule_rounded,
                color: AppPalette.sky,
                label: 'Mulai Tidur',
                value: sleepTime ?? '-',
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _StatCard(
                icon: Icons.wb_sunny_rounded,
                color: AppPalette.amber,
                label: 'Jam Bangun',
                value: wakeTime ?? '-',
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.child, this.padding, this.onTap});

  final Widget child;
  final EdgeInsetsGeometry? padding;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final s = DashboardStyle.of(context);
    final box = Container(
      width: double.infinity,
      padding: padding ?? const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: s.card,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: s.isDark ? s.hairline : AppPalette.cardBorder,
        ),
      ),
      child: child,
    );
    if (onTap == null) return box;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: box,
    );
  }
}

class _ScoreCard extends StatelessWidget {
  const _ScoreCard({
    required this.title,
    required this.score,
    required this.category,
    this.onTap,
  });

  final String title;
  final int score;
  final String? category;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final s = DashboardStyle.of(context);
    final progress = score.clamp(0, 100) / 100;
    // Status ringkas dari skor (lencana di kanan atas).
    final (badge, badgeColor) = score >= 85
        ? ('Optimal', _green)
        : score >= 70
        ? ('Baik', AppPalette.sky)
        : score >= 50
        ? ('Cukup', AppPalette.amberDeep)
        : ('Perlu Perhatian', const Color(0xFFD64545));

    return _Card(
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: const BoxDecoration(
                  color: _rose,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.6,
                    color: s.muted,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: badgeColor.withValues(alpha: s.isDark ? 0.22 : 0.12),
                  borderRadius: BorderRadius.circular(99),
                  border: Border.all(color: badgeColor.withValues(alpha: 0.35)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: badgeColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      badge,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: badgeColor,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              SizedBox(
                width: 108,
                height: 108,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox(
                      width: 108,
                      height: 108,
                      child: CircularProgressIndicator(
                        value: progress,
                        strokeWidth: 11,
                        backgroundColor: s.isDark
                            ? s.track
                            : const Color(0xFFFFE3EB),
                        color: _rose,
                        strokeCap: StrokeCap.round,
                      ),
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '$score',
                          style: TextStyle(
                            fontSize: 34,
                            fontWeight: FontWeight.w800,
                            color: s.ink,
                            height: 1,
                          ),
                        ),
                        Text(
                          '/ 100',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: s.muted,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 22),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _qualityText(category),
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: s.ink,
                      ),
                    ),
                    if (onTap != null) ...[
                      const SizedBox(height: 4),
                      const Text(
                        'Lihat detail  ›',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: _rose,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.icon,
    required this.color,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final Color color;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final s = DashboardStyle.of(context);
    return _Card(
      padding: const EdgeInsets.fromLTRB(12, 12, 10, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: color.withValues(alpha: s.isDark ? 0.22 : 0.13),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(icon, size: 18, color: color),
          ),
          const SizedBox(height: 10),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 11.5, color: s.muted),
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: s.ink,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyCard extends StatelessWidget {
  const _EmptyCard({required this.message, required this.onCatat});

  final String message;
  final VoidCallback onCatat;

  @override
  Widget build(BuildContext context) {
    final s = DashboardStyle.of(context);
    return _Card(
      padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 20),
      child: Column(
        children: [
          Icon(
            Icons.bedtime_outlined,
            size: 44,
            color: _rose.withValues(alpha: 0.4),
          ),
          const SizedBox(height: 10),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w600,
              color: s.muted,
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: 180,
            child: AppActionButton(
              label: 'Catat Sekarang',
              height: 46,
              onPressed: onCatat,
            ),
          ),
        ],
      ),
    );
  }
}

// ── Ringkasan durasi mingguan ─────────────────────────────────

class _WeeklyCard extends StatelessWidget {
  const _WeeklyCard({required this.weekly});

  final SleepWeeklySummaryModel? weekly;

  Color _qualityColor(String? color) {
    return switch (color) {
      'green' => _green,
      'orange' => AppPalette.amberDeep,
      'red' => const Color(0xFFD64545),
      _ => const Color(0xFF9CA3AF),
    };
  }

  @override
  Widget build(BuildContext context) {
    final s = DashboardStyle.of(context);
    final w = weekly;

    if (w == null || !w.hasData) {
      return _Card(
        child: Center(
          child: Text(
            'Belum ada ringkasan mingguan',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: s.muted,
            ),
          ),
        ),
      );
    }

    final days = w.chart;
    final n = days.isEmpty ? 7 : days.length;
    final end = DateTime.now();
    final start = end.subtract(Duration(days: n - 1));
    final fmt = DateFormat('d MMM', 'id');
    final range =
        '${fmt.format(start)} - ${fmt.format(end)} ($n Hari Terakhir)';

    return _Card(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Ringkasan Durasi Mingguan',
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w800,
                        color: s.ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      range,
                      style: TextStyle(fontSize: 11.5, color: s.muted),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: s.isDark
                      ? AppPalette.sky.withValues(alpha: 0.2)
                      : AppPalette.skySoft,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Text(
                  'Target 7-8 Jam',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: AppPalette.skyStrong,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(
              color: s.isDark ? s.track : const Color(0xFFFFF4F7),
              borderRadius: BorderRadius.circular(16),
            ),
            child: IntrinsicHeight(
              child: Row(
                children: [
                  _MiniStat(
                    label: 'Rata-rata',
                    value: w.averageDuration ?? '-',
                  ),
                  _MiniDivider(color: s.hairline),
                  _MiniStat(
                    label: 'Utang Tidur',
                    value: w.totalDebt,
                    color: _green,
                  ),
                  _MiniDivider(color: s.hairline),
                  _MiniStat(
                    label: 'Status',
                    value: w.qualityLabel,
                    color: _qualityColor(w.qualityColor),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 6),
          Expanded(child: _DurationBars(days: days)),
        ],
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat({required this.label, required this.value, this.color});

  final String label;
  final String value;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final s = DashboardStyle.of(context);
    return Expanded(
      child: Column(
        children: [
          Text(label, style: TextStyle(fontSize: 11.5, color: s.muted)),
          const SizedBox(height: 3),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: color ?? s.ink,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniDivider extends StatelessWidget {
  const _MiniDivider({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) =>
      VerticalDivider(width: 1, thickness: 1, color: color);
}

/// Grafik batang durasi 7 hari: nilai di atas batang, garis target putus-putus
/// (7 jam), dan hari ini disorot. Dilukis dengan widget biasa (tanpa pustaka
/// grafik) agar ringan.
class _DurationBars extends StatelessWidget {
  const _DurationBars({required this.days});

  final List<SleepChartDay> days;

  static const double _labelH = 16;
  static const double _dayH = 22;

  @override
  Widget build(BuildContext context) {
    final s = DashboardStyle.of(context);

    if (days.isEmpty) {
      return Center(
        child: Text(
          'Belum ada data grafik',
          style: TextStyle(color: s.muted, fontSize: 13),
        ),
      );
    }

    final hours = [for (final d in days) d.durationMinutes / 60];
    final peak = hours.fold<double>(0, (a, b) => a > b ? a : b);
    final maxY = (_targetHours * 1.3 > peak * 1.12)
        ? _targetHours * 1.3
        : peak * 1.12;
    final soft = s.isDark
        ? _rose.withValues(alpha: 0.32)
        : const Color(0xFFFFC9D6);

    return LayoutBuilder(
      builder: (context, constraints) {
        final plotH = (constraints.maxHeight - _dayH).clamp(40.0, 600.0);
        final barArea = plotH - _labelH;
        final targetY = barArea * (_targetHours / maxY);

        return Column(
          children: [
            SizedBox(
              height: plotH,
              child: Stack(
                children: [
                  // Garis target putus-putus + labelnya.
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: targetY,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        const Text(
                          'Garis Target: 7 Jam',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: AppPalette.skyStrong,
                          ),
                        ),
                        const SizedBox(height: 2),
                        SizedBox(
                          height: 1,
                          width: double.infinity,
                          child: CustomPaint(
                            painter: _DashedLine(
                              color: AppPalette.skyStrong.withValues(
                                alpha: 0.7,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      for (var i = 0; i < days.length; i++)
                        Expanded(
                          child: _Bar(
                            hours: hours[i],
                            barHeight: hours[i] <= 0
                                ? 4
                                : (barArea * hours[i] / maxY).clamp(
                                    6.0,
                                    barArea,
                                  ),
                            isToday: i == days.length - 1,
                            soft: soft,
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            SizedBox(
              height: _dayH,
              child: Row(
                children: [
                  for (var i = 0; i < days.length; i++)
                    Expanded(
                      child: Center(
                        child: Text(
                          days[i].day,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: i == days.length - 1
                                ? FontWeight.w800
                                : FontWeight.w600,
                            color: i == days.length - 1 ? _rose : s.muted,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({
    required this.hours,
    required this.barHeight,
    required this.isToday,
    required this.soft,
  });

  final double hours;
  final double barHeight;
  final bool isToday;
  final Color soft;

  @override
  Widget build(BuildContext context) {
    final s = DashboardStyle.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          SizedBox(
            height: _DurationBars._labelH,
            child: hours <= 0
                ? null
                : FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      '${hours.toStringAsFixed(1)}j',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: isToday ? FontWeight.w800 : FontWeight.w600,
                        color: isToday ? _rose : s.muted,
                      ),
                    ),
                  ),
          ),
          Container(
            height: barHeight,
            decoration: BoxDecoration(
              color: isToday ? _rose : soft,
              borderRadius: BorderRadius.circular(10),
            ),
          ),
        ],
      ),
    );
  }
}

class _DashedLine extends CustomPainter {
  const _DashedLine({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.2;
    const dash = 4.0, gap = 3.0;
    double x = 0;
    while (x < size.width) {
      canvas.drawLine(
        Offset(x, 0),
        Offset((x + dash).clamp(0, size.width), 0),
        paint,
      );
      x += dash + gap;
    }
  }

  @override
  bool shouldRepaint(covariant _DashedLine old) => old.color != color;
}

// ── Tombol bawah & kesalahan ──────────────────────────────────

class _AddButton extends StatelessWidget {
  const _AddButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = DashboardStyle.of(context);
    return Material(
      color: s.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(
          color: s.isDark ? s.hairline : const Color(0xFFFFD3DF),
        ),
      ),
      child: InkWell(
        customBorder: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        onTap: onTap,
        child: const SizedBox(
          width: 54,
          height: 54,
          child: Icon(Icons.add_rounded, size: 26, color: _rose),
        ),
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final s = DashboardStyle.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.cloud_off_rounded, size: 48, color: s.faint),
            const SizedBox(height: 16),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: s.ink,
              ),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: 170,
              child: AppActionButton(
                label: 'Coba Lagi',
                height: 46,
                onPressed: onRetry,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
