import 'dart:async';
import 'dart:convert';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:mobile/config/api_config.dart';
import 'package:mobile/database/local_database.dart';
import 'package:mobile/models/sync_status.dart';
import 'package:mobile/repositories/catalog_repository.dart';
import 'package:mobile/repositories/food_log_repository.dart';
import 'package:mobile/repositories/health_profile_repository.dart';
import 'package:mobile/repositories/supplement_log_repository.dart';
import 'package:mobile/repositories/water_intake_repository.dart';
import 'package:mobile/services/api_cache_manager.dart';
import 'package:mobile/services/auth_service.dart';
import 'package:mobile/services/supplement_reminder_service.dart';
import 'package:sqflite/sqflite.dart';

class SyncStateSummary {
  final bool isSyncing;
  final bool isMigratingHistory;
  final int pendingCount;
  final int failedCount;

  const SyncStateSummary({
    this.isSyncing = false,
    this.isMigratingHistory = false,
    this.pendingCount = 0,
    this.failedCount = 0,
  });

  bool get hasPendingWork => pendingCount > 0 || failedCount > 0 || isSyncing;
}

class SyncService {
  SyncService._();

  static final SyncService instance = SyncService._();

  static const int _historyPageSize = 100;
  static const int _maxAutoRetries = 5;
  static const Duration _httpTimeout = Duration(seconds: 15);

  final ValueNotifier<SyncStateSummary> stateNotifier =
      ValueNotifier<SyncStateSummary>(const SyncStateSummary());

  http.Client _httpClient = http.Client();
  StreamSubscription<List<ConnectivityResult>>? _connectivitySub;
  Timer? _retryTimer;
  int _retryBackoffStep = 0;

  bool _initialized = false;
  bool _isSyncing = false;
  bool _resyncRequested = false;

  @visibleForTesting
  set httpClient(http.Client client) => _httpClient = client;

  Future<void> init({bool listenPlatformConnectivity = true}) async {
    if (_initialized) return;
    _initialized = true;

    ConnectivityService.instance.addReconnectListener(_onServerReconnected);

    if (listenPlatformConnectivity) {
      try {
        _connectivitySub =
            Connectivity().onConnectivityChanged.listen((results) {
          final hasInterface =
              results.any((r) => r != ConnectivityResult.none);
          if (hasInterface) {
            unawaited(_probeAndSync());
          }
        });
      } catch (_) {
        // Safe in headless test environments without platform channels.
      }
    }

    await refreshQueueSummary();
  }

  void dispose() {
    _retryTimer?.cancel();
    _retryTimer = null;
    _connectivitySub?.cancel();
    _connectivitySub = null;
    ConnectivityService.instance.removeReconnectListener(_onServerReconnected);
    _initialized = false;
  }

  void _onServerReconnected() {
    _retryBackoffStep = 0;
    unawaited(syncAll(includeCatalog: true));
  }

  Future<void> _probeAndSync() async {
    final reachable = await checkApiReachable();
    if (reachable) {
      await syncAll(includeCatalog: true);
    }
  }

  /// Verifies real Laravel API reachability rather than trusting Wi-Fi/mobile interface status alone.
  Future<bool> checkApiReachable() async {
    try {
      final uri = Uri.parse('${ApiConfig.apiBaseUrl}/test');
      final response = await _httpClient
          .get(uri, headers: const {'Accept': 'application/json'})
          .timeout(const Duration(seconds: 5));
      final ok = response.statusCode >= 200 && response.statusCode < 500;
      if (ok) {
        ConnectivityService.instance.reportSuccess();
      }
      return ok;
    } catch (_) {
      return false;
    }
  }

  Future<void> onSessionStarted() async {
    _retryTimer?.cancel();
    _retryBackoffStep = 0;
    await refreshQueueSummary();
    unawaited(syncAll(includeCatalog: true));
  }

  Future<void> onSessionEnded() async {
    _retryTimer?.cancel();
    _retryTimer = null;
    _resyncRequested = false;
    stateNotifier.value = const SyncStateSummary();
  }

  Future<void> triggerSync({bool resetFailedRetries = false}) async {
    if (resetFailedRetries) {
      await _resetRetryCountsForActiveUser();
    }
    unawaited(syncAll(includeCatalog: false));
  }

  /// Mengulang sinkronisasi satu item transaksi yang berstatus gagal.
  Future<void> retryLogItem({
    required String table,
    required String localId,
  }) async {
    final userId = (await AuthService.instance.currentUser)?.effectiveId;
    if (userId == null || localId.isEmpty) return;

    final db = await LocalDatabase.instance.database;
    final count = await db.update(
      table,
      {
        'retry_count': 0,
        'sync_status': SyncStatus.pending.value,
        'last_sync_error': null,
      },
      where: 'local_id = ? AND user_id = ?',
      whereArgs: [localId, userId],
    );
    if (count > 0) {
      _notifyRepoForTable(table);
    }
    await syncAll(includeCatalog: false);
  }

  /// Mengulang sinkronisasi seluruh transaksi asupan air yang gagal pada tanggal terkait.
  Future<void> retryWaterForDate({DateTime? date}) async {
    final userId = (await AuthService.instance.currentUser)?.effectiveId;
    if (userId == null) return;

    final dateStr = WaterIntakeRepository.formatDate(date ?? DateTime.now());
    final db = await LocalDatabase.instance.database;
    final count = await db.update(
      'water_intakes_local',
      {
        'retry_count': 0,
        'sync_status': SyncStatus.pending.value,
        'last_sync_error': null,
      },
      where: 'user_id = ? AND date = ? AND sync_status = ?',
      whereArgs: [userId, dateStr, SyncStatus.failed.value],
    );
    if (count > 0) {
      WaterIntakeRepository.instance.notifyChanged();
    }
    await syncAll(includeCatalog: false);
  }

  void _notifyRepoForTable(String table) {
    switch (table) {
      case 'food_logs_local':
        FoodLogRepository.instance.notifyChanged();
        break;
      case 'water_intakes_local':
        WaterIntakeRepository.instance.notifyChanged();
        break;
      case 'supplement_logs_local':
        SupplementLogRepository.instance.notifyChanged();
        break;
      case 'health_profiles_local':
        HealthProfileRepository.instance.notifyChanged();
        break;
    }
  }

  Future<void> syncAll({bool includeCatalog = false}) async {
    if (_isSyncing) {
      _resyncRequested = true;
      return;
    }

    _isSyncing = true;
    await refreshQueueSummary(isSyncing: true);

    try {
      do {
        _resyncRequested = false;

        final reachable = await checkApiReachable();
        if (!reachable) {
          unawaited(ConnectivityService.instance.reportFailure());
          break;
        }

        if (includeCatalog) {
          await CatalogRepository.instance.syncCatalogs();
          includeCatalog = false;
        }

        final token = await AuthService.instance.token;
        if (token == null || token.isEmpty) {
          break;
        }

        var user = await AuthService.instance.currentUser;
        if (user?.id == null) {
          await AuthService.instance.syncUserFromApi();
          user = await AuthService.instance.currentUser;
        }
        final userId = user?.id;
        if (userId == null) {
          break;
        }

        await _recoverInterruptedSyncingRows(userId);
        await _pushPendingTransactions(userId, token);

        if (await _isSameActiveSession(userId, token)) {
          await migrateUserHistoryIfNeeded(userId, token);
        }
      } while (_resyncRequested);
    } finally {
      _isSyncing = false;
      final summary = await refreshQueueSummary(isSyncing: false);
      if (summary.pendingCount > 0 || summary.failedCount > 0) {
        _scheduleRetryIfNeeded();
      }
    }
  }

  Future<bool> _isSameActiveSession(int expectedUserId, String expectedToken) async {
    final currentToken = await AuthService.instance.token;
    final currentUser = await AuthService.instance.currentUser;
    return currentToken == expectedToken && currentUser?.id == expectedUserId;
  }

  Future<void> _recoverInterruptedSyncingRows(int userId) async {
    final db = await LocalDatabase.instance.database;
    for (final table in const [
      'food_logs_local',
      'water_intakes_local',
      'supplement_logs_local',
      'health_profiles_local',
    ]) {
      await db.update(
        table,
        {'sync_status': SyncStatus.pending.value},
        where: 'user_id = ? AND sync_status = ?',
        whereArgs: [userId, SyncStatus.syncing.value],
      );
    }
  }

  Future<void> _resetRetryCountsForActiveUser() async {
    final userId = (await AuthService.instance.currentUser)?.id;
    if (userId == null) return;
    final db = await LocalDatabase.instance.database;
    for (final table in const [
      'food_logs_local',
      'water_intakes_local',
      'supplement_logs_local',
      'health_profiles_local',
    ]) {
      await db.update(
        table,
        {
          'retry_count': 0,
          'sync_status': SyncStatus.pending.value,
        },
        where: 'user_id = ? AND sync_status = ?',
        whereArgs: [userId, SyncStatus.failed.value],
      );
    }
  }

  Future<void> _pushPendingTransactions(int userId, String token) async {
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      'Authorization': 'Bearer $token',
    };

    final okHealth = await _pushPendingHealthProfile(userId, token, headers);
    if (!okHealth) return;

    final okFood = await _pushPendingFoodLogs(userId, token, headers);
    if (!okFood) return;

    final okWater = await _pushPendingWaterIntakes(userId, token, headers);
    if (!okWater) return;

    await _pushPendingSupplementLogs(userId, token, headers);
  }

  Future<bool> _pushPendingHealthProfile(
    int userId,
    String token,
    Map<String, String> headers,
  ) async {
    final db = await LocalDatabase.instance.database;
    final rows = await db.query(
      'health_profiles_local',
      where: 'user_id = ? AND sync_status IN (?, ?) AND retry_count < ?',
      whereArgs: [
        userId,
        SyncStatus.pending.value,
        SyncStatus.failed.value,
        _maxAutoRetries,
      ],
      limit: 1,
    );

    if (rows.isEmpty) return true;
    if (!await _isSameActiveSession(userId, token)) return false;

    final row = rows.first;
    final pendingOnboarding =
        (row['pending_onboarding'] as num?)?.toInt() == 1;

    await db.update(
      'health_profiles_local',
      {'sync_status': SyncStatus.syncing.value},
      where: 'user_id = ?',
      whereArgs: [userId],
    );
    HealthProfileRepository.instance.notifyChanged();

    final payload = <String, dynamic>{
      if (row['height'] != null) 'height': row['height'],
      if (row['weight'] != null) 'weight': row['weight'],
      if (row['target_weight'] != null) 'target_weight': row['target_weight'],
      if (row['age'] != null) 'age': row['age'],
      if (row['delivery_date'] != null) 'delivery_date': row['delivery_date'],
    };

    try {
      final http.Response response;
      if (pendingOnboarding) {
        response = await _httpClient
            .post(
              Uri.parse('${ApiConfig.apiBaseUrl}/user/onboarding'),
              headers: headers,
              body: jsonEncode(payload),
            )
            .timeout(_httpTimeout);
      } else {
        response = await _httpClient
            .put(
              Uri.parse('${ApiConfig.apiBaseUrl}/profile'),
              headers: headers,
              body: jsonEncode(payload),
            )
            .timeout(_httpTimeout);
      }

      if (!await _isSameActiveSession(userId, token)) return false;

      if (response.statusCode == 401) {
        await db.update(
          'health_profiles_local',
          {'sync_status': SyncStatus.pending.value},
          where: 'user_id = ?',
          whereArgs: [userId],
        );
        HealthProfileRepository.instance.notifyChanged();
        return false;
      }

      if (response.statusCode == 200) {
        await db.update(
          'health_profiles_local',
          {
            'pending_onboarding': 0,
            'sync_status': SyncStatus.synced.value,
            'retry_count': 0,
            'last_sync_error': null,
          },
          where: 'user_id = ?',
          whereArgs: [userId],
        );
        ApiCacheManager.instance.invalidate('progress_summary');
        HealthProfileRepository.instance.notifyChanged();
        return true;
      }

      final retries = ((row['retry_count'] as num?)?.toInt() ?? 0) + 1;
      final errMsg =
          'HTTP ${response.statusCode}: ${_extractErrorMessage(response.body)}';
      await db.update(
        'health_profiles_local',
        {
          'sync_status': SyncStatus.failed.value,
          'retry_count': retries,
          'last_sync_error':
              errMsg.length > 300 ? errMsg.substring(0, 300) : errMsg,
        },
        where: 'user_id = ?',
        whereArgs: [userId],
      );
      HealthProfileRepository.instance.notifyChanged();
      return response.statusCode < 500;
    } catch (e) {
      final retries = ((row['retry_count'] as num?)?.toInt() ?? 0) + 1;
      final errMsg = e.toString();
      await db.update(
        'health_profiles_local',
        {
          'sync_status': SyncStatus.failed.value,
          'retry_count': retries,
          'last_sync_error':
              errMsg.length > 300 ? errMsg.substring(0, 300) : errMsg,
        },
        where: 'user_id = ?',
        whereArgs: [userId],
      );
      HealthProfileRepository.instance.notifyChanged();
      if (ConnectivityService.isNetworkOrServerError(e)) {
        unawaited(ConnectivityService.instance.reportFailure());
        return false;
      }
      return true;
    }
  }

  Future<bool> _pushPendingFoodLogs(
    int userId,
    String token,
    Map<String, String> headers,
  ) async {
    final db = await LocalDatabase.instance.database;
    final rows = await db.query(
      'food_logs_local',
      where:
          'user_id = ? AND sync_status IN (?, ?) AND retry_count < ?',
      whereArgs: [
        userId,
        SyncStatus.pending.value,
        SyncStatus.failed.value,
        _maxAutoRetries,
      ],
      orderBy: 'created_at ASC',
    );

    bool changed = false;
    for (final row in rows) {
      if (!await _isSameActiveSession(userId, token)) return false;

      final localId = row['local_id'].toString();
      final serverId = (row['server_id'] as num?)?.toInt();
      final action = PendingAction.fromString(row['pending_action'] as String?) ??
          (serverId == null ? PendingAction.create : PendingAction.update);

      await db.update(
        'food_logs_local',
        {'sync_status': SyncStatus.syncing.value},
        where: 'local_id = ? AND user_id = ?',
        whereArgs: [localId, userId],
      );
      FoodLogRepository.instance.notifyChanged();

      try {
        http.Response response;
        if (action == PendingAction.delete) {
          if (serverId == null) {
            await db.delete(
              'food_logs_local',
              where: 'local_id = ? AND user_id = ?',
              whereArgs: [localId, userId],
            );
            changed = true;
            continue;
          }
          response = await _httpClient
              .delete(
                Uri.parse('${ApiConfig.apiBaseUrl}/food-logs/$serverId'),
                headers: headers,
              )
              .timeout(_httpTimeout);

          if (!await _isSameActiveSession(userId, token)) return false;
          if (response.statusCode == 200 || response.statusCode == 404) {
            await db.delete(
              'food_logs_local',
              where: 'local_id = ? AND user_id = ?',
              whereArgs: [localId, userId],
            );
            changed = true;
            continue;
          }
        } else if (action == PendingAction.update && serverId != null) {
          response = await _httpClient
              .put(
                Uri.parse('${ApiConfig.apiBaseUrl}/food-logs/$serverId'),
                headers: headers,
                body: jsonEncode({
                  'makanan_id': row['makanan_id'],
                  'nama_makanan': row['nama_makanan'],
                  'weight': row['weight'],
                  'kcal': row['kcal'],
                  'protein': row['protein'],
                  'carbs': row['carbs'],
                  'fat': row['fat'],
                  'category': row['category'],
                }),
              )
              .timeout(_httpTimeout);
        } else {
          response = await _httpClient
              .post(
                Uri.parse('${ApiConfig.apiBaseUrl}/food-logs'),
                headers: headers,
                body: jsonEncode({
                  'client_uuid': localId,
                  'logged_at': row['created_at'],
                  'makanan_id': row['makanan_id'],
                  'nama_makanan': row['nama_makanan'],
                  'weight': row['weight'],
                  'kcal': row['kcal'],
                  'protein': row['protein'],
                  'carbs': row['carbs'],
                  'fat': row['fat'],
                  'category': row['category'],
                }),
              )
              .timeout(_httpTimeout);
        }

        if (!await _isSameActiveSession(userId, token)) return false;

        if (response.statusCode == 401) {
          await _revertToPending(db, 'food_logs_local', localId, userId);
          return false;
        }

        if (response.statusCode == 200 || response.statusCode == 201) {
          final decoded = jsonDecode(response.body) as Map<String, dynamic>;
          final data = (decoded['data'] as Map<String, dynamic>?) ?? const {};
          final newServerId =
              int.tryParse(data['id']?.toString() ?? '') ?? serverId;

          await db.update(
            'food_logs_local',
            {
              'server_id': newServerId,
              'sync_status': SyncStatus.synced.value,
              'pending_action': null,
              'retry_count': 0,
              'last_sync_error': null,
            },
            where: 'local_id = ? AND user_id = ?',
            whereArgs: [localId, userId],
          );
          ApiCacheManager.instance.invalidate('progress_summary');
          changed = true;
        } else {
          await _markFailed(
            db: db,
            table: 'food_logs_local',
            localId: localId,
            userId: userId,
            currentRetries: (row['retry_count'] as num?)?.toInt() ?? 0,
            error: 'HTTP ${response.statusCode}: ${_extractErrorMessage(response.body)}',
          );
          if (response.statusCode >= 500) return false;
        }
      } catch (e) {
        await _markFailed(
          db: db,
          table: 'food_logs_local',
          localId: localId,
          userId: userId,
          currentRetries: (row['retry_count'] as num?)?.toInt() ?? 0,
          error: e.toString(),
        );
        if (ConnectivityService.isNetworkOrServerError(e)) {
          unawaited(ConnectivityService.instance.reportFailure());
          return false;
        }
      }
    }

    if (changed) {
      FoodLogRepository.instance.notifyChanged();
    }
    return true;
  }

  Future<bool> _pushPendingWaterIntakes(
    int userId,
    String token,
    Map<String, String> headers,
  ) async {
    final db = await LocalDatabase.instance.database;
    final rows = await db.query(
      'water_intakes_local',
      where:
          'user_id = ? AND sync_status IN (?, ?) AND retry_count < ?',
      whereArgs: [
        userId,
        SyncStatus.pending.value,
        SyncStatus.failed.value,
        _maxAutoRetries,
      ],
      orderBy: 'created_at ASC',
    );

    bool changed = false;
    for (final row in rows) {
      if (!await _isSameActiveSession(userId, token)) return false;

      final localId = row['local_id'].toString();
      final op = row['operation']?.toString() ?? 'add';
      final amount = (row['amount_ml'] as num?)?.toInt() ?? 0;
      final dateStr = row['date']?.toString();

      await db.update(
        'water_intakes_local',
        {'sync_status': SyncStatus.syncing.value},
        where: 'local_id = ? AND user_id = ?',
        whereArgs: [localId, userId],
      );
      WaterIntakeRepository.instance.notifyChanged();

      try {
        final endpoint = op == 'reduce'
            ? '${ApiConfig.apiBaseUrl}/user/water-intake/reduce'
            : '${ApiConfig.apiBaseUrl}/user/water-intake/add';

        final response = await _httpClient
            .post(
              Uri.parse(endpoint),
              headers: headers,
              body: jsonEncode({
                'amount': amount,
                'date': dateStr,
                'client_uuid': localId,
              }),
            )
            .timeout(_httpTimeout);

        if (!await _isSameActiveSession(userId, token)) return false;

        if (response.statusCode == 401) {
          await _revertToPending(db, 'water_intakes_local', localId, userId);
          return false;
        }

        if (response.statusCode == 200 || response.statusCode == 201) {
          final decoded = jsonDecode(response.body) as Map<String, dynamic>;
          final data = decoded['data'];
          final serverId = data is Map<String, dynamic>
              ? int.tryParse(data['id']?.toString() ?? '')
              : null;
          final goal = (decoded['goal_intake'] as num?)?.toInt();
          if (goal != null && goal > 0) {
            await WaterIntakeRepository.instance.setGoalIntake(userId, goal);
          }

          await db.update(
            'water_intakes_local',
            {
              'server_id': ?serverId,
              'sync_status': SyncStatus.synced.value,
              'retry_count': 0,
              'last_sync_error': null,
            },
            where: 'local_id = ? AND user_id = ?',
            whereArgs: [localId, userId],
          );
          ApiCacheManager.instance.invalidate('progress_summary');
          changed = true;
        } else {
          await _markFailed(
            db: db,
            table: 'water_intakes_local',
            localId: localId,
            userId: userId,
            currentRetries: (row['retry_count'] as num?)?.toInt() ?? 0,
            error: 'HTTP ${response.statusCode}: ${_extractErrorMessage(response.body)}',
          );
          if (response.statusCode >= 500) return false;
        }
      } catch (e) {
        await _markFailed(
          db: db,
          table: 'water_intakes_local',
          localId: localId,
          userId: userId,
          currentRetries: (row['retry_count'] as num?)?.toInt() ?? 0,
          error: e.toString(),
        );
        if (ConnectivityService.isNetworkOrServerError(e)) {
          unawaited(ConnectivityService.instance.reportFailure());
          return false;
        }
      }
    }

    if (changed) {
      WaterIntakeRepository.instance.notifyChanged();
    }
    return true;
  }

  Future<bool> _pushPendingSupplementLogs(
    int userId,
    String token,
    Map<String, String> headers,
  ) async {
    final db = await LocalDatabase.instance.database;
    final rows = await db.query(
      'supplement_logs_local',
      where:
          'user_id = ? AND sync_status IN (?, ?) AND retry_count < ?',
      whereArgs: [
        userId,
        SyncStatus.pending.value,
        SyncStatus.failed.value,
        _maxAutoRetries,
      ],
      orderBy: 'created_at ASC',
    );

    bool changed = false;
    for (final row in rows) {
      if (!await _isSameActiveSession(userId, token)) return false;

      final localId = row['local_id'].toString();
      final serverId = (row['server_id'] as num?)?.toInt();
      final action = PendingAction.fromString(row['pending_action'] as String?) ??
          (serverId == null ? PendingAction.create : PendingAction.update);

      await db.update(
        'supplement_logs_local',
        {'sync_status': SyncStatus.syncing.value},
        where: 'local_id = ? AND user_id = ?',
        whereArgs: [localId, userId],
      );
      SupplementLogRepository.instance.notifyChanged();

      try {
        http.Response response;
        if (action == PendingAction.delete) {
          if (serverId == null) {
            await db.delete(
              'supplement_logs_local',
              where: 'local_id = ? AND user_id = ?',
              whereArgs: [localId, userId],
            );
            changed = true;
            continue;
          }
          response = await _httpClient
              .delete(
                Uri.parse(
                  '${ApiConfig.apiBaseUrl}/supplement-logs/$serverId',
                ),
                headers: headers,
              )
              .timeout(_httpTimeout);

          if (!await _isSameActiveSession(userId, token)) return false;
          if (response.statusCode == 200 || response.statusCode == 404) {
            await db.delete(
              'supplement_logs_local',
              where: 'local_id = ? AND user_id = ?',
              whereArgs: [localId, userId],
            );
            changed = true;
            continue;
          }
        } else if (action == PendingAction.update && serverId != null) {
          response = await _httpClient
              .put(
                Uri.parse(
                  '${ApiConfig.apiBaseUrl}/supplement-logs/$serverId',
                ),
                headers: headers,
                body: jsonEncode({
                  'supplement_id': row['supplement_id'],
                  'nama_suplemen': row['nama_suplemen'],
                  'komposisi': row['komposisi'],
                  'kemasan': row['kemasan'],
                  'aturan_pakai': row['aturan_pakai'],
                  'gambar': row['gambar'],
                  'source': row['source'],
                  'reminder_time': row['reminder_time'],
                  'is_taken': (row['is_taken'] as num?)?.toInt() == 1,
                }),
              )
              .timeout(_httpTimeout);
        } else {
          response = await _httpClient
              .post(
                Uri.parse('${ApiConfig.apiBaseUrl}/supplement-logs'),
                headers: headers,
                body: jsonEncode({
                  'client_uuid': localId,
                  'logged_at': row['created_at'],
                  'supplement_id': row['supplement_id'],
                  'nama_suplemen': row['nama_suplemen'],
                  'komposisi': row['komposisi'],
                  'kemasan': row['kemasan'],
                  'aturan_pakai': row['aturan_pakai'],
                  'gambar': row['gambar'],
                  'source': row['source'],
                  'reminder_time': row['reminder_time'],
                  'is_taken': (row['is_taken'] as num?)?.toInt() == 1,
                }),
              )
              .timeout(_httpTimeout);
        }

        if (!await _isSameActiveSession(userId, token)) return false;

        if (response.statusCode == 401) {
          await _revertToPending(db, 'supplement_logs_local', localId, userId);
          return false;
        }

        if (response.statusCode == 200 || response.statusCode == 201) {
          final decoded = jsonDecode(response.body) as Map<String, dynamic>;
          final data = (decoded['data'] as Map<String, dynamic>?) ?? const {};
          final newServerId =
              int.tryParse(data['id']?.toString() ?? '') ?? serverId;

          await db.update(
            'supplement_logs_local',
            {
              'server_id': newServerId,
              'sync_status': SyncStatus.synced.value,
              'pending_action': null,
              'retry_count': 0,
              'last_sync_error': null,
            },
            where: 'local_id = ? AND user_id = ?',
            whereArgs: [localId, userId],
          );
          changed = true;
        } else {
          await _markFailed(
            db: db,
            table: 'supplement_logs_local',
            localId: localId,
            userId: userId,
            currentRetries: (row['retry_count'] as num?)?.toInt() ?? 0,
            error: 'HTTP ${response.statusCode}: ${_extractErrorMessage(response.body)}',
          );
          if (response.statusCode >= 500) return false;
        }
      } catch (e) {
        await _markFailed(
          db: db,
          table: 'supplement_logs_local',
          localId: localId,
          userId: userId,
          currentRetries: (row['retry_count'] as num?)?.toInt() ?? 0,
          error: e.toString(),
        );
        if (ConnectivityService.isNetworkOrServerError(e)) {
          unawaited(ConnectivityService.instance.reportFailure());
          return false;
        }
      }
    }

    if (changed) {
      SupplementLogRepository.instance.notifyChanged();
    }
    return true;
  }

  Future<void> migrateUserHistoryIfNeeded(int userId, String token) async {
    final db = await LocalDatabase.instance.database;
    final headers = <String, String>{
      'Accept': 'application/json',
      'Authorization': 'Bearer $token',
    };

    final profileDone = await _isHistoryDone(db, userId, 'health_profile');
    final foodDone = await _isHistoryDone(db, userId, 'food_logs');
    final waterDone = await _isHistoryDone(db, userId, 'water_intakes');
    final suppDone = await _isHistoryDone(db, userId, 'supplement_logs');
    if (profileDone && foodDone && waterDone && suppDone) return;

    await refreshQueueSummary(isSyncing: true, isMigratingHistory: true);

    if (!profileDone && await _isSameActiveSession(userId, token)) {
      await _migrateHealthProfile(db, userId, token, headers);
    }

    if (!foodDone) {
      await _migratePaginatedEntity(
        db: db,
        userId: userId,
        token: token,
        entityType: 'food_logs',
        buildUri: (page) => Uri.parse('${ApiConfig.apiBaseUrl}/food-logs')
            .replace(queryParameters: {
          'all': '1',
          'order': 'asc',
          'per_page': '$_historyPageSize',
          'page': '$page',
        }),
        headers: headers,
        savePage: (txn, items, _) => FoodLogRepository.instance
            .upsertServerLogs(userId, items, txn: txn),
      );
      FoodLogRepository.instance.notifyChanged();
    }

    if (!waterDone && await _isSameActiveSession(userId, token)) {
      await _migratePaginatedEntity(
        db: db,
        userId: userId,
        token: token,
        entityType: 'water_intakes',
        buildUri: (page) =>
            Uri.parse('${ApiConfig.apiBaseUrl}/user/water-intake/history')
                .replace(queryParameters: {
          'order': 'asc',
          'per_page': '$_historyPageSize',
          'page': '$page',
        }),
        headers: headers,
        savePage: (txn, items, decoded) async {
          final goal = (decoded['goal_intake'] as num?)?.toInt();
          if (goal != null && goal > 0) {
            await WaterIntakeRepository.instance.setGoalIntake(userId, goal);
          }
          await WaterIntakeRepository.instance
              .upsertServerHistory(userId, items, txn: txn);
        },
      );
      WaterIntakeRepository.instance.notifyChanged();
    }

    if (!suppDone && await _isSameActiveSession(userId, token)) {
      await _migratePaginatedEntity(
        db: db,
        userId: userId,
        token: token,
        entityType: 'supplement_logs',
        buildUri: (page) =>
            Uri.parse('${ApiConfig.apiBaseUrl}/supplement-logs')
                .replace(queryParameters: {
          'order': 'asc',
          'per_page': '$_historyPageSize',
          'page': '$page',
        }),
        headers: headers,
        savePage: (txn, items, _) => SupplementLogRepository.instance
            .upsertServerLogs(userId, items, txn: txn),
      );
      SupplementLogRepository.instance.notifyChanged();
      unawaited(SupplementReminderService.instance.syncRemindersForUser(userId));
    }
  }

  Future<void> _migrateHealthProfile(
    Database db,
    int userId,
    String token,
    Map<String, String> headers,
  ) async {
    try {
      final response = await _httpClient
          .get(
            Uri.parse('${ApiConfig.apiBaseUrl}/profile'),
            headers: headers,
          )
          .timeout(_httpTimeout);

      if (!await _isSameActiveSession(userId, token)) return;
      if (response.statusCode != 200) return;

      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic> &&
          decoded['data'] is Map<String, dynamic>) {
        final data = decoded['data'] as Map<String, dynamic>;
        final saved = await HealthProfileRepository.instance
            .upsertFromServer(userId, data);
        if (saved != null && saved.isComplete) {
          await AuthService.instance.setHealthDataComplete(true);
        }
      }

      await db.insert(
        'user_sync_state',
        {
          'user_id': userId,
          'entity_type': 'health_profile',
          'initial_history_completed': 1,
          'last_completed_page': 1,
          'last_synced_at': DateTime.now().toIso8601String(),
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    } catch (e) {
      if (ConnectivityService.isNetworkOrServerError(e)) {
        unawaited(ConnectivityService.instance.reportFailure());
      }
    }
  }

  Future<void> _migratePaginatedEntity({
    required Database db,
    required int userId,
    required String token,
    required String entityType,
    required Uri Function(int page) buildUri,
    required Map<String, String> headers,
    required Future<void> Function(
      Transaction txn,
      List<dynamic> items,
      Map<String, dynamic> fullDecoded,
    ) savePage,
  }) async {
    final stateRows = await db.query(
      'user_sync_state',
      where: 'user_id = ? AND entity_type = ?',
      whereArgs: [userId, entityType],
      limit: 1,
    );

    int lastCompleted = stateRows.isEmpty
        ? 0
        : ((stateRows.first['last_completed_page'] as num?)?.toInt() ?? 0);
    int page = lastCompleted + 1;
    int lastPage = page;

    while (page <= lastPage) {
      if (!await _isSameActiveSession(userId, token)) return;

      try {
        final response = await _httpClient
            .get(buildUri(page), headers: headers)
            .timeout(_httpTimeout);

        if (response.statusCode == 404 && entityType == 'water_intakes') {
          // Graceful fallback if older server lacks /history: fetch weekly summary once.
          await _fallbackMigrateWaterWeekly(db, userId, headers);
          return;
        }

        if (response.statusCode != 200) {
          return;
        }

        final decoded = jsonDecode(response.body) as Map<String, dynamic>;
        final items = (decoded['data'] as List<dynamic>?) ?? const <dynamic>[];
        final meta = (decoded['meta'] as Map<String, dynamic>?) ?? const {};
        lastPage = (meta['last_page'] as num?)?.toInt() ?? 1;
        final isFinalPage = page >= lastPage;

        if (!await _isSameActiveSession(userId, token)) return;

        await db.transaction((txn) async {
          await savePage(txn, items, decoded);
          await txn.insert(
            'user_sync_state',
            {
              'user_id': userId,
              'entity_type': entityType,
              'initial_history_completed': isFinalPage ? 1 : 0,
              'last_completed_page': page,
              'last_synced_at': DateTime.now().toIso8601String(),
            },
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        });

        page++;
        // Yield to UI event loop between pages so large histories never cause frame jank.
        await Future<void>.delayed(Duration.zero);
      } catch (e) {
        if (ConnectivityService.isNetworkOrServerError(e)) {
          unawaited(ConnectivityService.instance.reportFailure());
        }
        return;
      }
    }
  }

  Future<void> _fallbackMigrateWaterWeekly(
    Database db,
    int userId,
    Map<String, String> headers,
  ) async {
    final res = await _httpClient
        .get(
          Uri.parse('${ApiConfig.apiBaseUrl}/user/water-intake/weekly'),
          headers: headers,
        )
        .timeout(_httpTimeout);
    if (res.statusCode != 200) return;

    final decoded = jsonDecode(res.body) as Map<String, dynamic>;
    final days = (decoded['data'] as List<dynamic>?) ?? const <dynamic>[];
    for (final d in days) {
      if (d is! Map<String, dynamic>) continue;
      final dateStr = d['date']?.toString();
      final totalMl = (d['total_ml'] as num?)?.toInt() ?? 0;
      if (dateStr != null) {
        await WaterIntakeRepository.instance.reconcileSyncedDateTotal(
          userId: userId,
          dateStr: dateStr,
          serverTotalMl: totalMl,
          goalMl: (d['goal_ml'] as num?)?.toInt(),
        );
      }
    }

    await db.insert(
      'user_sync_state',
      {
        'user_id': userId,
        'entity_type': 'water_intakes',
        'initial_history_completed': 1,
        'last_completed_page': 1,
        'last_synced_at': DateTime.now().toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<bool> _isHistoryDone(
    Database db,
    int userId,
    String entityType,
  ) async {
    final rows = await db.query(
      'user_sync_state',
      where: 'user_id = ? AND entity_type = ?',
      whereArgs: [userId, entityType],
      limit: 1,
    );
    return rows.isNotEmpty &&
        ((rows.first['initial_history_completed'] as num?)?.toInt() == 1);
  }

  Future<void> _revertToPending(
    Database db,
    String table,
    String localId,
    int userId,
  ) async {
    await db.update(
      table,
      {'sync_status': SyncStatus.pending.value},
      where: 'local_id = ? AND user_id = ?',
      whereArgs: [localId, userId],
    );
    _notifyRepoForTable(table);
  }

  Future<void> _markFailed({
    required Database db,
    required String table,
    required String localId,
    required int userId,
    required int currentRetries,
    required String error,
  }) async {
    await db.update(
      table,
      {
        'sync_status': SyncStatus.failed.value,
        'retry_count': currentRetries + 1,
        'last_sync_error':
            error.length > 300 ? error.substring(0, 300) : error,
      },
      where: 'local_id = ? AND user_id = ?',
      whereArgs: [localId, userId],
    );
    _notifyRepoForTable(table);
  }

  void _scheduleRetryIfNeeded() {
    if (_retryTimer?.isActive ?? false) return;
    final seconds = (5 * (1 << _retryBackoffStep.clamp(0, 3))).clamp(5, 60);
    _retryBackoffStep = (_retryBackoffStep + 1).clamp(0, 4);

    _retryTimer = Timer(Duration(seconds: seconds), () {
      _retryTimer = null;
      unawaited(syncAll(includeCatalog: false));
    });
  }

  Future<SyncStateSummary> refreshQueueSummary({
    bool? isSyncing,
    bool isMigratingHistory = false,
  }) async {
    final userId = (await AuthService.instance.currentUser)?.id;
    if (userId == null) {
      const empty = SyncStateSummary();
      stateNotifier.value = empty;
      return empty;
    }

    final db = await LocalDatabase.instance.database;
    int pending = 0;
    int failed = 0;

    for (final table in const [
      'food_logs_local',
      'water_intakes_local',
      'supplement_logs_local',
      'health_profiles_local',
    ]) {
      pending += Sqflite.firstIntValue(
            await db.rawQuery(
              'SELECT COUNT(*) FROM $table WHERE user_id = ? AND sync_status IN (?, ?)',
              [userId, SyncStatus.pending.value, SyncStatus.syncing.value],
            ),
          ) ??
          0;
      failed += Sqflite.firstIntValue(
            await db.rawQuery(
              'SELECT COUNT(*) FROM $table WHERE user_id = ? AND sync_status = ?',
              [userId, SyncStatus.failed.value],
            ),
          ) ??
          0;
    }

    final summary = SyncStateSummary(
      isSyncing: isSyncing ?? _isSyncing,
      isMigratingHistory: isMigratingHistory,
      pendingCount: pending,
      failedCount: failed,
    );
    stateNotifier.value = summary;
    return summary;
  }

  static String _extractErrorMessage(String body) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic> && decoded['message'] != null) {
        return decoded['message'].toString();
      }
    } catch (_) {}
    return body;
  }
}
