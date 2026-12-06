import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// Notifikasi tetap di panel atas Android selama tracking berjalan
/// (waktu, jarak, langkah, pace). Hanya tampil di perangkat ini; tidak ada
/// yang dikirim ke server, email, atau layanan lain.
///
/// Memakai id & channel yang sama dengan layanan latar depan Geolocator,
/// sehingga notifikasi layanan itu diganti isinya (bukan dua notifikasi).
class TrackingNotifications {
  TrackingNotifications._();

  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  static GlobalKey<NavigatorState>? _navigatorKey;

  /// Sama dengan `ONGOING_NOTIFICATION_ID` di GeolocatorLocationService.
  static const int notificationId = 75415;

  /// Sama dengan `CHANNEL_ID` di GeolocatorLocationService.
  static const String channelId = 'geolocator_channel_01';
  static const String channelName = 'Pelacakan aktivitas';
  static const String payloadOpenTracking = 'open_tracking';

  /// True selama halaman tracking terbuka; ketukan notifikasi lalu cukup
  /// membuka aplikasi tanpa membuat halaman tracking baru.
  static bool screenActive = false;

  static bool get _supported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  /// Dipakai juga oleh pengingat suplemen (satu plugin untuk seluruh app).
  static FlutterLocalNotificationsPlugin get plugin => _plugin;

  static bool _initialized = false;

  /// Menginisialisasi plugin sekali saja; aman dipanggil berulang.
  static Future<void> ensureInitialized() async {
    if (_initialized || !_supported) return;

    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    // Jangan minta izin notifikasi saat aplikasi dibuka; izin diminta
    // hanya ketika tracking dimulai.
    const darwinInit = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );
    const initSettings = InitializationSettings(
      android: androidInit,
      iOS: darwinInit,
    );

    await _plugin.initialize(
      initSettings,
      onDidReceiveNotificationResponse: _onNotificationResponse,
    );
    _initialized = true;
  }

  static Future<void> init(GlobalKey<NavigatorState> navigatorKey) async {
    _navigatorKey = navigatorKey;
    if (!_supported) return;

    await ensureInitialized();

    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    await android?.createNotificationChannel(
      const AndroidNotificationChannel(
        channelId,
        channelName,
        description: 'Statistik saat melacak lari, jalan, atau bersepeda',
        importance: Importance.low,
        playSound: false,
        enableVibration: false,
        showBadge: false,
      ),
    );
  }

  static void _onNotificationResponse(NotificationResponse response) {
    if (response.payload != payloadOpenTracking) return;
    if (screenActive) return; // halaman tracking sudah terbuka
    _navigatorKey?.currentState?.pushNamed<void>('/tracking');
  }

  /// Tampilkan / perbarui notifikasi tracking.
  ///
  /// [elapsed] dipakai agar jam di notifikasi terus berjalan sendiri
  /// (chronometer) saat [running] true, juga ketika layar mati.
  static Future<void> showOrUpdate({
    required String title,
    required String body,
    required Duration elapsed,
    required bool running,
  }) async {
    if (!_supported) return;
    final android = AndroidNotificationDetails(
      channelId,
      channelName,
      channelDescription: 'Statistik saat melacak lari, jalan, atau bersepeda',
      importance: Importance.low,
      priority: Priority.low,
      ongoing: true,
      autoCancel: false,
      onlyAlertOnce: true,
      playSound: false,
      enableVibration: false,
      category: AndroidNotificationCategory.progress,
      visibility: NotificationVisibility.public,
      showWhen: true,
      when: DateTime.now().millisecondsSinceEpoch - elapsed.inMilliseconds,
      usesChronometer: running,
      styleInformation: BigTextStyleInformation(body),
    );
    const darwin = DarwinNotificationDetails(
      presentSound: false,
      presentBadge: false,
    );

    try {
      await _plugin.show(
        notificationId,
        title,
        body,
        NotificationDetails(android: android, iOS: darwin),
        payload: payloadOpenTracking,
      );
    } catch (e) {
      debugPrint('TrackingNotifications.showOrUpdate: $e');
    }
  }

  static Future<void> cancel() async {
    if (!_supported) return;
    try {
      await _plugin.cancel(notificationId);
    } catch (e) {
      debugPrint('TrackingNotifications.cancel: $e');
    }
  }

  /// If the app was opened by tapping the tracking notification (cold start).
  static Future<NotificationAppLaunchDetails?> getLaunchDetails() async {
    if (!_supported) return null;
    return _plugin.getNotificationAppLaunchDetails();
  }
}
