class SleepHistoryItem {
  const SleepHistoryItem({
    required this.id,
    required this.date,
    required this.dateIso,
    required this.sleepDuration,
    required this.score,
    required this.statusLabel,
    required this.emoji,
    this.sleepTime,
    this.wakeTime,
    this.nightWakings = 0,
    this.awakeDuration = 0,
    this.mood,
    this.notes,
  });

  final int id;
  final String date;
  final String dateIso;
  final String sleepDuration;
  final int score;
  final String statusLabel;
  final String emoji;

  /// Jam mulai tidur & bangun, mis. "21:15" dan "07:48".
  final String? sleepTime;
  final String? wakeTime;

  /// Berapa kali terbangun dan total lama terjaga (menit).
  final int nightWakings;
  final int awakeDuration;

  /// Kondisi saat bangun: sangat_baik, baik, netral, buruk, sangat_buruk.
  final String? mood;
  final String? notes;

  factory SleepHistoryItem.fromJson(Map<String, dynamic> json) {
    return SleepHistoryItem(
      id: (json['id'] as num?)?.toInt() ?? 0,
      date: json['date'] as String? ?? '-',
      dateIso: json['date_iso'] as String? ?? '',
      sleepDuration: json['sleep_duration'] as String? ?? '-',
      score: (json['score'] as num?)?.toInt() ?? 0,
      statusLabel: json['status_label'] as String? ?? '-',
      emoji: json['emoji'] as String? ?? '😐',
      sleepTime: json['sleep_time'] as String?,
      wakeTime: json['wake_time'] as String?,
      nightWakings: (json['night_wakings'] as num?)?.toInt() ?? 0,
      awakeDuration: (json['awake_duration'] as num?)?.toInt() ?? 0,
      mood: json['mood'] as String?,
      notes: json['notes'] as String?,
    );
  }
}
