import 'package:flutter/material.dart';
import 'package:mobile/models/activity_model.dart';
import 'package:mobile/screens/activity_history_screen.dart';
import 'package:mobile/services/activity_service.dart';
import 'package:mobile/services/api_cache_manager.dart';
import 'package:mobile/services/auth_service.dart';
import 'package:mobile/theme/app_colors.dart';
import 'package:skeletonizer/skeletonizer.dart';

class LangkahCard extends StatefulWidget {
  const LangkahCard({super.key});

  @override
  State<LangkahCard> createState() => _LangkahCardState();
}

class _LangkahCardState extends State<LangkahCard> {
  static const String _cacheKey = 'activity_summary_langkah';
  ActivitySummaryResponse? _data;
  Object? _error;
  bool _loading = true;
  bool _missingToken = false;

  @override
  void initState() {
    super.initState();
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
        _loading = false;
        _error = null;
      });
    } catch (e, st) {
      debugPrint('LangkahCard error: $e\n$st');
      if (!mounted) return;
      setState(() {
        if (_data == null) _error = e;
        _loading = false;
      });
    }
  }

  String _mainStepsLine() {
    if (_loading && _data == null) {
      return '1.250';
    }
    if (_missingToken || (_error != null && _data == null) || _data == null) {
      return '--';
    }

    final steps = _data!.todayStepsEstimate;
    if (steps >= 1000) {
      return '${(steps / 1000).toStringAsFixed(1)}k';
    }
    return '$steps';
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardColor = isDark ? darkSurface : lightSurface;
    final textPrimary = isDark ? darkTextPrimary : lightTextPrimary;
    final textSecondary = isDark ? darkTextSecondary : lightTextSecondary;
    final border = isDark ? darkBorder : lightBorder;
    const accent = Color(0xFF6D4AE0);

    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const ActivityHistoryScreen()),
        );
      },
      child: Skeletonizer(
        enabled: _loading && _data == null,
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: cardColor,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.directions_walk_rounded,
                    size: 16,
                    color: accent,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Langkah',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: textPrimary,
                      ),
                    ),
                  ),
                  Icon(
                    Icons.chevron_right_rounded,
                    color: textSecondary,
                    size: 18,
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      _mainStepsLine(),
                      maxLines: 1,
                      style: TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w800,
                        color: textPrimary,
                        letterSpacing: -0.8,
                        height: 1.0,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'langkah hari ini',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                      color: textSecondary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Divider(color: border, height: 1),
                  const SizedBox(height: 10),
                  Text(
                    'Target 10.500 langkah',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: textSecondary,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
