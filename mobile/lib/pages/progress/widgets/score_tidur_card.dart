import 'package:flutter/material.dart';
import 'package:mobile/models/sleep_latest_model.dart';
import 'package:mobile/pages/sleep/sleep_dashboard_page.dart';
import 'package:mobile/services/api_cache_manager.dart';
import 'package:mobile/services/sleep_service.dart';
import 'package:mobile/theme/app_colors.dart';
import 'package:skeletonizer/skeletonizer.dart';

class ScoreTidurCard extends StatefulWidget {
  const ScoreTidurCard({super.key});

  @override
  State<ScoreTidurCard> createState() => _ScoreTidurCardState();
}

class _ScoreTidurCardState extends State<ScoreTidurCard> {
  static const String _cacheKey = 'sleep_latest_score';
  final _sleepService = SleepService();
  SleepLatestModel? _latest;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    final cached = ApiCacheManager.instance.getCachedSync(_cacheKey);
    if (cached is SleepLatestModel) {
      _latest = cached;
      _loading = false;
    }
    _loadLatest();
  }

  Future<void> _loadLatest({bool forceRefresh = false}) async {
    if (mounted) {
      setState(() => _loading = _latest == null);
    }
    try {
      final latest = await ApiCacheManager.instance.getOrFetch(
        _cacheKey,
        () => _sleepService.fetchLatestLog(),
        forceRefresh: forceRefresh,
      );
      if (!mounted) return;
      setState(() {
        if (latest is SleepLatestModel) _latest = latest;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _latest ??= const SleepLatestModel(hasData: false);
        _loading = false;
      });
    }
  }

  void _openPelacakanTidur() {
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => const SleepDashboardPage(),
      ),
    ).then((_) {
      if (mounted) _loadLatest(forceRefresh: true);
    });
  }

  String get _scoreText {
    if (_loading && _latest == null) return '85';
    if (_latest?.hasData == true && _latest?.score != null) {
      return '${_latest!.score}';
    }
    return '--';
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardColor = isDark ? darkSurface : lightSurface;
    final textPrimary = isDark ? darkTextPrimary : lightTextPrimary;
    final textSecondary = isDark ? darkTextSecondary : lightTextSecondary;
    final border = isDark ? darkBorder : lightBorder;
    const sleepAccent = Color(0xFFC0407A);

    return GestureDetector(
      onTap: _openPelacakanTidur,
      child: Skeletonizer(
        enabled: _loading && _latest == null,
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
                    Icons.bedtime_rounded,
                    size: 16,
                    color: sleepAccent,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Skor Tidur',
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
                  Text(
                    _scoreText,
                    style: TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w800,
                      color: textPrimary,
                      letterSpacing: -0.8,
                      height: 1.0,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'skor kualitas tidur',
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
                    'Lihat Detail',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: textPrimary,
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
