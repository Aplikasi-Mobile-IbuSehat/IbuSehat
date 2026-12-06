import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:mobile/config/api_config.dart';
import 'package:mobile/models/water_intake_model.dart';
import 'package:mobile/repositories/water_intake_repository.dart';
import 'package:mobile/services/api_cache_manager.dart';
import 'package:mobile/services/auth_service.dart';
import 'package:mobile/services/sync_service.dart';

class WaterIntakeService {
  WaterIntakeService._();
  static final WaterIntakeService instance = WaterIntakeService._();

  WaterIntakeModel? _cachedModel;
  int? _cachedForUserId;

  String get _getUrl => '${ApiConfig.apiBaseUrl}/user/water-intake';

  WaterIntakeModel? getCachedSync() {
    final currentId = AuthService.instance.cachedUserSync?.effectiveId;
    if (currentId != null && _cachedForUserId == currentId) {
      return _cachedModel;
    }
    return null;
  }

  Future<int?> _resolveUserId() async {
    final user = await AuthService.instance.currentUser;
    return user?.effectiveId;
  }

  Future<WaterIntakeModel> getWaterIntake({bool forceRefresh = false}) async {
    final userId = await _resolveUserId();
    if (userId == null) {
      return const WaterIntakeModel(
        waterIntake: 0,
        goalIntake: WaterIntakeRepository.defaultGoalMl,
      );
    }

    final local =
        await WaterIntakeRepository.instance.getWaterIntakeModel(userId);
    _cachedModel = local;
    _cachedForUserId = userId;

    if (forceRefresh) {
      await _reconcileWithServer(userId);
      final refreshed =
          await WaterIntakeRepository.instance.getWaterIntakeModel(userId);
      _cachedModel = refreshed;
      _cachedForUserId = userId;
      return refreshed;
    } else {
      unawaited(_reconcileWithServer(userId));
    }

    return local;
  }

  Future<WaterIntakeModel> addWaterIntake(int amount) async {
    final userId = await _resolveUserId();
    if (userId == null) {
      throw Exception('Sesi pengguna tidak ditemukan. Silakan masuk kembali.');
    }

    final updated = await WaterIntakeRepository.instance.addWater(
      userId: userId,
      amountMl: amount,
    );
    _cachedModel = updated;
    _cachedForUserId = userId;
    ApiCacheManager.instance.invalidate('progress_summary');
    unawaited(SyncService.instance.triggerSync());
    return updated;
  }

  Future<WaterIntakeModel> reduceWaterIntake(int amount) async {
    final userId = await _resolveUserId();
    if (userId == null) {
      throw Exception('Sesi pengguna tidak ditemukan. Silakan masuk kembali.');
    }

    final updated = await WaterIntakeRepository.instance.reduceWater(
      userId: userId,
      amountMl: amount,
    );
    _cachedModel = updated;
    _cachedForUserId = userId;
    ApiCacheManager.instance.invalidate('progress_summary');
    unawaited(SyncService.instance.triggerSync());
    return updated;
  }

  Future<void> _reconcileWithServer(int userId) async {
    try {
      final todayStr = WaterIntakeRepository.formatDate(DateTime.now());
      if (await WaterIntakeRepository.instance
          .hasUnsyncedForDate(userId, todayStr)) {
        await SyncService.instance.syncAll(includeCatalog: false);
        if (await WaterIntakeRepository.instance
            .hasUnsyncedForDate(userId, todayStr)) {
          return;
        }
      }

      final token = await AuthService.instance.token;
      if (token == null || token.isEmpty) return;

      final response = await http
          .get(
            Uri.parse('$_getUrl?date=$todayStr'),
            headers: await AuthService.instance.jsonHeadersWithAuth(),
          )
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final body = jsonDecode(response.body) as Map<String, dynamic>;
        final serverTotal =
            int.tryParse(body['water_intake']?.toString() ?? '') ?? 0;
        final serverGoal = int.tryParse(body['goal_intake']?.toString() ?? '');

        final activeId = (await AuthService.instance.currentUser)?.effectiveId;
        if (activeId != userId) return;

        await WaterIntakeRepository.instance.reconcileSyncedDateTotal(
          userId: userId,
          dateStr: todayStr,
          serverTotalMl: serverTotal,
          goalMl: serverGoal,
        );
        _cachedModel =
            await WaterIntakeRepository.instance.getWaterIntakeModel(userId);
        _cachedForUserId = userId;
        ConnectivityService.instance.reportSuccess();
      }
    } catch (e) {
      if (ConnectivityService.isNetworkOrServerError(e)) {
        unawaited(ConnectivityService.instance.reportFailure());
      }
    }
  }

  void clearCache() {
    _cachedModel = null;
    _cachedForUserId = null;
  }
}
