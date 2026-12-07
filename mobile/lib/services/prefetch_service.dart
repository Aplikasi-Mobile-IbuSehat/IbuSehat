import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:mobile/services/activity_service.dart';
import 'package:mobile/services/api_cache_manager.dart';
import 'package:mobile/services/auth_service.dart';
import 'package:mobile/services/sleep_service.dart';

/// Prefetch cerdas: menyiapkan data halaman yang paling mungkin dibuka
/// berikutnya saat Bunda berada di sebuah tab, sehingga halaman tujuan
/// langsung terisi dari cache (stale-while-revalidate) tanpa menunggu jaringan.
///
/// Prinsip:
///  - On-demand: hanya data tujuan yang relevan dengan tab aktif;
///  - bertahap: ditunda sebentar setelah tab tampil agar tidak berebut
///    jaringan/CPU dengan pemuatan layar yang sedang dilihat;
///  - tidak berulang: data yang sudah ada di cache dilewati.
class Prefetch {
  Prefetch._();

  static const String activityHistoryKey = 'activity_history_list';
  static const String sleepHistoryWeekKey = 'sleep_history_weekly';
  static const String healthProfileKey = 'user_health_profile';

  static final Set<String> _inFlight = {};

  /// Panggil saat sebuah tab bottom-nav dibuka.
  static void onTab(int index) {
    Future<void>.delayed(const Duration(milliseconds: 900), () {
      switch (index) {
        case 0: // Beranda → riwayat aktivitas (dari kartu mingguan)
        case 1: // Progress → riwayat aktivitas & riwayat tidur
          _warm(activityHistoryKey, ActivityService.fetchActivities);
          _warm(
            sleepHistoryWeekKey,
            () => SleepService().fetchHistory(period: 'weekly'),
          );
        case 4: // Pengaturan → Data Kesehatan & kalkulator BMI
          _warm(healthProfileKey, AuthService.instance.fetchProfile);
        default:
          break;
      }
    });
  }

  static Future<void> _warm(
    String key,
    Future<dynamic> Function() fetch,
  ) async {
    if (_inFlight.contains(key)) return;
    if (ApiCacheManager.instance.hasCachedSync(key)) return;
    _inFlight.add(key);
    try {
      final value = await fetch();
      ApiCacheManager.instance.set(key, value);
      if (!kReleaseMode) debugPrint('[PREFETCH] $key siap');
    } catch (_) {
      // Prefetch bersifat best-effort; kegagalan tidak perlu ditampilkan.
    } finally {
      _inFlight.remove(key);
    }
  }
}
