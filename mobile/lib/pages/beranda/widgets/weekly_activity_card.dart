import 'package:flutter/material.dart';
import 'package:mobile/models/streak_models.dart';
import 'package:mobile/pages/beranda/streak_detail_page.dart';
import 'package:mobile/pages/beranda/widgets/dashboard_style.dart';
import 'package:mobile/theme/app_colors.dart';

/// Status satu hari di minggu berjalan.
enum DayStatus { done, today, missed, future }

const _pink = AppPalette.rose;
const _pinkSoft = AppPalette.roseSoft;
const _amber = AppPalette.amberDeep;
const _amberSoft = AppPalette.amberSoft;

/// Kartu streak di Beranda: label "STREAK AKTIF", rekor, jumlah hari
/// berturut-turut, keterangan, lalu tujuh hari minggu berjalan (Min–Sab).
/// Hari yang selesai berupa lingkaran pink bercentang. Seluruh kartu bisa
/// diketuk untuk membuka detail streak (di sana juga ada tombol bagikan).
class WeeklyActivityCard extends StatelessWidget {
  const WeeklyActivityCard({
    super.key,
    required this.streakData,
    required this.onRefreshStreak,
  });

  final StreakData? streakData;
  final VoidCallback onRefreshStreak;

  void _openDetail(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => StreakDetailPage(
          currentStreak: streakData?.streakActive ?? 0,
          longestStreak: streakData?.streakLongest ?? 0,
        ),
      ),
    ).then((_) => onRefreshStreak());
  }

  @override
  Widget build(BuildContext context) {
    final s = DashboardStyle.of(context);
    final current = streakData?.streakActive ?? 0;
    final longest = streakData?.streakLongest ?? 0;
    final radius = BorderRadius.circular(24);

    // Bayangan di Container luar; Material membulat agar efek ketuk
    // mengikuti sudut kartu.
    return Container(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: s.isDark
            ? null
            : [
                BoxShadow(
                  color: _pink.withValues(alpha: 0.08),
                  blurRadius: 22,
                  offset: const Offset(0, 8),
                ),
              ],
      ),
      child: Material(
        color: s.card,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(
            color: s.isDark ? s.hairline : const Color(0xFFFFE6EF),
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _openDetail(context),
          borderRadius: radius,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 14, 10, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    _Pill(
                      icon: Icons.local_fire_department_rounded,
                      iconColor: _pink,
                      text: current > 0 ? 'STREAK AKTIF' : 'STREAK',
                      textColor: _pink,
                      background: s.isDark
                          ? _pink.withValues(alpha: 0.22)
                          : _pinkSoft,
                      letterSpacing: 0.8,
                    ),
                    const Spacer(),
                    _Pill(
                      icon: Icons.emoji_events_rounded,
                      iconColor: const Color(0xFFE0A100),
                      text: 'Rekor: $longest hari',
                      textColor: s.isDark ? const Color(0xFFE0A100) : _amber,
                      background: s.isDark
                          ? const Color(0x33E0A100)
                          : _amberSoft,
                    ),
                    IconButton(
                      onPressed: () => _showStreakInfoDialog(context, s),
                      tooltip: 'Tentang streak',
                      icon: Icon(
                        Icons.info_outline_rounded,
                        size: 19,
                        color: s.muted,
                      ),
                      visualDensity: VisualDensity.compact,
                      splashRadius: 20,
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 8),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Text('$current', style: s.figure(40)),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              'hari berturut-turut',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: s.ink,
                              ),
                            ),
                          ),
                        ],
                      ),
                      // Saat streak sedang jadi rekor, keterangan disembunyikan.
                      if (current == 0 || current < longest) ...[
                        const SizedBox(height: 6),
                        _Caption(current: current, longest: longest),
                      ],
                      const SizedBox(height: 16),
                      _WeekRow(streakData: streakData),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showStreakInfoDialog(BuildContext context, DashboardStyle s) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: s.card,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Tentang streak',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: s.ink,
          ),
        ),
        content: Text(
          'Streak menghitung berapa hari berturut-turut kamu aktif. '
          'Satu hari terhitung saat kamu menyelesaikan latihan atau '
          'mencatat kesehatanmu.\n\n'
          'Hari yang sudah selesai ditandai lingkaran pink bercentang.',
          style: TextStyle(
            fontSize: 14,
            color: s.muted,
            height: 1.5,
            fontWeight: FontWeight.w500,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            style: TextButton.styleFrom(foregroundColor: _pink),
            child: const Text(
              'Mengerti',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

/// Pil kecil berikon, mis. "STREAK AKTIF" atau "Rekor: 2 hari".
class _Pill extends StatelessWidget {
  const _Pill({
    required this.icon,
    required this.iconColor,
    required this.text,
    required this.textColor,
    required this.background,
    this.letterSpacing = 0,
  });

  final IconData icon;
  final Color iconColor;
  final String text;
  final Color textColor;
  final Color background;
  final double letterSpacing;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: iconColor),
          const SizedBox(width: 4),
          Text(
            text,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: letterSpacing,
              color: textColor,
            ),
          ),
        ],
      ),
    );
  }
}

class _Caption extends StatelessWidget {
  const _Caption({required this.current, required this.longest});

  final int current;
  final int longest;

  @override
  Widget build(BuildContext context) {
    final s = DashboardStyle.of(context);
    final text = current == 0
        ? 'Selesaikan latihan atau catat kesehatanmu hari ini untuk memulai.'
        : 'Berturut-turut. ${longest - current} hari lagi menyamai '
              'rekormu.';

    return Text(
      text,
      style: TextStyle(
        fontSize: 13,
        height: 1.4,
        fontWeight: FontWeight.w500,
        color: s.muted,
      ),
    );
  }
}

/// Tujuh hari minggu berjalan (Minggu–Sabtu): nama hari, lingkaran status,
/// lalu tanggal.
class _WeekRow extends StatelessWidget {
  const _WeekRow({required this.streakData});

  final StreakData? streakData;

  static const _dayLabels = ['Min', 'Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab'];

  List<DayStatus> _statuses(DateTime startOfWeek, DateTime today) {
    final byDate = <String, String>{
      for (final d in streakData?.calendar ?? const <CalendarDay>[])
        d.date.length >= 10 ? d.date.substring(0, 10) : d.date: d.status,
    };

    return List.generate(7, (i) {
      final day = startOfWeek.add(Duration(days: i));
      final key =
          '${day.year.toString().padLeft(4, '0')}-'
          '${day.month.toString().padLeft(2, '0')}-'
          '${day.day.toString().padLeft(2, '0')}';

      if (byDate[key] == 'completed') return DayStatus.done;
      if (DateUtils.isSameDay(day, today)) return DayStatus.today;
      return day.isAfter(today) ? DayStatus.future : DayStatus.missed;
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = DashboardStyle.of(context);
    final today = DateUtils.dateOnly(DateTime.now());
    final startOfWeek = today.subtract(Duration(days: today.weekday % 7));
    final statuses = _statuses(startOfWeek, today);

    return Semantics(
      label:
          'Minggu ini: '
          '${statuses.where((d) => d == DayStatus.done).length} dari 7 hari '
          'selesai',
      excludeSemantics: true,
      child: Row(
        children: [
          for (var i = 0; i < 7; i++)
            Expanded(
              child: _DayColumn(
                label: _dayLabels[i],
                date: startOfWeek.add(Duration(days: i)).day,
                status: statuses[i],
                s: s,
              ),
            ),
        ],
      ),
    );
  }
}

class _DayColumn extends StatelessWidget {
  const _DayColumn({
    required this.label,
    required this.date,
    required this.status,
    required this.s,
  });

  final String label;
  final int date;
  final DayStatus status;
  final DashboardStyle s;

  @override
  Widget build(BuildContext context) {
    final highlighted = status == DayStatus.done || status == DayStatus.today;
    final labelColor = highlighted
        ? _pink
        : s.muted.withValues(alpha: status == DayStatus.future ? 0.7 : 1);
    final weight = highlighted ? FontWeight.w800 : FontWeight.w600;

    return Column(
      children: [
        Text(
          label,
          style: TextStyle(fontSize: 11, fontWeight: weight, color: labelColor),
        ),
        const SizedBox(height: 6),
        _DayCircle(status: status, s: s),
        const SizedBox(height: 6),
        Text(
          '$date',
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: weight,
            color: highlighted ? _pink : s.muted,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

class _DayCircle extends StatelessWidget {
  const _DayCircle({required this.status, required this.s});

  final DayStatus status;
  final DashboardStyle s;

  static const double _size = 34;

  @override
  Widget build(BuildContext context) {
    final dot = Container(
      width: 5,
      height: 5,
      decoration: BoxDecoration(
        color: status == DayStatus.today ? _pink : s.faint,
        shape: BoxShape.circle,
      ),
    );

    return switch (status) {
      DayStatus.done => Container(
        width: _size,
        height: _size,
        decoration: BoxDecoration(
          color: _pink,
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: _pink.withValues(alpha: 0.3),
              blurRadius: 8,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: const Icon(Icons.check_rounded, size: 18, color: Colors.white),
      ),
      DayStatus.today => Container(
        width: _size,
        height: _size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: s.card,
          shape: BoxShape.circle,
          border: Border.all(color: _pink, width: 1.6),
        ),
        child: dot,
      ),
      DayStatus.missed => Container(
        width: _size,
        height: _size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: s.isDark ? s.track : const Color(0xFFEDF1F7),
          shape: BoxShape.circle,
        ),
        child: dot,
      ),
      DayStatus.future => Container(
        width: _size,
        height: _size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: s.card,
          shape: BoxShape.circle,
          border: Border.all(
            color: s.isDark ? s.hairline : const Color(0xFFE9E6EE),
          ),
        ),
        child: dot,
      ),
    };
  }
}
