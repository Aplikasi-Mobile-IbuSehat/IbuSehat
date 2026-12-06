import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:mobile/pages/progress/widgets/stat_tile.dart';
import 'package:mobile/models/activity_model.dart';
import 'package:mobile/services/activity_service.dart';
import 'package:mobile/services/api_cache_manager.dart';
import 'package:mobile/services/auth_service.dart';
import 'package:mobile/screens/activity_history_screen.dart';
import 'package:mobile/theme/app_colors.dart';

class LangkahCard extends StatefulWidget {
  const LangkahCard({super.key});

  @override
  State<LangkahCard> createState() => _LangkahCardState();
}

class _LangkahCardState extends State<LangkahCard> {
  static const _targetSteps = 10500;
  static const _blue = AppPalette.skyStrong;
  static const String _cacheKey = 'activity_summary_langkah';

  ActivitySummaryResponse? _data;
  Object? _error;
  bool _loading = true;
  bool _missingToken = false;

  @override
  void initState() {
    super.initState();
    // Tampilkan data tersimpan dulu agar kartu tetap terisi saat offline.
    final cached = ApiCacheManager.instance.getCachedSync(_cacheKey);
    if (cached is ActivitySummaryResponse) {
      _data = cached;
      _loading = false;
    }
    _load();
  }

  Future<void> refresh() => _load(forceRefresh: true);

  Future<void> _load({bool forceRefresh = false}) async {
    if (mounted) {
      setState(() {
        _loading = _data == null;
        _error = null;
        _missingToken = false;
      });
    }

    try {
      final loggedIn = await AuthService.instance.isLoggedIn;

      if (!loggedIn) {
        if (!mounted) return;
        setState(() {
          _data = null;
          _missingToken = true;
          _loading = false;
        });
        return;
      }

      final d = await ApiCacheManager.instance.getOrFetch(
        _cacheKey,
        () => ActivityService.fetchSummary(),
        forceRefresh: forceRefresh,
      );

      if (!mounted) return;

      setState(() {
        if (d is ActivitySummaryResponse) _data = d;
        _error = null;
        _loading = false;
      });
    } catch (e, st) {
      debugPrint("LangkahCard error: $e\n$st");
      if (!mounted) return;
      setState(() {
        if (_data == null) _error = e;
        _loading = false;
      });
    }
  }

  String _mainStepsLine() {
    if (_loading) {
      return '...';
    }
    if (_missingToken) {
      return '--';
    }
    if (_error != null) {
      return '--';
    }
    if (_data == null) {
      return '--';
    }

    return NumberFormat.decimalPattern('id').format(_data!.todayStepsEstimate);
  }

  @override
  Widget build(BuildContext context) {
    final hasData =
        !_loading && !_missingToken && _error == null && _data != null;

    return StatTile(
      icon: Icons.directions_walk_rounded,
      color: _blue,
      loading: _loading,
      value: _mainStepsLine(),
      unit: hasData ? 'langkah' : null,
      caption: _error != null
          ? 'Belum bisa dimuat. Ketuk untuk melihat riwayat.'
          : 'Hari ini · target 10.500',
      progress: hasData ? _data!.todayStepsEstimate / _targetSteps : 0,
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const ActivityHistoryScreen()),
        );
      },
    );
  }
}
