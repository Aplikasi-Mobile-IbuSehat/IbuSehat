import 'dart:math' as math;

/// Satu pembacaan GPS mentah.
class GpsFix {
  const GpsFix({
    required this.lat,
    required this.lng,
    required this.accuracy,
    required this.time,
    this.speed = -1,
    this.speedAccuracy = 0,
  });

  final double lat;
  final double lng;

  /// Radius akurasi (meter), dari sistem.
  final double accuracy;
  final DateTime time;

  /// Kecepatan dari sistem (m/s); negatif = tidak tersedia.
  final double speed;

  /// Akurasi kecepatan (m/s); 0 = tidak tersedia.
  final double speedAccuracy;
}

/// Parameter per jenis aktivitas.
class GpsFilterConfig {
  const GpsFilterConfig({
    required this.minMovingSpeed,
    required this.maxSpeed,
    required this.processNoise,
  });

  /// Kecepatan (m/s) minimum agar dianggap bergerak.
  final double minMovingSpeed;

  /// Kecepatan (m/s) maksimum yang masuk akal; di atas ini = lompatan GPS.
  final double maxSpeed;

  /// Seberapa cepat posisi boleh berubah dalam filter Kalman (m/s).
  final double processNoise;

  static const running = GpsFilterConfig(
    minMovingSpeed: 1.0,
    maxSpeed: 8,
    processNoise: 3.5,
  );
  static const walking = GpsFilterConfig(
    minMovingSpeed: 0.6,
    maxSpeed: 4,
    processNoise: 2,
  );
  static const cycling = GpsFilterConfig(
    minMovingSpeed: 1.5,
    maxSpeed: 22,
    processNoise: 8,
  );
}

/// Penyaring jejak GPS seperti aplikasi lari: menghaluskan getaran GPS,
/// mendeteksi kapan pengguna benar-benar diam, dan hanya menghitung jarak
/// saat bergerak. Tanpa ini, getaran GPS (3–15 m) saat berdiri diam ikut
/// terhitung sebagai jarak, langkah, dan pace, dan titik di peta "berjalan
/// sendiri".
///
/// Cara kerja:
///  1. Titik tidak akurat, basi, atau tidak urut dibuang.
///  2. Posisi dihaluskan dengan filter Kalman (bobot sesuai akurasi).
///  3. Status bergerak/diam memakai perpindahan bersih dalam ~10 detik
///     terakhir (getaran bolak-balik tidak menghasilkan perpindahan bersih)
///     dan kecepatan dari sistem, dengan histeresis agar tidak berkedip.
///  4. Jarak dihitung dari "jangkar" (titik terakhir yang dicatat) dan hanya
///     saat bergerak; waktu bergerak dipakai untuk pace (seperti auto-pause).
class GpsTrackFilter {
  GpsTrackFilter(this.config);

  GpsFilterConfig config;

  /// Titik dengan akurasi lebih buruk dari ini dibuang.
  static const double maxAccuracy = 25;

  /// Titik yang lebih tua dari ini (dibanding jam perangkat) dianggap basi.
  static const Duration maxAge = Duration(seconds: 15);

  static const Duration _window = Duration(seconds: 12);

  // Kalman
  double? _kLat;
  double? _kLng;
  double _variance = -1;
  DateTime? _kTime;

  final List<({double lat, double lng, DateTime t, double acc})> _history = [];

  int _movingVotes = 0;
  int _stillVotes = 0;

  /// Apakah pengguna sedang bergerak.
  bool moving = false;

  /// Jarak yang dihitung (meter).
  double distanceM = 0;

  /// Lama waktu bergerak (detik), untuk pace & kecepatan rata-rata.
  double movingSeconds = 0;

  ({double lat, double lng})? _anchor;
  DateTime? _anchorTime;
  DateTime? _lastAccepted;

  ({double lat, double lng})? _display;

  /// Posisi untuk ditampilkan di peta: halus saat bergerak, diam di tempat
  /// saat pengguna diam (tidak "berjalan sendiri").
  ({double lat, double lng})? get display => _display;

  /// Titik rute baru dari panggilan [add] terakhir (null bila tidak ada).
  ({double lat, double lng})? lastCommitted;

  /// Mulai sesi baru: jarak & waktu bergerak nol.
  void resetSession() {
    distanceM = 0;
    movingSeconds = 0;
    _anchor = null;
    _anchorTime = null;
    moving = false;
    _movingVotes = 0;
    _stillVotes = 0;
  }

  /// Titik awal rekaman (posisi halus saat tombol mulai ditekan) sebagai
  /// jangkar jarak pertama.
  void seedAnchor(double lat, double lng, DateTime time) {
    _anchor = (lat: lat, lng: lng);
    _anchorTime = time;
  }

  /// Setelah jeda: jangan hitung jarak yang ditempuh selama dijeda.
  void restartSegment() {
    _anchor = null;
    _anchorTime = null;
    moving = false;
    _movingVotes = 0;
    _stillVotes = 0;
    _history.clear();
  }

  /// Proses satu titik GPS. Mengembalikan true bila titik rute baru dicatat
  /// (lihat [lastCommitted]). [recording] false = hanya memperbarui tampilan.
  bool add(GpsFix f, {required bool recording, DateTime? now}) {
    lastCommitted = null;
    if (!f.lat.isFinite || !f.lng.isFinite) return false;
    if (f.accuracy <= 0 || f.accuracy > maxAccuracy) return false;
    final clock = now ?? DateTime.now();
    if (clock.difference(f.time) > maxAge) return false; // basi
    if (_lastAccepted != null && !f.time.isAfter(_lastAccepted!)) {
      return false; // tidak urut / duplikat
    }
    _lastAccepted = f.time;

    // 2. Haluskan (Kalman).
    final s = _kalman(f);

    // 3. Riwayat ~10 detik untuk perpindahan bersih.
    _history.add((lat: s.lat, lng: s.lng, t: f.time, acc: f.accuracy));
    while (_history.length > 2 &&
        f.time.difference(_history.first.t) > _window) {
      _history.removeAt(0);
    }

    final evidence = _movementEvidence(f);
    if (evidence) {
      _movingVotes++;
      _stillVotes = 0;
    } else {
      _stillVotes++;
      _movingVotes = 0;
    }
    final wasMoving = moving;
    if (!moving && _movingVotes >= 3) moving = true;
    if (moving && _stillVotes >= 4) moving = false;

    // Tampilan: diam = tetap di jangkar / posisi saat berhenti.
    if (moving || _display == null) {
      _display = s;
    } else if (wasMoving && !moving) {
      _display = s;
    }

    if (!recording) return false;

    // 4. Jarak dari jangkar.
    final anchor = _anchor;
    if (anchor == null) {
      _anchor = s;
      _anchorTime = f.time;
      lastCommitted = s;
      return true;
    }
    if (!moving) {
      return false; // diam: abaikan getaran, jangkar tidak bergeser
    }

    final d = _meters(anchor.lat, anchor.lng, s.lat, s.lng);
    final dt = f.time.difference(_anchorTime!).inMilliseconds / 1000;
    final minStep = math.max(4.0, f.accuracy * 0.4);
    if (d < minStep) return false;
    if (dt > 0 && d / dt > config.maxSpeed) {
      // Lompatan GPS: pindahkan jangkar tanpa menambah jarak.
      _anchor = s;
      _anchorTime = f.time;
      return false;
    }

    distanceM += d;
    // Waktu bergerak: selang antar titik yang dicatat (dibatasi agar celah
    // sinyal panjang tidak terhitung).
    movingSeconds += dt.clamp(0, 10).toDouble();
    _anchor = s;
    _anchorTime = f.time;
    lastCommitted = s;
    return true;
  }

  bool _movementEvidence(GpsFix f) {
    if (_history.length < 3) return false;
    final first = _history.first;
    final last = _history.last;
    final span = last.t.difference(first.t).inMilliseconds / 1000;
    if (span < 3) return false;

    final net = _meters(first.lat, first.lng, last.lat, last.lng);
    final avgAcc =
        _history.map((e) => e.acc).reduce((a, b) => a + b) / _history.length;
    final netSpeed = net / span;

    // Perpindahan bersih harus melampaui getaran GPS (bergantung akurasi).
    final noiseFloor = math.max(8.0, avgAcc * 1.4);
    final netOk = net >= noiseFloor && netSpeed >= config.minMovingSpeed * 0.7;

    // Kecepatan dari sistem, bila dapat dipercaya.
    final sysSpeed =
        f.speed >= 0 && (f.speedAccuracy <= 0 || f.speed > f.speedAccuracy)
        ? f.speed
        : null;

    if (sysSpeed != null) {
      return sysSpeed >= config.minMovingSpeed && net >= noiseFloor * 0.6;
    }
    return netOk;
  }

  ({double lat, double lng}) _kalman(GpsFix f) {
    final acc = math.max(1.0, f.accuracy);
    if (_variance < 0 || _kLat == null) {
      _kLat = f.lat;
      _kLng = f.lng;
      _variance = acc * acc;
      _kTime = f.time;
      return (lat: f.lat, lng: f.lng);
    }
    final dt = f.time.difference(_kTime!).inMilliseconds;
    if (dt > 0) {
      _variance += dt * config.processNoise * config.processNoise / 1000;
      _kTime = f.time;
    }
    final k = _variance / (_variance + acc * acc);
    _kLat = _kLat! + k * (f.lat - _kLat!);
    _kLng = _kLng! + k * (f.lng - _kLng!);
    _variance = (1 - k) * _variance;
    return (lat: _kLat!, lng: _kLng!);
  }

  /// Jarak dua koordinat (meter), rumus haversine.
  static double _meters(double lat1, double lng1, double lat2, double lng2) {
    const r = 6371000.0;
    final dLat = (lat2 - lat1) * math.pi / 180;
    final dLng = (lng2 - lng1) * math.pi / 180;
    final a =
        math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(lat1 * math.pi / 180) *
            math.cos(lat2 * math.pi / 180) *
            math.sin(dLng / 2) *
            math.sin(dLng / 2);
    return 2 * r * math.atan2(math.sqrt(a), math.sqrt(1 - a));
  }
}
