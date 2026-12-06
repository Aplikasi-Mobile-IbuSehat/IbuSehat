// Model untuk pencatat latihan: template, rutinitas, dan "terakhir kali".

/// Satuan target satu set.
enum SetUnit {
  reps('reps', 'Reps'),
  detik('detik', 'Detik'),
  menit('menit', 'Menit');

  const SetUnit(this.api, this.label);

  final String api;
  final String label;

  /// Hanya latihan berbasis repetisi yang mencatat beban (kg).
  bool get usesWeight => this == SetUnit.reps;

  static SetUnit parse(Object? value) => SetUnit.values.firstWhere(
        (u) => u.api == value,
        orElse: () => SetUnit.reps,
      );
}

/// Satu latihan beserta takaran bawaannya (dari katalog, template, atau
/// rutinitas).
class ExerciseSpec {
  const ExerciseSpec({
    required this.name,
    this.targetMuscle,
    this.equipment,
    this.imageAsset,
    this.sets = 3,
    this.target = 10,
    this.unit = SetUnit.reps,
    this.restSeconds = 60,
    this.weightKg = 0,
  });

  final String name;
  final String? targetMuscle;
  final String? equipment;
  final String? imageAsset;
  final int sets;
  final int target;
  final SetUnit unit;
  final int restSeconds;

  /// Beban per set (kg); 0 = tanpa beban. Hanya untuk latihan berbasis reps.
  final double weightKg;

  /// Teks takaran singkat, mis. "3 × 12 reps" atau "10 menit".
  String get prescription => sets == 1 && unit != SetUnit.reps
      ? '$target ${unit.api}'
      : '$sets × $target ${unit.api}';

  /// "Perut · Mat" — keterangan otot & alat.
  String get subtitle => [
        if (targetMuscle != null && targetMuscle!.trim().isNotEmpty)
          targetMuscle!.trim(),
        if (equipment != null &&
            equipment!.trim().isNotEmpty &&
            equipment!.trim().toLowerCase() != 'none')
          equipment!.trim(),
      ].join(' · ');

  ExerciseSpec copyWith({
    int? sets,
    int? target,
    int? restSeconds,
    double? weightKg,
    SetUnit? unit,
  }) =>
      ExerciseSpec(
        name: name,
        targetMuscle: targetMuscle,
        equipment: equipment,
        imageAsset: imageAsset,
        sets: sets ?? this.sets,
        target: target ?? this.target,
        unit: unit ?? this.unit,
        restSeconds: restSeconds ?? this.restSeconds,
        weightKg: weightKg ?? this.weightKg,
      );

  /// Perkiraan durasi latihan ini (detik) termasuk istirahat antar set.
  int get estimatedSeconds => switch (unit) {
        SetUnit.menit => sets * target * 60 + (sets - 1) * restSeconds,
        SetUnit.detik => sets * (target + restSeconds),
        SetUnit.reps => sets * (target * 3 + restSeconds),
      };

  factory ExerciseSpec.fromJson(Map<String, dynamic> json) => ExerciseSpec(
        name: json['name']?.toString() ?? '-',
        targetMuscle: json['target_muscle']?.toString(),
        equipment: json['equipment']?.toString(),
        imageAsset: json['image_asset']?.toString(),
        sets: (json['sets'] as num?)?.toInt() ?? 3,
        target: (json['target'] as num?)?.toInt() ?? 10,
        unit: SetUnit.parse(json['unit']),
        restSeconds: (json['rest_seconds'] as num?)?.toInt() ?? 60,
      );

  Map<String, dynamic> toJson() => {
        'name': name,
        'target_muscle': targetMuscle,
        'equipment': equipment,
        'image_asset': imageAsset,
        'sets': sets,
        'target': target,
        'unit': unit.api,
        'rest_seconds': restSeconds,
      };
}

/// Template siap pakai: satu program pada satu level.
class WorkoutTemplate {
  const WorkoutTemplate({
    required this.id,
    required this.programName,
    required this.level,
    required this.imageAsset,
    required this.estimatedMinutes,
    required this.muscles,
    required this.exercises,
  });

  final String id;
  final String programName;
  final String level;
  final String? imageAsset;
  final int estimatedMinutes;
  final List<String> muscles;
  final List<ExerciseSpec> exercises;

  String get title => '$programName · $level';

  factory WorkoutTemplate.fromJson(Map<String, dynamic> json) =>
      WorkoutTemplate(
        id: json['id']?.toString() ?? '',
        programName: json['program_name']?.toString() ?? '-',
        level: json['level']?.toString() ?? '-',
        imageAsset: json['image_asset']?.toString(),
        estimatedMinutes: (json['estimated_minutes'] as num?)?.toInt() ?? 0,
        muscles: [
          for (final m in json['muscles'] as List? ?? const []) m.toString(),
        ],
        exercises: [
          for (final e in json['exercises'] as List? ?? const [])
            ExerciseSpec.fromJson(e as Map<String, dynamic>),
        ],
      );
}

/// Rutinitas buatan user ("Rutinitas saya").
class WorkoutRoutine {
  const WorkoutRoutine({
    required this.id,
    required this.name,
    required this.exercises,
  });

  final int id;
  final String name;
  final List<ExerciseSpec> exercises;

  int get estimatedMinutes {
    var seconds = 0;
    for (final e in exercises) {
      seconds += switch (e.unit) {
        SetUnit.menit => e.target * 60,
        SetUnit.detik => e.sets * (e.target + e.restSeconds),
        SetUnit.reps => e.sets * (40 + e.restSeconds),
      };
    }
    return ((seconds / 60 / 5).round() * 5).clamp(5, 600);
  }

  factory WorkoutRoutine.fromJson(Map<String, dynamic> json) => WorkoutRoutine(
        id: (json['id'] as num).toInt(),
        name: json['name']?.toString() ?? 'Rutinitas',
        exercises: [
          for (final e in json['exercises'] as List? ?? const [])
            ExerciseSpec.fromJson(e as Map<String, dynamic>),
        ],
      );
}

/// Satu set dari sesi terakhir, untuk kolom "Terakhir".
class LastSet {
  const LastSet({required this.weightKg, required this.value, required this.unit});

  final double? weightKg;
  final int value;
  final SetUnit unit;

  factory LastSet.fromJson(Map<String, dynamic> json) => LastSet(
        weightKg: (json['weight_kg'] as num?)?.toDouble(),
        value: (json['value'] as num?)?.toInt() ?? 0,
        unit: SetUnit.parse(json['unit']),
      );
}
