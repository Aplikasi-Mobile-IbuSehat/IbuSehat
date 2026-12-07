import 'package:flutter/material.dart';
import 'package:mobile/widgets/app_action_button.dart';
import 'package:mobile/models/workout_log_models.dart';
import 'package:mobile/pages/beranda/widgets/dashboard_style.dart';
import 'package:mobile/pages/workout/log/exercise_media.dart';
import 'package:mobile/pages/workout/log/exercise_picker_page.dart';
import 'package:mobile/services/workout_log_service.dart';
import 'package:mobile/widgets/custom_toast.dart';

/// Buat atau ubah rutinitas. Mengembalikan `true` bila tersimpan.
class RoutineEditorPage extends StatefulWidget {
  const RoutineEditorPage({super.key, this.routine});

  final WorkoutRoutine? routine;

  @override
  State<RoutineEditorPage> createState() => _RoutineEditorPageState();
}

class _RoutineEditorPageState extends State<RoutineEditorPage> {
  late final TextEditingController _name;
  late final List<ExerciseSpec> _exercises;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.routine?.name ?? '');
    _exercises = [...?widget.routine?.exercises];
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    final picked = await ExercisePickerPage.open(context);
    if (picked != null && mounted) setState(() => _exercises.add(picked));
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.isEmpty) {
      CustomToast.show(context, 'Beri nama rutinitas dulu.', isError: true);
      return;
    }
    if (_exercises.isEmpty) {
      CustomToast.show(
        context,
        'Tambahkan minimal satu latihan.',
        isError: true,
      );
      return;
    }

    setState(() => _saving = true);
    try {
      await WorkoutLogService.saveRoutine(
        id: widget.routine?.id,
        name: name,
        exercises: _exercises,
      );
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      CustomToast.show(
        context,
        e.toString().replaceFirst('Exception: ', ''),
        isError: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = DashboardStyle.of(context);

    return Scaffold(
      backgroundColor: s.pageBackground,
      // Tombol simpan tidak ikut naik saat keyboard terbuka.
      resizeToAvoidBottomInset: false,
      appBar: AppBar(
        backgroundColor: s.pageBackground,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.close_rounded, color: s.ink),
          tooltip: 'Tutup',
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          widget.routine == null ? 'Rutinitas baru' : 'Ubah rutinitas',
          style: TextStyle(
            color: s.ink,
            fontWeight: FontWeight.w800,
            fontSize: 18,
          ),
        ),
      ),
      // Tombol simpan di slot bawah: toast keluar dari belakangnya.
      bottomNavigationBar: StickyActionBar(
        fade: false,
        child: AppActionButton(
          label: 'Simpan Rutinitas',
          loading: _saving,
          onPressed: _save,
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          TextField(
            controller: _name,
            textCapitalization: TextCapitalization.sentences,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: s.ink,
            ),
            decoration: InputDecoration(
              labelText: 'Nama rutinitas',
              hintText: 'mis. Pagi hari ringan',
              filled: true,
              fillColor: s.card,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide(color: s.hairline),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide(color: s.hairline),
              ),
            ),
          ),
          const SizedBox(height: 16),
          for (var i = 0; i < _exercises.length; i++) ...[
            _ExerciseEditor(
              exercise: _exercises[i],
              onChanged: (e) => setState(() => _exercises[i] = e),
              onRemove: () => setState(() => _exercises.removeAt(i)),
            ),
            const SizedBox(height: 10),
          ],
          OutlinedButton.icon(
            onPressed: _add,
            icon: const Icon(Icons.add_rounded),
            label: const Text(
              'Tambah latihan',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            style: OutlinedButton.styleFrom(
              foregroundColor: s.ink,
              backgroundColor: s.card,
              side: BorderSide(color: s.hairline),
              minimumSize: const Size.fromHeight(52),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
          ),
          const KeyboardSpacer(),
        ],
      ),
    );
  }
}

class _ExerciseEditor extends StatelessWidget {
  const _ExerciseEditor({
    required this.exercise,
    required this.onChanged,
    required this.onRemove,
  });

  final ExerciseSpec exercise;
  final ValueChanged<ExerciseSpec> onChanged;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final s = DashboardStyle.of(context);

    Widget stepper(
      String label,
      int value,
      int min,
      int max,
      ValueChanged<int> onSet,
    ) {
      return Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: s.muted,
              ),
            ),
            const SizedBox(height: 4),
            Container(
              decoration: BoxDecoration(
                color: s.track,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    tooltip: 'Kurangi $label',
                    onPressed: value > min ? () => onSet(value - 1) : null,
                    icon: const Icon(Icons.remove_rounded, size: 18),
                  ),
                  Expanded(
                    child: Text(
                      '$value',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: s.ink,
                      ),
                    ),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    tooltip: 'Tambah $label',
                    onPressed: value < max ? () => onSet(value + 1) : null,
                    icon: const Icon(Icons.add_rounded, size: 18),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 12, 6, 14),
      decoration: s.cardDecoration(),
      child: Column(
        children: [
          Row(
            children: [
              ExerciseThumb(exercise: exercise, size: 44),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      exercise.name,
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: s.ink,
                      ),
                    ),
                    if (exercise.subtitle.isNotEmpty)
                      Text(
                        exercise.subtitle,
                        style: TextStyle(fontSize: 12, color: s.muted),
                      ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Hapus ${exercise.name}',
                onPressed: onRemove,
                icon: Icon(Icons.delete_outline_rounded, color: s.muted),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: Row(
              children: [
                stepper(
                  'Set',
                  exercise.sets,
                  1,
                  10,
                  (v) => onChanged(exercise.copyWith(sets: v)),
                ),
                const SizedBox(width: 10),
                stepper(
                  exercise.unit.label,
                  exercise.target,
                  1,
                  exercise.unit == SetUnit.detik ? 600 : 200,
                  (v) => onChanged(exercise.copyWith(target: v)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
