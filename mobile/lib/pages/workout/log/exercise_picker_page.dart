import 'package:flutter/material.dart';
import 'package:mobile/models/workout_log_models.dart';
import 'package:mobile/pages/beranda/widgets/dashboard_style.dart';
import 'package:mobile/pages/workout/log/exercise_media.dart';
import 'package:mobile/services/workout_log_service.dart';

/// Pilih satu latihan dari katalog. Mengembalikan [ExerciseSpec] terpilih.
class ExercisePickerPage extends StatefulWidget {
  const ExercisePickerPage({super.key, this.title = 'Tambah latihan'});

  final String title;

  static Future<ExerciseSpec?> open(BuildContext context, {String? title}) {
    return Navigator.of(context).push<ExerciseSpec>(
      MaterialPageRoute(
        builder: (_) => ExercisePickerPage(title: title ?? 'Tambah latihan'),
      ),
    );
  }

  @override
  State<ExercisePickerPage> createState() => _ExercisePickerPageState();
}

class _ExercisePickerPageState extends State<ExercisePickerPage> {
  late Future<List<ExerciseSpec>> _future;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _future = WorkoutLogService.fetchCatalog();
  }

  @override
  Widget build(BuildContext context) {
    final s = DashboardStyle.of(context);

    return Scaffold(
      backgroundColor: s.pageBackground,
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
          widget.title,
          style: TextStyle(
            color: s.ink,
            fontWeight: FontWeight.w800,
            fontSize: 18,
          ),
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
            child: TextField(
              autofocus: false,
              onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
              decoration: InputDecoration(
                hintText: 'Cari latihan atau otot',
                prefixIcon: Icon(Icons.search_rounded, color: s.muted),
                filled: true,
                fillColor: s.card,
                contentPadding: const EdgeInsets.symmetric(vertical: 12),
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
          ),
          Expanded(
            child: FutureBuilder<List<ExerciseSpec>>(
              future: _future,
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) {
                  return const Center(
                    child: CircularProgressIndicator(
                      color: DashboardStyle.iris,
                    ),
                  );
                }
                if (snapshot.hasError) {
                  return Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Daftar latihan belum bisa dimuat.',
                          style: TextStyle(color: s.muted),
                        ),
                        TextButton(
                          onPressed: () => setState(() {
                            _future = WorkoutLogService.fetchCatalog();
                          }),
                          child: const Text('Coba lagi'),
                        ),
                      ],
                    ),
                  );
                }

                final items = (snapshot.data ?? const <ExerciseSpec>[])
                    .where(
                      (e) =>
                          _query.isEmpty ||
                          e.name.toLowerCase().contains(_query) ||
                          (e.targetMuscle ?? '').toLowerCase().contains(_query),
                    )
                    .toList();

                if (items.isEmpty) {
                  return Center(
                    child: Text(
                      'Tidak ada latihan yang cocok.',
                      style: TextStyle(color: s.muted),
                    ),
                  );
                }

                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                  itemCount: items.length,
                  separatorBuilder: (context, index) =>
                      const SizedBox(height: 8),
                  itemBuilder: (context, i) {
                    final e = items[i];
                    return Material(
                      color: Colors.transparent,
                      child: Ink(
                        decoration: s.cardDecoration(),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(
                            DashboardStyle.radius,
                          ),
                          onTap: () => Navigator.pop(context, e),
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Row(
                              children: [
                                ExerciseThumb(exercise: e, size: 48),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        e.name,
                                        style: TextStyle(
                                          fontSize: 14.5,
                                          fontWeight: FontWeight.w700,
                                          color: s.ink,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        [e.subtitle, e.prescription]
                                            .where((t) => t.isNotEmpty)
                                            .join(' · '),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: s.muted,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Icon(
                                  Icons.add_circle_outline_rounded,
                                  color: DashboardStyle.iris,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
