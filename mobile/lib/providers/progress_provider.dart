import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:mobile/models/progress_summary_model.dart';
import 'package:mobile/repositories/food_log_repository.dart';
import 'package:mobile/repositories/water_intake_repository.dart';
import 'package:mobile/services/progress_service.dart';

class ProgressProvider with ChangeNotifier {
  final ProgressService _progressService;

  ProgressProvider({ProgressService? progressService})
      : _progressService = progressService ?? ProgressService.instance {
    _summary = _progressService.getCachedSync();
    FoodLogRepository.instance.changeNotifier.addListener(_onLocalDataChanged);
    WaterIntakeRepository.instance.changeNotifier
        .addListener(_onLocalDataChanged);
  }

  ProgressSummaryModel? _summary;
  bool _isLoading = false;
  String? _errorMessage;
  Future<void>? _activeFetch;

  ProgressSummaryModel? get summary => _summary;
  bool get isLoading => _isLoading && _summary == null;
  String? get errorMessage => _errorMessage;
  bool get hasData => _summary != null;

  void _onLocalDataChanged() {
    unawaited(fetchSummary(forceRefresh: false));
  }

  @override
  void dispose() {
    FoodLogRepository.instance.changeNotifier
        .removeListener(_onLocalDataChanged);
    WaterIntakeRepository.instance.changeNotifier
        .removeListener(_onLocalDataChanged);
    super.dispose();
  }

  Future<void> fetchSummary({bool forceRefresh = false}) {
    if (_activeFetch != null && !forceRefresh) {
      return _activeFetch!;
    }
    final future = _doFetch(forceRefresh: forceRefresh);
    _activeFetch = future;
    return future.whenComplete(() {
      if (identical(_activeFetch, future)) {
        _activeFetch = null;
      }
    });
  }

  Future<void> _doFetch({required bool forceRefresh}) async {
    final hadData = _summary != null;
    if (!hadData) {
      _isLoading = true;
      _errorMessage = null;
      notifyListeners();
    }

    try {
      final summary = await _progressService.getProgressSummary(
        forceRefresh: forceRefresh,
      );
      _summary = summary;
      _errorMessage = null;
    } catch (e) {
      if (_summary == null) {
        _errorMessage = 'Gagal memuat data progress';
      }
      debugPrint('ProgressProvider error: $e');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void clear() {
    _summary = null;
    _isLoading = false;
    _errorMessage = null;
    notifyListeners();
  }
}
