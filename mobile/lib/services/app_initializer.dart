import 'dart:async';

import 'package:intl/date_symbol_data_local.dart';
import 'package:mobile/database/local_database.dart';
import 'package:mobile/repositories/catalog_repository.dart';
import 'package:mobile/repositories/chatbot_faq_repository.dart';
import 'package:mobile/services/api_cache_manager.dart';
import 'package:mobile/services/auth_service.dart';
import 'package:mobile/services/supplement_reminder_service.dart';
import 'package:mobile/services/sync_service.dart';
import 'package:mobile/theme/app_theme.dart';

enum InitialRoute { login, onboarding, home }

class AppInitializer {
  static Future<InitialRoute> initialize() {
    final completer = Completer<InitialRoute>();

    final timeoutTimer = Timer(const Duration(seconds: 15), () {
      if (!completer.isCompleted) {
        completer.completeError(
          TimeoutException(
            'Koneksi lambat. Gagal menyiapkan aplikasi dalam 15 detik.',
          ),
        );
      }
    });

    _performInitialization().then((result) {
      if (!completer.isCompleted) completer.complete(result);
    }).catchError((Object e) {
      if (!completer.isCompleted) completer.completeError(e);
    }).whenComplete(() {
      timeoutTimer.cancel();
    });

    return completer.future;
  }

  static Future<InitialRoute> _performInitialization() async {
    await Future.wait([
      LocalDatabase.instance.database.then(
        (_) => ChatbotFaqRepository.instance.ensureSeeded(),
      ),
      SyncService.instance.init(),
      initializeDateFormatting('id', null),
      appThemeController.load(),
    ]);

    final loggedIn = await AuthService.instance.isLoggedIn;
    if (!loggedIn) {
      unawaited(_syncCatalogInBackground());
      return InitialRoute.login;
    }

    final cachedUser = await AuthService.instance.currentUser;
    if (cachedUser != null) {
      unawaited(
        SupplementReminderService.instance
            .syncRemindersForUser(cachedUser.effectiveId),
      );
      unawaited(_syncSessionInBackground());
      final onboardingDone = await AuthService.instance.isOnboardingDone;
      return onboardingDone ? InitialRoute.home : InitialRoute.onboarding;
    }

    final serverReachable =
        await ConnectivityService.instance.checkServerReachable();
    if (serverReachable) {
      unawaited(CatalogRepository.instance.syncCatalogs());
      try {
        await AuthService.instance
            .syncUserFromApi()
            .timeout(const Duration(seconds: 5));
      } catch (_) {
        // Lanjutkan dengan sesi lokal bila sinkronisasi profil melewati batas waktu.
      }
      unawaited(SupplementReminderService.instance.syncRemindersForActiveUser());
      unawaited(SyncService.instance.onSessionStarted());
    } else {
      unawaited(ConnectivityService.instance.reportFailure());
    }

    final onboardingDone = await AuthService.instance.isOnboardingDone;
    return onboardingDone ? InitialRoute.home : InitialRoute.onboarding;
  }

  static Future<void> _syncCatalogInBackground() async {
    final serverReachable =
        await ConnectivityService.instance.checkServerReachable();
    if (serverReachable) {
      await CatalogRepository.instance.syncCatalogs();
    } else {
      await ConnectivityService.instance.reportFailure();
    }
  }

  static Future<void> _syncSessionInBackground() async {
    final serverReachable =
        await ConnectivityService.instance.checkServerReachable();
    if (!serverReachable) {
      await ConnectivityService.instance.reportFailure();
      return;
    }

    unawaited(CatalogRepository.instance.syncCatalogs());
    try {
      await AuthService.instance
          .syncUserFromApi()
          .timeout(const Duration(seconds: 5));
    } catch (_) {}
    unawaited(SyncService.instance.onSessionStarted());
  }
}
