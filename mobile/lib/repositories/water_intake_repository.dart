import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:mobile/database/local_database.dart';
import 'package:mobile/models/sync_status.dart';
import 'package:mobile/models/water_intake_model.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

class WaterIntakeRepository {
  WaterIntakeRepository._();

  static final WaterIntakeRepository instance = WaterIntakeRepository._();
  static const int defaultGoalMl = 2000;
  static const Uuid _uuid = Uuid();

  final ValueNotifier<int> changeNotifier = ValueNotifier<int>(0);

  void notifyChanged() => changeNotifier.value++;

  static String formatDate(DateTime date) =>
      DateFormat('yyyy-MM-dd').format(date);

  static String normalizeDate(String? raw) {
    if (raw == null || raw.isEmpty) return formatDate(DateTime.now());
    if (raw.length >= 10) return raw.substring(0, 10);
    final parsed = DateTime.tryParse(raw);
    return parsed != null ? formatDate(parsed) : formatDate(DateTime.now());
  }

  Future<int> getGoalIntake(int userId) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt('water_goal_user_$userId') ?? defaultGoalMl;
  }

  Future<void> setGoalIntake(int userId, int goalMl) async {
    if (goalMl <= 0) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('water_goal_user_$userId', goalMl);
  }

  Future<int> getTotalForDate(
    int userId, {
    DateTime? date,
  }) async {
    final db = await LocalDatabase.instance.database;
    final dateStr = formatDate(date ?? DateTime.now());

    final rows = await db.rawQuery(
      '''
      SELECT COALESCE(SUM(
        CASE WHEN operation = 'reduce' THEN -amount_ml ELSE amount_ml END
      ), 0) AS net_ml
      FROM water_intakes_local
      WHERE user_id = ? AND date = ?
      ''',
      [userId, dateStr],
    );

    final net = (rows.first['net_ml'] as num?)?.toInt() ?? 0;
    return net < 0 ? 0 : net;
  }

  Future<WaterIntakeModel> getWaterIntakeModel(
    int userId, {
    DateTime? date,
  }) async {
    final total = await getTotalForDate(userId, date: date);
    final goal = await getGoalIntake(userId);
    return WaterIntakeModel(waterIntake: total, goalIntake: goal);
  }

  Future<WaterIntakeModel> addWater({
    required int userId,
    required int amountMl,
    DateTime? date,
  }) async {
    if (amountMl <= 0) return getWaterIntakeModel(userId, date: date);

    final db = await LocalDatabase.instance.database;
    final targetDate = date ?? DateTime.now();
    final dateStr = formatDate(targetDate);
    final nowIso = DateTime.now().toIso8601String();
    final localId = _uuid.v4();

    await db.insert(
      'water_intakes_local',
      {
        'local_id': localId,
        'server_id': null,
        'user_id': userId,
        'operation': 'add',
        'amount_ml': amountMl,
        'date': dateStr,
        'sync_status': SyncStatus.pending.value,
        'retry_count': 0,
        'last_sync_error': null,
        'created_at': nowIso,
        'updated_at': nowIso,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );

    notifyChanged();
    return getWaterIntakeModel(userId, date: targetDate);
  }

  Future<WaterIntakeModel> reduceWater({
    required int userId,
    required int amountMl,
    DateTime? date,
  }) async {
    final targetDate = date ?? DateTime.now();
    if (amountMl <= 0) return getWaterIntakeModel(userId, date: targetDate);

    final currentTotal = await getTotalForDate(userId, date: targetDate);
    final effectiveReduce = amountMl.clamp(0, currentTotal);
    if (effectiveReduce <= 0) {
      return getWaterIntakeModel(userId, date: targetDate);
    }

    final db = await LocalDatabase.instance.database;
    final dateStr = formatDate(targetDate);
    final nowIso = DateTime.now().toIso8601String();
    final localId = _uuid.v4();

    await db.insert(
      'water_intakes_local',
      {
        'local_id': localId,
        'server_id': null,
        'user_id': userId,
        'operation': 'reduce',
        'amount_ml': effectiveReduce,
        'date': dateStr,
        'sync_status': SyncStatus.pending.value,
        'retry_count': 0,
        'last_sync_error': null,
        'created_at': nowIso,
        'updated_at': nowIso,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );

    notifyChanged();
    return getWaterIntakeModel(userId, date: targetDate);
  }

  Future<Map<String, int>> getDailyWaterRange(
    int userId,
    DateTime startDate,
    DateTime endDate,
  ) async {
    final db = await LocalDatabase.instance.database;
    final startStr = formatDate(startDate);
    final endStr = formatDate(endDate);

    final rows = await db.rawQuery(
      '''
      SELECT date, COALESCE(SUM(
        CASE WHEN operation = 'reduce' THEN -amount_ml ELSE amount_ml END
      ), 0) AS net_ml
      FROM water_intakes_local
      WHERE user_id = ? AND date >= ? AND date <= ?
      GROUP BY date
      ''',
      [userId, startStr, endStr],
    );

    final result = <String, int>{};
    for (final r in rows) {
      final d = r['date']?.toString();
      if (d != null) {
        final net = (r['net_ml'] as num?)?.toInt() ?? 0;
        result[d] = net < 0 ? 0 : net;
      }
    }
    return result;
  }

  Future<bool> hasUnsyncedForDate(int userId, String dateStr) async {
    final db = await LocalDatabase.instance.database;
    final count = Sqflite.firstIntValue(
          await db.rawQuery(
            'SELECT COUNT(*) FROM water_intakes_local WHERE user_id = ? AND date = ? AND sync_status != ?',
            [userId, dateStr, SyncStatus.synced.value],
          ),
        ) ??
        0;
    return count > 0;
  }

  Future<SyncStatus> getDateSyncStatus(
    int userId, {
    DateTime? date,
  }) async {
    final db = await LocalDatabase.instance.database;
    final dateStr = formatDate(date ?? DateTime.now());
    final rows = await db.query(
      'water_intakes_local',
      columns: ['sync_status'],
      where: 'user_id = ? AND date = ? AND sync_status != ?',
      whereArgs: [userId, dateStr, SyncStatus.synced.value],
    );

    if (rows.isEmpty) return SyncStatus.synced;

    var hasSyncing = false;
    for (final row in rows) {
      final status = SyncStatus.fromString(row['sync_status']?.toString());
      if (status == SyncStatus.failed) return SyncStatus.failed;
      if (status == SyncStatus.syncing) hasSyncing = true;
    }
    return hasSyncing ? SyncStatus.syncing : SyncStatus.pending;
  }

  /// Reconciles local synced rows on [dateStr] with server truth only when there are zero unsynced local operations.
  Future<void> reconcileSyncedDateTotal({
    required int userId,
    required String dateStr,
    required int serverTotalMl,
    int? goalMl,
  }) async {
    if (goalMl != null && goalMl > 0) {
      await setGoalIntake(userId, goalMl);
    }

    if (await hasUnsyncedForDate(userId, dateStr)) {
      return;
    }

    final currentLocal = await getTotalForDate(
      userId,
      date: DateTime.tryParse(dateStr),
    );
    if (currentLocal == serverTotalMl) return;

    final db = await LocalDatabase.instance.database;
    final nowIso = DateTime.now().toIso8601String();

    await db.transaction((txn) async {
      await txn.delete(
        'water_intakes_local',
        where: 'user_id = ? AND date = ? AND sync_status = ?',
        whereArgs: [userId, dateStr, SyncStatus.synced.value],
      );
      if (serverTotalMl > 0) {
        await txn.insert(
          'water_intakes_local',
          {
            'local_id': 'srv_water_sum_${userId}_$dateStr',
            'server_id': null,
            'user_id': userId,
            'operation': 'add',
            'amount_ml': serverTotalMl,
            'date': dateStr,
            'sync_status': SyncStatus.synced.value,
            'retry_count': 0,
            'last_sync_error': null,
            'created_at': nowIso,
            'updated_at': nowIso,
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
    });
    notifyChanged();
  }

  Future<void> upsertServerHistory(
    int userId,
    List<dynamic> serverItems, {
    Transaction? txn,
  }) async {
    if (serverItems.isEmpty) return;
    if (txn != null) {
      await _upsertInExecutor(txn, userId, serverItems);
      notifyChanged();
      return;
    }

    final db = await LocalDatabase.instance.database;
    await db.transaction((innerTxn) async {
      await _upsertInExecutor(innerTxn, userId, serverItems);
    });
    notifyChanged();
  }

  Future<void> _upsertInExecutor(
    DatabaseExecutor executor,
    int userId,
    List<dynamic> serverItems,
  ) async {
    for (final raw in serverItems) {
      if (raw is! Map<String, dynamic>) continue;
      final serverId = int.tryParse(raw['id']?.toString() ?? '');
      if (serverId == null) continue;

      final clientUuid = raw['client_uuid']?.toString();
      List<Map<String, Object?>> existing = await executor.query(
        'water_intakes_local',
        where: 'server_id = ?',
        whereArgs: [serverId],
        limit: 1,
      );

      if (existing.isEmpty && clientUuid != null && clientUuid.isNotEmpty) {
        existing = await executor.query(
          'water_intakes_local',
          where: 'local_id = ? AND user_id = ?',
          whereArgs: [clientUuid, userId],
          limit: 1,
        );
      }

      final dateStr = normalizeDate(raw['date']?.toString());
      // Remove any synthetic summary placeholder for this date before inserting real server rows.
      await executor.delete(
        'water_intakes_local',
        where: 'local_id = ? AND user_id = ?',
        whereArgs: ['srv_water_sum_${userId}_$dateStr', userId],
      );

      if (existing.isNotEmpty &&
          existing.first['sync_status']?.toString() != SyncStatus.synced.value) {
        if (existing.first['server_id'] == null) {
          await executor.update(
            'water_intakes_local',
            {'server_id': serverId},
            where: 'local_id = ?',
            whereArgs: [existing.first['local_id']],
          );
        }
        continue;
      }

      final localId = existing.isNotEmpty
          ? existing.first['local_id'].toString()
          : ((clientUuid != null && clientUuid.isNotEmpty)
              ? clientUuid
              : 'srv_water_$serverId');
      final createdAt =
          raw['created_at']?.toString() ?? DateTime.now().toIso8601String();
      final updatedAt = raw['updated_at']?.toString() ?? createdAt;

      await executor.insert(
        'water_intakes_local',
        {
          'local_id': localId,
          'server_id': serverId,
          'user_id': userId,
          'operation': 'add',
          'amount_ml': int.tryParse(raw['amount_ml']?.toString() ?? '') ?? 0,
          'date': dateStr,
          'sync_status': SyncStatus.synced.value,
          'retry_count': 0,
          'last_sync_error': null,
          'created_at': createdAt,
          'updated_at': updatedAt,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
  }
}
