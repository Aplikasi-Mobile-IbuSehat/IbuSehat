import 'package:flutter/material.dart';
import 'package:mobile/widgets/shimmer_skeleton.dart';
import 'package:mobile/models/workout_log_models.dart';
import 'package:mobile/pages/beranda/widgets/dashboard_style.dart';
import 'package:mobile/pages/workout/log/routine_editor_page.dart';
import 'package:mobile/pages/workout/log/workout_plan_cards.dart';
import 'package:mobile/pages/workout/log/exercise_chooser_page.dart';
import 'package:mobile/pages/workout/log/exercise_picker_page.dart';
import 'package:mobile/pages/workout/log/workout_setup_page.dart';
import 'package:mobile/pages/workout/widgets/running_banner.dart';
import 'package:mobile/services/auth_service.dart';
import 'package:mobile/services/workout_log_service.dart';
import 'package:mobile/widgets/app_header_actions.dart';
import 'package:mobile/widgets/app_page_background.dart';
import 'package:mobile/widgets/custom_toast.dart';
import 'package:mobile/widgets/health_gate.dart';
import 'package:mobile/theme/app_colors.dart';

/// Halaman Workout: lari (kartu "Mulai Melangkah"), rutinitas buatan user,
/// dan template latihan. Memulai rutinitas/template membuka sesi latihan
/// tempat user mencatat set, beban, dan repetisi.
class WorkoutPage extends StatefulWidget {
  const WorkoutPage({super.key});

  @override
  State<WorkoutPage> createState() => _WorkoutPageState();
}

enum _Tab { routines, templates }

const _pink = AppPalette.rose;
const _pinkSoft = AppPalette.roseSoft;
const _blue = AppPalette.sky;
const _blueSoft = AppPalette.skySoft;

/// Label kedua tiap program (lihat `WorkoutTemplateController` di backend).
const Map<String, PlanTag> _programTags = {
  'pemulihan-lembut': (
    label: 'Aman Postpartum',
    icon: Icons.verified_user_outlined,
  ),
  'gerak-pagi-ringan': (label: 'Anti-Lelah', icon: Icons.wb_sunny_outlined),
  'lentur-rileks': (label: 'Relaksasi', icon: Icons.spa_outlined),
  'inti-panggul': (label: 'Dasar Panggul', icon: Icons.favorite_border_rounded),
  'kuat-stabil': (label: 'Stabilitas', icon: Icons.balance_rounded),
  'kekuatan-tubuh': (
    label: 'Seluruh Tubuh',
    icon: Icons.accessibility_new_rounded,
  ),
};

class _WorkoutPageState extends State<WorkoutPage> {
  static const _levels = ['Semua', 'Pemula', 'Menengah', 'Berpengalaman'];

  final ScrollController _scrollController = ScrollController();
  bool _isScrolled = false;

  _Tab _tab = _Tab.templates;
  String _level = 'Semua';

  late Future<List<WorkoutTemplate>> _templates;
  Future<List<WorkoutRoutine>>? _routines;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    _templates = WorkoutLogService.fetchTemplates();
    _loadRoutines();
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    final isScrolled = _scrollController.offset > 5;
    if (isScrolled != _isScrolled) setState(() => _isScrolled = isScrolled);
  }

  void _loadRoutines() {
    setState(() {
      _routines = AuthService.instance.isLoggedIn.then(
        (loggedIn) =>
            loggedIn ? WorkoutLogService.fetchRoutines() : <WorkoutRoutine>[],
      );
    });
  }

  // ---------------------------------------------------------------------------
  // Aksi
  // ---------------------------------------------------------------------------

  /// Alur: pilih olahraga → atur set & repetisi/menit → Mulai (video).
  Future<void> _start(
    String name,
    List<ExerciseSpec> exercises, {
    String? level,
    List<String> muscles = const [],
  }) async {
    // Program latihan memakai data kesehatan (lihat HealthGate).
    if (!await HealthGate.ensure(context) || !mounted) return;

    await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => ExerciseChooserPage(
          title: name,
          exercises: exercises,
          level: level,
          muscles: muscles,
        ),
      ),
    );
  }

  /// Langsung ke halaman atur untuk satu olahraga.
  Future<void> _startExercise(ExerciseSpec exercise, {String? level}) async {
    if (!await HealthGate.ensure(context) || !mounted) return;
    final saved = await ExerciseSetupPage.open(context, exercise, level: level);
    if (saved && mounted) {
      CustomToast.show(context, 'Latihan tersimpan. Kerja bagus!');
    }
  }

  /// Pilih olahraga dari katalog lengkap, lalu atur & mulai.
  Future<void> _pickAnyExercise() async {
    if (!await HealthGate.ensure(context) || !mounted) return;
    final picked = await ExercisePickerPage.open(
      context,
      title: 'Pilih olahraga',
    );
    if (picked == null || !mounted) return;
    final saved = await ExerciseSetupPage.open(context, picked);
    if (saved && mounted) {
      CustomToast.show(context, 'Latihan tersimpan. Kerja bagus!');
    }
  }

  Future<void> _saveTemplate(WorkoutTemplate t) async {
    try {
      await WorkoutLogService.saveRoutine(
        name: t.title,
        exercises: t.exercises,
      );
      if (!mounted) return;
      CustomToast.show(context, '"${t.title}" disimpan ke Rutinitas saya.');
      _loadRoutines();
    } catch (e) {
      if (!mounted) return;
      CustomToast.show(
        context,
        e.toString().replaceFirst('Exception: ', ''),
        isError: true,
      );
    }
  }

  Future<void> _editRoutine([WorkoutRoutine? routine]) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => RoutineEditorPage(routine: routine),
      ),
    );
    if (saved == true && mounted) {
      setState(() => _tab = _Tab.routines);
      _loadRoutines();
    }
  }

  Future<void> _deleteRoutine(WorkoutRoutine r) async {
    final s = DashboardStyle.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: s.card,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'Hapus rutinitas?',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        content: Text(
          '"${r.name}" akan dihapus. Riwayat latihan tetap tersimpan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red.shade600),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await WorkoutLogService.deleteRoutine(r.id);
      _loadRoutines();
    } catch (e) {
      if (!mounted) return;
      CustomToast.show(
        context,
        e.toString().replaceFirst('Exception: ', ''),
        isError: true,
      );
    }
  }

  // ---------------------------------------------------------------------------
  // UI
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final s = DashboardStyle.of(context);

    return AppPageBackground(
      soft: true,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: CustomScrollView(
          controller: _scrollController,
          physics: const BouncingScrollPhysics(),
          slivers: [
            SliverAppBar(
              pinned: true,
              expandedHeight: 95.0,
              backgroundColor: _isScrolled
                  ? (s.isDark
                        ? s.pageBackground
                        : Colors.white.withValues(alpha: 0.92))
                  : Colors.transparent,
              surfaceTintColor: Colors.transparent,
              elevation: _isScrolled ? 1 : 0,
              scrolledUnderElevation: 0,
              automaticallyImplyLeading: false,
              actions: [AppHeaderActions(titleColor: s.ink)],
              flexibleSpace: FlexibleSpaceBar(
                titlePadding: const EdgeInsets.only(left: 20, bottom: 16),
                centerTitle: false,
                title: Text(
                  'Workout',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color: s.ink,
                    fontSize: 24,
                    letterSpacing: -0.8,
                  ),
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 120),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 8),
                    const RunningBanner(),
                    const SizedBox(height: 20),
                    // Kedua kartu sama tinggi walau keterangannya beda panjang.
                    IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(
                            child: _QuickAction(
                              icon: Icons.add_circle_outline_rounded,
                              label: 'Rutinitas Baru',
                              subtitle: 'Buat jadwal mandiri',
                              color: _pink,
                              soft: _pinkSoft,
                              circle: true,
                              onTap: () => _editRoutine(),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _QuickAction(
                              icon: Icons.category_outlined,
                              label: 'Pilih Olahraga',
                              subtitle: 'Eksplor katalog gerak',
                              color: _blue,
                              soft: _blueSoft,
                              onTap: _pickAnyExercise,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    _Segmented(
                      value: _tab,
                      onChanged: (t) => setState(() => _tab = t),
                    ),
                    const SizedBox(height: 14),
                    if (_tab == _Tab.templates)
                      ..._templateSection(s)
                    else
                      ..._routineSection(s),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _templateSection(DashboardStyle s) => [
    SizedBox(
      height: 38,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: _levels.length,
        separatorBuilder: (context, index) => const SizedBox(width: 8),
        itemBuilder: (context, i) => _LevelChip(
          level: _levels[i],
          selected: _levels[i] == _level,
          onTap: () => setState(() => _level = _levels[i]),
        ),
      ),
    ),
    const SizedBox(height: 14),
    FutureBuilder<List<WorkoutTemplate>>(
      future: _templates,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const SkeletonList(
            itemCount: 3,
            itemHeight: 88,
            padding: EdgeInsets.symmetric(vertical: 8),
          );
        }
        if (snapshot.hasError) {
          return _Message(
            text: 'Template latihan belum bisa dimuat.',
            action: 'Coba lagi',
            onAction: () => setState(() {
              _templates = WorkoutLogService.fetchTemplates();
            }),
          );
        }
        final items = (snapshot.data ?? const <WorkoutTemplate>[])
            .where((t) => _level == 'Semua' || t.level == _level)
            .toList();
        return Column(
          children: [
            for (final t in items) ...[
              WorkoutPlanCard(
                title: t.programName,
                badge: t.level,
                tag:
                    _programTags[t.id] ??
                    (
                      label: 'Aman Postpartum',
                      icon: Icons.verified_user_outlined,
                    ),
                minutes: t.estimatedMinutes,
                exercises: t.exercises,
                imageAsset: t.imageAsset,
                onStart: () => _start(
                  t.title,
                  t.exercises,
                  level: t.level,
                  muscles: t.muscles,
                ),
                onExerciseTap: (e) => _startExercise(e, level: t.level),
                onSave: () => _saveTemplate(t),
              ),
              const SizedBox(height: 12),
            ],
          ],
        );
      },
    ),
  ];

  List<Widget> _routineSection(DashboardStyle s) => [
    FutureBuilder<List<WorkoutRoutine>>(
      future: _routines,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const SkeletonList(
            itemCount: 3,
            itemHeight: 88,
            padding: EdgeInsets.symmetric(vertical: 8),
          );
        }
        if (snapshot.hasError) {
          return _Message(
            text: 'Rutinitas belum bisa dimuat.',
            action: 'Coba lagi',
            onAction: _loadRoutines,
          );
        }
        final items = snapshot.data ?? const <WorkoutRoutine>[];
        if (items.isEmpty) {
          return _Message(
            text:
                'Belum ada rutinitas. Buat sendiri, atau ketuk "Simpan" '
                'pada template yang kamu suka.',
            action: 'Buat rutinitas',
            onAction: () => _editRoutine(),
          );
        }
        return Column(
          children: [
            for (final r in items) ...[
              WorkoutPlanCard(
                title: r.name,
                minutes: r.estimatedMinutes,
                exercises: r.exercises,
                onStart: () => _start(r.name, r.exercises),
                onExerciseTap: _startExercise,
                menu: PopupMenuButton<String>(
                  tooltip: 'Opsi ${r.name}',
                  icon: Icon(Icons.more_horiz_rounded, color: s.ink),
                  onSelected: (v) =>
                      v == 'edit' ? _editRoutine(r) : _deleteRoutine(r),
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'edit', child: Text('Ubah')),
                    PopupMenuItem(value: 'delete', child: Text('Hapus')),
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],
          ],
        );
      },
    ),
  ];
}

/// Kartu aksi cepat: ikon dalam lingkaran/kotak lembut, judul, keterangan.
class _QuickAction extends StatelessWidget {
  const _QuickAction({
    required this.icon,
    required this.label,
    required this.subtitle,
    required this.color,
    required this.soft,
    required this.onTap,
    this.circle = false,
  });

  final IconData icon;
  final String label;
  final String subtitle;
  final Color color;
  final Color soft;
  final bool circle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = DashboardStyle.of(context);
    return Material(
      color: Colors.transparent,
      child: Ink(
        decoration: BoxDecoration(
          color: s.card,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: s.isDark ? s.hairline : const Color(0xFFF3E6EC),
          ),
          boxShadow: s.isDark
              ? null
              : [
                  BoxShadow(
                    color: _pink.withValues(alpha: 0.05),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ],
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
            child: Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: s.isDark ? color.withValues(alpha: 0.22) : soft,
                    shape: circle ? BoxShape.circle : BoxShape.rectangle,
                    borderRadius: circle ? null : BorderRadius.circular(11),
                  ),
                  child: Icon(icon, size: 19, color: color),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: s.ink,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          height: 1.25,
                          color: circle ? s.muted : color,
                        ),
                      ),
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
}

/// Tab "Rutinitas Saya" / "Template Siap Pakai" dengan pilihan aktif pink.
class _Segmented extends StatelessWidget {
  const _Segmented({required this.value, required this.onChanged});

  final _Tab value;
  final ValueChanged<_Tab> onChanged;

  @override
  Widget build(BuildContext context) {
    final s = DashboardStyle.of(context);

    Widget item(_Tab tab, String label) {
      final selected = tab == value;
      return Expanded(
        child: Semantics(
          button: true,
          selected: selected,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => onChanged(tab),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.symmetric(vertical: 11),
              decoration: BoxDecoration(
                color: selected ? _pink : Colors.transparent,
                borderRadius: BorderRadius.circular(12),
                boxShadow: selected
                    ? [
                        BoxShadow(
                          color: _pink.withValues(alpha: 0.3),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ]
                    : null,
              ),
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                  color: selected ? Colors.white : s.muted,
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: s.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: s.isDark ? s.hairline : const Color(0xFFF3E6EC),
        ),
      ),
      child: Row(
        children: [
          item(_Tab.routines, 'Rutinitas Saya'),
          item(_Tab.templates, 'Template Siap Pakai'),
        ],
      ),
    );
  }
}

/// Filter level: "Semua Latihan" atau level dengan titik warna.
class _LevelChip extends StatelessWidget {
  const _LevelChip({
    required this.level,
    required this.selected,
    required this.onTap,
  });

  final String level;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = DashboardStyle.of(context);
    final all = level == 'Semua';
    return Material(
      color: selected ? _pink : s.card,
      shape: StadiumBorder(
        side: BorderSide(
          color: selected
              ? _pink
              : (s.isDark ? s.hairline : const Color(0xFFF0E3EA)),
        ),
      ),
      child: InkWell(
        onTap: onTap,
        customBorder: const StadiumBorder(),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (!all) ...[
                Container(
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(
                    color: selected ? Colors.white : levelColor(level),
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 7),
              ],
              Text(
                all ? 'Semua Latihan' : level,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: selected ? Colors.white : s.ink,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({
    required this.text,
    required this.action,
    required this.onAction,
  });

  final String text;
  final String action;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    final s = DashboardStyle.of(context);
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: s.cardDecoration(),
      child: Column(
        children: [
          Text(
            text,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13.5, height: 1.4, color: s.muted),
          ),
          const SizedBox(height: 10),
          TextButton(
            onPressed: onAction,
            style: TextButton.styleFrom(foregroundColor: _pink),
            child: Text(
              action,
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
  }
}
