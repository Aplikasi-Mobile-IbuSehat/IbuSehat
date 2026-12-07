import 'dart:math' show max;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:mobile/models/progress_summary_model.dart';
import 'package:mobile/pages/beranda/widgets/dashboard_style.dart';
import 'package:mobile/providers/progress_provider.dart';
import 'package:provider/provider.dart';
import 'package:mobile/theme/app_colors.dart';

const _pink = AppPalette.roseLight; // batang di bawah target
const _blue = AppPalette.skyStrong; // batang tercapai target
const _lavender = AppPalette.lavenderTrack;

/// Metrik yang bisa dipilih lewat tab.
enum _Metric { latihan, kalori, hidrasi }

/// Data satu metrik untuk grafik.
typedef _Series = ({
  List<DailyIntake> daily,
  int target,
  int average,
  String unit,
  String averageUnit,
  String targetShort,
});

/// Kartu "Aktivitas & Latihan Mingguan": tab Latihan / Kalori / Hidrasi,
/// batang 7 hari terakhir (biru = mencapai target, maroon = di bawah target)
/// dengan garis target, lalu jumlah hari tercapai vs di bawah target.
/// Butuh tinggi terbatas dari induknya: grafiknya mengisi sisa tinggi.
class WeeklyActivityCard extends StatefulWidget {
  const WeeklyActivityCard({super.key});

  @override
  State<WeeklyActivityCard> createState() => _WeeklyActivityCardState();
}

class _WeeklyActivityCardState extends State<WeeklyActivityCard> {
  _Metric _metric = _Metric.latihan;

  static final _number = NumberFormat.decimalPattern('id');

  static const _letters = ['M', 'S', 'S', 'R', 'K', 'J', 'S'];

  /// Huruf hari untuk [daysAgo] hari sebelum hari ini (Minggu = M).
  static String _dayLetter(int daysAgo) {
    final date = DateTime.now().subtract(Duration(days: daysAgo));
    return _letters[date.weekday % 7];
  }

  _Series _series(WeeklySummary? weekly) => switch (_metric) {
    _Metric.latihan => (
      daily: weekly?.workout.daily ?? const [],
      target: weekly?.workout.targetDailyMinutes ?? 25,
      average: weekly?.workout.average ?? 0,
      unit: 'mnt',
      averageUnit: 'menit/hari',
      targetShort: '${weekly?.workout.targetDailyMinutes ?? 25}m',
    ),
    _Metric.kalori => (
      daily: weekly?.nutrition.daily ?? const [],
      target: weekly?.nutrition.targetDailyKkal ?? 2067,
      average: weekly?.nutrition.average ?? 0,
      unit: 'kkal',
      averageUnit: 'kkal/hari',
      targetShort:
          '${_number.format(weekly?.nutrition.targetDailyKkal ?? 2067)} kkal',
    ),
    _Metric.hidrasi => (
      daily: weekly?.water.daily ?? const [],
      target: weekly?.water.targetDailyMl ?? 2000,
      average: weekly?.water.average ?? 0,
      unit: 'ml',
      averageUnit: 'ml/hari',
      targetShort: '${_number.format(weekly?.water.targetDailyMl ?? 2000)} ml',
    ),
  };

  @override
  Widget build(BuildContext context) {
    final s = DashboardStyle.of(context);
    final weekly = context.watch<ProgressProvider>().summary?.weekly;
    final data = _series(weekly);

    // Tujuh hari terakhir (terlama → hari ini), sesuai data API.
    final days = data.daily.length > 7
        ? data.daily.sublist(data.daily.length - 7)
        : data.daily;
    final met = days
        .where((d) => data.target > 0 && d.amount >= data.target)
        .length;
    final below = days.length - met;
    final peak = days.isEmpty
        ? 0.0
        : days.map((d) => d.amount.toDouble()).reduce(max);
    final maxY = max(data.target * 1.25, peak * 1.1).toDouble();

    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
      decoration: BoxDecoration(
        color: s.card,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(
          color: s.isDark ? s.hairline : const Color(0xFFF2E1E8),
        ),
        boxShadow: s.isDark
            ? null
            : [
                BoxShadow(
                  color: AppPalette.rose.withValues(alpha: 0.06),
                  blurRadius: 22,
                  offset: const Offset(0, 8),
                ),
              ],
      ),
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
                      'Aktivitas & Latihan Mingguan',
                      style: TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w800,
                        color: s.ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Rata-rata ${_number.format(data.average)} '
                      '${data.averageUnit} · Target '
                      '${_number.format(data.target)} ${data.unit}',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: s.muted,
                      ),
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
                  color: s.isDark ? s.track : _lavender,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '7 Hari',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: s.isDark ? s.ink : AppPalette.lavender,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _Tabs(value: _metric, onChanged: (m) => setState(() => _metric = m)),
          const SizedBox(height: 10),
          // Label garis target di atas grafik agar tidak menimpa batang.
          Align(
            alignment: Alignment.centerRight,
            child: Text(
              'Target ${data.targetShort}',
              style: TextStyle(
                color: s.muted,
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(height: 4),
          // Grafik mengisi sisa tinggi kartu (kartu mengisi sisa layar).
          Expanded(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 180),
              layoutBuilder: (current, previous) => Stack(
                fit: StackFit.expand,
                children: [...previous, ?current],
              ),
              child: KeyedSubtree(
                key: ValueKey(_metric),
                child: days.isEmpty
                    ? Center(
                        child: Text(
                          'Belum ada data 7 hari terakhir.',
                          style: TextStyle(fontSize: 12.5, color: s.muted),
                        ),
                      )
                    : BarChart(
                        BarChartData(
                          alignment: BarChartAlignment.spaceAround,
                          maxY: maxY,
                          minY: 0,
                          gridData: const FlGridData(show: false),
                          borderData: FlBorderData(show: false),
                          barTouchData: BarTouchData(
                            touchTooltipData: BarTouchTooltipData(
                              getTooltipColor: (_) =>
                                  DashboardStyle.streakSurface,
                              getTooltipItem:
                                  (
                                    group,
                                    groupIndex,
                                    rod,
                                    rodIndex,
                                  ) => BarTooltipItem(
                                    '${_number.format(rod.toY)} ${data.unit}',
                                    const TextStyle(
                                      color: Colors.white,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                            ),
                          ),
                          extraLinesData: ExtraLinesData(
                            horizontalLines: [
                              HorizontalLine(
                                y: data.target.toDouble(),
                                color: s.faint,
                                strokeWidth: 1.2,
                                dashArray: const [2, 3],
                              ),
                            ],
                          ),
                          titlesData: FlTitlesData(
                            leftTitles: const AxisTitles(),
                            rightTitles: const AxisTitles(),
                            topTitles: const AxisTitles(),
                            bottomTitles: AxisTitles(
                              sideTitles: SideTitles(
                                showTitles: true,
                                reservedSize: 24,
                                getTitlesWidget: (value, meta) {
                                  final i = value.toInt();
                                  if (i < 0 || i >= days.length) {
                                    return const SizedBox.shrink();
                                  }
                                  final isToday = i == days.length - 1;
                                  return SideTitleWidget(
                                    meta: meta,
                                    space: 8,
                                    child: Text(
                                      _dayLetter(days.length - 1 - i),
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: isToday
                                            ? FontWeight.w800
                                            : FontWeight.w600,
                                        color: isToday ? s.ink : s.muted,
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                          ),
                          barGroups: [
                            for (var i = 0; i < days.length; i++)
                              BarChartGroupData(
                                x: i,
                                barRods: [
                                  BarChartRodData(
                                    toY: days[i].amount.toDouble(),
                                    width: 16,
                                    color:
                                        data.target > 0 &&
                                            days[i].amount >= data.target
                                        ? _blue
                                        : _pink,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                ],
                              ),
                          ],
                        ),
                      ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Divider(
            height: 1,
            color: s.isDark ? s.hairline : const Color(0xFFF0EAF0),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _Legend(
                  color: _blue,
                  label: 'Tercapai target',
                  days: met,
                ),
              ),
              _Legend(color: _pink, label: 'Di bawah target', days: below),
            ],
          ),
        ],
      ),
    );
  }
}

class _Tabs extends StatelessWidget {
  const _Tabs({required this.value, required this.onChanged});

  final _Metric value;
  final ValueChanged<_Metric> onChanged;

  static const _labels = {
    _Metric.latihan: 'Latihan',
    _Metric.kalori: 'Kalori',
    _Metric.hidrasi: 'Hidrasi',
  };

  @override
  Widget build(BuildContext context) {
    final s = DashboardStyle.of(context);
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: s.isDark ? s.track : _lavender,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          for (final m in _Metric.values)
            Expanded(
              child: Semantics(
                button: true,
                selected: m == value,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onChanged(m),
                  // Warna dasar tetap sama (hanya alfa yang beranimasi) agar tidak
                  // ada kilatan gelap akibat interpolasi dari "transparent",
                  // dan bobot huruf tetap supaya lebar teks tidak melompat.
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    curve: Curves.easeOut,
                    padding: const EdgeInsets.symmetric(vertical: 7),
                    decoration: BoxDecoration(
                      color: s.card.withValues(alpha: m == value ? 1 : 0),
                      borderRadius: BorderRadius.circular(11),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(
                            alpha: m == value ? 0.06 : 0,
                          ),
                          blurRadius: 6,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: AnimatedDefaultTextStyle(
                      duration: const Duration(milliseconds: 160),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: m == value ? AppPalette.rose : s.muted,
                      ),
                      child: Text(_labels[m]!),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend({required this.color, required this.label, required this.days});

  final Color color;
  final String label;
  final int days;

  @override
  Widget build(BuildContext context) {
    final s = DashboardStyle.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text.rich(
          TextSpan(
            style: TextStyle(fontSize: 12, color: s.muted),
            children: [
              TextSpan(text: '$label: '),
              TextSpan(
                text: '$days hari',
                style: TextStyle(fontWeight: FontWeight.w800, color: s.ink),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
