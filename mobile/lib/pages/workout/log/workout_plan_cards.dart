import 'package:flutter/material.dart';
import 'package:mobile/models/workout_log_models.dart';
import 'package:mobile/pages/beranda/widgets/dashboard_style.dart';
import 'package:mobile/pages/workout/log/exercise_media.dart';
import 'package:mobile/theme/app_colors.dart';

const _pink = AppPalette.rose;
const _pinkSoft = AppPalette.roseSoft;
const _blue = AppPalette.sky;
const _blueSoft = AppPalette.skySoft;
const _purple = AppPalette.purple;

/// Warna penanda level template (titik di filter & label level).
Color levelColor(String level) => switch (level) {
  'Pemula' => _blue,
  'Menengah' => _pink,
  'Berpengalaman' => _purple,
  _ => _pink,
};

/// Label kecil kedua di kartu, mis. "Aman Postpartum" dengan ikonnya.
typedef PlanTag = ({String label, IconData icon});

/// Kartu satu rencana latihan (template atau rutinitas): gambar, label,
/// judul, durasi & jumlah gerakan, otot sasaran, daftar gerakan yang bisa
/// dibuka, lalu tombol simpan dan "Mulai".
class WorkoutPlanCard extends StatefulWidget {
  const WorkoutPlanCard({
    super.key,
    required this.title,
    required this.minutes,
    required this.exercises,
    required this.onStart,
    this.badge,
    this.tag,
    this.imageAsset,
    this.onSave,
    this.menu,
    this.onExerciseTap,
  });

  /// Dipanggil saat satu olahraga di daftar diketuk.
  final ValueChanged<ExerciseSpec>? onExerciseTap;

  final String title;
  final int minutes;
  final List<ExerciseSpec> exercises;
  final VoidCallback onStart;

  /// Level, mis. "Pemula" (label pink).
  final String? badge;

  /// Label kedua (biru), mis. "Aman Postpartum".
  final PlanTag? tag;
  final String? imageAsset;
  final VoidCallback? onSave;
  final Widget? menu;

  @override
  State<WorkoutPlanCard> createState() => _WorkoutPlanCardState();
}

class _WorkoutPlanCardState extends State<WorkoutPlanCard> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final s = DashboardStyle.of(context);
    final asset = widget.imageAsset?.trim() ?? '';
    final thumb = asset.isNotEmpty
        ? Image.asset(
            'assets/images/programs/$asset',
            width: 68,
            height: 68,
            fit: BoxFit.cover,
            errorBuilder: (context, error, stack) => _fallbackThumb(s),
          )
        : (widget.exercises.isNotEmpty
              ? ExerciseThumb(
                  exercise: widget.exercises.first,
                  size: 68,
                  playable: false,
                )
              : _fallbackThumb(s));

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
      decoration: BoxDecoration(
        color: s.card,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: s.isDark ? s.hairline : const Color(0xFFF3E6EC),
        ),
        boxShadow: s.isDark
            ? null
            : [
                BoxShadow(
                  color: _pink.withValues(alpha: 0.06),
                  blurRadius: 20,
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
              ClipRRect(borderRadius: BorderRadius.circular(16), child: thumb),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (widget.badge != null || widget.tag != null) ...[
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          if (widget.badge != null)
                            _Label(
                              text: widget.badge!,
                              color: _pink,
                              background: s.isDark
                                  ? _pink.withValues(alpha: 0.22)
                                  : _pinkSoft,
                            ),
                          if (widget.tag != null)
                            _Label(
                              text: widget.tag!.label,
                              icon: widget.tag!.icon,
                              color: _blue,
                              background: s.isDark
                                  ? _blue.withValues(alpha: 0.2)
                                  : _blueSoft,
                            ),
                        ],
                      ),
                      const SizedBox(height: 6),
                    ],
                    Text(
                      widget.title,
                      style: TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w800,
                        color: s.ink,
                        height: 1.2,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Row(
                      children: [
                        const Icon(
                          Icons.schedule_rounded,
                          size: 14,
                          color: _pink,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '~${widget.minutes} mnt',
                          style: TextStyle(fontSize: 12.5, color: s.muted),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 7),
                          child: Text(
                            '·',
                            style: TextStyle(
                              color: s.faint,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        const Icon(
                          Icons.swap_calls_rounded,
                          size: 14,
                          color: _blue,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '${widget.exercises.length} gerakan',
                          style: TextStyle(fontSize: 12.5, color: s.muted),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              ?widget.menu,
            ],
          ),
          if (_expanded) ...[
            const SizedBox(height: 12),
            for (final e in widget.exercises)
              InkWell(
                onTap: widget.onExerciseTap == null
                    ? null
                    : () => widget.onExerciseTap!(e),
                borderRadius: BorderRadius.circular(12),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Row(
                    children: [
                      ExerciseThumb(exercise: e, size: 40, playable: false),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          e.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: s.ink,
                          ),
                        ),
                      ),
                      Text(
                        e.prescription,
                        style: TextStyle(fontSize: 12, color: s.muted),
                      ),
                      if (widget.onExerciseTap != null)
                        Icon(
                          Icons.chevron_right_rounded,
                          size: 18,
                          color: s.muted,
                        ),
                    ],
                  ),
                ),
              ),
          ],
          const SizedBox(height: 10),
          Divider(
            height: 1,
            color: s.isDark ? s.hairline : const Color(0xFFF6EBF0),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              InkWell(
                onTap: () => setState(() => _expanded = !_expanded),
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 2,
                    vertical: 6,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        _expanded
                            ? 'Tutup detail gerakan'
                            : 'Lihat detail gerakan',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: s.isDark ? s.muted : const Color(0xFFB0607E),
                        ),
                      ),
                      const SizedBox(width: 2),
                      Icon(
                        _expanded
                            ? Icons.expand_less_rounded
                            : Icons.expand_more_rounded,
                        size: 18,
                        color: s.isDark ? s.muted : const Color(0xFFB0607E),
                      ),
                    ],
                  ),
                ),
              ),
              const Spacer(),
              if (widget.onSave != null) ...[
                Tooltip(
                  message: 'Simpan ke Rutinitas saya',
                  child: Material(
                    color: s.card,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: BorderSide(color: _pink.withValues(alpha: 0.35)),
                    ),
                    child: InkWell(
                      onTap: widget.onSave,
                      borderRadius: BorderRadius.circular(12),
                      child: const SizedBox(
                        width: 40,
                        height: 40,
                        child: Icon(
                          Icons.bookmark_border_rounded,
                          size: 20,
                          color: _pink,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
              ],
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFFF27BA4), _pink],
                  ),
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: [
                    BoxShadow(
                      color: _pink.withValues(alpha: 0.28),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: widget.onStart,
                    borderRadius: BorderRadius.circular(12),
                    child: const SizedBox(
                      height: 40,
                      child: Padding(
                        padding: EdgeInsets.symmetric(horizontal: 18),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.play_arrow_rounded,
                              size: 18,
                              color: Colors.white,
                            ),
                            SizedBox(width: 4),
                            Text(
                              'Mulai',
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                                fontSize: 14,
                              ),
                            ),
                          ],
                        ),
                      ),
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

  Widget _fallbackThumb(DashboardStyle s) => SizedBox(
    width: 68,
    height: 68,
    child: ColoredBox(
      color: s.isDark ? s.track : _pinkSoft,
      child: const Icon(Icons.self_improvement_rounded, color: _pink, size: 30),
    ),
  );
}

class _Label extends StatelessWidget {
  const _Label({
    required this.text,
    required this.color,
    required this.background,
    this.icon,
  });

  final String text;
  final Color color;
  final Color background;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: color),
            const SizedBox(width: 4),
          ],
          Text(
            text,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
