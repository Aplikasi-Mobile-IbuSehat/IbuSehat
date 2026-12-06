import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:mobile/models/workout_log_models.dart';
import 'package:mobile/pages/beranda/widgets/dashboard_style.dart';
import 'package:mobile/pages/workout/log/exercise_media.dart';
import 'package:mobile/pages/workout/log/workout_player_page.dart';
import 'package:mobile/services/auth_service.dart';
import 'package:mobile/services/workout_log_service.dart';
import 'package:mobile/theme/app_colors.dart';

const _pink = AppPalette.rose;
const _pinkDeep = AppPalette.roseDeep;
const _pinkLight = AppPalette.roseLight;
const _pinkSoft = AppPalette.roseSoft;
const _blue = AppPalette.sky;
const _blueSoft = AppPalette.skySoft;
const _sheetLight = AppPalette.sheet;
const _green = AppPalette.greenDeep;
const _greenSoft = AppPalette.greenSoft;
const _orange = AppPalette.orange;

/// Langkah 2 — atur SATU olahraga: pilih jenis target (repetisi, detik, atau
/// menit), jumlah set, target per set, beban, dan istirahat. Tombol "Mulai
/// Latihan Sekarang" langsung membuka halaman video yang memandu sesuai
/// pengaturan ini.
///
/// Mengembalikan `true` lewat Navigator bila latihan selesai & tersimpan.
class ExerciseSetupPage extends StatefulWidget {
  const ExerciseSetupPage({super.key, required this.exercise, this.level});

  final ExerciseSpec exercise;

  /// Level program asal (mis. "Pemula"); null bila tidak diketahui.
  final String? level;

  /// Buka halaman atur untuk [exercise]; hasil `true` bila tersimpan.
  static Future<bool> open(
    BuildContext context,
    ExerciseSpec exercise, {
    String? level,
  }) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => ExerciseSetupPage(exercise: exercise, level: level),
      ),
    );
    return saved == true;
  }

  @override
  State<ExerciseSetupPage> createState() => _ExerciseSetupPageState();
}

class _ExerciseSetupPageState extends State<ExerciseSetupPage> {
  late ExerciseSpec _e = widget.exercise;
  List<LastSet>? _last;
  double? _bodyWeight;
  bool _previewPlaying = false;
  int _previewIndex = 0;

  static final _kg = NumberFormat('#,##0.#', 'id');
  static const _restStep = 15;
  static const _restMax = 180;

  @override
  void initState() {
    super.initState();
    _loadLast();
    _loadBodyWeight();
    AuthService.instance.profileRevision.addListener(_loadBodyWeight);
  }

  @override
  void dispose() {
    AuthService.instance.profileRevision.removeListener(_loadBodyWeight);
    super.dispose();
  }

  Future<void> _loadLast() async {
    try {
      final last = await WorkoutLogService.fetchLastSets([_e.name]);
      if (mounted) setState(() => _last = last[_e.name]);
    } catch (_) {
      // Hanya pengingat; halaman tetap bisa dipakai tanpa data ini.
    }
  }

  Future<void> _loadBodyWeight() async {
    try {
      final data = await AuthService.instance.fetchProfile();
      final weight = (data['weight'] as num?)?.toDouble();
      if (mounted && weight != null && weight > 0)
        setState(() => _bodyWeight = weight);
    } catch (_) {
      // Tetap pakai perkiraan 60 kg.
    }
  }

  void _set(ExerciseSpec e) => setState(() {
    _e = e;
    if (_previewIndex >= _moveCount) _previewIndex = 0;
  });

  /// Ganti jenis target; nilai target disesuaikan agar masuk akal.
  void _changeUnit(SetUnit unit) {
    if (unit == _e.unit) return;
    final target = switch (unit) {
      SetUnit.reps => 12,
      SetUnit.detik => 30,
      SetUnit.menit => 5,
    };
    _set(_e.copyWith(unit: unit, target: target));
  }

  int get _targetMax => switch (_e.unit) {
    SetUnit.reps => 100,
    SetUnit.detik => 600,
    SetUnit.menit => 60,
  };

  int get _targetStep => _e.unit == SetUnit.detik ? 5 : 1;

  /// Jumlah gerakan berbeda yang benar-benar diputar: tiap set satu video,
  /// berulang dari awal bila set lebih banyak dari video.
  int get _moveCount {
    final videos = exerciseVideoUrls(_e).length;
    if (videos == 0) return 1;
    return _e.sets.clamp(1, videos);
  }

  bool get _hasMoves => exerciseMovesFor(_e) != null;

  String get _previewMoveName =>
      _hasMoves ? exerciseMoveName(_e, _previewIndex) : _e.name;

  int get _estimatedMinutes => (_e.estimatedSeconds / 60).ceil().clamp(1, 999);

  int get _kcal => estimateExerciseKcal(
    _e.name,
    exerciseActiveSeconds(_e),
    _bodyWeight ?? 60,
  );

  String get _summary {
    final per = switch (_e.unit) {
      SetUnit.reps => '${_e.target} repetisi',
      SetUnit.detik => '${_e.target} detik',
      SetUnit.menit => '${_e.target} menit',
    };
    final weight = _e.unit.usesWeight && _e.weightKg > 0
        ? ' · ${_kg.format(_e.weightKg)} kg'
        : '';
    return '${_e.sets} set × $per$weight • sekitar $_estimatedMinutes menit';
  }

  static String _restLabel(int seconds) {
    if (seconds == 0) return 'Tanpa';
    if (seconds < 60) return '$seconds dtk';
    return '${NumberFormat('#,##0.#', 'id').format(seconds / 60)} mnt';
  }

  String? get _lastText {
    final sets = _last;
    if (sets == null || sets.isEmpty) return null;
    final b = sets.last;
    final w = b.weightKg != null && b.weightKg! > 0
        ? '${_kg.format(b.weightKg)} kg × '
        : '';
    return 'Terakhir kali: ${sets.length} set, $w${b.value} ${b.unit.api}';
  }

  void _nextPreview() {
    if (_moveCount < 2) return;
    setState(() => _previewIndex = (_previewIndex + 1) % _moveCount);
  }

  Future<void> _start() async {
    // Jeda video pratinjau selama halaman pemutar terbuka (hemat kuota).
    setState(() => _previewPlaying = false);
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => WorkoutPlayerPage(name: _e.name, exercises: [_e]),
      ),
    );
    if (!mounted) return;
    if (saved == true) Navigator.pop(context, true);
  }

  /// Lembar info: otot & alat, level, urutan gerakan per set, catatan
  /// terakhir, dan tips keamanan.
  void _showInfo() {
    final s = DashboardStyle.of(context);
    final e = _e;
    final lastText = _lastText;
    final level = widget.level?.trim() ?? '';
    final details = [
      e.subtitle,
      if (level.isNotEmpty) 'Level $level',
    ].where((t) => t.isNotEmpty).join(' · ');
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: s.card,
      showDragHandle: true,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                e.name,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: s.ink,
                ),
              ),
              if (details.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(details, style: TextStyle(fontSize: 13.5, color: s.muted)),
              ],
              if (_hasMoves) ...[
                const SizedBox(height: 18),
                Text(
                  'URUTAN GERAKAN',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1,
                    color: s.muted,
                  ),
                ),
                const SizedBox(height: 10),
                for (var i = 0; i < e.sets; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(
                      children: [
                        Container(
                          width: 30,
                          height: 30,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: s.isDark
                                ? _pink.withValues(alpha: 0.25)
                                : _pinkSoft,
                            shape: BoxShape.circle,
                          ),
                          child: Text(
                            '${i + 1}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              color: _pink,
                              fontSize: 13,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Set ${i + 1} · ${exerciseMoveName(e, i)}',
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w600,
                              color: s.ink,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
              if (lastText != null) ...[
                const SizedBox(height: 8),
                Row(
                  children: [
                    Icon(Icons.history_rounded, size: 16, color: s.faint),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        lastText,
                        style: TextStyle(fontSize: 13, color: s.muted),
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 8),
              Text(
                'Sekitar $_estimatedMinutes menit · perkiraan $_kcal kkal '
                '(berat badan ${_kg.format(_bodyWeight ?? 60)} kg'
                '${_bodyWeight == null ? ', perkiraan' : ''}).',
                style: TextStyle(fontSize: 12.5, color: s.muted),
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: s.isDark ? _blue.withValues(alpha: 0.18) : _blueSoft,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.favorite_outline_rounded,
                      color: _blue,
                      size: 20,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Bergeraklah perlahan dan tetap bernapas. Hentikan bila terasa nyeri, '
                        'pusing, atau ada perdarahan, lalu konsultasikan ke bidan/dokter.',
                        style: TextStyle(
                          fontSize: 13,
                          height: 1.4,
                          color: s.ink,
                        ),
                      ),
                    ),
                  ],
                ),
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
    final e = _e;
    final sheetColor = s.isDark ? s.pageBackground : _sheetLight;
    final description = exerciseDescription(e) ?? e.subtitle;

    final targetIcon = switch (e.unit) {
      SetUnit.reps => Icons.replay_rounded,
      SetUnit.detik => Icons.schedule_rounded,
      SetUnit.menit => Icons.hourglass_empty_rounded,
    };
    final targetTitle = switch (e.unit) {
      SetUnit.reps => 'Repetisi per set',
      SetUnit.detik => 'Detik per set',
      SetUnit.menit => 'Menit per set',
    };
    final targetSub = e.unit == SetUnit.reps
        ? 'Jumlah gerakan tiap set'
        : 'Durasi fokus tiap gerakan';
    final targetValue = switch (e.unit) {
      SetUnit.reps => '${e.target} rep',
      SetUnit.detik => '${e.target} dtk',
      SetUnit.menit => '${e.target} mnt',
    };

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: Scaffold(
        backgroundColor: sheetColor,
        body: Column(
          children: [
            Expanded(
              child: ListView(
                padding: EdgeInsets.zero,
                children: [
                  _VideoHero(
                    exercise: e,
                    urls: exerciseVideoForSet(e, _previewIndex),
                    playing: _previewPlaying,
                    title: e.name.toUpperCase(),
                    description: description,
                    previewNote: _hasMoves && _previewMoveName != e.name
                        ? 'Pratinjau set ${_previewIndex + 1}: $_previewMoveName'
                        : null,
                    moveIndex: _previewIndex,
                    moveCount: _moveCount,
                    onBack: () => Navigator.pop(context),
                    onMore: _showInfo,
                    onToggle: () =>
                        setState(() => _previewPlaying = !_previewPlaying),
                    onNextMove: _moveCount > 1 ? _nextPreview : null,
                  ),
                  // Lembar konten menimpa bagian bawah video.
                  Transform.translate(
                    offset: const Offset(0, -_VideoHero.overlap),
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
                      decoration: BoxDecoration(
                        color: sheetColor,
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(28),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // Ringkasan cepat: durasi, jumlah set, dan perkiraan kalori.
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              _InfoChip(
                                icon: Icons.schedule_rounded,
                                label: '$_estimatedMinutes mnt',
                                iconColor: _pink,
                                textColor: s.ink,
                                background: s.card,
                                border: s.isDark
                                    ? s.hairline
                                    : const Color(0xFFF1E3EA),
                              ),
                              _InfoChip(
                                icon: Icons.layers_outlined,
                                label: '${e.sets} set',
                                iconColor: _pink,
                                textColor: s.ink,
                                background: s.card,
                                border: s.isDark
                                    ? s.hairline
                                    : const Color(0xFFF1E3EA),
                              ),
                              _InfoChip(
                                icon: Icons.local_fire_department_rounded,
                                label: '$_kcal kkal',
                                iconColor: _orange,
                                textColor: _green,
                                background: s.isDark
                                    ? _green.withValues(alpha: 0.2)
                                    : _greenSoft,
                                border: _green.withValues(alpha: 0.18),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          _Card(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                _CardTitle(
                                  icon: Icons.track_changes_rounded,
                                  color: _pink,
                                  soft: _pinkSoft,
                                  title: 'TARGET LATIHAN',
                                  trailing: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: s.isDark
                                          ? _pink.withValues(alpha: 0.22)
                                          : _pinkSoft,
                                      borderRadius: BorderRadius.circular(99),
                                    ),
                                    child: const Text(
                                      'Kustomisasi',
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w800,
                                        color: _pink,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 14),
                                _UnitSwitch(
                                  value: e.unit,
                                  onChanged: _changeUnit,
                                ),
                                const SizedBox(height: 16),
                                _StepRow(
                                  icon: Icons.layers_outlined,
                                  title: 'Jumlah set',
                                  subtitle: 'Target perulangan gerakan',
                                  value: '${e.sets} set',
                                  color: _pink,
                                  soft: _pinkSoft,
                                  onMinus: e.sets > 1
                                      ? () => _set(e.copyWith(sets: e.sets - 1))
                                      : null,
                                  onPlus: e.sets < 10
                                      ? () => _set(e.copyWith(sets: e.sets + 1))
                                      : null,
                                ),
                                const SizedBox(height: 14),
                                _StepRow(
                                  icon: targetIcon,
                                  title: targetTitle,
                                  subtitle: targetSub,
                                  value: targetValue,
                                  color: _pink,
                                  soft: _pinkSoft,
                                  onMinus: e.target > _targetStep
                                      ? () => _set(
                                          e.copyWith(
                                            target: e.target - _targetStep,
                                          ),
                                        )
                                      : null,
                                  onPlus: e.target < _targetMax
                                      ? () => _set(
                                          e.copyWith(
                                            target: e.target + _targetStep,
                                          ),
                                        )
                                      : null,
                                ),
                                if (e.unit.usesWeight) ...[
                                  const SizedBox(height: 14),
                                  _StepRow(
                                    icon: Icons.fitness_center_rounded,
                                    title: 'Beban (opsional)',
                                    subtitle: 'Biarkan "Tanpa" bila tanpa alat',
                                    value: e.weightKg == 0
                                        ? 'Tanpa'
                                        : '${_kg.format(e.weightKg)} kg',
                                    color: _pink,
                                    soft: _pinkSoft,
                                    onMinus: e.weightKg > 0
                                        ? () => _set(
                                            e.copyWith(
                                              weightKg: (e.weightKg - 0.5)
                                                  .clamp(0, 200),
                                            ),
                                          )
                                        : null,
                                    onPlus: e.weightKg < 200
                                        ? () => _set(
                                            e.copyWith(
                                              weightKg: e.weightKg + 0.5,
                                            ),
                                          )
                                        : null,
                                  ),
                                ],
                              ],
                            ),
                          ),
                          if (e.sets > 1) ...[
                            const SizedBox(height: 14),
                            _Card(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  const _CardTitle(
                                    icon: Icons.local_cafe_outlined,
                                    color: _blue,
                                    soft: _blueSoft,
                                    title: 'WAKTU ISTIRAHAT ANTAR SET',
                                  ),
                                  const SizedBox(height: 14),
                                  _StepRow(
                                    icon: Icons.shield_outlined,
                                    title: 'Durasi istirahat',
                                    subtitle: 'Jeda relaksasi napas ibu',
                                    value: _restLabel(e.restSeconds),
                                    color: _blue,
                                    soft: _blueSoft,
                                    onMinus: e.restSeconds > 0
                                        ? () => _set(
                                            e.copyWith(
                                              restSeconds:
                                                  ((e.restSeconds - 1) ~/
                                                          _restStep *
                                                          _restStep)
                                                      .clamp(0, _restMax),
                                            ),
                                          )
                                        : null,
                                    onPlus: e.restSeconds < _restMax
                                        ? () => _set(
                                            e.copyWith(
                                              restSeconds:
                                                  ((e.restSeconds ~/ _restStep +
                                                              1) *
                                                          _restStep)
                                                      .clamp(0, _restMax),
                                            ),
                                          )
                                        : null,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            _BottomBar(summary: _summary, onStart: _start),
          ],
        ),
      ),
    );
  }
}

/// Video pratinjau di bagian atas (sampai ke balik status bar), dengan tombol
/// kembali, label "LATIHAN", menu info, tombol putar, serta judul dan deskripsi
/// latihan yang menimpa bagian bawah video (teks putih di atas gradasi gelap).
/// Video portrait ditampilkan utuh di tengah dengan poster buram sebagai latar.
class _VideoHero extends StatelessWidget {
  const _VideoHero({
    required this.exercise,
    required this.urls,
    required this.playing,
    required this.title,
    required this.description,
    required this.previewNote,
    required this.moveIndex,
    required this.moveCount,
    required this.onBack,
    required this.onMore,
    required this.onToggle,
    required this.onNextMove,
  });

  /// Seberapa jauh lembar konten menimpa bagian bawah video.
  static const double overlap = 26;

  final ExerciseSpec exercise;
  final List<String> urls;
  final bool playing;
  final String title;
  final String description;

  /// Mis. "Pratinjau set 2: Peregangan Lengan Duduk"; null bila set 1.
  final String? previewNote;
  final int moveIndex;
  final int moveCount;
  final VoidCallback onBack;
  final VoidCallback onMore;
  final VoidCallback onToggle;
  final VoidCallback? onNextMove;

  @override
  Widget build(BuildContext context) {
    final poster = exercisePosterUrl(exercise);
    final top = MediaQuery.paddingOf(context).top;
    final width = MediaQuery.sizeOf(context).width;
    final height = (width * 0.74).clamp(260.0, 380.0) + top;

    return SizedBox(
      height: height,
      child: ColoredBox(
        color: const Color(0xFF2A2230),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (poster != null)
              ImageFiltered(
                imageFilter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                child: Image.network(
                  poster,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => const SizedBox.shrink(),
                ),
              ),
            ColoredBox(color: Colors.black.withValues(alpha: 0.1)),
            Padding(
              padding: EdgeInsets.only(top: top, bottom: overlap),
              child: ExerciseVideo(
                key: ValueKey(urls.isEmpty ? '' : urls.first),
                urls: urls,
                playing: playing,
                fit: BoxFit.contain,
                placeholder: poster != null
                    ? Image.network(
                        poster,
                        fit: BoxFit.contain,
                        errorBuilder: (_, _, _) => const SizedBox.shrink(),
                      )
                    : FittedBox(
                        fit: BoxFit.cover,
                        child: ExerciseThumb(
                          exercise: exercise,
                          size: 240,
                          playable: false,
                        ),
                      ),
              ),
            ),
            // Gelap tipis di atas agar tombol tetap terbaca.
            const Positioned(
              left: 0,
              right: 0,
              top: 0,
              height: 120,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0x55000000), Color(0x00000000)],
                  ),
                ),
              ),
            ),
            // Gradasi gelap di bawah agar judul putih kontras dengan video.
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: height * 0.62,
              child: const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color(0x001C1218),
                      Color(0x991C1218),
                      Color(0xE61C1218),
                    ],
                    stops: [0, 0.5, 1],
                  ),
                ),
              ),
            ),
            if (urls.isNotEmpty)
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onToggle,
                  child: AnimatedOpacity(
                    duration: const Duration(milliseconds: 200),
                    opacity: playing ? 0 : 1,
                    child: Padding(
                      padding: EdgeInsets.only(
                        top: top + 40,
                        bottom: overlap + 70,
                      ),
                      child: Center(
                        child: ClipOval(
                          child: BackdropFilter(
                            filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
                            child: Container(
                              width: 56,
                              height: 56,
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.3),
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.6),
                                ),
                              ),
                              child: const Icon(
                                Icons.play_arrow_rounded,
                                color: Colors.white,
                                size: 34,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            Positioned(
              left: 16,
              right: 16,
              top: top + 10,
              child: Row(
                children: [
                  _RoundButton(
                    icon: Icons.chevron_left_rounded,
                    tooltip: 'Kembali',
                    onTap: onBack,
                  ),
                  const Spacer(),
                  const _GlassChip(
                    children: [
                      Text(
                        'LATIHAN',
                        style: TextStyle(
                          letterSpacing: 1.4,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                  const Spacer(),
                  _RoundButton(
                    icon: Icons.more_horiz_rounded,
                    tooltip: 'Info latihan',
                    onTap: onMore,
                  ),
                ],
              ),
            ),
            Positioned(
              left: 20,
              right: 16,
              bottom: overlap + 14,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (onNextMove != null) ...[
                    Align(
                      alignment: Alignment.centerRight,
                      child: _GlassChip(
                        onTap: onNextMove,
                        children: [
                          Text('Gerak ${moveIndex + 1}/$moveCount'),
                          const SizedBox(width: 2),
                          const Icon(
                            Icons.chevron_right_rounded,
                            size: 16,
                            color: Colors.white,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                  // Teks tidak menahan ketukan: ketuk di mana saja tetap memutar video.
                  IgnorePointer(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w900,
                            color: Colors.white,
                            height: 1.1,
                            letterSpacing: 0.3,
                            shadows: [
                              Shadow(
                                color: Color(0x99000000),
                                blurRadius: 12,
                                offset: Offset(0, 2),
                              ),
                            ],
                          ),
                        ),
                        if (description.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            description,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13,
                              height: 1.35,
                              fontWeight: FontWeight.w500,
                              color: Colors.white.withValues(alpha: 0.9),
                              shadows: const [
                                Shadow(color: Color(0x80000000), blurRadius: 8),
                              ],
                            ),
                          ),
                        ],
                        if (previewNote != null) ...[
                          const SizedBox(height: 4),
                          Text(
                            previewNote!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFFFFE6EF),
                              shadows: [
                                Shadow(color: Color(0x80000000), blurRadius: 8),
                              ],
                            ),
                          ),
                        ],
                      ],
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

class _RoundButton extends StatelessWidget {
  const _RoundButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.white.withValues(alpha: 0.94),
        shape: const CircleBorder(),
        elevation: 0,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: 40,
            height: 40,
            child: Icon(icon, color: const Color(0xFF2B2230), size: 24),
          ),
        ),
      ),
    );
  }
}

class _GlassChip extends StatelessWidget {
  const _GlassChip({required this.children, this.onTap});

  final List<Widget> children;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final chip = ClipRRect(
      borderRadius: BorderRadius.circular(99),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.35),
            borderRadius: BorderRadius.circular(99),
            border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
          ),
          child: DefaultTextStyle(
            style: const TextStyle(
              color: Colors.white,
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: children),
          ),
        ),
      ),
    );
    if (onTap == null) return chip;
    return Tooltip(
      message: 'Lihat gerakan berikutnya',
      child: GestureDetector(onTap: onTap, child: chip),
    );
  }
}

/// Chip info kecil: durasi, jumlah set, kalori.
class _InfoChip extends StatelessWidget {
  const _InfoChip({
    required this.icon,
    required this.label,
    required this.iconColor,
    required this.textColor,
    required this.background,
    required this.border,
  });

  final IconData icon;
  final String label;
  final Color iconColor;
  final Color textColor;
  final Color background;
  final Color border;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: iconColor),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: textColor,
            ),
          ),
        ],
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final s = DashboardStyle.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
      decoration: BoxDecoration(
        color: s.card,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: s.isDark ? s.hairline : const Color(0xFFFFE6EF),
        ),
        boxShadow: s.isDark
            ? null
            : [
                BoxShadow(
                  color: _pink.withValues(alpha: 0.07),
                  blurRadius: 24,
                  offset: const Offset(0, 8),
                ),
              ],
      ),
      child: child,
    );
  }
}

class _CardTitle extends StatelessWidget {
  const _CardTitle({
    required this.icon,
    required this.color,
    required this.soft,
    required this.title,
    this.trailing,
  });

  final IconData icon;
  final Color color;
  final Color soft;
  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final s = DashboardStyle.of(context);
    return Row(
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
          child: Text(
            title,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.4,
              color: s.ink,
            ),
          ),
        ),
        ?trailing,
      ],
    );
  }
}

/// Pilihan jenis target: Repetisi / Detik / Menit.
class _UnitSwitch extends StatelessWidget {
  const _UnitSwitch({required this.value, required this.onChanged});

  final SetUnit value;
  final ValueChanged<SetUnit> onChanged;

  static const _items = [
    (SetUnit.reps, 'Repetisi', Icons.replay_rounded),
    (SetUnit.detik, 'Detik', Icons.schedule_rounded),
    (SetUnit.menit, 'Menit', Icons.hourglass_empty_rounded),
  ];

  @override
  Widget build(BuildContext context) {
    final s = DashboardStyle.of(context);
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: s.isDark ? s.track : const Color(0xFFF1F3F8),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          for (final (unit, label, icon) in _items)
            Expanded(
              child: Semantics(
                button: true,
                selected: unit == value,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onChanged(unit),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    height: 40,
                    decoration: BoxDecoration(
                      color: unit == value ? _pink : Colors.transparent,
                      borderRadius: BorderRadius.circular(11),
                      boxShadow: unit == value
                          ? [
                              BoxShadow(
                                color: _pink.withValues(alpha: 0.3),
                                blurRadius: 10,
                                offset: const Offset(0, 4),
                              ),
                            ]
                          : null,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          icon,
                          size: 16,
                          color: unit == value ? Colors.white : s.muted,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          label,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: unit == value ? Colors.white : s.muted,
                          ),
                        ),
                      ],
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

/// Satu baris pengaturan: ikon, judul + keterangan, lalu − nilai +.
class _StepRow extends StatelessWidget {
  const _StepRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.color,
    required this.soft,
    required this.onMinus,
    required this.onPlus,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String value;
  final Color color;
  final Color soft;
  final VoidCallback? onMinus;
  final VoidCallback? onPlus;

  @override
  Widget build(BuildContext context) {
    final s = DashboardStyle.of(context);

    Widget button(IconData icon, VoidCallback? onTap, String tip) => Tooltip(
      message: tip,
      child: Material(
        color: onTap == null
            ? s.track
            : (s.isDark ? color.withValues(alpha: 0.22) : soft),
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: 36,
            height: 36,
            child: Icon(icon, size: 20, color: onTap == null ? s.faint : color),
          ),
        ),
      ),
    );

    return Row(
      children: [
        Icon(icon, size: 19, color: color),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w700,
                  color: s.ink,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: TextStyle(fontSize: 11.5, color: s.muted, height: 1.25),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        button(Icons.remove_rounded, onMinus, 'Kurangi'),
        SizedBox(
          width: 70,
          child: Text(
            value,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: s.ink,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
        button(Icons.add_rounded, onPlus, 'Tambah'),
      ],
    );
  }
}

/// Ringkasan takaran + tombol besar "Mulai Latihan Sekarang".
class _BottomBar extends StatelessWidget {
  const _BottomBar({required this.summary, required this.onStart});

  final String summary;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    final s = DashboardStyle.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
      decoration: BoxDecoration(
        color: s.isDark ? s.pageBackground : _sheetLight,
        border: Border(
          top: BorderSide(
            color: s.isDark ? s.hairline : const Color(0xFFFFE6EF),
          ),
        ),
      ),
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.only(bottom: 14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
              decoration: BoxDecoration(
                color: s.card,
                borderRadius: BorderRadius.circular(99),
                border: Border.all(
                  color: s.isDark ? s.hairline : const Color(0xFFF1E3EA),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.schedule_rounded, size: 15, color: _pink),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      summary,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: s.muted,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [_pinkLight, _pink, _pinkDeep],
                ),
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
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
                  borderRadius: BorderRadius.circular(20),
                  onTap: onStart,
                  child: const SizedBox(
                    height: 58,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.play_arrow_rounded,
                          color: Colors.white,
                          size: 26,
                        ),
                        SizedBox(width: 8),
                        Text(
                          'Mulai Latihan Sekarang',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
