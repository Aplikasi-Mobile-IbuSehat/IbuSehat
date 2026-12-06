import 'package:flutter/material.dart';
import 'package:mobile/models/sleep_latest_model.dart';
import 'package:mobile/pages/sleep/sleep_dashboard_page.dart';
import 'package:mobile/services/api_cache_manager.dart';
import 'package:mobile/services/sleep_service.dart';
import 'package:mobile/pages/beranda/widgets/dashboard_style.dart';
import 'package:mobile/pages/progress/widgets/stat_tile.dart';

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
    // Tampilkan data tersimpan dulu agar kartu tetap terisi saat offline.
    final cached = ApiCacheManager.instance.getCachedSync(_cacheKey);
    if (cached is SleepLatestModel) {
      _latest = cached;
      _loading = false;
    }
    _loadLatest();
  }

  Future<void> _loadLatest({bool forceRefresh = false}) async {
    if (mounted) setState(() => _loading = _latest == null);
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
      MaterialPageRoute<void>(builder: (_) => const SleepDashboardPage()),
    ).then((_) {
      if (mounted) _loadLatest(forceRefresh: true);
    });
  }

  /// Durasi tidur terakhir, mis. "7j 20m".
  String get _durationText {
    if (_loading) return '…';
    final duration = _latest?.sleepDuration?.trim() ?? '';
    if (_latest?.hasData == true && duration.isNotEmpty) return duration;
    return '--';
  }

  /// Kategori dari API (Good/Fair/Poor/Bad Sleep) dalam bahasa Indonesia,
  /// beserta warnanya.
  static (String, Color) _quality(String category) {
    final c = category.toLowerCase();
    if (c.contains('good') || c.contains('baik')) {
      return ('Baik', const Color(0xFF22A45D));
    }
    if (c.contains('fair') || c.contains('cukup')) {
      return ('Cukup', const Color(0xFFD08700));
    }
    if (c.contains('poor') || c.contains('kurang')) {
      return ('Kurang', DashboardStyle.rose);
    }
    if (c.contains('bad') || c.contains('buruk')) {
      return ('Buruk', const Color(0xFFD64545));
    }
    return (category, DashboardStyle.rose);
  }

  @override
  Widget build(BuildContext context) {
    final s = DashboardStyle.of(context);
    final hasData = !_loading && _latest?.hasData == true;
    final category = _latest?.category?.trim() ?? '';
    final (qualityLabel, qualityColor) = _quality(category);

    return StatTile(
      icon: Icons.bedtime_rounded,
      color: DashboardStyle.rose,
      loading: _loading,
      value: _durationText,
      smallLetters: true,
      caption: hasData ? 'Catat tidur semalam' : 'Belum ada catatan tidur',
      badge: hasData && category.isNotEmpty
          ? Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              decoration: BoxDecoration(
                color: qualityColor.withValues(alpha: s.isDark ? 0.25 : 0.14),
                borderRadius: BorderRadius.circular(99),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: qualityColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 5),
                  Text(
                    'Kualitas $qualityLabel',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: qualityColor,
                    ),
                  ),
                ],
              ),
            )
          : null,
      onTap: _loading ? null : _openPelacakanTidur,
    );
  }
}
