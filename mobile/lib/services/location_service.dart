import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart';

/// Hasil pengecekan lokasi sebelum tracking.
enum LocationAccess {
  /// Izin diberikan dan GPS menyala.
  granted,

  /// GPS / layanan lokasi perangkat mati.
  serviceOff,

  /// Pengguna menolak izin (masih bisa diminta lagi).
  denied,

  /// Ditolak permanen; hanya bisa diubah dari Pengaturan.
  deniedForever,
}

class LocationService {
  LocationService._();

  /// Minta izin lokasi lewat dialog sistem (Android/iOS) atau browser (web).
  ///
  /// Memakai Geolocator karena didukung di semua platform, termasuk web.
  static Future<LocationAccess> requestAccess() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      return LocationAccess.serviceOff;
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    switch (permission) {
      case LocationPermission.deniedForever:
        return LocationAccess.deniedForever;
      case LocationPermission.denied:
      case LocationPermission.unableToDetermine:
        return LocationAccess.denied;
      case LocationPermission.whileInUse:
      case LocationPermission.always:
        return LocationAccess.granted;
    }
  }

  /// Izin menampilkan notifikasi tracking di panel atas (Android 13+).
  /// Hanya notifikasi lokal di perangkat; tidak ada yang dikirim keluar.
  static Future<void> requestTrackingNotificationPermission() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await Permission.notification.request();
    } catch (e) {
      debugPrint('LocationService notification permission: $e');
    }
  }

  /// Haversine distance in kilometers.
  static double haversineKm(
    double lat1,
    double lon1,
    double lat2,
    double lon2,
  ) {
    const r = 6371.0;
    final dLat = _rad(lat2 - lat1);
    final dLon = _rad(lon2 - lon1);
    final a =
        math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(_rad(lat1)) *
            math.cos(_rad(lat2)) *
            math.sin(dLon / 2) *
            math.sin(dLon / 2);
    final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    return r * c;
  }

  static double _rad(double deg) => deg * math.pi / 180.0;
}
