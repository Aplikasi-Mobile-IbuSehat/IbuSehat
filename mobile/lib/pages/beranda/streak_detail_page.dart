import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:mobile/models/streak_models.dart';
import 'package:mobile/pages/beranda/share_achievement_page.dart';
import 'package:mobile/pages/beranda/widgets/dashboard_style.dart';
import 'package:mobile/services/streak_service.dart';
import 'package:mobile/widgets/app_page_background.dart';
import 'package:mobile/theme/app_colors.dart';

const _pink = AppPalette.rose;
const _pinkLight = AppPalette.roseGlow;
const _blue = AppPalette.sky;
const _amber = AppPalette.amber;

/// Detail streak "Streak Pemulihan": kartu gelap berisi streak saat ini dan
/// kemajuan menuju rekor, tiga statistik, kalender bulanan (hari aktif yang
/// berturut-turut tersambung menjadi kapsul pink), dan tombol bagikan.
class StreakDetailPage extends StatefulWidget {
  const StreakDetailPage({
    super.key,
    required this.currentStreak,
    required this.longestStreak,
  });

  final int currentStreak;
  final int longestStreak;

  @override
  State<StreakDetailPage> createState() => _StreakDetailPageState();
}

class _StreakDetailPageState extends State<StreakDetailPage> {
  StreakData? _streakData;
  bool _isLoading = true;
  bool _loadFailed = false;
  DateTime _selectedMonth = DateTime(DateTime.now().year, DateTime.now().month);

  int get _current => _streakData?.streakActive ?? widget.currentStreak;
  int get _longest => _streakData?.streakLongest ?? widget.longestStreak;

  bool get _isCurrentMonth {
    final now = DateTime.now();
    return _selectedMonth.year == now.year && _selectedMonth.month == now.month;
  }

  @override
  void initState() {
    super.initState();
    _fetchData();
  }

  Future<void> _fetchData() async {
    setState(() {
      _isLoading = true;
      _loadFailed = false;
    });

    try {
      final data = await StreakService().getStreakData(
        year: _selectedMonth.year,
        month: _selectedMonth.month,
      );
      if (!mounted) return;
      setState(() {
        _streakData = data;
        _isLoading = false;
      });
    } catch (e) {
      debugPrint('Error fetching streak data: $e');
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _loadFailed = true;
      });
    }
  }

  void _changeMonth(int delta) {
    setState(() {
      _selectedMonth = DateTime(
        _selectedMonth.year,
        _selectedMonth.month + delta,
      );
    });
    _fetchData();
  }

  void _share() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ShareAchievementPage(streakDays: _current),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = DashboardStyle.of(context);

    final insets = MediaQuery.paddingOf(context);

    // Satu layar tanpa gulir: kalender mengisi sisa ruang dan tinggi
    // barisnya menyesuaikan (lihat _CalendarCard).
    return AppPageBackground(
      soft: true,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: Column(
          children: [
            _Header(
              topInset: insets.top,
              onBack: () => Navigator.pop(context),
              onShare: _share,
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _HeroCard(current: _current, longest: _longest),
                    const SizedBox(height: 12),
                    _StatsRow(
                      longest: _longest,
                      activeDays: _streakData?.hariAktifBulanIni ?? 0,
                      daysInMonth: DateUtils.getDaysInMonth(
                        _selectedMonth.year,
                        _selectedMonth.month,
                      ),
                      monthLabel: _isCurrentMonth
                          ? 'bulan ini'
                          : DateFormat('MMMM', 'id').format(_selectedMonth),
                      totalActivities: _streakData?.totalAktivitas ?? 0,
                    ),
                    const SizedBox(height: 12),
                    Expanded(
                      child: LayoutBuilder(
                        builder: (context, constraints) => Align(
                          alignment: Alignment.topCenter,
                          child: SingleChildScrollView(
                            // Hanya tergulir di layar yang sangat pendek.
                            physics: const ClampingScrollPhysics(),
                            child: _CalendarCard(
                              maxHeight: constraints.maxHeight,
                              month: _selectedMonth,
                              calendar: _streakData?.calendar ?? const [],
                              isLoading: _isLoading,
                              loadFailed: _loadFailed,
                              canGoNext: !_isCurrentMonth,
                              onPrevious: () => _changeMonth(-1),
                              onNext: () => _changeMonth(1),
                              onRetry: _fetchData,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(20, 12, 20, 14 + insets.bottom),
              child: _ShareButton(onTap: _share, isDark: s.isDark),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Header
// ---------------------------------------------------------------------------

/// Bilah atas putih yang terpisah dari isi (sudut bawah membulat dan
/// bayangan halus), dimulai dari balik status bar.
class _Header extends StatelessWidget {
  const _Header({
    required this.topInset,
    required this.onBack,
    required this.onShare,
  });

  final double topInset;
  final VoidCallback onBack;
  final VoidCallback onShare;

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
                  'Streak Pemulihan',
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
            icon: Icons.ios_share_rounded,
            tooltip: 'Bagikan streak',
            onTap: onShare,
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
  final VoidCallback onTap;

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

// ---------------------------------------------------------------------------
// Kartu utama (gelap)
// ---------------------------------------------------------------------------

class _HeroCard extends StatelessWidget {
  const _HeroCard({required this.current, required this.longest});

  final int current;
  final int longest;

  @override
  Widget build(BuildContext context) {
    final s = DashboardStyle.of(context);
    final target = longest > current ? longest : current;
    final progress = target == 0 ? 0.0 : current / target;
    final isRecord = current > 0 && current >= longest;

    // Saat streak sedang jadi rekor, tidak ada teks keterangan.
    final String? caption = current == 0
        ? 'Selesaikan latihan atau catat kesehatanmu hari ini untuk memulai streak baru.'
        : isRecord
        ? null
        : '${longest - current} hari lagi untuk menyamai rekormu. Tetap aktif setiap hari, ya!';

    final border = s.isDark ? s.hairline : AppPalette.cardBorder;

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        color: s.card,
        gradient: s.isDark
            ? null
            : const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Colors.white, AppPalette.roseFaint],
              ),
        border: Border.all(color: border),
        boxShadow: s.isDark
            ? null
            : [
                BoxShadow(
                  color: _pink.withValues(alpha: 0.10),
                  blurRadius: 22,
                  offset: const Offset(0, 10),
                ),
              ],
      ),
      child: Stack(
        children: [
          // Cahaya pink lembut di pojok kanan atas.
          Positioned(
            right: -60,
            top: -70,
            child: Container(
              width: 200,
              height: 200,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    _pink.withValues(alpha: 0.12),
                    _pink.withValues(alpha: 0),
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    _SoftPill(
                      leading: Container(
                        width: 6,
                        height: 6,
                        decoration: const BoxDecoration(
                          color: _pink,
                          shape: BoxShape.circle,
                        ),
                      ),
                      text: 'Streak Saat Ini',
                      color: _pink,
                      background: AppPalette.roseSoft,
                    ),
                    const Spacer(),
                    if (current > 0)
                      const _SoftPill(
                        leading: Icon(
                          Icons.local_fire_department_rounded,
                          size: 13,
                          color: AppPalette.orange,
                        ),
                        text: 'Konsistensi Aktif',
                        color: AppPalette.skyStrong,
                        background: AppPalette.skySoft,
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text('$current', style: s.figure(54, color: s.ink)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Hari Berturut-turut',
                        style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                          color: s.ink,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                  decoration: BoxDecoration(
                    color: s.isDark
                        ? _pink.withValues(alpha: 0.10)
                        : AppPalette.roseFaint,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: s.isDark
                          ? s.hairline
                          : _pink.withValues(alpha: 0.18),
                    ),
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Icon(
                            isRecord
                                ? Icons.military_tech_rounded
                                : Icons.flag_rounded,
                            size: 16,
                            color: AppPalette.amber,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              isRecord ? 'Rekor Baru Tercapai' : 'Menuju Rekor',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: s.ink,
                              ),
                            ),
                          ),
                          Text(
                            '$current / $target hari',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: _pink,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 9),
                      Container(
                        height: 7,
                        decoration: BoxDecoration(
                          color: s.isDark ? s.track : AppPalette.roseSoft,
                          borderRadius: BorderRadius.circular(99),
                        ),
                        alignment: Alignment.centerLeft,
                        child: FractionallySizedBox(
                          widthFactor: progress.clamp(0.0, 1.0),
                          child: Container(
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [AppPalette.roseLight, _pink],
                              ),
                              borderRadius: BorderRadius.circular(99),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (caption != null) ...[
                  const SizedBox(height: 12),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('✨', style: TextStyle(fontSize: 14)),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          caption,
                          style: TextStyle(
                            fontSize: 12.5,
                            height: 1.4,
                            fontWeight: FontWeight.w500,
                            color: s.muted,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Pil kecil berlatar lembut (pink / biru) di kartu streak.
class _SoftPill extends StatelessWidget {
  const _SoftPill({
    required this.leading,
    required this.text,
    required this.color,
    required this.background,
  });

  final Widget leading;
  final String text;
  final Color color;
  final Color background;

  @override
  Widget build(BuildContext context) {
    final s = DashboardStyle.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: s.isDark ? color.withValues(alpha: 0.18) : background,
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          leading,
          const SizedBox(width: 6),
          Text(
            text,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Statistik
// ---------------------------------------------------------------------------

class _StatsRow extends StatelessWidget {
  const _StatsRow({
    required this.longest,
    required this.activeDays,
    required this.daysInMonth,
    required this.monthLabel,
    required this.totalActivities,
  });

  final int longest;
  final int activeDays;
  final int daysInMonth;
  final String monthLabel;
  final int totalActivities;

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: _StatTile(
              label: 'Rekor',
              icon: Icons.emoji_events_rounded,
              color: _amber,
              value: '$longest',
              unit: 'hari',
              note: 'terpanjang',
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _StatTile(
              label: 'Hari Aktif',
              icon: Icons.calendar_month_rounded,
              color: _blue,
              value: '$activeDays',
              unit: '/$daysInMonth',
              note: monthLabel,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _StatTile(
              label: 'Aktivitas',
              icon: Icons.auto_awesome_rounded,
              color: _pink,
              value: NumberFormat.decimalPattern('id').format(totalActivities),
              unit: 'sesi',
              note: 'total sesi',
            ),
          ),
        ],
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.label,
    required this.icon,
    required this.color,
    required this.value,
    required this.unit,
    required this.note,
  });

  final String label;
  final IconData icon;
  final Color color;
  final String value;
  final String unit;
  final String note;

  @override
  Widget build(BuildContext context) {
    final s = DashboardStyle.of(context);

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 12, 10, 12),
      decoration: _whiteCard(s, radius: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: s.muted,
                  ),
                ),
              ),
              Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: s.isDark ? 0.22 : 0.13),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, size: 14, color: color),
              ),
            ],
          ),
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(value, style: s.figure(24)),
                const SizedBox(width: 3),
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
          const SizedBox(height: 2),
          Text(
            note,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w500,
              color: s.muted,
            ),
          ),
        ],
      ),
    );
  }
}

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

// ---------------------------------------------------------------------------
// Kalender bulanan dengan rantai streak
// ---------------------------------------------------------------------------

enum _DayState { active, idle, outside }

typedef _Day = ({DateTime date, _DayState state, bool isToday});

class _CalendarCard extends StatelessWidget {
  const _CalendarCard({
    required this.maxHeight,
    required this.month,
    required this.calendar,
    required this.isLoading,
    required this.loadFailed,
    required this.canGoNext,
    required this.onPrevious,
    required this.onNext,
    required this.onRetry,
  });

  /// Tinggi yang tersedia; tinggi baris kalender menyesuaikan agar muat.
  final double maxHeight;
  final DateTime month;
  final List<CalendarDay> calendar;
  final bool isLoading;
  final bool loadFailed;
  final bool canGoNext;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final VoidCallback onRetry;

  static const _weekdays = ['Min', 'Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab'];

  /// Warna kolom: Minggu pink, Sabtu biru, lainnya netral.
  static Color? columnColor(int weekdayIndex) => switch (weekdayIndex) {
    0 => _pink,
    6 => _blue,
    _ => null,
  };

  List<List<_Day>> _weeks() {
    final completed = <String>{
      for (final d in calendar)
        if (d.status == 'completed')
          d.date.length >= 10 ? d.date.substring(0, 10) : d.date,
    };
    String key(DateTime d) => DateFormat('yyyy-MM-dd').format(d);

    final today = DateUtils.dateOnly(DateTime.now());
    final first = DateTime(month.year, month.month, 1);
    final start = first.subtract(Duration(days: first.weekday % 7));
    final daysInMonth = DateUtils.getDaysInMonth(month.year, month.month);
    final cells = first.weekday % 7 + daysInMonth;
    final weekCount = (cells / 7).ceil();

    return List.generate(weekCount, (w) {
      return List.generate(7, (d) {
        final date = start.add(Duration(days: w * 7 + d));
        final inMonth = date.month == month.month;
        final state = !inMonth
            ? _DayState.outside
            : completed.contains(key(date))
            ? _DayState.active
            : _DayState.idle;
        return (
          date: date,
          state: state,
          isToday: inMonth && DateUtils.isSameDay(date, today),
        );
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = DashboardStyle.of(context);
    final weeks = _weeks();
    // Judul, nama hari, legenda, dan padding kartu = sekitar 124 px (dengan sedikit cadangan).
    final rowHeight = ((maxHeight - 124) / weeks.length).clamp(30.0, 42.0);
    final todayLabel = DateFormat('d MMM', 'id').format(DateTime.now());

    Widget navButton(IconData icon, String tip, VoidCallback? onTap) => Tooltip(
      message: tip,
      child: Material(
        color: s.card,
        shape: CircleBorder(
          side: BorderSide(
            color: s.isDark ? s.hairline : const Color(0xFFEDE6EA),
          ),
        ),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: 32,
            height: 32,
            child: Icon(icon, size: 20, color: onTap == null ? s.faint : s.ink),
          ),
        ),
      ),
    );

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: _whiteCard(s),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  DateFormat('MMMM yyyy', 'id').format(month),
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: s.ink,
                  ),
                ),
              ),
              navButton(
                Icons.chevron_left_rounded,
                'Bulan sebelumnya',
                isLoading ? null : onPrevious,
              ),
              const SizedBox(width: 8),
              navButton(
                Icons.chevron_right_rounded,
                'Bulan berikutnya',
                isLoading || !canGoNext ? null : onNext,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              for (var i = 0; i < 7; i++)
                Expanded(
                  child: Center(
                    child: Text(
                      _weekdays[i],
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color:
                            columnColor(i)?.withValues(alpha: 0.85) ?? s.muted,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          if (isLoading)
            SizedBox(
              height: weeks.length * rowHeight,
              child: const Center(
                child: SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.5,
                    color: _pink,
                  ),
                ),
              ),
            )
          else if (loadFailed)
            SizedBox(
              height: weeks.length * rowHeight,
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Riwayat streak belum bisa dimuat.',
                      style: TextStyle(fontSize: 13, color: s.muted),
                    ),
                    TextButton(
                      onPressed: onRetry,
                      style: TextButton.styleFrom(foregroundColor: _pink),
                      child: const Text(
                        'Coba lagi',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            for (final week in weeks) _WeekRow(days: week, height: rowHeight),
          const SizedBox(height: 10),
          Wrap(
            spacing: 18,
            runSpacing: 6,
            alignment: WrapAlignment.center,
            children: [
              _Legend(
                swatch: Container(
                  width: 22,
                  height: 12,
                  decoration: BoxDecoration(
                    color: _pink,
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
                label: 'Hari aktif',
              ),
              _Legend(
                swatch: Container(
                  width: 13,
                  height: 13,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: _pink, width: 1.8),
                  ),
                ),
                label: 'Hari ini ($todayLabel)',
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _WeekRow extends StatelessWidget {
  const _WeekRow({required this.days, required this.height});

  final List<_Day> days;
  final double height;

  @override
  Widget build(BuildContext context) {
    final s = DashboardStyle.of(context);

    return SizedBox(
      height: height,
      child: Stack(
        children: [
          Positioned.fill(
            child: CustomPaint(
              painter: _WeekChainPainter(
                states: [for (final d in days) d.state],
                todayIndex: days.indexWhere((d) => d.isToday),
                ringFill: s.card,
              ),
            ),
          ),
          Row(
            children: [
              for (var i = 0; i < days.length; i++)
                Expanded(
                  child: Center(
                    child: Text(
                      '${days[i].date.day}',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight:
                            days[i].state == _DayState.active || days[i].isToday
                            ? FontWeight.w800
                            : FontWeight.w500,
                        color: _dayColor(days[i], i, s),
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  static Color _dayColor(_Day d, int column, DashboardStyle s) {
    if (d.isToday) return _pink;
    return switch (d.state) {
      _DayState.active => Colors.white,
      _DayState.outside => s.faint,
      _DayState.idle =>
        _CalendarCard.columnColor(column)?.withValues(alpha: 0.85) ?? s.ink,
    };
  }
}

class _WeekChainPainter extends CustomPainter {
  _WeekChainPainter({
    required this.states,
    required this.todayIndex,
    required this.ringFill,
  });

  final List<_DayState> states;
  final int todayIndex;
  final Color ringFill;

  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.width / states.length;
    final r = (size.height / 2 - 4).clamp(12.0, 16.0);
    final cy = size.height / 2;
    double cx(int i) => cell * (i + 0.5);

    final fill = Paint()
      ..shader = const LinearGradient(
        colors: [_pinkLight, _pink],
      ).createShader(Offset.zero & size);

    var i = 0;
    while (i < states.length) {
      if (states[i] != _DayState.active) {
        i++;
        continue;
      }
      final start = i;
      while (i + 1 < states.length && states[i + 1] == _DayState.active) {
        i++;
      }
      canvas.drawRRect(
        RRect.fromLTRBR(
          cx(start) - r,
          cy - r,
          cx(i) + r,
          cy + r,
          Radius.circular(r),
        ),
        fill,
      );
      i++;
    }

    // Hari ini: lingkaran putih bergaris pink (juga di dalam kapsul).
    if (todayIndex >= 0) {
      final center = Offset(cx(todayIndex), cy);
      final inChain = states[todayIndex] == _DayState.active;
      final radius = inChain ? r - 3 : r - 1;
      canvas.drawCircle(center, radius, Paint()..color = ringFill);
      canvas.drawCircle(
        center,
        radius,
        Paint()
          ..color = _pink
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8,
      );
    }
  }

  @override
  bool shouldRepaint(_WeekChainPainter old) =>
      old.todayIndex != todayIndex ||
      old.ringFill != ringFill ||
      !_sameStates(old.states, states);

  static bool _sameStates(List<_DayState> a, List<_DayState> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}

class _Legend extends StatelessWidget {
  const _Legend({required this.swatch, required this.label});

  final Widget swatch;
  final String label;

  @override
  Widget build(BuildContext context) {
    final s = DashboardStyle.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        swatch,
        const SizedBox(width: 6),
        Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: s.muted,
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Tombol bagikan
// ---------------------------------------------------------------------------

class _ShareButton extends StatelessWidget {
  const _ShareButton({required this.onTap, required this.isDark});

  final VoidCallback onTap;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFF27BA4), _pink, Color(0xFFD93A72)],
        ),
        borderRadius: BorderRadius.circular(18),
        boxShadow: isDark
            ? null
            : [
                BoxShadow(
                  color: _pink.withValues(alpha: 0.35),
                  blurRadius: 18,
                  offset: const Offset(0, 8),
                ),
              ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          child: const SizedBox(
            height: 56,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.share_rounded, color: Colors.white, size: 20),
                SizedBox(width: 10),
                Text(
                  'Bagikan Pencapaian Streak',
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
    );
  }
}
