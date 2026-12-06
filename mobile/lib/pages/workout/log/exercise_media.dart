import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:mobile/models/workout_log_models.dart';
import 'package:mobile/pages/beranda/widgets/dashboard_style.dart';
import 'package:mobile/utils/postpartum_moves.dart';
import 'package:video_player/video_player.dart';

export 'package:mobile/utils/postpartum_moves.dart' show ExerciseMove;

/// Thumbnail latihan. Bila [playable], diberi ikon putar dan bisa diketuk
/// untuk membuka video latihan.
class ExerciseThumb extends StatelessWidget {
  const ExerciseThumb({
    super.key,
    required this.exercise,
    this.size = 52,
    this.playable = true,
  });

  final ExerciseSpec exercise;
  final double size;
  final bool playable;

  static const _assetPrefix = 'assets/images/workouts/';

  @override
  Widget build(BuildContext context) {
    final s = DashboardStyle.of(context);
    final asset = exercise.imageAsset?.trim() ?? '';

    final placeholder = ColoredBox(
      color: s.track,
      child: Icon(
        Icons.fitness_center_rounded,
        color: s.muted,
        size: size * 0.42,
      ),
    );

    // Card bergerakan tanpa gambar aset: pakai sampul video gerakan pertama.
    final poster = asset.isEmpty ? exercisePosterUrl(exercise) : null;

    final image = ClipRRect(
      borderRadius: BorderRadius.circular(size * 0.24),
      child: SizedBox(
        width: size,
        height: size,
        child: asset.isNotEmpty
            ? Image.asset(
                '$_assetPrefix$asset',
                fit: BoxFit.cover,
                errorBuilder: (context, error, stack) => placeholder,
              )
            : poster != null
            ? Image.network(
                poster,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stack) => placeholder,
              )
            : placeholder,
      ),
    );

    // Olahraga tanpa video cukup tampil sebagai gambar.
    if (!playable || exerciseVideoUrls(exercise).isEmpty) return image;

    return Semantics(
      button: true,
      label: 'Putar video ${exercise.name}',
      child: GestureDetector(
        onTap: () => showExerciseVideo(context, exercise),
        child: Stack(
          alignment: Alignment.center,
          children: [
            image,
            Container(
              width: size * 0.42,
              height: size * 0.42,
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.45),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.play_arrow_rounded,
                color: Colors.white,
                size: size * 0.3,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Video sebuah olahraga (lihat [exerciseMoves]). Olahraga tanpa video →
/// daftar kosong, dan tampilannya memakai gambar latihan.
List<String> exerciseVideoUrls(ExerciseSpec exercise) {
  final moves = exerciseMovesFor(exercise);
  return moves == null ? const [] : [for (final m in moves) m.url];
}

/// Gerakan bervideo untuk sebuah olahraga: gerakannya sendiri lalu gerakan
/// lain dari aktor yang sama (satu gerakan per set), atau `null` bila
/// olahraga itu belum punya video.
List<ExerciseMove>? exerciseMovesFor(ExerciseSpec exercise) =>
    movesForExercise(exercise.name);

/// Gambar sampul video olahraga (Pexels), untuk thumbnail.
String? exercisePosterUrl(ExerciseSpec exercise) {
  final moves = exerciseMovesFor(exercise);
  return moves == null
      ? null
      : '${moves.first.poster}?auto=compress&cs=tinysrgb&w=360';
}

/// Deskripsi singkat olahraga, atau `null` bila belum ada.
String? exerciseDescription(ExerciseSpec exercise) =>
    exerciseDescriptions[exercise.name.trim().toLowerCase()];

/// Detik gerak (tanpa istirahat) bila semua set diselesaikan; latihan
/// repetisi dihitung ±3 detik per repetisi.
int exerciseActiveSeconds(ExerciseSpec e) => switch (e.unit) {
  SetUnit.detik => e.sets * e.target,
  SetUnit.menit => e.sets * e.target * 60,
  SetUnit.reps => e.sets * e.target * 3,
};

/// Perkiraan kalori: MET × 3,5 × berat badan / 200 per menit gerak.
/// Gerakan napas, peregangan, dan yoga memakai MET ringan (2,5); gerakan
/// penguatan memakai MET sedang (4,5).
int estimateExerciseKcal(String name, int activeSeconds, double bodyWeightKg) {
  final n = name.toLowerCase();
  const light = [
    'napas',
    'pose',
    'stretch',
    'peregangan',
    'yoga',
    'pemanasan',
    'cat-cow',
    'putar',
    'raih',
    'tekuk',
    'ayun',
    'downward',
  ];
  final met = switch (n) {
    _
        when n.contains('burpee') ||
            n.contains('jump') ||
            n.contains('mountain') =>
      8.0,
    _ when n.contains('bike') => 6.0,
    _ when light.any(n.contains) => 2.5,
    _ => 4.5,
  };
  return (met * 3.5 * bodyWeightKg / 200 * activeSeconds / 60).round();
}

/// Nama gerakan yang diputar pada set ke-[setIndex], mengikuti gerakan
/// aktor di video. Untuk olahraga biasa = nama olahraganya.
String exerciseMoveName(ExerciseSpec exercise, int setIndex) {
  final moves = exerciseMovesFor(exercise);
  return moves == null ? exercise.name : moves[setIndex % moves.length].name;
}

/// Video untuk set ke-[setIndex] (0-based): set 1 memakai video 1, set 2
/// memakai video 2, dan seterusnya. Kosong bila olahraga tidak punya video.
List<String> exerciseVideoForSet(ExerciseSpec exercise, int setIndex) {
  final urls = exerciseVideoUrls(exercise);
  return urls.isEmpty ? const [] : [urls[setIndex % urls.length]];
}

/// Lembar bawah berisi video latihan.
Future<void> showExerciseVideo(BuildContext context, ExerciseSpec exercise) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: DashboardStyle.of(context).card,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => _ExerciseVideoSheet(exercise: exercise),
  );
}

/// Memutar video olahraga satu per satu secara bergantian: video 1 selesai,
/// lanjut video 2, lalu kembali ke video 1. Tanpa suara.
class ExerciseVideo extends StatefulWidget {
  const ExerciseVideo({
    super.key,
    required this.urls,
    this.playing = true,
    this.placeholder,
    this.fit = BoxFit.cover,
  });

  final List<String> urls;
  final bool playing;

  /// Cara video mengisi bingkai; `BoxFit.contain` menampilkan tubuh utuh.
  final BoxFit fit;

  /// Ditampilkan selama video dimuat atau bila gagal diputar.
  final Widget? placeholder;

  @override
  State<ExerciseVideo> createState() => _ExerciseVideoState();
}

class _ExerciseVideoState extends State<ExerciseVideo> {
  VideoPlayerController? _controller;
  int _index = 0;
  bool _failed = false;
  bool _advancing = false;

  @override
  void initState() {
    super.initState();
    if (widget.urls.isNotEmpty) _load(0);
  }

  @override
  void didUpdateWidget(ExerciseVideo old) {
    super.didUpdateWidget(old);
    if (!listEquals(old.urls, widget.urls)) {
      _load(0);
      return;
    }
    final c = _controller;
    if (old.playing != widget.playing && c != null && c.value.isInitialized) {
      widget.playing ? c.play() : c.pause();
    }
  }

  @override
  void dispose() {
    _controller?.removeListener(_onTick);
    _controller?.dispose();
    super.dispose();
  }

  /// Muat video ke-[index]. Video lama tetap tampil sampai yang baru siap,
  /// supaya pergantian tidak berkedip.
  void _load(int index) {
    if (widget.urls.isEmpty) {
      // Tidak ada video: lepas video sebelumnya, tampilkan gambar saja.
      final old = _controller;
      if (old == null) return;
      old.removeListener(_onTick);
      setState(() {
        _controller = null;
        _failed = false;
      });
      old.dispose();
      return;
    }
    final i = index % widget.urls.length;
    final url = widget.urls[i];
    final next = VideoPlayerController.networkUrl(Uri.parse(url));
    final single = widget.urls.length == 1;

    next
      ..setLooping(single)
      ..setVolume(0)
      ..initialize()
          .then((_) {
            // Abaikan bila halaman sudah ditutup atau daftar video sudah berganti.
            if (!mounted || !widget.urls.contains(url)) {
              next.dispose();
              return;
            }
            final old = _controller;
            old?.removeListener(_onTick);
            setState(() {
              _controller = next;
              _index = i;
              _failed = false;
              _advancing = false;
            });
            old?.dispose();
            next.addListener(_onTick);
            if (widget.playing) next.play();
          })
          .catchError((_) {
            next.dispose();
            if (!mounted || !widget.urls.contains(url)) return;
            final current = _controller;
            if (current != null) {
              // Gagal saat ganti klip: ulangi klip yang sedang tampil.
              _advancing = false;
              current.seekTo(Duration.zero);
              if (widget.playing) current.play();
            } else if (i == 0 && widget.urls.length > 1) {
              _load(1); // klip pertama gagal, coba klip kedua
            } else {
              setState(() => _failed = true);
            }
          });
  }

  void _onTick() {
    final c = _controller;
    if (c == null || _advancing || widget.urls.length < 2) return;
    final v = c.value;
    if (!v.isInitialized || v.duration == Duration.zero) return;
    if (v.position >= v.duration - const Duration(milliseconds: 250)) {
      _advancing = true;
      _load(_index + 1);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = _controller;
    final ready = c != null && c.value.isInitialized;

    if (widget.urls.isEmpty) {
      return widget.placeholder ?? const SizedBox.expand();
    }

    if (!ready) {
      return Stack(
        fit: StackFit.expand,
        children: [
          ?widget.placeholder,
          Center(
            child: _failed
                ? const Text(
                    'Video belum bisa diputar',
                    style: TextStyle(color: Colors.white70),
                  )
                : const CircularProgressIndicator(
                    color: Colors.white,
                    strokeWidth: 2.5,
                  ),
          ),
        ],
      );
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        FittedBox(
          fit: widget.fit,
          clipBehavior: Clip.hardEdge,
          child: SizedBox(
            width: c.value.size.width,
            height: c.value.size.height,
            child: VideoPlayer(c),
          ),
        ),
        if (widget.urls.length > 1)
          Positioned(
            top: 10,
            right: 10,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.55),
                borderRadius: BorderRadius.circular(99),
              ),
              child: Text(
                'Video ${_index + 1}/${widget.urls.length}',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _ExerciseVideoSheet extends StatelessWidget {
  const _ExerciseVideoSheet({required this.exercise});

  final ExerciseSpec exercise;

  @override
  Widget build(BuildContext context) {
    final s = DashboardStyle.of(context);

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: s.hairline,
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
            ),
            const SizedBox(height: 16),
            ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: AspectRatio(
                aspectRatio: 16 / 10,
                child: ColoredBox(
                  color: Colors.black,
                  child: ExerciseVideo(urls: exerciseVideoForSet(exercise, 0)),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              exercise.name,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: s.ink,
              ),
            ),
            if (exercise.subtitle.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                exercise.subtitle,
                style: TextStyle(fontSize: 13, color: s.muted),
              ),
            ],
            const SizedBox(height: 4),
            Text(
              'Target: ${exercise.prescription}',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: s.muted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
