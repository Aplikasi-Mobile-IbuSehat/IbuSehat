import 'package:flutter/foundation.dart';
import 'package:mobile/models/sleep_weekly_summary_model.dart';
import 'package:mobile/services/api_cache_manager.dart';
import 'package:mobile/services/sleep_service.dart';

/// Provider untuk mengelola state data tidur mingguan
/// Digunakan untuk sinkronisasi data antara halaman input dan Beranda
class SleepProvider with ChangeNotifier {
  static const String _cacheKey = 'sleep_weekly_summary';
  final SleepService _sleepService;

  SleepProvider({SleepService? sleepService})
      : _sleepService = sleepService ?? SleepService() {
    final cached = ApiCacheManager.instance.getCachedSync(_cacheKey);
    if (cached is SleepWeeklySummaryModel) {
      _weeklySummary = cached;
    }
  }

  SleepWeeklySummaryModel? _weeklySummary;
  bool _isLoading = false;
  String? _errorMessage;
  Future<void>? _activeFetch;

  SleepWeeklySummaryModel? get weeklySummary => _weeklySummary;
  bool get isLoading => _isLoading && _weeklySummary == null;
  String? get errorMessage => _errorMessage;
  bool get hasData => _weeklySummary?.hasData ?? false;

  /// Mengambil data ringkasan tidur mingguan dari API (dengan deduplikasi & fallback cache)
  Future<void> fetchWeeklySummary({bool forceRefresh = false}) {
    if (_activeFetch != null && !forceRefresh) {
      return _activeFetch!;
    }
    final future = _doFetch(forceRefresh: forceRefresh);
    _activeFetch = future;
    return future.whenComplete(() {
      if (identical(_activeFetch, future)) {
        _activeFetch = null;
      }
    });
  }

  Future<void> _doFetch({required bool forceRefresh}) async {
    if (_weeklySummary == null) {
      _isLoading = true;
      _errorMessage = null;
      notifyListeners();
    }

    try {
      debugPrint('=== SleepProvider: Fetch dimulai...');
      final result = await ApiCacheManager.instance.getOrFetch(
        _cacheKey,
        () => _sleepService.fetchWeeklySummary(),
        forceRefresh: forceRefresh,
      );
      if (result is SleepWeeklySummaryModel) {
        _weeklySummary = result;
      }
      _errorMessage = null;
      debugPrint(
        '=== SleepProvider: Fetch berhasil, hasData=${_weeklySummary?.hasData}',
      );
    } on SleepServiceException catch (e) {
      if (_weeklySummary == null) {
        _errorMessage = e.message;
      }
      debugPrint(
        '=== SleepProvider: Error fetch gagal (SleepServiceException): ${e.message}',
      );
    } catch (e, st) {
      if (_weeklySummary == null) {
        _errorMessage = 'Gagal memuat data tidur';
      }
      debugPrint('=== SleepProvider: Error fetch gagal: $e\n$st');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Reset data (untuk logout atau clear cache)
  void clear() {
    _weeklySummary = null;
    _isLoading = false;
    _errorMessage = null;
    ApiCacheManager.instance.invalidate(_cacheKey);
    notifyListeners();
  }

  /// Konversi durasi string (format "Xj Ym") ke total jam desimal
  /// Contoh: "7j 30m" -> 7.5 jam
  double getTotalHoursFromDuration(String? duration) {
    if (duration == null || duration.isEmpty || duration == '-') return 0.0;

    try {
      final parts = duration.split(' ');
      if (parts.length != 2) return 0.0;

      final hours = int.tryParse(parts[0].replaceAll('j', '')) ?? 0;
      final minutes = int.tryParse(parts[1].replaceAll('m', '')) ?? 0;

      return hours + (minutes / 60.0);
    } catch (e) {
      debugPrint('=== SleepProvider: Error parsing duration "$duration": $e');
      return 0.0;
    }
  }

  /// Mendapatkan total jam tidur mingguan
  double get weeklyTotalHours {
    if (!hasData) return 0.0;

    final totalHours = _weeklySummary?.totalHours;

    if (totalHours != null && totalHours > 0) {
      return totalHours;
    }

    final chart = _weeklySummary?.chart ?? [];
    double totalFromChart = 0.0;

    for (final day in chart) {
      if (day.durationMinutes > 0) {
        totalFromChart += day.durationMinutes / 60.0;
      }
    }

    return totalFromChart;
  }

  /// Mendapatkan persentase progress terhadap target 49 jam per minggu
  int get weeklyProgressPercent {
    const targetHours = 49.0;
    final total = weeklyTotalHours;

    if (total <= 0) return 0;

    final percent = (total / targetHours * 100).round();
    return percent.clamp(0, 100);
  }
}
