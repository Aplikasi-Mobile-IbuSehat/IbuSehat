import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:intl/intl.dart';
import 'package:latlong2/latlong.dart';
import 'package:mobile/models/recording_session_result.dart';
import 'package:mobile/screens/activity_summary_screen.dart';
import 'package:mobile/services/gps_track_filter.dart';
import 'package:mobile/services/location_service.dart';
import 'package:mobile/services/tracking_notifications.dart';
import 'package:mobile/theme/app_colors.dart';
import 'package:mobile/utils/map_tiles.dart';
import 'package:mobile/widgets/custom_toast.dart';
import 'package:mobile/widgets/stats_panel.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

/// Akurasi (meter) yang dianggap "tepat": titik rute dicatat bila sebaik ini.
const double _kGoodAccuracyMeters = 20;

/// Posisi lebih tua dari ini (mis. lokasi terakhir tersimpan) tidak dipakai
/// sebagai titik awal rekaman.
const Duration _kMaxFixAge = Duration(seconds: 15);

const _orange = AppPalette.orange;
const _panel = Color(0xFF0F172A);

/// Mode aktivitas: label, tipe API, ikon, langkah per meter, kcal per km,
/// dan kecepatan maksimum masuk akal (m/s) untuk menolak lompatan GPS.
typedef _Mode = ({
  String label,
  String api,
  IconData icon,
  double stride,
  double kcalPerKm,
  double maxSpeed,
});

const List<_Mode> _modes = [
  (
    label: 'Berlari',
    api: 'running',
    icon: Icons.directions_run_rounded,
    stride: 1.0,
    kcalPerKm: 60,
    maxSpeed: 8,
  ),
  (
    label: 'Berjalan',
    api: 'walking',
    icon: Icons.directions_walk_rounded,
    stride: 0.72,
    kcalPerKm: 45,
    maxSpeed: 4,
  ),
  (
    label: 'Bersepeda',
    api: 'cycling',
    icon: Icons.directions_bike_rounded,
    stride: 0,
    kcalPerKm: 25,
    maxSpeed: 22,
  ),
];

/// Tracking lari / jalan / sepeda ala Strava: peta OpenStreetMap, lokasi dari
/// GPS perangkat (Android memakai Google Fused Location), dan tetap merekam
/// saat layar mati lewat layanan latar depan + notifikasi tetap.
class TrackingScreen extends StatefulWidget {
  const TrackingScreen({super.key});

  @override
  State<TrackingScreen> createState() => _TrackingScreenState();
}

class _TrackingScreenState extends State<TrackingScreen> {
  final MapController _mapController = MapController();
  bool _mapReady = false;

  /// Peta mengikuti posisi; mati bila pengguna menggeser peta.
  bool _follow = true;

  LocationAccess? _access;
  String? _locationError;

  Position? _fix;

  /// Posisi yang ditampilkan: dihaluskan saringan GPS dan diam di tempat saat
  /// pengguna berhenti (tidak "bergerak sendiri" karena getaran GPS).
  LatLng? get _here {
    final d = _gps.display;
    if (d != null) return LatLng(d.lat, d.lng);
    return _fix == null ? null : LatLng(_fix!.latitude, _fix!.longitude);
  }

  /// Saringan jejak GPS: jarak hanya dihitung saat benar-benar bergerak.
  final GpsTrackFilter _gps = GpsTrackFilter(GpsFilterConfig.running);

  static GpsFilterConfig _configFor(String api) => switch (api) {
    'walking' => GpsFilterConfig.walking,
    'cycling' => GpsFilterConfig.cycling,
    _ => GpsFilterConfig.running,
  };

  StreamSubscription<Position>? _sub;
  bool _subInBackgroundMode = false;

  final List<LatLng> _route = [];
  double get _distanceM => _gps.distanceM;

  int _modeIndex = 0;
  _Mode get _mode => _modes[_modeIndex];

  bool _hasStarted = false;
  bool _recording = false;
  DateTime? _sessionStart;
  DateTime? _segmentStart;
  int _completedSeconds = 0;

  Timer? _uiTicker;
  Timer? _notifTicker;
  Timer? _retryTimer;

  static const _fallbackCenter = LatLng(1.1301, 104.0529); // Batam
  static const _followZoom = 17.0;

  // ── Waktu & statistik ────────────────────────────────────────

  int get _elapsedSeconds {
    var sec = _completedSeconds;
    if (_recording && _segmentStart != null) {
      sec += DateTime.now().difference(_segmentStart!).inSeconds;
    }
    return sec;
  }

  double get _distanceKm => _distanceM / 1000;

  int get _steps => _mode.stride <= 0 ? 0 : (_distanceM / _mode.stride).round();

  int get _calories => (_distanceKm * _mode.kcalPerKm).round();

  String _timeText() {
    final t = _elapsedSeconds;
    final h = t ~/ 3600;
    final m = (t % 3600) ~/ 60;
    final s = t % 60;
    final mm = m.toString().padLeft(2, '0');
    final ss = s.toString().padLeft(2, '0');
    return h > 0 ? '$h:$mm:$ss' : '$mm:$ss';
  }

  String _distanceText() {
    final f = NumberFormat.decimalPattern('id_ID')
      ..minimumFractionDigits = 2
      ..maximumFractionDigits = 2;
    return f.format(_distanceKm);
  }

  String _paceText() {
    // Pace dari waktu BERGERAK (bukan waktu total), dan baru tampil setelah
    // 50 m agar tidak melonjak di awal.
    final moving = _gps.movingSeconds;
    if (_distanceKm < 0.05 || moving <= 0) return '--:--';
    final pace = (moving / 60.0) / _distanceKm;
    if (pace > 99) return '--:--';
    final pm = pace.floor();
    final ps = ((pace - pm) * 60).round().clamp(0, 59);
    return '$pm:${ps.toString().padLeft(2, '0')}';
  }

  String _speedText() {
    final moving = _gps.movingSeconds;
    if (moving <= 0) return '0,0';
    final kmh = _distanceKm / (moving / 3600);
    return NumberFormat('0.0', 'id_ID').format(kmh);
  }

  String _stepsText() => NumberFormat.decimalPattern('id_ID').format(_steps);

  // ── Siklus hidup ─────────────────────────────────────────────

  @override
  void initState() {
    super.initState();
    TrackingNotifications.screenActive = true;
    WidgetsBinding.instance.addPostFrameCallback((_) => _prepareLocation());
  }

  @override
  void dispose() {
    TrackingNotifications.screenActive = false;
    _uiTicker?.cancel();
    _notifTicker?.cancel();
    _retryTimer?.cancel();
    unawaited(_sub?.cancel());
    unawaited(TrackingNotifications.cancel());
    unawaited(WakelockPlus.disable().catchError((_) {}));
    _mapController.dispose();
    super.dispose();
  }

  // ── Lokasi ───────────────────────────────────────────────────

  /// Minta izin (dialog sistem / browser), lalu mulai membaca GPS.
  Future<void> _prepareLocation() async {
    setState(() {
      _access = null;
      _locationError = null;
    });

    LocationAccess access;
    try {
      access = await LocationService.requestAccess();
    } catch (e) {
      debugPrint('TrackingScreen.requestAccess: $e');
      access = LocationAccess.denied;
    }
    if (!mounted) return;
    setState(() {
      _access = access;
      _locationError = switch (access) {
        LocationAccess.granted => null,
        LocationAccess.serviceOff => 'GPS mati. Ketuk untuk menyalakan',
        LocationAccess.denied => 'Izin lokasi ditolak. Ketuk untuk izinkan',
        LocationAccess.deniedForever =>
          'Izin lokasi diblokir. Ketuk untuk buka pengaturan',
      };
    });
    if (access != LocationAccess.granted) return;

    // Posisi terakhir yang tersimpan muncul lebih dulu (tidak ada di web).
    if (!kIsWeb) {
      try {
        final last = await Geolocator.getLastKnownPosition();
        if (last != null && mounted && _fix == null) _onPosition(last);
      } catch (e) {
        debugPrint('TrackingScreen.lastKnown: $e');
      }
    }

    await _listen(background: _hasStarted);

    // Satu pembacaan langsung agar tidak menunggu event stream pertama.
    try {
      final now = await Geolocator.getCurrentPosition(
        locationSettings: _settings(background: false),
      ).timeout(const Duration(seconds: 20));
      if (mounted) _onPosition(now);
    } catch (e) {
      debugPrint('TrackingScreen.currentPosition: $e');
      if (mounted && _fix == null) {
        setState(
          () => _locationError =
              'Lokasi belum ditemukan. Pastikan GPS aktif lalu ketuk untuk coba lagi',
        );
      }
    }
  }

  Future<void> _onSignalTap() async {
    if (_access == LocationAccess.deniedForever) {
      await Geolocator.openAppSettings();
    } else if (_access == LocationAccess.serviceOff && !kIsWeb) {
      await Geolocator.openLocationSettings();
    }
    await _prepareLocation();
  }

  LocationSettings _settings({required bool background}) {
    if (kIsWeb) {
      return WebSettings(
        accuracy: LocationAccuracy.best,
        maximumAge: Duration.zero,
      );
    }
    if (defaultTargetPlatform == TargetPlatform.android) {
      return AndroidSettings(
        accuracy: LocationAccuracy.bestForNavigation,
        distanceFilter: 0,
        intervalDuration: const Duration(seconds: 1),
        // Layanan latar depan: tracking tetap jalan saat layar mati.
        foregroundNotificationConfig: background
            ? const ForegroundNotificationConfig(
                notificationTitle: 'IbuSehat sedang melacak aktivitas',
                notificationText: 'Waktu, jarak, dan langkah diperbarui…',
                notificationChannelName: TrackingNotifications.channelName,
                setOngoing: true,
                enableWakeLock: true,
              )
            : null,
      );
    }
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      return AppleSettings(
        accuracy: LocationAccuracy.bestForNavigation,
        activityType: ActivityType.fitness,
        distanceFilter: 0,
        pauseLocationUpdatesAutomatically: false,
        allowBackgroundLocationUpdates: background,
        showBackgroundLocationIndicator: background,
      );
    }
    return const LocationSettings(accuracy: LocationAccuracy.best);
  }

  /// Mulai (ulang) aliran posisi. [background] menyalakan layanan latar
  /// depan agar GPS tetap terbaca saat aplikasi tidak terlihat.
  Future<void> _listen({required bool background}) async {
    if (_sub != null && _subInBackgroundMode == background) return;
    await _sub?.cancel();
    _subInBackgroundMode = background;
    _sub =
        Geolocator.getPositionStream(
          locationSettings: _settings(background: background),
        ).listen(
          _onPosition,
          onError: (Object e) {
            debugPrint('TrackingScreen position stream: $e');
            if (!mounted) return;
            setState(
              () =>
                  _locationError = 'Sinyal lokasi terputus, menyambung ulang…',
            );
            // Sambung ulang otomatis (mis. sinyal hilang sebentar di gedung).
            final wasBackground = _subInBackgroundMode;
            unawaited(_sub?.cancel());
            _sub = null;
            _retryTimer?.cancel();
            _retryTimer = Timer(const Duration(seconds: 3), () {
              if (mounted && _access == LocationAccess.granted) {
                _listen(background: wasBackground);
              }
            });
          },
        );
  }

  void _onPosition(Position p) {
    if (!mounted || !p.latitude.isFinite || !p.longitude.isFinite) return;
    final first = _fix == null;
    setState(() {
      _fix = p;
      _locationError = null;
      final committed = _gps.add(
        GpsFix(
          lat: p.latitude,
          lng: p.longitude,
          accuracy: p.accuracy,
          time: p.timestamp,
          speed: p.speed,
          speedAccuracy: p.speedAccuracy,
        ),
        recording: _recording,
      );
      final c = _gps.lastCommitted;
      if (_recording && committed && c != null) {
        _route.add(LatLng(c.lat, c.lng));
      }
    });
    final here = _here;
    if (here == null) return;
    // Lokasi pertama: dekatkan peta ke posisi pengguna.
    if (first) {
      _moveMap(here, zoom: _followZoom);
    } else if (_follow) {
      _moveMap(here);
    }
  }

  /// Umur titik GPS (untuk menolak lokasi lama tersimpan).
  bool get _fixIsFresh =>
      _fix != null && DateTime.now().difference(_fix!.timestamp) <= _kMaxFixAge;

  void _moveMap(LatLng center, {double? zoom}) {
    if (!_mapReady) return;
    try {
      _mapController.move(center, zoom ?? _mapController.camera.zoom);
    } catch (e) {
      debugPrint('TrackingScreen._moveMap: $e');
    }
  }

  void _recenter() {
    final here = _here;
    setState(() => _follow = true);
    if (here != null) _moveMap(here, zoom: _followZoom);
  }

  GpsSignal get _signal {
    if (_locationError != null && _fix == null) return GpsSignal.error;
    if (_access != LocationAccess.granted && _access != null) {
      return GpsSignal.error;
    }
    if (_fix == null) return GpsSignal.searching;
    return _fix!.accuracy <= _kGoodAccuracyMeters
        ? GpsSignal.good
        : GpsSignal.weak;
  }

  String get _signalText {
    final acc = _fix == null ? null : '±${_fix!.accuracy.round()} m';
    return switch (_signal) {
      GpsSignal.error => _locationError ?? 'Lokasi tidak tersedia',
      GpsSignal.searching =>
        _access == null ? 'Meminta izin lokasi…' : 'Mencari sinyal GPS…',
      GpsSignal.weak => 'Sinyal GPS lemah ($acc) · tunggu sebentar',
      GpsSignal.good =>
        _recording && !_gps.moving
            ? 'Berhenti · jarak tidak bertambah'
            : 'GPS akurat ($acc) · siap',
    };
  }

  // ── Rekam ────────────────────────────────────────────────────

  Future<void> _onPlayPause() async {
    if (!_hasStarted) {
      await _start();
    } else if (_recording) {
      _pause();
    } else {
      _resume();
    }
  }

  Future<void> _start() async {
    if (_fix == null || !_fixIsFresh) {
      _snack('Menunggu sinyal GPS…');
      if (_access != LocationAccess.granted) await _prepareLocation();
      return;
    }
    // Agar titik awal tepat sasaran, sarankan menunggu sinyal akurat.
    if (_fix!.accuracy > _kGoodAccuracyMeters) {
      final go = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Sinyal GPS masih lemah'),
          content: Text(
            'Akurasi saat ini ±${_fix!.accuracy.round()} m. Tunggu beberapa '
            'detik di area terbuka agar rute dan jarak lebih tepat.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Tunggu'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: FilledButton.styleFrom(backgroundColor: _orange),
              child: const Text('Mulai saja'),
            ),
          ],
        ),
      );
      if (go != true || !mounted) return;
    }

    await LocationService.requestTrackingNotificationPermission();
    if (!mounted) return;

    setState(() {
      _hasStarted = true;
      _recording = true;
      _sessionStart = DateTime.now();
      _segmentStart = DateTime.now();
      _completedSeconds = 0;
      _gps.config = _configFor(_mode.api);
      _gps.resetSession();
      _route.clear();
      _follow = true;
      // Titik awal: posisi halus saat ini (bukan lokasi lama tersimpan).
      final startAt = _here;
      if (startAt != null) {
        _route.add(startAt);
        _gps.seedAnchor(startAt.latitude, startAt.longitude, _fix!.timestamp);
      }
    });

    unawaited(WakelockPlus.enable().catchError((_) {}));
    await _listen(background: true);
    _startTickers();
    unawaited(_updateNotification());
  }

  void _pause() {
    setState(() {
      if (_segmentStart != null) {
        _completedSeconds += DateTime.now()
            .difference(_segmentStart!)
            .inSeconds;
      }
      _segmentStart = null;
      _recording = false;
    });
    unawaited(_updateNotification());
  }

  void _resume() {
    setState(() {
      _recording = true;
      _segmentStart = DateTime.now();
      // Jangan menghitung jarak selama jeda.
      _gps.restartSegment();
    });
    unawaited(_updateNotification());
  }

  void _startTickers() {
    _uiTicker?.cancel();
    _uiTicker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && _recording) setState(() {});
    });
    _notifTicker?.cancel();
    _notifTicker = Timer.periodic(
      const Duration(seconds: 5),
      (_) => _updateNotification(),
    );
  }

  Future<void> _updateNotification() async {
    if (!_hasStarted) return;
    final parts = <String>[
      '⏱ ${_timeText()}',
      '📍 ${_distanceText()} km',
      if (_mode.stride > 0) '👣 ${_stepsText()} langkah',
      if (_mode.stride > 0)
        '⚡ ${_paceText()} /km'
      else
        '🚴 ${_speedText()} km/j',
    ];
    await TrackingNotifications.showOrUpdate(
      title: _recording
          ? 'IbuSehat · ${_mode.label}'
          : 'IbuSehat · ${_mode.label} (dijeda)',
      body: parts.join('  ·  '),
      elapsed: Duration(seconds: _elapsedSeconds),
      running: _recording,
    );
  }

  Future<void> _stopEverything() async {
    _uiTicker?.cancel();
    _notifTicker?.cancel();
    await _sub?.cancel();
    _sub = null;
    await TrackingNotifications.cancel();
    try {
      await WakelockPlus.disable();
    } catch (_) {}
  }

  Future<void> _confirmFinish() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Akhiri sesi?'),
        content: Text(
          'Waktu ${_timeText()} · jarak ${_distanceText()} km. '
          'Sesi akan diakhiri dan ringkasannya ditampilkan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Lanjutkan'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: Colors.red.shade700),
            child: const Text('Selesai'),
          ),
        ],
      ),
    );
    if (ok == true) await _finish();
  }

  Future<void> _finish() async {
    if (_recording && _segmentStart != null) {
      _completedSeconds += DateTime.now().difference(_segmentStart!).inSeconds;
      _segmentStart = null;
      _recording = false;
    }
    await _stopEverything();

    // Pastikan rute punya titik terakhir (posisi saat selesai).
    final end = _here;
    if (end != null && (_route.isEmpty || _route.last != end)) {
      _route.add(end);
    }

    final ended = DateTime.now();
    final pace = _paceText();
    final result = RecordingSessionResult(
      apiType: _mode.api,
      route: List<LatLng>.from(_route),
      durationSeconds: _completedSeconds,
      distanceKm: _distanceKm,
      calories: _calories,
      startedAt: _sessionStart ?? ended,
      endedAt: ended,
      paceDisplay: pace == '--:--' ? '0:00' : pace,
    );

    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => ActivitySummaryScreen(session: result),
      ),
    );
  }

  /// Keluar saat sesi berjalan: tanyakan dulu agar sesi tidak hilang.
  Future<void> _onBack() async {
    if (!_hasStarted) {
      Navigator.of(context).pop();
      return;
    }
    final leave = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Keluar dari tracking?'),
        content: const Text(
          'Sesi yang sedang berjalan belum disimpan. Akhiri sesi dulu untuk '
          'menyimpannya, atau keluar tanpa menyimpan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Tetap di sini'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              'Keluar tanpa simpan',
              style: TextStyle(color: Colors.red.shade700),
            ),
          ),
        ],
      ),
    );
    if (leave != true || !mounted) return;
    await _stopEverything();
    if (mounted) Navigator.of(context).pop();
  }

  void _snack(String text) {
    CustomToast.show(context, text);
  }

  // ── Tampilan ─────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final here = _here;
    final canStart = _hasStarted || here != null;
    final bottomPad = MediaQuery.paddingOf(context).bottom + 16;

    return PopScope(
      canPop: !_hasStarted,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _onBack();
      },
      child: Scaffold(
        backgroundColor: _panel,
        body: Column(
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  FlutterMap(
                    mapController: _mapController,
                    options: MapOptions(
                      backgroundColor: const Color(0xFFE8E4DC),
                      initialCenter: here ?? _fallbackCenter,
                      initialZoom: here == null ? 13 : _followZoom,
                      maxZoom: 19,
                      onMapReady: () {
                        _mapReady = true;
                        if (_here != null) _moveMap(_here!, zoom: _followZoom);
                      },
                      onPositionChanged: (_, hasGesture) {
                        if (hasGesture && _follow) {
                          setState(() => _follow = false);
                        }
                      },
                    ),
                    children: [
                      osmTileLayer(),
                      if (here != null && _fix!.accuracy > 0)
                        CircleLayer(
                          circles: [
                            CircleMarker(
                              point: here,
                              radius: _fix!.accuracy,
                              useRadiusInMeter: true,
                              color: AppPalette.sky.withValues(alpha: 0.15),
                              borderColor: AppPalette.sky.withValues(
                                alpha: 0.4,
                              ),
                              borderStrokeWidth: 1,
                            ),
                          ],
                        ),
                      if (_route.length >= 2)
                        PolylineLayer(
                          polylines: [
                            Polyline(
                              points: List<LatLng>.from(_route),
                              strokeWidth: 6,
                              color: _orange,
                              borderStrokeWidth: 1.5,
                              borderColor: Colors.white,
                            ),
                          ],
                        ),
                      MarkerLayer(
                        markers: [
                          if (_route.isNotEmpty)
                            Marker(
                              point: _route.first,
                              width: 16,
                              height: 16,
                              child: _dot(AppPalette.green, 16),
                            ),
                          if (here != null)
                            Marker(
                              point: here,
                              width: 22,
                              height: 22,
                              child: _dot(AppPalette.skyStrong, 22),
                            ),
                        ],
                      ),
                      osmAttribution(),
                    ],
                  ),
                  SafeArea(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _MapButton(
                            icon: Icons.keyboard_arrow_down_rounded,
                            tooltip: 'Kembali',
                            onTap: _onBack,
                          ),
                          const Spacer(),
                          _MapButton(
                            icon: _follow
                                ? Icons.my_location_rounded
                                : Icons.location_searching_rounded,
                            tooltip: 'Pusatkan ke lokasi saya',
                            onTap: here == null ? null : _recenter,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Container(
              width: double.infinity,
              decoration: const BoxDecoration(
                color: _panel,
                borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
              ),
              padding: EdgeInsets.fromLTRB(14, 12, 14, bottomPad),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  StatsPanel(
                    signal: _signal,
                    signalText: _signalText,
                    onSignalTap: _signal == GpsSignal.error
                        ? _onSignalTap
                        : null,
                    stats: [
                      (_timeText(), 'Waktu'),
                      (_distanceText(), 'Jarak (km)'),
                      if (_mode.stride > 0) ...[
                        (_stepsText(), 'Langkah'),
                        (_paceText(), 'Pace (/km)'),
                      ] else
                        (_speedText(), 'Kecepatan (km/j)'),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(
                        child: _RoundAction(
                          icon: _mode.icon,
                          label: _mode.label,
                          color: _orange,
                          background: const Color(0xFF422006),
                          // Mode dikunci setelah sesi dimulai.
                          onTap: _hasStarted
                              ? null
                              : () => setState(() {
                                  _modeIndex = (_modeIndex + 1) % _modes.length;
                                  _gps.config = _configFor(_mode.api);
                                }),
                        ),
                      ),
                      Expanded(
                        child: _PlayButton(
                          recording: _recording,
                          enabled: canStart,
                          label: !_hasStarted
                              ? 'Mulai'
                              : (_recording ? 'Jeda' : 'Lanjut'),
                          onTap: _onPlayPause,
                        ),
                      ),
                      Expanded(
                        child: _hasStarted
                            ? _RoundAction(
                                icon: Icons.stop_rounded,
                                label: 'Selesai',
                                color: Colors.white,
                                labelColor: Colors.red.shade200,
                                background: Colors.red.shade700,
                                onTap: _confirmFinish,
                              )
                            : _RoundAction(
                                icon: Icons.my_location_rounded,
                                label: 'Lokasi Saya',
                                color: Colors.white70,
                                background: const Color(0xFF1E293B),
                                onTap: here == null ? null : _recenter,
                              ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _dot(Color color, double size) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: color,
      shape: BoxShape.circle,
      border: Border.all(color: Colors.white, width: 2.5),
      boxShadow: [
        BoxShadow(color: Colors.black.withValues(alpha: 0.3), blurRadius: 4),
      ],
    ),
  );
}

class _MapButton extends StatelessWidget {
  const _MapButton({required this.icon, required this.tooltip, this.onTap});

  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.white,
        shape: const CircleBorder(),
        elevation: 3,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Icon(
              icon,
              size: 26,
              color: onTap == null ? Colors.black26 : const Color(0xFF17161C),
            ),
          ),
        ),
      ),
    );
  }
}

class _RoundAction extends StatelessWidget {
  const _RoundAction({
    required this.icon,
    required this.label,
    required this.color,
    required this.background,
    this.labelColor,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final Color background;
  final Color? labelColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: onTap == null ? 0.55 : 1,
      child: Column(
        children: [
          Material(
            color: background,
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Icon(icon, color: color, size: 24),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: labelColor ?? Colors.white70,
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _PlayButton extends StatelessWidget {
  const _PlayButton({
    required this.recording,
    required this.enabled,
    required this.label,
    required this.onTap,
  });

  final bool recording;
  final bool enabled;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Opacity(
          opacity: enabled ? 1 : 0.45,
          child: Material(
            color: _orange,
            shape: const CircleBorder(),
            elevation: 4,
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: enabled ? onTap : null,
              child: SizedBox(
                width: 68,
                height: 68,
                child: Icon(
                  recording ? Icons.pause_rounded : Icons.play_arrow_rounded,
                  color: Colors.white,
                  size: 40,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          label,
          style: const TextStyle(
            color: _orange,
            fontWeight: FontWeight.w800,
            fontSize: 12.5,
          ),
        ),
      ],
    );
  }
}
