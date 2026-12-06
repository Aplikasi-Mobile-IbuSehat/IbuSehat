import 'dart:async';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:mobile/config/api_config.dart';
import 'package:mobile/repositories/chatbot_faq_repository.dart';
import 'package:mobile/services/api_cache_manager.dart';
import 'package:mobile/services/api_service.dart';
import 'package:mobile/services/chatbot/offline_chat_engine.dart';

class HybridChatResponse {
  final String reply;
  final bool answeredOffline;
  final bool isEmergency;
  final int? sessionId;
  final Map<String, dynamic>? saved;
  final String? saveError;
  final int? quotaUsed;
  final int? quotaLimit;

  const HybridChatResponse({
    required this.reply,
    required this.answeredOffline,
    this.isEmergency = false,
    this.sessionId,
    this.saved,
    this.saveError,
    this.quotaUsed,
    this.quotaLimit,
  });
}

/// Mengelola deteksi keterjangkauan backend secara nyata dan pengalihan
/// otomatis antara alur Gemini API (online) dan mesin FAQ SQLite (offline).
class ChatbotRouterService {
  ChatbotRouterService._();

  static final ChatbotRouterService instance = ChatbotRouterService._();

  static const Duration probeTimeout = Duration(seconds: 3);
  static const Duration onlineChatTimeout = Duration(seconds: 12);

  final ValueNotifier<bool> isOfflineModeNotifier = ValueNotifier<bool>(false);

  http.Client _httpClient = http.Client();
  late ApiService _apiService = ApiService(client: _httpClient);

  StreamSubscription<List<ConnectivityResult>>? _connectivitySub;
  Timer? _periodicProbeTimer;
  Future<bool>? _probeInFlight;
  DateTime? _lastReachabilityCheck;
  bool _monitoring = false;

  bool get isOfflineMode => isOfflineModeNotifier.value;

  ApiService get apiService => _apiService;

  @visibleForTesting
  set httpClient(http.Client client) {
    _httpClient = client;
    _apiService = ApiService(client: client);
  }

  /// Memulai pemantauan koneksi saat layar chat aktif.
  Future<void> startMonitoring({
    bool listenPlatformConnectivity = true,
    bool enablePeriodicProbe = true,
  }) async {
    await ChatbotFaqRepository.instance.ensureSeeded();

    if (!_monitoring) {
      _monitoring = true;
      isOfflineModeNotifier.value = ConnectivityService.instance.isOffline;
      ConnectivityService.instance.isOfflineNotifier
          .addListener(_onGlobalOfflineChanged);

      if (listenPlatformConnectivity) {
        try {
          _connectivitySub =
              Connectivity().onConnectivityChanged.listen((results) {
            final hasSignal =
                results.any((r) => r != ConnectivityResult.none);
            if (!hasSignal) {
              _setOffline(true);
            } else {
              unawaited(verifyBackendReachable(force: true));
            }
          });
        } catch (_) {
          // Aman dijalankan pada lingkungan pengujian tanpa platform channel.
        }
      }

      if (enablePeriodicProbe) {
        _periodicProbeTimer?.cancel();
        _periodicProbeTimer = Timer.periodic(
          const Duration(seconds: 12),
          (_) => unawaited(verifyBackendReachable(force: true)),
        );
      }
    }

    await verifyBackendReachable(force: true);
  }

  void stopMonitoring() {
    _periodicProbeTimer?.cancel();
    _periodicProbeTimer = null;
    _connectivitySub?.cancel();
    _connectivitySub = null;
    if (_monitoring) {
      ConnectivityService.instance.isOfflineNotifier
          .removeListener(_onGlobalOfflineChanged);
      _monitoring = false;
    }
  }

  void _onGlobalOfflineChanged() {
    final globalOffline = ConnectivityService.instance.isOffline;
    if (globalOffline != isOfflineModeNotifier.value) {
      isOfflineModeNotifier.value = globalOffline;
    }
  }

  void _setOffline(bool offline) {
    if (isOfflineModeNotifier.value != offline) {
      isOfflineModeNotifier.value = offline;
    }
  }

  /// Memverifikasi apakah backend Laravel benar-benar terjangkau dalam 3 detik,
  /// tidak sekadar mengandalkan ikon sinyal Wi-Fi atau seluler perangkat.
  Future<bool> verifyBackendReachable({bool force = false}) {
    final now = DateTime.now();
    if (!force &&
        _lastReachabilityCheck != null &&
        now.difference(_lastReachabilityCheck!) < const Duration(seconds: 4)) {
      return Future<bool>.value(!isOfflineModeNotifier.value);
    }

    return _probeInFlight ??= _doProbe().whenComplete(() {
      _probeInFlight = null;
      _lastReachabilityCheck = DateTime.now();
    });
  }

  Future<bool> _doProbe() async {
    try {
      final response = await _httpClient
          .get(
            Uri.parse('${ApiConfig.apiBaseUrl}/test'),
            headers: const {'Accept': 'application/json'},
          )
          .timeout(probeTimeout);

      final reachable =
          response.statusCode >= 200 && response.statusCode < 500;
      _setOffline(!reachable);
      if (reachable) {
        ConnectivityService.instance.reportSuccess();
      }
      return reachable;
    } catch (_) {
      _setOffline(true);
      return false;
    }
  }

  /// Mengirim pesan ke alur Gemini online bila backend terjangkau, atau langsung
  /// beralih mulus ke mesin FAQ offline bila koneksi terputus / timeout di tengah jalan.
  Future<HybridChatResponse> sendMessage(
    String prompt, {
    int? sessionId,
  }) async {
    final reachable = await verifyBackendReachable();
    if (!reachable) {
      return _answerOffline(prompt);
    }

    try {
      ChatResult onlineResult;
      try {
        onlineResult = await _apiService.sendChatMessage(
          prompt,
          sessionId: sessionId,
          timeout: onlineChatTimeout,
        );
      } on ChatAccessException catch (e) {
        if (e.code != 'SESSION_NOT_FOUND' || sessionId == null) rethrow;
        onlineResult = await _apiService.sendChatMessage(
          prompt,
          timeout: onlineChatTimeout,
        );
      }

      _setOffline(false);
      ConnectivityService.instance.reportSuccess();

      return HybridChatResponse(
        reply: onlineResult.reply,
        answeredOffline: false,
        isEmergency: onlineResult.isEmergency,
        sessionId: onlineResult.sessionId,
        saved: onlineResult.saved,
        saveError: onlineResult.saveError,
        quotaUsed: onlineResult.quotaUsed,
        quotaLimit: onlineResult.quotaLimit,
      );
    } on ChatAccessException {
      // Penolakan akses bisnis resmi dari backend yang sedang online (misal kuota habis / data kesehatan belum lengkap).
      rethrow;
    } on ChatNetworkException {
      _setOffline(true);
      return _answerOffline(prompt);
    } on TimeoutException {
      _setOffline(true);
      return _answerOffline(prompt);
    } on SocketException {
      _setOffline(true);
      return _answerOffline(prompt);
    } on http.ClientException {
      _setOffline(true);
      return _answerOffline(prompt);
    } catch (e) {
      if (ConnectivityService.isNetworkOrServerError(e)) {
        _setOffline(true);
        return _answerOffline(prompt);
      }
      rethrow;
    }
  }

  Future<HybridChatResponse> _answerOffline(String prompt) async {
    final localAnswer = await OfflineChatEngine.instance.answer(prompt);
    return HybridChatResponse(
      reply: localAnswer.reply,
      answeredOffline: true,
      isEmergency: localAnswer.isEmergency,
    );
  }
}
