import 'dart:async';

import 'package:app_settings/app_settings.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:mobile/database/local_database.dart';
import 'package:mobile/models/supplement.dart';
import 'package:mobile/services/auth_service.dart';
import 'package:mobile/services/tracking_notifications.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

class ScheduledReminderRecord {
  final int id;
  final String title;
  final String body;
  final DateTime scheduledAt;
  final String payload;

  const ScheduledReminderRecord({
    required this.id,
    required this.title,
    required this.body,
    required this.scheduledAt,
    required this.payload,
  });
}

typedef ReminderScheduleHandler = Future<void> Function(
  ScheduledReminderRecord record,
);
typedef ReminderCancelHandler = Future<void> Function(int id);

/// Menjadwalkan pengingat suplemen harian secara lokal agar tetap berjalan saat offline.
class SupplementReminderService {
  SupplementReminderService._();

  static final SupplementReminderService instance =
      SupplementReminderService._();

  static const String channelId = 'supplement_reminder';
  static const String channelName = 'Pengingat Suplemen';
  static const String notificationTitle = 'Waktunya Minum Suplemen!';
  static const String _scheduledIdsKey = 'supplement_local_notif_ids';

  bool _initialized = false;
  bool _tzInitialized = false;

  @visibleForTesting
  ReminderScheduleHandler? testScheduleHandler;

  @visibleForTesting
  ReminderCancelHandler? testCancelHandler;

  FlutterLocalNotificationsPlugin get _plugin => TrackingNotifications.plugin;

  Future<void> init() async {
    _ensureTimeZoneInitialized();
    if (!_initialized) {
      _initialized = true;
      try {
        await TrackingNotifications.ensureInitialized();
        final android = _plugin.resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
        await android?.createNotificationChannel(
          const AndroidNotificationChannel(
            channelId,
            channelName,
            description: 'Notifikasi pengingat jadwal minum suplemen harian',
            importance: Importance.high,
            playSound: true,
          ),
        );
      } on MissingPluginException {
        // Headless test environment without native notification plugin.
      } catch (e) {
        debugPrint('SupplementReminderService.init error: $e');
      }
    }

    await syncRemindersForActiveUser();
  }

  void _ensureTimeZoneInitialized() {
    if (_tzInitialized) return;
    tz_data.initializeTimeZones();
    final offset = DateTime.now().timeZoneOffset;
    tz.Location? matched;

    if (offset == const Duration(hours: 7)) {
      matched = tz.getLocation('Asia/Jakarta');
    } else if (offset == const Duration(hours: 8)) {
      matched = tz.getLocation('Asia/Makassar');
    } else if (offset == const Duration(hours: 9)) {
      matched = tz.getLocation('Asia/Jayapura');
    } else if (offset == Duration.zero) {
      matched = tz.UTC;
    } else {
      final nowMs = DateTime.now().millisecondsSinceEpoch;
      for (final loc in tz.timeZoneDatabase.locations.values) {
        if (Duration(milliseconds: loc.timeZone(nowMs).offset) == offset) {
          matched = loc;
          break;
        }
      }
    }

    tz.setLocalLocation(matched ?? tz.getLocation('Asia/Jakarta'));
    _tzInitialized = true;
  }

  /// Menghitung ID notifikasi deterministik di luar rentang TrackingNotifications (9001).
  static int notificationIdForLocalId(String localId) {
    var hash = 0x811c9dc5;
    for (final codeUnit in localId.codeUnits) {
      hash ^= codeUnit;
      hash = (hash * 0x01000193) & 0x7fffffff;
    }
    return 10000 + (hash % 80000);
  }

  static String buildNotificationBody(String supplementName) {
    final trimmed = supplementName.trim();
    final label = trimmed.isEmpty ? 'suplemen Anda' : trimmed;
    return 'Jangan lupa minum $label sekarang.';
  }

  /// Menentukan waktu alarm berikutnya.
  /// Jika suplemen sudah diminum hari ini atau jam pengingat hari ini sudah lewat,
  /// jadwal dimulai besok pada jam yang sama dan berulang setiap hari.
  static DateTime computeNextTrigger({
    required TimeOfDay reminderTime,
    required bool isTaken,
    DateTime? updatedAt,
    DateTime? now,
  }) {
    final ref = now ?? DateTime.now();
    var candidate = DateTime(
      ref.year,
      ref.month,
      ref.day,
      reminderTime.hour,
      reminderTime.minute,
    );

    final takenToday = isTaken &&
        (updatedAt == null ||
            (updatedAt.year == ref.year &&
                updatedAt.month == ref.month &&
                updatedAt.day == ref.day));

    if (takenToday || !candidate.isAfter(ref)) {
      candidate = candidate.add(const Duration(days: 1));
    }

    return candidate;
  }

  Future<void> syncRemindersForActiveUser() async {
    final user = await AuthService.instance.currentUser;
    if (user == null) {
      await cancelAllReminders();
      return;
    }
    await syncRemindersForUser(user.effectiveId);
  }

  Future<void> syncRemindersForUser(int userId, {DateTime? now}) async {
    _ensureTimeZoneInitialized();
    final db = await LocalDatabase.instance.database;
    final rows = await db.query(
      'supplement_logs_local',
      where: 'user_id = ? AND is_deleted = 0',
      whereArgs: [userId],
    );

    final desiredIds = <int>{};

    for (final row in rows) {
      final localId = row['local_id']?.toString();
      if (localId == null || localId.isEmpty) continue;

      final reminderTime =
          Supplement.parseReminderTime(row['reminder_time']?.toString());
      if (reminderTime == null) continue;

      final notifId = notificationIdForLocalId(localId);
      desiredIds.add(notifId);

      final isTaken =
          row['is_taken'] == 1 || row['is_taken'] == true || row['is_taken'] == '1';
      final updatedAt = DateTime.tryParse(row['updated_at']?.toString() ?? '');
      final name = (row['nama_suplemen'] ?? '').toString();

      await _scheduleNotification(
        id: notifId,
        localId: localId,
        supplementName: name,
        reminderTime: reminderTime,
        isTaken: isTaken,
        updatedAt: updatedAt,
        now: now,
      );
    }

    final prefs = await SharedPreferences.getInstance();
    final previousRaw = prefs.getStringList(_scheduledIdsKey) ?? const <String>[];
    for (final rawId in previousRaw) {
      final parsed = int.tryParse(rawId);
      if (parsed != null && !desiredIds.contains(parsed)) {
        await _cancelById(parsed);
      }
    }

    await prefs.setStringList(
      _scheduledIdsKey,
      desiredIds.map((e) => e.toString()).toList(growable: false),
    );
  }

  Future<void> scheduleOrUpdateFromRow(
    Map<String, Object?> row, {
    DateTime? now,
  }) async {
    _ensureTimeZoneInitialized();
    final localId = row['local_id']?.toString();
    if (localId == null || localId.isEmpty) return;

    final notifId = notificationIdForLocalId(localId);
    final isDeleted = (row['is_deleted'] as num?)?.toInt() == 1;
    final reminderTime =
        Supplement.parseReminderTime(row['reminder_time']?.toString());

    if (isDeleted || reminderTime == null) {
      await cancelForLocalId(localId);
      return;
    }

    final isTaken =
        row['is_taken'] == 1 || row['is_taken'] == true || row['is_taken'] == '1';
    final updatedAt = DateTime.tryParse(row['updated_at']?.toString() ?? '');
    final name = (row['nama_suplemen'] ?? '').toString();

    await _scheduleNotification(
      id: notifId,
      localId: localId,
      supplementName: name,
      reminderTime: reminderTime,
      isTaken: isTaken,
      updatedAt: updatedAt,
      now: now,
    );

    final prefs = await SharedPreferences.getInstance();
    final ids = (prefs.getStringList(_scheduledIdsKey) ?? const <String>[])
        .toSet()
      ..add(notifId.toString());
    await prefs.setStringList(_scheduledIdsKey, ids.toList(growable: false));
  }

  Future<void> cancelForLocalId(String localId) async {
    if (localId.isEmpty) return;
    final notifId = notificationIdForLocalId(localId);
    await _cancelById(notifId);

    final prefs = await SharedPreferences.getInstance();
    final ids = (prefs.getStringList(_scheduledIdsKey) ?? const <String>[])
        .toSet()
      ..remove(notifId.toString());
    await prefs.setStringList(_scheduledIdsKey, ids.toList(growable: false));
  }

  Future<void> cancelAllReminders() async {
    final prefs = await SharedPreferences.getInstance();
    final previousRaw = prefs.getStringList(_scheduledIdsKey) ?? const <String>[];
    for (final rawId in previousRaw) {
      final parsed = int.tryParse(rawId);
      if (parsed != null) {
        await _cancelById(parsed);
      }
    }
    await prefs.remove(_scheduledIdsKey);
  }

  Future<void> _scheduleNotification({
    required int id,
    required String localId,
    required String supplementName,
    required TimeOfDay reminderTime,
    required bool isTaken,
    DateTime? updatedAt,
    DateTime? now,
  }) async {
    final nextTrigger = computeNextTrigger(
      reminderTime: reminderTime,
      isTaken: isTaken,
      updatedAt: updatedAt,
      now: now,
    );
    final body = buildNotificationBody(supplementName);
    final payload = 'supplement_reminder:$localId';

    if (testScheduleHandler != null) {
      await testScheduleHandler!(
        ScheduledReminderRecord(
          id: id,
          title: notificationTitle,
          body: body,
          scheduledAt: nextTrigger,
          payload: payload,
        ),
      );
      return;
    }

    if (!_initialized) return;

    try {
      final scheduledTz = tz.TZDateTime(
        tz.local,
        nextTrigger.year,
        nextTrigger.month,
        nextTrigger.day,
        nextTrigger.hour,
        nextTrigger.minute,
      );

      const details = NotificationDetails(
        android: AndroidNotificationDetails(
          channelId,
          channelName,
          channelDescription: 'Notifikasi pengingat jadwal minum suplemen harian',
          importance: Importance.high,
          priority: Priority.high,
          icon: '@mipmap/ic_launcher',
        ),
        iOS: DarwinNotificationDetails(
          presentAlert: true,
          presentBadge: true,
          presentSound: true,
        ),
      );

      try {
        await _plugin.zonedSchedule(
          id,
          notificationTitle,
          body,
          scheduledTz,
          details,
          androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
          matchDateTimeComponents: DateTimeComponents.time,
          payload: payload,
        );
      } on PlatformException {
        // Fallback ke inexact schedule jika izin exact alarm dibatasi OS.
        await _plugin.zonedSchedule(
          id,
          notificationTitle,
          body,
          scheduledTz,
          details,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          matchDateTimeComponents: DateTimeComponents.time,
          payload: payload,
        );
      }
    } on MissingPluginException {
      // Headless test environment without platform channel.
    } catch (e) {
      debugPrint('SupplementReminderService schedule error: $e');
    }
  }

  Future<void> _cancelById(int id) async {
    if (testCancelHandler != null) {
      await testCancelHandler!(id);
      return;
    }
    if (!_initialized) return;
    try {
      await _plugin.cancel(id);
    } on MissingPluginException {
      // Headless test environment without platform channel.
    } catch (e) {
      debugPrint('SupplementReminderService cancel error: $e');
    }
  }

  /// Memeriksa izin notifikasi sebelum menyimpan pengingat lokal.
  Future<bool> checkAndPromptPermission(BuildContext context) async {
    final status = await Permission.notification.status;
    if (status.isGranted) return true;

    if (!context.mounted) return false;

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? const Color(0xFF1E1E1E) : Colors.white;
    final textPrimary = isDark ? Colors.white : const Color(0xFF1A1A1A);
    final textSecondary =
        isDark ? Colors.grey.shade400 : Colors.grey.shade600;
    const brandAccent = Color(0xFF8B5CF6);

    final bool? shouldProceed = await showDialog<bool>(
      context: context,
      barrierDismissible: true,
      builder: (dialogCtx) => Dialog(
        backgroundColor: surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        elevation: 0,
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  color: brandAccent.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.notifications_active_rounded,
                  color: brandAccent,
                  size: 30,
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'Aktifkan Notifikasi?',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: textPrimary,
                  letterSpacing: -0.3,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'Pengingat memerlukan notifikasi agar dapat mengingatkan Anda. Aktifkan sekarang?',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14,
                  height: 1.5,
                  color: textSecondary,
                ),
              ),
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    child: TextButton(
                      onPressed: () => Navigator.pop(dialogCtx, false),
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: Text(
                        'Nanti',
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                          color: textSecondary,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () => Navigator.pop(dialogCtx, true),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: brandAccent,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: const Text(
                        'Aktifkan',
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );

    if (shouldProceed != true) return false;

    if (status.isDenied) {
      final iosPlugin = _plugin.resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin>();
      await iosPlugin?.requestPermissions(
        alert: true,
        badge: true,
        sound: true,
      );
      final reqResult = await Permission.notification.request();
      if (reqResult.isGranted) {
        return true;
      }
      if (reqResult.isPermanentlyDenied) {
        await AppSettings.openAppSettings(type: AppSettingsType.notification);
      }
      return false;
    } else {
      await AppSettings.openAppSettings(type: AppSettingsType.notification);
      return false;
    }
  }
}
