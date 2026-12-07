import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/services/gps_track_filter.dart';

/// Satu derajat lintang ≈ 111 320 m.
const _mPerDeg = 111320.0;

/// Getaran GPS acak di sekitar titik (meter), seperti sinyal nyata saat diam.
GpsFix _jitterFix(
  math.Random rnd,
  double lat,
  double lng,
  DateTime t, {
  double noise = 6,
  double acc = 8,
  bool withSpeed = true,
}) {
  final dx = (rnd.nextDouble() * 2 - 1) * noise;
  final dy = (rnd.nextDouble() * 2 - 1) * noise;
  return GpsFix(
    lat: lat + dy / _mPerDeg,
    lng: lng + dx / (_mPerDeg * math.cos(lat * math.pi / 180)),
    accuracy: acc + rnd.nextDouble() * 4,
    time: t,
    // Saat diam, sistem sering melaporkan kecepatan palsu 0–1,2 m/s.
    speed: withSpeed ? rnd.nextDouble() * 1.2 : -1,
    speedAccuracy: withSpeed ? 1.5 : 0,
  );
}

void main() {
  final start = DateTime(2026, 12, 7, 6);

  test('berdiri diam 5 menit: jarak hampir nol, tidak dianggap bergerak', () {
    for (var seed = 1; seed <= 20; seed++) {
      final rnd = math.Random(seed);
      final f = GpsTrackFilter(GpsFilterConfig.running);
      for (var i = 0; i < 300; i++) {
        final t = start.add(Duration(seconds: i));
        f.add(
          _jitterFix(rnd, 1.13, 104.05, t, noise: 8),
          recording: true,
          now: t,
        );
      }
      expect(f.distanceM, lessThan(15), reason: 'seed $seed');
      expect(f.movingSeconds, lessThan(10), reason: 'seed $seed');
    }
  });

  test('diam tanpa data kecepatan dari sistem: tetap hampir nol', () {
    final rnd = math.Random(7);
    final f = GpsTrackFilter(GpsFilterConfig.walking);
    for (var i = 0; i < 300; i++) {
      final t = start.add(Duration(seconds: i));
      f.add(
        _jitterFix(rnd, 1.13, 104.05, t, noise: 7, withSpeed: false),
        recording: true,
        now: t,
      );
    }
    expect(f.distanceM, lessThan(15));
  });

  test('berlari lurus 3 m/s selama 200 detik: jarak ≈ 600 m', () {
    final rnd = math.Random(11);
    final f = GpsTrackFilter(GpsFilterConfig.running);
    for (var i = 0; i < 200; i++) {
      final t = start.add(Duration(seconds: i));
      final north = 3.0 * i; // meter
      final fix = _jitterFix(
        rnd,
        1.13 + north / _mPerDeg,
        104.05,
        t,
        noise: 4,
        acc: 6,
      );
      f.add(
        GpsFix(
          lat: fix.lat,
          lng: fix.lng,
          accuracy: fix.accuracy,
          time: t,
          speed: 3 + (rnd.nextDouble() - 0.5),
          speedAccuracy: 0.5,
        ),
        recording: true,
        now: t,
      );
    }
    expect(f.distanceM, inInclusiveRange(510, 660));
    expect(f.movingSeconds, greaterThan(170));
  });

  test('berjalan 1,3 m/s lalu berhenti: jarak tidak bertambah saat berhenti', () {
    final rnd = math.Random(21);
    final f = GpsTrackFilter(GpsFilterConfig.walking);
    var north = 0.0;
    for (var i = 0; i < 120; i++) {
      final t = start.add(Duration(seconds: i));
      north = 1.3 * i;
      final fix = _jitterFix(
        rnd,
        1.13 + north / _mPerDeg,
        104.05,
        t,
        noise: 3,
        acc: 6,
        withSpeed: false,
      );
      f.add(fix, recording: true, now: t);
    }
    final walked = f.distanceM;
    expect(walked, inInclusiveRange(120, 175)); // ≈ 156 m

    // Berdiri diam 3 menit di titik akhir.
    for (var i = 120; i < 300; i++) {
      final t = start.add(Duration(seconds: i));
      f.add(
        _jitterFix(rnd, 1.13 + north / _mPerDeg, 104.05, t, noise: 7),
        recording: true,
        now: t,
      );
    }
    expect(f.distanceM - walked, lessThan(15));
    expect(f.moving, isFalse);
  });

  test('titik basi dan tidak akurat dibuang', () {
    final f = GpsTrackFilter(GpsFilterConfig.running);
    final now = start.add(const Duration(minutes: 10));
    // Posisi lama (mis. lokasi terakhir tersimpan, jauh dari sekarang).
    expect(
      f.add(
        GpsFix(lat: 1.0, lng: 104.0, accuracy: 5, time: start),
        recording: true,
        now: now,
      ),
      isFalse,
    );
    // Akurasi buruk.
    expect(
      f.add(
        GpsFix(lat: 1.13, lng: 104.05, accuracy: 60, time: now),
        recording: true,
        now: now,
      ),
      isFalse,
    );
    expect(f.distanceM, 0);
  });
}
