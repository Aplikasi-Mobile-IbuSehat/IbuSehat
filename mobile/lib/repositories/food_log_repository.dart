import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:mobile/database/local_database.dart';
import 'package:mobile/models/food.dart';
import 'package:mobile/models/sync_status.dart';
import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

class FoodLogRepository {
  FoodLogRepository._();

  static final FoodLogRepository instance = FoodLogRepository._();
  static const Uuid _uuid = Uuid();

  final ValueNotifier<int> changeNotifier = ValueNotifier<int>(0);

  void notifyChanged() => changeNotifier.value++;

  static String formatDate(DateTime date) =>
      DateFormat('yyyy-MM-dd').format(date);

  static String extractLogDate(String? rawTimestamp) {
    if (rawTimestamp == null || rawTimestamp.isEmpty) {
      return formatDate(DateTime.now());
    }
    final parsed = DateTime.tryParse(rawTimestamp);
    if (parsed != null) {
      return formatDate(parsed.toLocal());
    }
    if (rawTimestamp.length >= 10) {
      return rawTimestamp.substring(0, 10);
    }
    return formatDate(DateTime.now());
  }

  Future<List<Food>> getLogsForDate(
    int userId, {
    DateTime? date,
  }) async {
    final db = await LocalDatabase.instance.database;
    final dateStr = formatDate(date ?? DateTime.now());

    final rows = await db.query(
      'food_logs_local',
      where: 'user_id = ? AND log_date = ? AND is_deleted = 0',
      whereArgs: [userId, dateStr],
      orderBy: 'created_at ASC',
    );

    return rows.map(Food.fromLocalLogRow).toList(growable: false);
  }

  Future<Food> addLog({
    required int userId,
    required Food food,
    DateTime? loggedAt,
  }) async {
    final db = await LocalDatabase.instance.database;
    final now = loggedAt ?? DateTime.now();
    final nowIso = now.toIso8601String();
    final dateStr = formatDate(now);
    final localId = _uuid.v4();
    final catalogId = food.catalogId ?? int.tryParse(food.id);

    final row = <String, Object?>{
      'local_id': localId,
      'server_id': null,
      'user_id': userId,
      'makanan_id': catalogId,
      'nama_makanan': food.name.trim(),
      'weight': food.weight,
      'kcal': food.kcal,
      'protein': food.protein,
      'carbs': food.carbs,
      'fat': food.fat,
      'category': food.category ?? '',
      'log_date': dateStr,
      'sync_status': SyncStatus.pending.value,
      'pending_action': PendingAction.create.value,
      'is_deleted': 0,
      'retry_count': 0,
      'last_sync_error': null,
      'created_at': nowIso,
      'updated_at': nowIso,
    };

    await db.insert(
      'food_logs_local',
      row,
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    notifyChanged();
    return Food.fromLocalLogRow(row);
  }

  Future<Food?> updateLog({
    required int userId,
    required String localId,
    required Food updated,
  }) async {
    final db = await LocalDatabase.instance.database;
    final existingRows = await db.query(
      'food_logs_local',
      where: 'local_id = ? AND user_id = ?',
      whereArgs: [localId, userId],
      limit: 1,
    );
    if (existingRows.isEmpty) return null;

    final existing = existingRows.first;
    final serverId = (existing['server_id'] as num?)?.toInt();
    final nextAction = serverId == null
        ? PendingAction.create.value
        : PendingAction.update.value;
    final nowIso = DateTime.now().toIso8601String();
    final catalogId = updated.catalogId ?? (existing['makanan_id'] as num?)?.toInt();

    final patch = <String, Object?>{
      'makanan_id': catalogId,
      'nama_makanan': updated.name.trim(),
      'weight': updated.weight,
      'kcal': updated.kcal,
      'protein': updated.protein,
      'carbs': updated.carbs,
      'fat': updated.fat,
      'category': updated.category ?? (existing['category'] as String? ?? ''),
      'sync_status': SyncStatus.pending.value,
      'pending_action': nextAction,
      'retry_count': 0,
      'last_sync_error': null,
      'updated_at': nowIso,
    };

    await db.update(
      'food_logs_local',
      patch,
      where: 'local_id = ? AND user_id = ?',
      whereArgs: [localId, userId],
    );

    notifyChanged();
    return Food.fromLocalLogRow({...existing, ...patch});
  }

  Future<bool> deleteLog({
    required int userId,
    required String localId,
  }) async {
    final db = await LocalDatabase.instance.database;
    final existingRows = await db.query(
      'food_logs_local',
      where: 'local_id = ? AND user_id = ?',
      whereArgs: [localId, userId],
      limit: 1,
    );
    if (existingRows.isEmpty) return false;

    final existing = existingRows.first;
    final serverId = (existing['server_id'] as num?)?.toInt();

    if (serverId == null) {
      await db.delete(
        'food_logs_local',
        where: 'local_id = ? AND user_id = ?',
        whereArgs: [localId, userId],
      );
    } else {
      await db.update(
        'food_logs_local',
        {
          'is_deleted': 1,
          'sync_status': SyncStatus.pending.value,
          'pending_action': PendingAction.delete.value,
          'retry_count': 0,
          'last_sync_error': null,
          'updated_at': DateTime.now().toIso8601String(),
        },
        where: 'local_id = ? AND user_id = ?',
        whereArgs: [localId, userId],
      );
    }

    notifyChanged();
    return true;
  }

  Future<Map<String, int>> getDailyCaloriesRange(
    int userId,
    DateTime startDate,
    DateTime endDate,
  ) async {
    final db = await LocalDatabase.instance.database;
    final startStr = formatDate(startDate);
    final endStr = formatDate(endDate);

    final rows = await db.rawQuery(
      '''
      SELECT log_date, COALESCE(SUM(kcal), 0) AS total_kcal
      FROM food_logs_local
      WHERE user_id = ? AND is_deleted = 0 AND log_date >= ? AND log_date <= ?
      GROUP BY log_date
      ''',
      [userId, startStr, endStr],
    );

    final result = <String, int>{};
    for (final r in rows) {
      final d = r['log_date']?.toString();
      if (d != null) {
        result[d] = ((r['total_kcal'] as num?)?.toDouble() ?? 0).round();
      }
    }
    return result;
  }

  Future<void> upsertServerLogs(
    int userId,
    List<dynamic> serverItems, {
    Transaction? txn,
  }) async {
    if (serverItems.isEmpty) return;
    if (txn != null) {
      await _upsertServerLogsInExecutor(txn, userId, serverItems);
      notifyChanged();
      return;
    }

    final db = await LocalDatabase.instance.database;
    await db.transaction((innerTxn) async {
      await _upsertServerLogsInExecutor(innerTxn, userId, serverItems);
    });
    notifyChanged();
  }

  Future<void> _upsertServerLogsInExecutor(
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
        'food_logs_local',
        where: 'server_id = ?',
        whereArgs: [serverId],
        limit: 1,
      );

      if (existing.isEmpty && clientUuid != null && clientUuid.isNotEmpty) {
        existing = await executor.query(
          'food_logs_local',
          where: 'local_id = ? AND user_id = ?',
          whereArgs: [clientUuid, userId],
          limit: 1,
        );
      }

      if (existing.isNotEmpty) {
        final row = existing.first;
        final status = row['sync_status']?.toString();
        // Preserve unsynced local edits or deletes over older server snapshots.
        if (status != SyncStatus.synced.value) {
          if (row['server_id'] == null) {
            await executor.update(
              'food_logs_local',
              {'server_id': serverId},
              where: 'local_id = ?',
              whereArgs: [row['local_id']],
            );
          }
          continue;
        }
      }

      final localId = existing.isNotEmpty
          ? existing.first['local_id'].toString()
          : ((clientUuid != null && clientUuid.isNotEmpty)
              ? clientUuid
              : 'srv_food_$serverId');
      final createdAt =
          raw['created_at']?.toString() ?? DateTime.now().toIso8601String();
      final updatedAt = raw['updated_at']?.toString() ?? createdAt;

      await executor.insert(
        'food_logs_local',
        {
          'local_id': localId,
          'server_id': serverId,
          'user_id': userId,
          'makanan_id': raw['makanan_id'] != null
              ? int.tryParse(raw['makanan_id'].toString())
              : null,
          'nama_makanan': (raw['nama_makanan'] ?? '').toString(),
          'weight': double.tryParse(raw['weight']?.toString() ?? '') ?? 0,
          'kcal': double.tryParse(raw['kcal']?.toString() ?? '') ?? 0,
          'protein': double.tryParse(raw['protein']?.toString() ?? '') ?? 0,
          'carbs': double.tryParse(raw['carbs']?.toString() ?? '') ?? 0,
          'fat': double.tryParse(raw['fat']?.toString() ?? '') ?? 0,
          'category': raw['category']?.toString() ?? '',
          'log_date': extractLogDate(createdAt),
          'sync_status': SyncStatus.synced.value,
          'pending_action': null,
          'is_deleted': 0,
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
