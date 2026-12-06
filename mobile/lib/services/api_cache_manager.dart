import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:mobile/config/api_config.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Mengelola cache lokal (in-memory + SharedPreferences), deduplikasi request,
/// exponential backoff, dan fallback offline-first.
class ApiCacheManager {
  ApiCacheManager._();

  static final ApiCacheManager instance = ApiCacheManager._();

  static const String _prefPrefix = 'api_cache_v1_';

  final Map<String, dynamic> _cache = {};
  final Map<String, DateTime> _timestamps = {};
  final Set<String> _staleKeys = {};
  final Map<String, Future<dynamic>> _inFlight = {};

  SharedPreferences? _prefs;
  Future<SharedPreferences> _getPrefs() async {
    return _prefs ??= await SharedPreferences.getInstance();
  }

  /// Ambil data yang sudah ada di memori (sinkron) jika pernah dimuat.
  dynamic getCachedSync(String key) => _cache[key];

  /// Ambil data dari memori atau dari SharedPreferences jika ada.
  Future<dynamic> getCached(String key) async {
    if (_cache.containsKey(key)) {
      return _cache[key];
    }
    try {
      final prefs = await _getPrefs();
      final raw = prefs.getString('$_prefPrefix$key');
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        _cache[key] = decoded;
        return decoded;
      }
    } catch (e) {
      debugPrint('ApiCacheManager: Failed reading persistent cache for $key - $e');
    }
    return null;
  }

  bool hasCachedSync(String key) => _cache.containsKey(key);

  Future<dynamic> getOrFetch(
    String key,
    Future<dynamic> Function() fetchCallback, {
    bool forceRefresh = false,
    Duration ttl = const Duration(minutes: 5),
    int maxRetries = 2,
    bool fallbackToCacheOnError = true,
  }) async {
    final now = DateTime.now();
    final isStale = _staleKeys.contains(key) ||
        (_timestamps.containsKey(key) &&
            now.difference(_timestamps[key]!) > ttl);

    if (!forceRefresh && !isStale && _cache.containsKey(key)) {
      debugPrint('ApiCacheManager: Cache HIT for $key');
      return _cache[key];
    }

    // Jika belum ada di memori dan bukan forceRefresh, cek persistent cache dulu
    if (!forceRefresh && !isStale && !_cache.containsKey(key)) {
      final diskCached = await getCached(key);
      if (diskCached != null) {
        debugPrint('ApiCacheManager: Disk Cache HIT for $key');
        return diskCached;
      }
    }

    // Request deduplication: jika ada request aktif dengan key yang sama, tunggu hasilnya
    if (_inFlight.containsKey(key)) {
      debugPrint('ApiCacheManager: Joining in-flight request for $key');
      return _inFlight[key]!;
    }

    final future = _executeWithBackoff(
      key,
      fetchCallback,
      maxRetries: maxRetries,
      fallbackToCacheOnError: fallbackToCacheOnError,
    );
    _inFlight[key] = future;

    try {
      return await future;
    } finally {
      _inFlight.remove(key);
    }
  }

  Future<dynamic> _executeWithBackoff(
    String key,
    Future<dynamic> Function() fetchCallback, {
    required int maxRetries,
    required bool fallbackToCacheOnError,
  }) async {
    int attempt = 0;
    Object? lastError;

    while (attempt <= maxRetries) {
      try {
        debugPrint(
          'ApiCacheManager: Fetching $key (attempt ${attempt + 1}/${maxRetries + 1})',
        );
        final data = await fetchCallback();
        _cache[key] = data;
        _timestamps[key] = DateTime.now();
        _staleKeys.remove(key);
        unawaited(_persistIfJsonCompatible(key, data));
        ConnectivityService.instance.reportSuccess();
        return data;
      } catch (e) {
        lastError = e;
        final isNetworkErr = ConnectivityService.isNetworkOrServerError(e);
        if (isNetworkErr) {
          unawaited(ConnectivityService.instance.reportFailure());
        }

        // Jika sudah punya cache lokal dan error karena jaringan, langsung gunakan cache
        // tanpa menahan UI terlalu lama, atau lakukan backoff singkat jika belum ada cache.
        if (fallbackToCacheOnError && _cache.containsKey(key)) {
          debugPrint(
            'ApiCacheManager: Serving cached fallback for $key after error: $e',
          );
          return _cache[key];
        }

        if (attempt >= maxRetries || !isNetworkErr) {
          break;
        }

        final delaySeconds = 1 << attempt; // 1s, 2s, 4s
        debugPrint(
          'ApiCacheManager: Backoff ${delaySeconds}s for $key after $e',
        );
        await Future<void>.delayed(Duration(seconds: delaySeconds));
        attempt++;
      }
    }

    // Cek disk cache sebagai fallback terakhir ketika offline
    if (fallbackToCacheOnError) {
      final cached = await getCached(key);
      if (cached != null) {
        debugPrint(
          'ApiCacheManager: Serving persistent cache fallback for $key',
        );
        return cached;
      }
    }

    debugPrint('ApiCacheManager: Error fetching data for $key - $lastError');
    throw lastError!;
  }

  Future<void> _persistIfJsonCompatible(String key, dynamic value) async {
    try {
      if (value is List || value is Map || value is String || value is num || value is bool) {
        final prefs = await _getPrefs();
        await prefs.setString('$_prefPrefix$key', jsonEncode(value));
      }
    } catch (_) {
      // Objek non-JSON (mis. model Dart) tetap disimpan di _cache memori
    }
  }

  /// Simpan nilai ke memori (dan ke disk bila kompatibel JSON).
  void set(String key, dynamic value) {
    _cache[key] = value;
    _timestamps[key] = DateTime.now();
    _staleKeys.remove(key);
    unawaited(_persistIfJsonCompatible(key, value));
    debugPrint('ApiCacheManager: Cache SET for $key');
  }

  /// Tandai cache sebagai stale tanpa menghapus data terakhir,
  /// sehingga jika jaringan terputus saat refresh, data terakhir tetap tersedia.
  void invalidate(String key) {
    _staleKeys.add(key);
    debugPrint('ApiCacheManager: Cache marked STALE for $key');
  }

  /// Hapus seluruh cache (misalnya saat logout).
  void clearAll() {
    _cache.clear();
    _timestamps.clear();
    _staleKeys.clear();
    _inFlight.clear();
    unawaited(_clearDiskCache());
    debugPrint('ApiCacheManager: All cache cleared');
  }

  Future<void> _clearDiskCache() async {
    try {
      final prefs = await _getPrefs();
      final keys = prefs
          .getKeys()
          .where((k) => k.startsWith(_prefPrefix))
          .toList(growable: false);
      for (final k in keys) {
        await prefs.remove(k);
      }
    } catch (_) {}
  }
}

/// Memvalidasi keterjangkauan server Laravel secara nyata (bukan sekadar status Wi-Fi)
/// dan memicu sinkronisasi ulang otomatis saat koneksi kembali.
class ConnectivityService {
  ConnectivityService._();

  static final ConnectivityService instance = ConnectivityService._();

  final ValueNotifier<bool> isOfflineNotifier = ValueNotifier<bool>(false);
  final Set<VoidCallback> _reconnectListeners = {};

  Timer? _probeTimer;
  int _backoffStep = 0;
  bool _isProbing = false;

  bool get isOffline => isOfflineNotifier.value;

  static bool isNetworkOrServerError(Object error) {
    if (error is SocketException ||
        error is TimeoutException ||
        error is http.ClientException) {
      return true;
    }
    final msg = error.toString().toLowerCase();
    return msg.contains('socketexception') ||
        msg.contains('failed host lookup') ||
        msg.contains('connection refused') ||
        msg.contains('connection reset') ||
        msg.contains('network is unreachable') ||
        msg.contains('software caused connection abort') ||
        msg.contains('timed out') ||
        msg.contains('timeout') ||
        msg.contains('tidak ada koneksi') ||
        msg.contains('tidak dapat terhubung') ||
        msg.contains('gagal terhubung ke server') ||
        msg.contains('clientexception');
  }

  void addReconnectListener(VoidCallback listener) {
    _reconnectListeners.add(listener);
  }

  void removeReconnectListener(VoidCallback listener) {
    _reconnectListeners.remove(listener);
  }

  /// Dipanggil saat request API berhasil mencapai server Laravel.
  void reportSuccess() {
    _probeTimer?.cancel();
    _probeTimer = null;
    _backoffStep = 0;

    if (isOfflineNotifier.value) {
      isOfflineNotifier.value = false;
      debugPrint('ConnectivityService: Server Laravel kembali online');
      _notifyReconnectListeners();
    }
  }

  /// Dipanggil saat request gagal karena indikasi jaringan / server mati.
  /// Memvalidasi langsung ke endpoint ringan Laravel API sebelum mengaktifkan banner offline.
  Future<void> reportFailure() async {
    final reachable = await checkServerReachable();
    if (!reachable) {
      if (!isOfflineNotifier.value) {
        isOfflineNotifier.value = true;
        debugPrint('ConnectivityService: Server Laravel tidak terjangkau (Offline)');
      }
      _scheduleNextProbe();
    } else {
      reportSuccess();
    }
  }

  /// Validasi nyata ke server Laravel (bukan hanya cek Wi-Fi/seluler).
  Future<bool> checkServerReachable() async {
    if (_isProbing) return !isOfflineNotifier.value;
    _isProbing = true;
    try {
      final uri = Uri.parse('${ApiConfig.apiBaseUrl}/test');
      final response = await http
          .get(uri, headers: const {'Accept': 'application/json'})
          .timeout(const Duration(seconds: 5));
      final reachable = response.statusCode >= 100 && response.statusCode < 500;
      if (reachable) {
        reportSuccess();
      }
      return reachable;
    } catch (_) {
      return false;
    } finally {
      _isProbing = false;
    }
  }

  void _scheduleNextProbe() {
    if (_probeTimer?.isActive ?? false) return;
    // Exponential backoff: 3s, 6s, 12s, 24s, maks 30s
    final seconds = (3 * (1 << _backoffStep.clamp(0, 3))).clamp(3, 30);
    _backoffStep = (_backoffStep + 1).clamp(0, 4);

    _probeTimer = Timer(Duration(seconds: seconds), () async {
      _probeTimer = null;
      if (!isOfflineNotifier.value) return;
      final ok = await checkServerReachable();
      if (!ok && isOfflineNotifier.value) {
        _scheduleNextProbe();
      }
    });
  }

  void _notifyReconnectListeners() {
    final listeners = List<VoidCallback>.from(_reconnectListeners);
    for (final listener in listeners) {
      try {
        listener();
      } catch (e) {
        debugPrint('ConnectivityService: Reconnect listener error: $e');
      }
    }
  }
}
