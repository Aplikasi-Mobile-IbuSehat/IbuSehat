import 'dart:convert';
import 'dart:math' as math;

import 'package:http/http.dart' as http;
import 'package:mobile/config/api_config.dart';
import 'package:mobile/models/progress_summary_model.dart';
import 'package:mobile/repositories/food_log_repository.dart';
import 'package:mobile/repositories/health_profile_repository.dart';
import 'package:mobile/repositories/water_intake_repository.dart';
import 'package:mobile/services/api_cache_manager.dart';
import 'package:mobile/services/auth_service.dart';

class ProgressService {
  ProgressService._();
  static final ProgressService instance = ProgressService._();

  static const _cacheKey = 'progress_summary';
  static const Map<int, String> _indonesianDays = {
    DateTime.sunday: 'M',
    DateTime.monday: 'S',
    DateTime.tuesday: 'S',
    DateTime.wednesday: 'R',
    DateTime.thursday: 'K',
    DateTime.friday: 'J',
    DateTime.saturday: 'S',
  };

  String get _summaryUrl => '${ApiConfig.apiBaseUrl}/progress/summary';

  ProgressSummaryModel? getCachedSync() {
    final cached = ApiCacheManager.instance.getCachedSync(_cacheKey);
    if (cached is ProgressSummaryModel) return cached;
    if (cached is Map<String, dynamic>) {
      return ProgressSummaryModel.fromJson(cached);
    }
    return null;
  }

  Future<ProgressSummaryModel> getProgressSummary({
    bool forceRefresh = false,
  }) async {
    ProgressSummaryModel? remoteSummary;

    try {
      final result = await ApiCacheManager.instance.getOrFetch(
        _cacheKey,
        () => _fetchRawFromApi(),
        forceRefresh: forceRefresh,
      );
      if (result is ProgressSummaryModel) {
        remoteSummary = result;
      } else if (result is Map<String, dynamic>) {
        remoteSummary = ProgressSummaryModel.fromJson(result);
      }
    } catch (_) {
      final diskCached = await ApiCacheManager.instance.getCached(_cacheKey);
      if (diskCached is Map<String, dynamic>) {
        remoteSummary = ProgressSummaryModel.fromJson(diskCached);
      }
    }

    final user = await AuthService.instance.currentUser;
    if (user == null) {
      if (remoteSummary != null) return remoteSummary;
      throw Exception('Anda belum login.');
    }

    return _mergeWithLocalSqlite(user.effectiveId, remoteSummary);
  }

  Future<ProgressSummaryModel> _mergeWithLocalSqlite(
    int userId,
    ProgressSummaryModel? base,
  ) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final startDate = today.subtract(const Duration(days: 6));

    final localFoodByDate = await FoodLogRepository.instance
        .getDailyCaloriesRange(userId, startDate, today);
    final localWaterByDate = await WaterIntakeRepository.instance
        .getDailyWaterRange(userId, startDate, today);

    final localProfile =
        await HealthProfileRepository.instance.getProfile(userId);
    final profileCached =
        await ApiCacheManager.instance.getCached('user_health_profile');
    final profileMap = localProfile != null && localProfile.hasAnyHealthField
        ? localProfile.toMap()
        : (profileCached is Map<String, dynamic> ? profileCached : null);

    int dailyWaterTarget = base?.weekly.water.targetDailyMl ?? 2000;
    int dailyKkalTarget = base?.weekly.nutrition.targetDailyKkal ?? 2067;

    if (base == null && profileMap != null) {
      final weight = double.tryParse(profileMap['weight']?.toString() ?? '');
      final height = double.tryParse(profileMap['height']?.toString() ?? '');
      final age = int.tryParse(profileMap['age']?.toString() ?? '');
      if (weight != null && weight > 0) {
        dailyWaterTarget = (weight * 35).round();
      }
      if (weight != null && height != null && age != null) {
        final bmr = (10 * weight) + (6.25 * height) - (5 * age) - 161;
        final tdee = (bmr * 1.3).round();
        if (tdee > 500) dailyKkalTarget = tdee;
      }
    }

    final waterDaily = <DailyIntake>[];
    final nutritionDaily = <DailyIntake>[];
    int totalWater = 0;
    int totalKkal = 0;
    int todayWater = 0;
    int todayKkal = 0;

    for (int i = 6; i >= 0; i--) {
      final day = today.subtract(Duration(days: i));
      final dateStr = FoodLogRepository.formatDate(day);
      final label = (i == 0) ? 'H' : (_indonesianDays[day.weekday] ?? 'S');
      final slotIndex = 6 - i;

      final remoteDayWater =
          (base != null && slotIndex < base.weekly.water.daily.length)
              ? base.weekly.water.daily[slotIndex].amount
              : 0;
      final remoteDayKkal =
          (base != null && slotIndex < base.weekly.nutrition.daily.length)
              ? base.weekly.nutrition.daily[slotIndex].amount
              : 0;

      // Local SQLite is primary for today and any date with local logs; fallback to remote for unmigrated past days.
      final dayWater = localWaterByDate.containsKey(dateStr) || i == 0
          ? (localWaterByDate[dateStr] ?? 0)
          : remoteDayWater;
      final dayKkal = localFoodByDate.containsKey(dateStr) || i == 0
          ? (localFoodByDate[dateStr] ?? 0)
          : remoteDayKkal;

      waterDaily.add(DailyIntake(day: label, amount: dayWater));
      nutritionDaily.add(DailyIntake(day: label, amount: dayKkal));

      totalWater += dayWater;
      totalKkal += dayKkal;
      if (i == 0) {
        todayWater = dayWater;
        todayKkal = dayKkal;
      }
    }

    final targetWaterWeek = dailyWaterTarget * 7;
    final targetKkalWeek = dailyKkalTarget * 7;

    final waterSummary = WaterSummary(
      totalMl: totalWater,
      targetMl: targetWaterWeek,
      percent: targetWaterWeek > 0
          ? math.min(100, ((totalWater / targetWaterWeek) * 100).round())
          : 0,
      daily: waterDaily,
      average: (totalWater / 7).round(),
      today: todayWater,
      targetDailyMl: dailyWaterTarget,
    );

    final nutritionSummary = NutritionSummary(
      totalKkal: totalKkal,
      targetKkal: targetKkalWeek,
      percent: targetKkalWeek > 0
          ? math.min(100, ((totalKkal / targetKkalWeek) * 100).round())
          : 0,
      daily: nutritionDaily,
      average: (totalKkal / 7).round(),
      today: todayKkal,
      targetDailyKkal: dailyKkalTarget,
    );

    final workoutSummary = base?.weekly.workout ??
        WorkoutSummary(
          totalMinutes: 0,
          targetMinutes: 75,
          percent: 0,
          daily: List.generate(7, (idx) {
            final day = today.subtract(Duration(days: 6 - idx));
            final label =
                idx == 6 ? 'H' : (_indonesianDays[day.weekday] ?? 'S');
            return DailyIntake(day: label, amount: 0);
          }),
          average: 0,
          today: 0,
          targetDailyMinutes: 25,
        );

    return ProgressSummaryModel(
      weekly: WeeklySummary(
        water: waterSummary,
        nutrition: nutritionSummary,
        workout: workoutSummary,
      ),
    );
  }

  Future<Map<String, dynamic>> _fetchRawFromApi() async {
    final uri = Uri.parse(_summaryUrl);
    final headers = await AuthService.instance.jsonHeadersWithAuth();

    final response = await http
        .get(uri, headers: headers)
        .timeout(const Duration(seconds: 15));

    final body = jsonDecode(response.body) as Map<String, dynamic>;

    if (response.statusCode == 200 && body['status'] == 'success') {
      return body['data'] as Map<String, dynamic>;
    }

    throw Exception(body['message'] ?? 'Gagal mengambil ringkasan progress');
  }

  void clearCache() => ApiCacheManager.instance.invalidate(_cacheKey);
}
