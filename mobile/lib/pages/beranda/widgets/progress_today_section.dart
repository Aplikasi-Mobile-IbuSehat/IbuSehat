import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:mobile/pages/beranda/widgets/dashboard_style.dart';
import 'package:mobile/providers/progress_provider.dart';
import 'package:mobile/providers/sleep_provider.dart';
import 'package:provider/provider.dart';
import 'package:mobile/theme/app_colors.dart';

const double _gap = 12;

// Warna tiap metrik (ikon, pil persen, bilah progres).
const _workoutColor = AppPalette.rose;
const _waterColor = AppPalette.sky;
const _nutritionColor = AppPalette.green;
const _sleepColor = AppPalette.purple;

final _thousands = NumberFormat.decimalPattern('id');
final _oneDecimal = NumberFormat('#,##0.#', 'id');

/// Ringkasan empat metrik 7 hari terakhir (data `weekly` dari API progres,
/// yaitu hari ini dan 6 hari sebelumnya), dalam grid 2x2 yang mengisi
/// tinggi yang diberikan (lihat BerandaPage).
class ProgressTodaySection extends StatelessWidget {
  const ProgressTodaySection({super.key, required this.onTabSelected});

  final void Function(int) onTabSelected;

  /// Rentang tanggal data mingguan, mis. "18–24 Nov".
  static String _rangeLabel() {
    final today = DateUtils.dateOnly(DateTime.now());
    final start = today.subtract(const Duration(days: 6));
    final month = DateFormat('MMM', 'id');
    return start.month == today.month
        ? '${start.day}–${today.day} ${month.format(today)}'
        : '${start.day} ${month.format(start)}–${today.day} ${month.format(today)}';
  }

  @override
  Widget build(BuildContext context) {
    final s = DashboardStyle.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Text(
              'Minggu ini',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: s.ink,
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: s.isDark ? s.track : const Color(0xFFF0EEF3),
                borderRadius: BorderRadius.circular(99),
              ),
              child: Text(
                _rangeLabel(),
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: s.muted,
                ),
              ),
            ),
            const Spacer(),
            InkWell(
              onTap: () => onTabSelected(1),
              borderRadius: BorderRadius.circular(8),
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Lihat progress',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: DashboardStyle.rose,
                      ),
                    ),
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 18,
                      color: DashboardStyle.rose,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        const Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: WorkoutProgressCard()),
              SizedBox(width: _gap),
              Expanded(child: WaterProgressCard()),
            ],
          ),
        ),
        const SizedBox(height: _gap),
        const Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: NutritionProgressCard()),
              SizedBox(width: _gap),
              // Pojok kanan-bawah kartu ini tertutup tombol "+" melayang.
              Expanded(child: SleepProgressCard(avoidFabCorner: true)),
            ],
          ),
        ),
      ],
    );
  }
}

class WorkoutProgressCard extends StatelessWidget {
  const WorkoutProgressCard({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<ProgressProvider>(
      builder: (context, provider, _) {
        final workout = provider.summary?.weekly.workout;
        final target = workout?.targetMinutes ?? 75;

        return ProgressCard(
          title: 'Olahraga',
          icon: Icons.directions_run_rounded,
          color: _workoutColor,
          value: _thousands.format(workout?.totalMinutes ?? 0),
          unit: 'menit',
          target: 'Target: ${_thousands.format(target)} menit',
          percent: workout?.percent ?? 0,
        );
      },
    );
  }
}

class WaterProgressCard extends StatelessWidget {
  const WaterProgressCard({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<ProgressProvider>(
      builder: (context, provider, _) {
        final water = provider.summary?.weekly.water;
        final totalMl = water?.totalMl ?? 0;
        final targetMl = water?.targetMl ?? 14000;

        return ProgressCard(
          title: 'Air putih',
          icon: Icons.water_drop_rounded,
          color: _waterColor,
          value: _oneDecimal.format(totalMl / 1000),
          unit: 'liter',
          target: 'Target: ${_oneDecimal.format(targetMl / 1000)} liter',
          percent: water?.percent ?? 0,
        );
      },
    );
  }
}

class NutritionProgressCard extends StatelessWidget {
  const NutritionProgressCard({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<ProgressProvider>(
      builder: (context, provider, _) {
        final nutrition = provider.summary?.weekly.nutrition;
        final target = nutrition?.targetKkal ?? 14469;

        return ProgressCard(
          title: 'Nutrisi',
          icon: Icons.restaurant_rounded,
          color: _nutritionColor,
          value: _thousands.format(nutrition?.totalKkal ?? 0),
          unit: 'kkal',
          target: 'Target: ${_thousands.format(target)} kkal',
          percent: nutrition?.percent ?? 0,
        );
      },
    );
  }
}

class SleepProgressCard extends StatelessWidget {
  const SleepProgressCard({super.key, this.avoidFabCorner = false});

  /// True bila pojok kanan-bawah kartu tertutup tombol melayang.
  final bool avoidFabCorner;

  @override
  Widget build(BuildContext context) {
    return Consumer<SleepProvider>(
      builder: (context, provider, _) {
        return ProgressCard(
          title: 'Tidur',
          icon: Icons.bedtime_rounded,
          color: _sleepColor,
          value: _oneDecimal.format(provider.weeklyTotalHours),
          unit: 'jam',
          target: 'Target: 49 jam',
          percent: provider.weeklyProgressPercent,
          avoidBottomRightCorner: avoidFabCorner,
        );
      },
    );
  }
}

/// Kartu satu metrik: ikon di kotak lembut + pil persen di atas, nama,
/// angka besar, bilah progres berwarna, lalu target.
class ProgressCard extends StatelessWidget {
  const ProgressCard({
    super.key,
    required this.title,
    required this.icon,
    required this.color,
    required this.value,
    required this.unit,
    required this.target,
    required this.percent,
    this.avoidBottomRightCorner = false,
  });

  final String title;
  final IconData icon;
  final Color color;
  final String value;
  final String unit;
  final String target;
  final int percent;

  /// Bila true, bagian bawah kartu (angka, bilah, target) menyisakan ruang
  /// di kanan untuk tombol "+" melayang.
  final bool avoidBottomRightCorner;

  @override
  Widget build(BuildContext context) {
    final s = DashboardStyle.of(context);
    final progress = (percent / 100).clamp(0.0, 1.0);
    final active = percent > 0;

    return Semantics(
      label: '$title: $value $unit, $target, $percent persen',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
        decoration: BoxDecoration(
          color: s.card,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: s.isDark ? s.hairline : const Color(0xFFF3E9EE),
          ),
          boxShadow: s.isDark
              ? null
              : [
                  BoxShadow(
                    color: DashboardStyle.rose.withValues(alpha: 0.06),
                    blurRadius: 18,
                    offset: const Offset(0, 6),
                  ),
                ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: s.isDark ? 0.22 : 0.12),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Icon(icon, size: 17, color: color),
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: active
                        ? color.withValues(alpha: s.isDark ? 0.25 : 0.12)
                        : (s.isDark ? s.track : const Color(0xFFF2F1F5)),
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text(
                    '$percent%',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: active ? color : s.muted,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ],
            ),
            const Spacer(),
            Padding(
              padding: EdgeInsets.only(right: avoidBottomRightCorner ? 52 : 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: s.muted,
                    ),
                  ),
                  const SizedBox(height: 2),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text(value, style: s.figure(26)),
                        const SizedBox(width: 4),
                        Text(
                          unit,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: s.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 5),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(99),
                    child: LinearProgressIndicator(
                      value: progress,
                      minHeight: 5,
                      color: color,
                      backgroundColor: s.isDark
                          ? s.track
                          : const Color(0xFFF1EFF4),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    target,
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
            ),
          ],
        ),
      ),
    );
  }
}
