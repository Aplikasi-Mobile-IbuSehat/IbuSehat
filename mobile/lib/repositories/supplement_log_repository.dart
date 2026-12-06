import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:mobile/config/api_config.dart';
import 'package:mobile/database/local_database.dart';
import 'package:mobile/models/supplement.dart';
import 'package:mobile/models/sync_status.dart';
import 'package:mobile/services/supplement_reminder_service.dart';
import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

class SupplementLogRepository {
  SupplementLogRepository._();

  static final SupplementLogRepository instance = SupplementLogRepository._();
  static const Uuid _uuid = Uuid();

  final ValueNotifier<int> changeNotifier = ValueNotifier<int>(0);

  void notifyChanged() => changeNotifier.value++;

  static String formatDate(DateTime date) =>
      DateFormat('yyyy-MM-dd').format(date);

  static String? normalizeImageForStorage(String? imageUrl) {
    if (imageUrl == null || imageUrl.trim().isEmpty) return null;
    final raw = imageUrl.trim();
    final base = ApiConfig.baseUrl;
    if (base.isNotEmpty && raw.startsWith(base)) {
      final rel = raw.substring(base.length);
      final normalized = rel.startsWith('/') ? rel.substring(1) : rel;
      if (normalized.length <= 255) return normalized;
    }
    if (raw.length <= 255) return raw;
    final uri = Uri.tryParse(raw);
    final segments = uri?.pathSegments ?? const <String>[];
    if (segments.isNotEmpty && segments.last.length <= 255) {
      return segments.last;
    }
    return raw.substring(raw.length - 255);
  }

  Future<List<Supplement>> getLogs(int userId) async {
    final db = await LocalDatabase.instance.database;
    final rows = await db.query(
      'supplement_logs_local',
      where: 'user_id = ? AND is_deleted = 0',
      whereArgs: [userId],
      orderBy: 'created_at DESC',
    );

    return rows
        .map((r) => Supplement.fromLocalLogRow(r, baseUrl: ApiConfig.baseUrl))
        .toList(growable: false);
  }

  Future<Supplement> addLog({
    required int userId,
    required Supplement supplement,
    DateTime? loggedAt,
  }) async {
    final db = await LocalDatabase.instance.database;
    final now = loggedAt ?? DateTime.now();
    final nowIso = now.toIso8601String();
    final localId = _uuid.v4();
    final supplementId = int.tryParse(supplement.id);

    final row = <String, Object?>{
      'local_id': localId,
      'server_id': null,
      'user_id': userId,
      'supplement_id': supplementId,
      'nama_suplemen': supplement.name.trim(),
      'komposisi':
          supplement.composition.trim().isEmpty ? null : supplement.composition,
      'kemasan':
          supplement.packaging.trim().isEmpty ? null : supplement.packaging,
      'aturan_pakai':
          supplement.rules.trim().isEmpty ? null : supplement.rules,
      'gambar': normalizeImageForStorage(supplement.imageUrl),
      'source': supplement.source.trim().isEmpty
          ? 'Dicatat manual oleh pengguna'
          : supplement.source.trim(),
      'reminder_time': Supplement.formatReminderTime(supplement.reminderTime),
      'is_taken': supplement.isTaken ? 1 : 0,
      'log_date': formatDate(now),
      'sync_status': SyncStatus.pending.value,
      'pending_action': PendingAction.create.value,
      'is_deleted': 0,
      'retry_count': 0,
      'last_sync_error': null,
      'created_at': nowIso,
      'updated_at': nowIso,
    };

    await db.insert(
      'supplement_logs_local',
      row,
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    await SupplementReminderService.instance.scheduleOrUpdateFromRow(row);
    notifyChanged();
    return Supplement.fromLocalLogRow(row, baseUrl: ApiConfig.baseUrl);
  }

  Future<Supplement?> updateLog({
    required int userId,
    required Supplement supplement,
  }) async {
    final db = await LocalDatabase.instance.database;
    final existing = await _findRow(db, userId, supplement);
    if (existing == null) return null;

    final localId = existing['local_id'].toString();
    final serverId = (existing['server_id'] as num?)?.toInt();
    final nextAction = serverId == null
        ? PendingAction.create.value
        : PendingAction.update.value;
    final nowIso = DateTime.now().toIso8601String();

    final patch = <String, Object?>{
      'supplement_id': int.tryParse(supplement.id) ??
          (existing['supplement_id'] as num?)?.toInt(),
      'nama_suplemen': supplement.name.trim(),
      'komposisi':
          supplement.composition.trim().isEmpty ? null : supplement.composition,
      'kemasan':
          supplement.packaging.trim().isEmpty ? null : supplement.packaging,
      'aturan_pakai':
          supplement.rules.trim().isEmpty ? null : supplement.rules,
      'gambar': normalizeImageForStorage(supplement.imageUrl) ??
          existing['gambar'],
      'source': supplement.source.trim().isEmpty
          ? (existing['source'] ?? 'Dicatat manual oleh pengguna')
          : supplement.source.trim(),
      'reminder_time': Supplement.formatReminderTime(supplement.reminderTime),
      'is_taken': supplement.isTaken ? 1 : 0,
      'sync_status': SyncStatus.pending.value,
      'pending_action': nextAction,
      'retry_count': 0,
      'last_sync_error': null,
      'updated_at': nowIso,
    };

    await db.update(
      'supplement_logs_local',
      patch,
      where: 'local_id = ? AND user_id = ?',
      whereArgs: [localId, userId],
    );
    final merged = {...existing, ...patch};
    await SupplementReminderService.instance.scheduleOrUpdateFromRow(merged);
    notifyChanged();
    return Supplement.fromLocalLogRow(
      merged,
      baseUrl: ApiConfig.baseUrl,
    );
  }

  Future<bool> deleteLog({
    required int userId,
    required Supplement supplement,
  }) async {
    final db = await LocalDatabase.instance.database;
    final existing = await _findRow(db, userId, supplement);
    if (existing == null) return false;

    final localId = existing['local_id'].toString();
    final serverId = (existing['server_id'] as num?)?.toInt();

    if (serverId == null) {
      await db.delete(
        'supplement_logs_local',
        where: 'local_id = ? AND user_id = ?',
        whereArgs: [localId, userId],
      );
    } else {
      await db.update(
        'supplement_logs_local',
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

    await SupplementReminderService.instance.cancelForLocalId(localId);
    notifyChanged();
    return true;
  }

  Future<Map<String, Object?>?> _findRow(
    Database db,
    int userId,
    Supplement supplement,
  ) async {
    if (supplement.localId != null && supplement.localId!.isNotEmpty) {
      final rows = await db.query(
        'supplement_logs_local',
        where: 'local_id = ? AND user_id = ?',
        whereArgs: [supplement.localId, userId],
        limit: 1,
      );
      if (rows.isNotEmpty) return rows.first;
    }

    final parsedServerId =
        supplement.serverId ?? int.tryParse(supplement.logId ?? '');
    if (parsedServerId != null) {
      final rows = await db.query(
        'supplement_logs_local',
        where: 'server_id = ? AND user_id = ?',
        whereArgs: [parsedServerId, userId],
        limit: 1,
      );
      if (rows.isNotEmpty) return rows.first;
    }

    if (supplement.logId != null && supplement.logId!.isNotEmpty) {
      final rows = await db.query(
        'supplement_logs_local',
        where: 'local_id = ? AND user_id = ?',
        whereArgs: [supplement.logId, userId],
        limit: 1,
      );
      if (rows.isNotEmpty) return rows.first;
    }

    return null;
  }

  Future<void> upsertServerLogs(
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
    unawaited(SupplementReminderService.instance.syncRemindersForUser(userId));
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
        'supplement_logs_local',
        where: 'server_id = ?',
        whereArgs: [serverId],
        limit: 1,
      );

      if (existing.isEmpty && clientUuid != null && clientUuid.isNotEmpty) {
        existing = await executor.query(
          'supplement_logs_local',
          where: 'local_id = ? AND user_id = ?',
          whereArgs: [clientUuid, userId],
          limit: 1,
        );
      }

      if (existing.isNotEmpty) {
        final row = existing.first;
        if (row['sync_status']?.toString() != SyncStatus.synced.value) {
          if (row['server_id'] == null) {
            await executor.update(
              'supplement_logs_local',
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
              : 'srv_supp_$serverId');
      final createdAt =
          raw['created_at']?.toString() ?? DateTime.now().toIso8601String();
      final updatedAt = raw['updated_at']?.toString() ?? createdAt;
      final logDate = createdAt.length >= 10
          ? createdAt.substring(0, 10)
          : formatDate(DateTime.now());

      await executor.insert(
        'supplement_logs_local',
        {
          'local_id': localId,
          'server_id': serverId,
          'user_id': userId,
          'supplement_id': raw['supplement_id'] != null
              ? int.tryParse(raw['supplement_id'].toString())
              : null,
          'nama_suplemen': (raw['nama_suplemen'] ?? '').toString(),
          'komposisi': raw['komposisi']?.toString(),
          'kemasan': raw['kemasan']?.toString(),
          'aturan_pakai': raw['aturan_pakai']?.toString(),
          'gambar': normalizeImageForStorage(raw['gambar']?.toString()),
          'source': raw['source']?.toString(),
          'reminder_time': raw['reminder_time']?.toString(),
          'is_taken':
              (raw['is_taken'] == true || raw['is_taken']?.toString() == '1')
                  ? 1
                  : 0,
          'log_date': logDate,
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
