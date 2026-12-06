import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:mobile/models/workout_log_models.dart';
import 'package:mobile/pages/beranda/widgets/dashboard_style.dart';
import 'package:mobile/pages/workout/log/exercise_media.dart';
import 'package:mobile/pages/workout/log/workout_saved_view.dart';
import 'package:mobile/services/auth_service.dart';
import 'package:mobile/services/workout_log_service.dart';
import 'package:mobile/widgets/custom_toast.dart';
import 'package:mobile/utils/main_tab_request.dart';
import 'package:mobile/widgets/streak_celebration_overlay.dart';
import 'package:mobile/widgets/update_weight_sheet.dart';
import 'package:screenshot/screenshot.dart';
import 'package:share_plus/share_plus.dart';

/// Pemutar latihan. Satu olahraga berisi beberapa video: tiap set (bar di
/// bawah video) memutar videonya sendiri. Alurnya:
///
/// Bersiap → Set 1 (Video 1) → istirahat → Set 2 (Video 2) → … → ringkasan.
///
/// * Set berdurasi (detik/menit): hitung mundur "Selanjutnya dalam" berjalan
///   otomatis lalu pindah ke bar berikutnya.
/// * Set repetisi: lakukan gerakan, sesuaikan jumlah reps, tekan Berikutnya.
///
/// Mengembalikan `true` bila sesi tersimpan.
class WorkoutPlayerPage extends StatefulWidget {
  const WorkoutPlayerPage({
    super.key,
    required this.name,
    required this.exercises,
  });

  final String name;
  final List<ExerciseSpec> exercises;

  @override
  State<WorkoutPlayerPage> createState() => _WorkoutPlayerPageState();
}

enum _Phase { ready, work, rest, summary }

const _accent = DashboardStyle.rose;
const _readySeconds = 5;

class _WorkoutPlayerPageState extends State<WorkoutPlayerPage> {
  final DateTime _startedAt = DateTime.now();
  Timer? _ticker;
  int _elapsed = 0;

  /// Detik saat benar-benar bergerak (fase set), dasar perkiraan kalori.
  int _activeSeconds = 0;

  _Phase _phase = _Phase.ready;
  int _ex = 0; // olahraga aktif
  int _set = 0; // set aktif (0-based) = bar aktif

  /// Sisa detik hitung mundur fase saat ini (bersiap, istirahat, set waktu).
  int _countdown = _readySeconds;
  int _restTotal = 0;
  bool _paused = false;

  /// Nilai set yang sedang dikerjakan.
  int _reps = 0;
  double _weight = 0;

  /// Detik yang sudah berjalan pada set aktif.
  int _setElapsed = 0;

  late final List<List<LoggedSetPayload>> _logged = [
    for (final _ in widget.exercises) <LoggedSetPayload>[],
  ];

  /// Status simpan di layar selesai; `null` = belum ada yang disimpan.
  WorkoutSaveState? _saveState;
  String? _saveError;

  /// Berat badan dari Data Kesehatan, dasar perkiraan kalori.
  double? _bodyWeight;

  bool get _saving => _saveState == WorkoutSaveState.saving;

  static final _kg = NumberFormat('#,##0.#', 'id');

  ExerciseSpec get _spec => widget.exercises[_ex];
  bool get _isTimed => _spec.unit != SetUnit.reps;
  bool get _isLastSet => _set >= _spec.sets - 1;
  bool get _isLastExercise => _ex >= widget.exercises.length - 1;

  int get _doneSets => _logged.fold(0, (a, l) => a + l.length);

  /// Saat istirahat, video bar berikutnya sudah diputar sebagai pratinjau.
  ExerciseSpec get _displayed =>
      _phase == _Phase.rest && _isLastSet && !_isLastExercise
      ? widget.exercises[_ex + 1]
      : _spec;

  int get _displayedSet {
    if (_phase != _Phase.rest) return _set;
    return _isLastSet ? 0 : _set + 1;
  }

  int get _videoCount => exerciseVideoUrls(_displayed).length;

  /// Perkiraan kalori: MET × 3,5 × berat badan / 200 per menit gerak
  /// (berat badan dari profil; 60 kg bila belum diisi).
  int get _kcal =>
      estimateExerciseKcal(_spec.name, _activeSeconds, _bodyWeight ?? 60);

  /// Jumlah gerakan berbeda yang sudah dikerjakan.
  int get _moveCount {
    final names = <String>{};
    for (var i = 0; i < widget.exercises.length; i++) {
      for (var n = 0; n < _logged[i].length; n++) {
        names.add(exerciseMoveName(widget.exercises[i], n));
      }
    }
    return names.length;
  }

  @override
  void initState() {
    super.initState();
    _prepareSet();
    _countdown = _readySeconds; // hitung mundur "Bersiap" lebih dulu
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
    _loadBodyWeight();
    AuthService.instance.profileRevision.addListener(_loadBodyWeight);
  }

  @override
  void dispose() {
    _ticker?.cancel();
    AuthService.instance.profileRevision.removeListener(_loadBodyWeight);
    super.dispose();
  }

  // ---------------------------------------------------------------- alur --

  void _tick() {
    if (!mounted || _phase == _Phase.summary || _paused) return;

    setState(() {
      _elapsed++;
      switch (_phase) {
        case _Phase.ready:
          _countdown--;
          if (_countdown <= 0) _beginWork();
        case _Phase.rest:
          _countdown--;
          if (_countdown <= 3 && _countdown > 0) {
            HapticFeedback.selectionClick();
          }
          if (_countdown <= 0) _nextAfterRest();
        case _Phase.work:
          _setElapsed++;
          _activeSeconds++;
          if (_isTimed) {
            _countdown--;
            if (_countdown <= 3 && _countdown > 0) {
              HapticFeedback.selectionClick();
            }
            if (_countdown <= 0) _completeSet();
          }
        case _Phase.summary:
          break;
      }
    });
  }

  void _prepareSet() {
    _reps = _spec.target;
    _weight = _spec.weightKg;
    _setElapsed = 0;
    _countdown = _isTimed ? _targetSeconds(_spec) : 0;
  }

  static int _targetSeconds(ExerciseSpec e) =>
      e.unit == SetUnit.menit ? e.target * 60 : e.target;

  void _beginWork() {
    _phase = _Phase.work;
    _paused = false;
    _prepareSet();
    HapticFeedback.mediumImpact();
  }

  void _completeSet() {
    final spec = _spec;
    final value = switch (spec.unit) {
      SetUnit.reps => _reps,
      SetUnit.detik => _setElapsed.clamp(0, 1000),
      SetUnit.menit => math.max(1, (_setElapsed / 60).round()),
    };
    _logged[_ex].add(
      LoggedSetPayload(
        weightKg: spec.unit.usesWeight && _weight > 0 ? _weight : null,
        value: value,
        unit: spec.unit,
      ),
    );
    HapticFeedback.mediumImpact();

    if (_isLastSet && _isLastExercise) {
      _finish();
      return;
    }
    _startRest(spec.restSeconds);
  }

  void _startRest(int seconds) {
    if (seconds <= 0) {
      _nextAfterRest();
      return;
    }
    _phase = _Phase.rest;
    _restTotal = seconds;
    _countdown = seconds;
  }

  void _nextAfterRest() {
    if (_isLastSet) {
      if (_isLastExercise) {
        _finish();
        return;
      }
      _ex++;
      _set = 0;
    } else {
      _set++;
    }
    _beginWork();
  }

  /// Tombol "Berikutnya": maju satu langkah sesuai fase.
  void _next() {
    setState(() {
      switch (_phase) {
        case _Phase.ready:
          _beginWork();
        case _Phase.work:
          _paused = false;
          _completeSet();
        case _Phase.rest:
          _nextAfterRest();
        case _Phase.summary:
          break;
      }
    });
  }

  bool get _canGoBack => switch (_phase) {
    _Phase.rest => true,
    _Phase.work => _set > 0 || _ex > 0,
    _ => false,
  };

  /// Tombol "Sebelumnya": ulangi bar sebelumnya (catatannya dibatalkan).
  void _previous() {
    if (!_canGoBack) return;
    setState(() {
      if (_phase == _Phase.work) {
        if (_set > 0) {
          _set--;
        } else {
          _ex--;
          _set = _spec.sets - 1;
        }
      }
      // Hapus catatan bar yang diulang.
      if (_logged[_ex].length > _set) {
        _logged[_ex].removeRange(_set, _logged[_ex].length);
      }
      _beginWork();
    });
  }

  void _finish() {
    _phase = _Phase.summary;
    _paused = false;
    // Latihan langsung disimpan begitu selesai.
    if (_doneSets > 0 && _saveState == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _save());
    }
  }

  Future<void> _loadBodyWeight() async {
    try {
      final data = await AuthService.instance.fetchProfile();
      final weight = (data['weight'] as num?)?.toDouble();
      if (mounted && weight != null && weight > 0) {
        setState(() => _bodyWeight = weight);
      }
    } catch (_) {
      // Tetap pakai perkiraan 60 kg.
    }
  }

  void _togglePause() => setState(() => _paused = !_paused);

  // ------------------------------------------------------------- simpan --

  double get _volume {
    var total = 0.0;
    for (final sets in _logged) {
      for (final s in sets) {
        if (s.weightKg != null && s.unit == SetUnit.reps) {
          total += s.weightKg! * s.value;
        }
      }
    }
    return total;
  }

  Future<void> _save() async {
    if (_doneSets == 0 || _saving || _saveState == WorkoutSaveState.saved) {
      return;
    }
    setState(() {
      _saveState = WorkoutSaveState.saving;
      _saveError = null;
    });
    try {
      final result = await WorkoutLogService.saveSession(
        name: widget.name,
        startedAt: _startedAt,
        durationSeconds: _elapsed,
        exercises: [
          for (var i = 0; i < widget.exercises.length; i++)
            if (_logged[i].isNotEmpty)
              (name: widget.exercises[i].name, sets: _logged[i]),
        ],
      );
      if (!mounted) return;
      _ticker?.cancel();
      setState(() => _saveState = WorkoutSaveState.saved);

      if (result.isNewStreakDay && result.streakActive != null) {
        await showDialog<void>(
          context: context,
          barrierDismissible: false,
          builder: (context) => StreakCelebrationOverlay(
            streakActive: result.streakActive!,
            streakLongest: result.streakLongest ?? result.streakActive!,
            onDismiss: () => Navigator.of(context).pop(),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saveState = WorkoutSaveState.failed;
        _saveError = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  // ---------------------------------------------------- layar selesai --

  /// Tutup layar selesai; `true` bila sesi sudah tersimpan.
  void _close() => Navigator.pop(context, _saveState == WorkoutSaveState.saved);

  /// Kembali ke halaman utama dan buka tab Beranda.
  void _goHome() {
    mainTabRequest.value = 0;
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  Future<void> _editWeight() => showUpdateWeightSheet(context);

  Future<void> _saveAsRoutine() async {
    try {
      await WorkoutLogService.saveRoutine(
        name: widget.name,
        exercises: widget.exercises,
      );
      if (mounted) CustomToast.show(context, 'Disimpan ke Rutinitas saya.');
    } catch (e) {
      if (mounted) {
        CustomToast.show(
          context,
          e.toString().replaceFirst('Exception: ', ''),
          isError: true,
        );
      }
    }
  }

  List<WorkoutSetDetail> get _setDetails => [
    for (var i = 0; i < widget.exercises.length; i++)
      for (var n = 0; n < _logged[i].length; n++)
        (
          number: n + 1,
          move: exerciseMoveName(widget.exercises[i], n),
          result: _setText(_logged[i][n]),
        ),
  ];

  void _showSetDetails() {
    final s = DashboardStyle.of(context);
    final details = _setDetails;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: s.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Detail semua set',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: s.ink,
                ),
              ),
              const SizedBox(height: 4),
              Text(widget.name, style: TextStyle(fontSize: 13, color: s.muted)),
              const SizedBox(height: 12),
              for (final d in details)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: [
                      Container(
                        width: 30,
                        height: 30,
                        alignment: Alignment.center,
                        decoration: const BoxDecoration(
                          color: Color(0xFFFFE6EF),
                          shape: BoxShape.circle,
                        ),
                        child: Text(
                          '${d.number}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            color: _accent,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          d.move,
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                            color: s.ink,
                          ),
                        ),
                      ),
                      Text(
                        d.result,
                        style: TextStyle(fontSize: 13.5, color: s.muted),
                      ),
                    ],
                  ),
                ),
              if (details.isEmpty)
                Text(
                  'Belum ada set selesai.',
                  style: TextStyle(color: s.muted),
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// Bagikan kartu story 1080×1920 (Instagram Story atau aplikasi lain).
  Future<void> _shareStory() async {
    try {
      final image = await ScreenshotController().captureFromWidget(
        WorkoutStoryCard(
          exerciseName: widget.name,
          date: _startedAt,
          duration: formatWorkoutDuration(_elapsed),
          sets: _doneSets,
          kcal: _kcal,
        ),
        pixelRatio: 3,
        context: context,
        delay: const Duration(milliseconds: 200),
      );
      await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile.fromData(
              image,
              mimeType: 'image/png',
              name: 'ibusehat_latihan.png',
            ),
          ],
          text:
              'Latihan ${widget.name} selesai bersama IbuSehat! #IbuSehat #PulihBersama',
        ),
      );
    } catch (e) {
      if (mounted) {
        CustomToast.show(
          context,
          'Gambar belum bisa dibagikan dari perangkat ini.',
          isError: true,
        );
      }
    }
  }

  Future<void> _confirmExit() async {
    if (_phase == _Phase.summary) {
      _close();
      return;
    }
    final wasPaused = _paused;
    if (!wasPaused) _togglePause();

    final choice = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Berhenti latihan?'),
        content: Text(
          _doneSets == 0
              ? 'Belum ada set yang selesai, jadi tidak ada yang disimpan.'
              : 'Kamu sudah menyelesaikan $_doneSets set. Simpan yang sudah '
                    'dikerjakan, atau keluar tanpa menyimpan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, 'resume'),
            child: const Text('Lanjutkan'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, 'discard'),
            child: const Text('Keluar'),
          ),
          if (_doneSets > 0)
            FilledButton(
              onPressed: () => Navigator.pop(context, 'finish'),
              style: FilledButton.styleFrom(
                backgroundColor: DashboardStyle.iris,
              ),
              child: const Text('Selesai & simpan'),
            ),
        ],
      ),
    );
    if (!mounted) return;
    switch (choice) {
      case 'discard':
        Navigator.pop(context, false);
      case 'finish':
        setState(_finish);
      default:
        if (!wasPaused) _togglePause();
    }
  }

  // ---------------------------------------------------------------- UI --

  @override
  Widget build(BuildContext context) {
    final s = DashboardStyle.of(context);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_saving) _confirmExit();
      },
      child: Scaffold(
        backgroundColor: s.pageBackground,
        body: _phase == _Phase.summary
            ? SafeArea(child: _buildDone())
            : _buildPlayer(s),
      ),
    );
  }

  Widget _buildPlayer(DashboardStyle s) {
    final topInset = MediaQuery.paddingOf(context).top;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // ------------------------------------------------ video + kontrol atas
        Expanded(
          child: ClipRRect(
            borderRadius: const BorderRadius.vertical(
              bottom: Radius.circular(32),
            ),
            child: ColoredBox(
              color: Colors.black,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ExerciseVideo(
                    urls: exerciseVideoForSet(_displayed, _displayedSet),
                    // Diam saat Bersiap; berputar saat set & istirahat.
                    playing:
                        !_paused &&
                        (_phase == _Phase.work || _phase == _Phase.rest),
                    placeholder: Opacity(
                      opacity: 0.5,
                      child: FittedBox(
                        fit: BoxFit.cover,
                        child: ExerciseThumb(
                          exercise: _displayed,
                          size: 200,
                          playable: false,
                        ),
                      ),
                    ),
                  ),
                  ?_stageOverlay(),
                  Positioned(
                    top: topInset + 10,
                    left: 14,
                    right: 14,
                    child: Row(
                      children: [
                        _GlassButton(
                          icon: Icons.close_rounded,
                          tooltip: 'Berhenti',
                          onTap: _confirmExit,
                        ),
                        const Spacer(),
                        if (_videoCount > 1)
                          _GlassChip(
                            icon: Icons.play_circle_outline_rounded,
                            label:
                                'Video ${_displayedSet % _videoCount + 1} dari $_videoCount',
                          ),
                        const Spacer(),
                        _GlassChip(
                          icon: Icons.timer_outlined,
                          label: _clock(_elapsed),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),

        // ------------------------------------------------------ bar per video
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
          child: _SegmentBars(
            total: _spec.sets,
            done: _logged[_ex].length,
            current: _phase == _Phase.rest ? -1 : _set,
            currentProgress: _currentProgress,
            track: s.track,
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
          child: Row(
            children: [
              Text(
                _phase == _Phase.rest
                    ? 'ISTIRAHAT · BERIKUTNYA SET ${_displayedSet + 1}'
                    : 'SET ${_set + 1} DARI ${_spec.sets}',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1,
                  color: s.muted,
                ),
              ),
              const Spacer(),
              Text(
                _targetText(_spec),
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: s.muted,
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Nama gerakan mengikuti video yang sedang diputar.
              Text(
                exerciseMoveName(_displayed, _displayedSet),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: s.ink,
                  height: 1.2,
                ),
              ),
              // Nama latihan hanya ditampilkan bila berbeda dari nama gerakan.
              if (exerciseMoveName(_displayed, _displayedSet) !=
                  _displayed.name)
                Text(
                  _displayed.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: s.muted,
                  ),
                ),
            ],
          ),
        ),

        // ----------------------------------------------------- statistik
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: _StatsPanel(
            duration: _clock(_elapsed),
            kcal: '$_kcal',
            centerLabel: _centerLabel,
            centerValue: _centerValue,
            centerExtra: _phase == _Phase.rest
                ? TextButton(
                    onPressed: () => setState(() {
                      _countdown += 15;
                      _restTotal += 15;
                    }),
                    style: TextButton.styleFrom(
                      foregroundColor: _accent,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      minimumSize: const Size(0, 28),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: const Text(
                      '+15 detik',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                  )
                : null,
          ),
        ),

        // ------------------------------------- penyesuaian set repetisi
        if (_phase == _Phase.work && !_isTimed)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
            child: Row(
              children: [
                Expanded(
                  child: _MiniStepper(
                    label: 'Reps dilakukan',
                    value: '$_reps',
                    onMinus: _reps > 0 ? () => setState(() => _reps--) : null,
                    onPlus: _reps < 1000 ? () => setState(() => _reps++) : null,
                  ),
                ),
                if (_spec.unit.usesWeight) ...[
                  const SizedBox(width: 10),
                  Expanded(
                    child: _MiniStepper(
                      label: 'Beban',
                      value: _weight == 0
                          ? 'Tanpa'
                          : '${_kg.format(_weight)} kg',
                      onMinus: _weight > 0
                          ? () => setState(
                              () => _weight = math.max(0, _weight - 0.5),
                            )
                          : null,
                      onPlus: _weight < 500
                          ? () => setState(() => _weight += 0.5)
                          : null,
                    ),
                  ),
                ],
              ],
            ),
          ),

        // ---------------------------------------------------- tombol bawah
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 14),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: _canGoBack ? _previous : null,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: s.ink,
                      side: BorderSide(color: s.hairline),
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      minimumSize: const Size.fromHeight(54),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                      ),
                      textStyle: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    child: const FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.arrow_back_rounded, size: 18),
                          SizedBox(width: 6),
                          Text('Sebelumnya', maxLines: 1, softWrap: false),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                SizedBox(
                  width: 54,
                  height: 54,
                  child: IconButton.filled(
                    onPressed: _phase == _Phase.ready ? null : _togglePause,
                    tooltip: _paused ? 'Lanjut' : 'Jeda',
                    style: IconButton.styleFrom(
                      backgroundColor: s.track,
                      foregroundColor: s.ink,
                      disabledBackgroundColor: s.track.withValues(alpha: 0.5),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                      ),
                    ),
                    icon: Icon(
                      _paused ? Icons.play_arrow_rounded : Icons.pause_rounded,
                      size: 26,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    onPressed: _next,
                    style: FilledButton.styleFrom(
                      backgroundColor: DashboardStyle.iris,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      minimumSize: const Size.fromHeight(54),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                      ),
                      textStyle: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(_nextLabel, maxLines: 1, softWrap: false),
                          const SizedBox(width: 6),
                          Icon(_nextIcon, size: 18),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// Isi bar aktif (0–1).
  double get _currentProgress {
    if (_phase != _Phase.work) return 0;
    if (_isTimed) {
      final total = _targetSeconds(_spec);
      return total == 0 ? 0 : (_setElapsed / total).clamp(0.0, 1.0);
    }
    // Repetisi: perkiraan ±3 detik per repetisi.
    final estimate = math.max(1, _spec.target * 3);
    return (_setElapsed / estimate).clamp(0.0, 0.95);
  }

  String get _centerLabel => switch (_phase) {
    _Phase.ready => 'Mulai dalam',
    _Phase.rest => 'Istirahat',
    _ when _isTimed => 'Selanjutnya dalam',
    _ => 'Target repetisi',
  };

  String get _centerValue => switch (_phase) {
    _Phase.ready => _clock(_countdown),
    _Phase.rest => _clock(_countdown),
    _ when _isTimed => _clock(_countdown),
    _ => '${_spec.target}×',
  };

  String get _nextLabel => switch (_phase) {
    _Phase.ready => 'Mulai',
    _Phase.rest => 'Lewati',
    _ when _isLastSet && _isLastExercise => 'Selesai',
    _ => 'Berikutnya',
  };

  IconData get _nextIcon => switch (_phase) {
    _Phase.ready => Icons.play_arrow_rounded,
    _Phase.rest => Icons.skip_next_rounded,
    _ when _isLastSet && _isLastExercise => Icons.check_rounded,
    _ => Icons.arrow_forward_rounded,
  };

  /// Lapisan di atas video: Bersiap, Istirahat, atau Dijeda.
  Widget? _stageOverlay() {
    switch (_phase) {
      case _Phase.ready:
        return _CountdownOverlay(
          label: 'Bersiap',
          value: '$_countdown',
          caption: exerciseMoveName(_spec, _set),
        );
      case _Phase.rest:
        return _CountdownOverlay(
          label: 'Istirahat',
          value: _clock(_countdown),
          caption: 'Berikutnya: ${exerciseMoveName(_displayed, _displayedSet)}',
          progress: _restTotal == 0 ? null : _countdown / _restTotal,
        );
      case _Phase.work when _paused:
        return const _CountdownOverlay(
          label: 'Dijeda',
          icon: Icons.pause_rounded,
          caption: 'Tekan tombol putar untuk melanjutkan',
        );
      default:
        return null;
    }
  }

  /// Layar selesai latihan ("Latihan Tersimpan!").
  Widget _buildDone() {
    if (_doneSets == 0) {
      final s = DashboardStyle.of(context);
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Belum ada set selesai',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: s.ink,
                ),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: _close,
                style: FilledButton.styleFrom(backgroundColor: _accent),
                child: const Text('Tutup'),
              ),
            ],
          ),
        ),
      );
    }
    return WorkoutSavedView(
      exerciseName: widget.name,
      startedAt: _startedAt,
      durationSeconds: _elapsed,
      activeSeconds: _activeSeconds,
      volumeKg: _volume,
      doneSets: _doneSets,
      moveCount: _moveCount,
      kcal: _kcal,
      bodyWeightKg: _bodyWeight,
      saveState: _saveState ?? WorkoutSaveState.saving,
      saveError: _saveError,
      onClose: _close,
      onShare: _shareStory,
      onSaveRoutine: _saveAsRoutine,
      onShowDetails: _showSetDetails,
      onGoHome: _goHome,
      onRetrySave: _save,
      onEditWeight: _editWeight,
    );
  }

  static String _targetText(ExerciseSpec e) => switch (e.unit) {
    SetUnit.reps =>
      e.weightKg > 0
          ? '${e.sets} × ${e.target} reps · ${_kg.format(e.weightKg)} kg'
          : '${e.sets} × ${e.target} reps',
    SetUnit.detik => '${e.sets} × ${e.target} detik',
    SetUnit.menit => '${e.sets} × ${e.target} menit',
  };

  static String _setText(LoggedSetPayload s) => switch (s.unit) {
    SetUnit.reps =>
      s.weightKg != null
          ? '${_kg.format(s.weightKg)} kg × ${s.value}'
          : '${s.value} reps',
    SetUnit.detik => '${s.value} dtk',
    SetUnit.menit => '${s.value} mnt',
  };

  static String _clock(int seconds) {
    final s = math.max(0, seconds);
    return '${(s ~/ 60).toString().padLeft(2, '0')}:${(s % 60).toString().padLeft(2, '0')}';
  }
}

// ================================================================ widgets ==

/// Bar bersegmen: satu bar = satu set = satu video.
class _SegmentBars extends StatelessWidget {
  const _SegmentBars({
    required this.total,
    required this.done,
    required this.current,
    required this.currentProgress,
    required this.track,
  });

  final int total;
  final int done;

  /// Indeks bar yang sedang berjalan; -1 bila tidak ada (mis. istirahat).
  final int current;
  final double currentProgress;
  final Color track;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var i = 0; i < total; i++) ...[
          if (i > 0) const SizedBox(width: 6),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: SizedBox(
                height: 6,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ColoredBox(color: track),
                    FractionallySizedBox(
                      alignment: Alignment.centerLeft,
                      widthFactor: i < done
                          ? 1
                          : (i == current ? currentProgress : 0),
                      child: const ColoredBox(color: _accent),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// Panel statistik: Durasi | angka besar di tengah | Kkal.
class _StatsPanel extends StatelessWidget {
  const _StatsPanel({
    required this.duration,
    required this.kcal,
    required this.centerLabel,
    required this.centerValue,
    this.centerExtra,
  });

  final String duration;
  final String kcal;
  final String centerLabel;
  final String centerValue;
  final Widget? centerExtra;

  @override
  Widget build(BuildContext context) {
    final s = DashboardStyle.of(context);

    Widget side(String value, String label) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          value,
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w800,
            color: s.ink,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.8,
            color: s.faint,
          ),
        ),
      ],
    );

    Widget divider() => Container(width: 1, height: 44, color: s.hairline);

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
      decoration: s.cardDecoration(),
      child: Row(
        children: [
          Expanded(flex: 2, child: side(duration, 'DURASI')),
          divider(),
          Expanded(
            flex: 3,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  centerLabel,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: s.muted,
                  ),
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    centerValue,
                    style: TextStyle(
                      fontSize: 40,
                      fontWeight: FontWeight.w800,
                      color: s.ink,
                      height: 1.15,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                ?centerExtra,
              ],
            ),
          ),
          divider(),
          Expanded(flex: 2, child: side(kcal, 'KKAL')),
        ],
      ),
    );
  }
}

class _MiniStepper extends StatelessWidget {
  const _MiniStepper({
    required this.label,
    required this.value,
    required this.onMinus,
    required this.onPlus,
  });

  final String label;
  final String value;
  final VoidCallback? onMinus;
  final VoidCallback? onPlus;

  @override
  Widget build(BuildContext context) {
    final s = DashboardStyle.of(context);

    Widget button(IconData icon, VoidCallback? onTap, String tip) => SizedBox(
      width: 36,
      height: 36,
      child: IconButton(
        onPressed: onTap,
        tooltip: '$tip $label',
        padding: EdgeInsets.zero,
        icon: Icon(icon, size: 20),
        color: DashboardStyle.iris,
        disabledColor: s.faint,
      ),
    );

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 6, 6, 6),
      decoration: s.cardDecoration(),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: s.muted,
                  ),
                ),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: s.ink,
                  ),
                ),
              ],
            ),
          ),
          button(Icons.remove_rounded, onMinus, 'Kurangi'),
          button(Icons.add_rounded, onPlus, 'Tambah'),
        ],
      ),
    );
  }
}

/// Tombol bulat semi-transparan di atas video.
class _GlassButton extends StatelessWidget {
  const _GlassButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.black.withValues(alpha: 0.45),
      shape: const CircleBorder(),
      child: IconButton(
        onPressed: onTap,
        tooltip: tooltip,
        icon: Icon(icon, color: Colors.white),
      ),
    );
  }
}

class _GlassChip extends StatelessWidget {
  const _GlassChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: Colors.white),
          const SizedBox(width: 5),
          Text(
            label,
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: Colors.white,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class _CountdownOverlay extends StatelessWidget {
  const _CountdownOverlay({
    required this.label,
    this.value,
    this.icon,
    required this.caption,
    this.progress,
  });

  final String label;
  final String? value;
  final IconData? icon;
  final String caption;
  final double? progress;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: Colors.black.withValues(alpha: 0.5),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label.toUpperCase(),
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 2,
                  color: Color(0xFFF27BA4),
                ),
              ),
              const SizedBox(height: 6),
              if (icon != null)
                Icon(icon, size: 64, color: Colors.white)
              else
                Text(
                  value!,
                  style: const TextStyle(
                    fontSize: 64,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                    height: 1,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              if (progress != null) ...[
                const SizedBox(height: 14),
                SizedBox(
                  width: 160,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(99),
                    child: LinearProgressIndicator(
                      value: progress!.clamp(0.0, 1.0),
                      minHeight: 5,
                      color: _accent,
                      backgroundColor: Colors.white24,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 12),
              Text(
                caption,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
