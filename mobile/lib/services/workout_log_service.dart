import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:mobile/config/api_config.dart';
import 'package:mobile/models/workout_log_models.dart';
import 'package:mobile/services/auth_service.dart';

/// Satu set yang selesai dalam sesi, untuk disimpan ke server.
class LoggedSetPayload {
  const LoggedSetPayload({
    required this.weightKg,
    required this.value,
    required this.unit,
  });

  final double? weightKg;
  final int value;
  final SetUnit unit;

  Map<String, dynamic> toJson() => {
        'weight_kg': weightKg,
        'value': value,
        'unit': unit.api,
      };
}

/// Hasil menyimpan sesi.
class SessionSaveResult {
  const SessionSaveResult({this.streakActive, this.streakLongest, this.isNewStreakDay = false});

  final int? streakActive;
  final int? streakLongest;
  final bool isNewStreakDay;
}

/// API pencatat latihan: template, katalog, rutinitas, dan sesi.
class WorkoutLogService {
  WorkoutLogService._();

  static const _timeout = Duration(seconds: 15);

  static Uri _uri(String path, [Map<String, dynamic>? query]) =>
      Uri.parse('${ApiConfig.apiBaseUrl}$path')
          .replace(queryParameters: query);

  static Future<Map<String, String>> _headers({bool auth = true}) async {
    if (!auth) return const {'Accept': 'application/json'};
    final headers = await AuthService.instance.jsonHeadersWithAuth();
    if (!headers.containsKey('Authorization')) {
      throw Exception('Anda belum login. Silakan masuk kembali.');
    }
    return headers;
  }

  static dynamic _data(http.Response res, String failMessage) {
    if (res.statusCode < 200 || res.statusCode >= 300) {
      String message = failMessage;
      try {
        final body = jsonDecode(res.body);
        if (body is Map && body['message'] is String && res.statusCode == 422) {
          message = body['message'] as String;
        }
      } catch (_) {}
      throw Exception(message);
    }
    final body = jsonDecode(res.body);
    return body is Map ? body['data'] : null;
  }

  static Future<List<WorkoutTemplate>> fetchTemplates() async {
    final res = await http
        .get(_uri('/workout-templates'), headers: await _headers(auth: false))
        .timeout(_timeout);
    final data = _data(res, 'Gagal memuat template latihan.');
    return [
      for (final t in data as List? ?? const [])
        WorkoutTemplate.fromJson(t as Map<String, dynamic>),
    ];
  }

  static Future<List<ExerciseSpec>> fetchCatalog() async {
    final res = await http
        .get(_uri('/workout-exercises'), headers: await _headers(auth: false))
        .timeout(_timeout);
    final data = _data(res, 'Gagal memuat daftar latihan.');
    return [
      for (final e in data as List? ?? const [])
        ExerciseSpec.fromJson(e as Map<String, dynamic>),
    ];
  }

  static Future<List<WorkoutRoutine>> fetchRoutines() async {
    final res = await http
        .get(_uri('/workout-routines'), headers: await _headers())
        .timeout(_timeout);
    final data = _data(res, 'Gagal memuat rutinitas.');
    return [
      for (final r in data as List? ?? const [])
        WorkoutRoutine.fromJson(r as Map<String, dynamic>),
    ];
  }

  static Future<void> saveRoutine({
    int? id,
    required String name,
    required List<ExerciseSpec> exercises,
  }) async {
    final body = jsonEncode({
      'name': name,
      'exercises': [for (final e in exercises) e.toJson()],
    });
    final headers = await _headers();
    final res = id == null
        ? await http
            .post(_uri('/workout-routines'), headers: headers, body: body)
            .timeout(_timeout)
        : await http
            .put(_uri('/workout-routines/$id'), headers: headers, body: body)
            .timeout(_timeout);
    _data(res, 'Gagal menyimpan rutinitas.');
  }

  static Future<void> deleteRoutine(int id) async {
    final res = await http
        .delete(_uri('/workout-routines/$id'), headers: await _headers())
        .timeout(_timeout);
    _data(res, 'Gagal menghapus rutinitas.');
  }

  /// Set dari sesi terakhir untuk tiap nama latihan.
  static Future<Map<String, List<LastSet>>> fetchLastSets(
    List<String> names,
  ) async {
    if (names.isEmpty) return const {};
    final query = <String, dynamic>{'names[]': names};
    final res = await http
        .get(_uri('/workout-sessions/last-sets', query), headers: await _headers())
        .timeout(_timeout);
    final data = _data(res, 'Gagal memuat riwayat latihan.');
    if (data is! Map) return const {};
    return {
      for (final entry in data.entries)
        entry.key.toString(): [
          for (final s in entry.value as List? ?? const [])
            LastSet.fromJson(s as Map<String, dynamic>),
        ],
    };
  }

  static Future<SessionSaveResult> saveSession({
    required String name,
    required DateTime startedAt,
    required int durationSeconds,
    required List<({String name, List<LoggedSetPayload> sets})> exercises,
  }) async {
    final res = await http
        .post(
          _uri('/workout-sessions'),
          headers: await _headers(),
          body: jsonEncode({
            'name': name,
            'started_at': startedAt.toUtc().toIso8601String(),
            'duration_seconds': durationSeconds,
            'exercises': [
              for (final e in exercises)
                {
                  'name': e.name,
                  'sets': [for (final s in e.sets) s.toJson()],
                },
            ],
          }),
        )
        .timeout(_timeout);

    _data(res, 'Gagal menyimpan latihan. Coba lagi.');
    final streak = (jsonDecode(res.body) as Map)['streak'];
    if (streak is! Map) return const SessionSaveResult();
    return SessionSaveResult(
      streakActive: (streak['streak_active'] as num?)?.toInt(),
      streakLongest: (streak['streak_longest'] as num?)?.toInt(),
      isNewStreakDay: streak['is_new_streak_day'] == true,
    );
  }
}
