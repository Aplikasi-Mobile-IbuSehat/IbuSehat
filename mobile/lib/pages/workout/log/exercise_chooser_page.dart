import 'package:flutter/material.dart';
import 'package:mobile/models/workout_log_models.dart';
import 'package:mobile/pages/beranda/widgets/dashboard_style.dart';
import 'package:mobile/pages/workout/log/exercise_media.dart';
import 'package:mobile/pages/workout/log/workout_setup_page.dart';
import 'package:mobile/widgets/custom_toast.dart';
import 'package:mobile/theme/app_colors.dart';

const _pink = AppPalette.rose;
const _pinkSoft = AppPalette.roseSoft;
const _pinkFaint = AppPalette.roseFaint;
const _green = AppPalette.green;
const _greenSoft = AppPalette.greenSoft;

/// Langkah 1 — pilih satu olahraga dari sebuah program/rutinitas.
/// Mengetuk olahraga membuka halaman Atur latihan untuk olahraga itu saja.
/// Olahraga yang sudah diselesaikan di kunjungan ini diberi tanda centang.
class ExerciseChooserPage extends StatefulWidget {
  const ExerciseChooserPage({
    super.key,
    required this.title,
    required this.exercises,
    this.level,
    this.muscles = const [],
  });

  final String title;
  final List<ExerciseSpec> exercises;

  /// Otot sasaran program, mis. "Kaki", "Punggung", "Core".
  final List<String> muscles;

  /// Level program (mis. "Pemula"); diteruskan ke halaman Atur Latihan.
  /// Null untuk rutinitas buatan sendiri.
  final String? level;

  @override
  State<ExerciseChooserPage> createState() => _ExerciseChooserPageState();
}

class _ExerciseChooserPageState extends State<ExerciseChooserPage> {
  final Set<int> _done = {};

  /// Tampilan ringkas: hanya gambar & nama tiap olahraga.
  bool _compact = false;

  Future<void> _open(int index) async {
    final saved = await ExerciseSetupPage.open(
      context,
      widget.exercises[index],
      level: widget.level,
    );
    if (!saved || !mounted) return;
    setState(() => _done.add(index));
    CustomToast.show(context, 'Latihan tersimpan. Kerja bagus!');
  }

  /// Perkiraan durasi seluruh program (menit), dibulatkan ke atas.
  int get _totalMinutes {
    final seconds = widget.exercises.fold<int>(
      0,
      (sum, e) => sum + e.estimatedSeconds,
    );
    return (seconds / 60).ceil().clamp(1, 999);
  }

  /// Intensitas dari level program.
  String? get _intensity => switch (widget.level?.trim().toLowerCase()) {
    'pemula' => 'Ringan',
    'menengah' => 'Sedang',
    'berpengalaman' || 'lanjutan' => 'Berat',
    _ => null,
  };

  void _close() => Navigator.pop(context, _done.isNotEmpty);

  @override
  Widget build(BuildContext context) {
    final s = DashboardStyle.of(context);
    final total = widget.exercises.length;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _close();
      },
      child: Scaffold(
        backgroundColor: s.isDark ? s.pageBackground : const Color(0xFFFBF5F8),
        body: SafeArea(
          bottom: false,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 6, 16, 6),
                child: Row(
                  children: [
                    IconButton(
                      onPressed: _close,
                      tooltip: 'Kembali',
                      icon: Icon(
                        Icons.chevron_left_rounded,
                        color: s.ink,
                        size: 30,
                      ),
                    ),
                    Expanded(
                      child: Text(
                        'Pilih olahraga',
                        style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                          color: s.ink,
                        ),
                      ),
                    ),
                    Tooltip(
                      message: _compact
                          ? 'Tampilan lengkap'
                          : 'Tampilan ringkas',
                      child: Material(
                        color: s.isDark
                            ? _pink.withValues(alpha: 0.22)
                            : _pinkSoft,
                        shape: const CircleBorder(),
                        child: InkWell(
                          customBorder: const CircleBorder(),
                          onTap: () => setState(() => _compact = !_compact),
                          child: SizedBox(
                            width: 40,
                            height: 40,
                            child: Icon(
                              _compact
                                  ? Icons.open_in_full_rounded
                                  : Icons.close_fullscreen_rounded,
                              size: 19,
                              color: _pink,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 28),
                  children: [
                    _ProgramCard(
                      title: widget.title,
                      isProgram: widget.level != null,
                      subtitle: _done.isEmpty
                          ? 'Pilih satu olahraga, atur set & repetisinya, lalu mulai.'
                          : '${_done.length} dari $total olahraga selesai. Pilih olahraga berikutnya.',
                      progress: total == 0 ? 0 : _done.length / total,
                      stats: [
                        (Icons.format_list_bulleted_rounded, '$total Latihan'),
                        (Icons.schedule_rounded, '~$_totalMinutes Menit'),
                        if (_intensity != null)
                          (Icons.spa_outlined, 'Tingkat $_intensity'),
                      ],
                      muscles: widget.muscles,
                    ),
                    const SizedBox(height: 16),
                    for (var i = 0; i < total; i++) ...[
                      _ExerciseTile(
                        exercise: widget.exercises[i],
                        done: _done.contains(i),
                        compact: _compact,
                        onTap: () => _open(i),
                      ),
                      const SizedBox(height: 12),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Kartu ringkasan program: label, judul, petunjuk, dan tiga info singkat.
class _ProgramCard extends StatelessWidget {
  const _ProgramCard({
    required this.title,
    required this.isProgram,
    required this.subtitle,
    required this.progress,
    required this.stats,
    this.muscles = const [],
  });

  final String title;
  final bool isProgram;
  final String subtitle;
  final double progress;
  final List<(IconData, String)> stats;
  final List<String> muscles;

  @override
  Widget build(BuildContext context) {
    final s = DashboardStyle.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      decoration: BoxDecoration(
        color: s.card,
        gradient: s.isDark
            ? null
            : const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Colors.white, _pinkFaint],
              ),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: s.isDark ? s.hairline : const Color(0xFFFFE6EF),
        ),
        boxShadow: s.isDark
            ? null
            : [
                BoxShadow(
                  color: _pink.withValues(alpha: 0.07),
                  blurRadius: 22,
                  offset: const Offset(0, 8),
                ),
              ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
            decoration: BoxDecoration(
              color: s.isDark ? _pink.withValues(alpha: 0.22) : _pinkSoft,
              borderRadius: BorderRadius.circular(99),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 5,
                  height: 5,
                  decoration: const BoxDecoration(
                    color: _pink,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 5),
                Text(
                  isProgram ? 'PROGRAM AKTIF' : 'RUTINITAS SAYA',
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.8,
                    color: _pink,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Text(
            title,
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              color: s.ink,
              height: 1.2,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: TextStyle(fontSize: 12.5, color: s.muted, height: 1.35),
          ),
          if (progress > 0) ...[
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 6,
                backgroundColor: s.isDark ? s.track : _pinkSoft,
                color: _pink,
              ),
            ),
          ],
          const SizedBox(height: 12),
          // Tinggi ketiga chip disamakan walau teksnya ada yang dua baris.
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < stats.length; i++) ...[
                  if (i > 0)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 5),
                      child: Center(
                        child: Text(
                          '·',
                          style: TextStyle(
                            color: s.faint,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                  Expanded(
                    child: _StatChip(icon: stats[i].$1, label: stats[i].$2),
                  ),
                ],
              ],
            ),
          ),
          if (muscles.isNotEmpty) ...[
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 5, right: 8),
                  child: Text(
                    'Otot sasaran',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: s.muted,
                    ),
                  ),
                ),
                Expanded(
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (var i = 0; i < muscles.length; i++)
                        _MuscleChip(text: muscles[i], blue: i.isOdd),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Chip otot sasaran, bergantian pink dan biru.
class _MuscleChip extends StatelessWidget {
  const _MuscleChip({required this.text, required this.blue});

  final String text;
  final bool blue;

  @override
  Widget build(BuildContext context) {
    final s = DashboardStyle.of(context);
    final color = blue ? AppPalette.skyStrong : AppPalette.roseDeep;
    final background = s.isDark
        ? (blue ? AppPalette.sky : _pink).withValues(alpha: 0.18)
        : (blue ? AppPalette.skySoft : AppPalette.roseFaint);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}

class _StatChip extends StatelessWidget {
  const _StatChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final s = DashboardStyle.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      decoration: BoxDecoration(
        color: s.isDark ? _pink.withValues(alpha: 0.14) : _pinkFaint,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _pink.withValues(alpha: 0.12)),
      ),
      child: Row(
        children: [
          Icon(icon, size: 14, color: _pink),
          const SizedBox(width: 5),
          Expanded(
            child: Text(
              label,
              maxLines: 2,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: s.ink,
                height: 1.2,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ExerciseTile extends StatelessWidget {
  const _ExerciseTile({
    required this.exercise,
    required this.done,
    required this.compact,
    required this.onTap,
  });

  final ExerciseSpec exercise;
  final bool done;
  final bool compact;
  final VoidCallback onTap;

  /// Latihan berisi beberapa gerakan: daftar gerakannya; lainnya: otot & alat.
  static String _detail(ExerciseSpec e) {
    final moves = exerciseMovesFor(e);
    return moves == null || moves.length < 2
        ? e.subtitle
        : moves.map((m) => m.name).join(' · ');
  }

  /// Ikon kecil di depan keterangan, mengikuti alat latihan.
  static IconData _detailIcon(ExerciseSpec e) {
    final text = '${e.name} ${e.equipment ?? ''}'.toLowerCase();
    if (text.contains('band')) return Icons.open_in_full_rounded;
    if (text.contains('dumbbell')) return Icons.fitness_center_rounded;
    if (text.contains('bola') || text.contains('ball'))
      return Icons.sports_volleyball_outlined;
    return Icons.self_improvement_rounded;
  }

  @override
  Widget build(BuildContext context) {
    final s = DashboardStyle.of(context);
    final e = exercise;
    final detail = _detail(e);
    final hasVideo = exerciseVideoUrls(e).isNotEmpty;
    final thumbSize = compact ? 48.0 : 62.0;

    final thumb = Stack(
      alignment: Alignment.center,
      children: [
        ExerciseThumb(exercise: e, size: thumbSize, playable: false),
        if (hasVideo)
          Container(
            width: thumbSize * 0.42,
            height: thumbSize * 0.42,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.92),
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.15),
                  blurRadius: 6,
                ),
              ],
            ),
            child: Icon(
              Icons.play_arrow_rounded,
              color: _pink,
              size: thumbSize * 0.3,
            ),
          ),
      ],
    );

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Ink(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
          decoration: BoxDecoration(
            color: s.card,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: done
                  ? _green.withValues(alpha: 0.35)
                  : (s.isDark ? s.hairline : const Color(0xFFF6E7EE)),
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
          ),
          child: Row(
            children: [
              hasVideo
                  ? Semantics(
                      button: true,
                      label: 'Putar video ${e.name}',
                      child: GestureDetector(
                        onTap: () => showExerciseVideo(context, e),
                        child: thumb,
                      ),
                    )
                  : thumb,
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      e.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: s.ink,
                      ),
                    ),
                    if (!compact && detail.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Icon(_detailIcon(e), size: 13, color: _pink),
                          const SizedBox(width: 5),
                          Expanded(
                            child: Text(
                              detail,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 12, color: s.muted),
                            ),
                          ),
                        ],
                      ),
                    ],
                    if (!compact || done) ...[
                      const SizedBox(height: 7),
                      _SuggestionPill(
                        done: done,
                        text: done ? 'Selesai' : 'Saran: ${e.prescription}',
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: done
                      ? (s.isDark ? _green.withValues(alpha: 0.25) : _greenSoft)
                      : (s.isDark ? _pink.withValues(alpha: 0.22) : _pinkSoft),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  done ? Icons.check_rounded : Icons.chevron_right_rounded,
                  size: 19,
                  color: done ? _green : _pink,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SuggestionPill extends StatelessWidget {
  const _SuggestionPill({required this.text, required this.done});

  final String text;
  final bool done;

  @override
  Widget build(BuildContext context) {
    final s = DashboardStyle.of(context);
    final color = done ? _green : _pink;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: s.isDark
            ? color.withValues(alpha: 0.2)
            : (done ? _greenSoft : _pinkSoft),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            done
                ? Icons.check_circle_rounded
                : Icons.local_fire_department_rounded,
            size: 13,
            color: color,
          ),
          const SizedBox(width: 4),
          Text(
            text,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
