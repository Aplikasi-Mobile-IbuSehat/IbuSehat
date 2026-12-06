import 'dart:async';

import 'package:flutter/material.dart';
import 'package:mobile/pages/diet/food_log_section.dart';
import 'package:mobile/pages/diet/supplement_list_section.dart';
import 'package:mobile/pages/diet/water_intake_section.dart';
import 'package:mobile/repositories/catalog_repository.dart';
import 'package:mobile/services/api_cache_manager.dart';
import 'package:mobile/theme/app_colors.dart';
import 'package:mobile/widgets/app_header_actions.dart';
import 'package:mobile/widgets/modern_sliver_refresh.dart';

class DietPage extends StatefulWidget {
  const DietPage({super.key});

  @override
  State<DietPage> createState() => _DietPageState();
}

class _DietPageState extends State<DietPage> with AutomaticKeepAliveClientMixin {
  final ScrollController _scrollController = ScrollController();
  final GlobalKey<DietFoodLogSectionState> _foodLogKey = GlobalKey();
  final GlobalKey<DietWaterIntakeSectionState> _waterIntakeKey = GlobalKey();
  final GlobalKey<DietSupplementListSectionState> _supplementKey = GlobalKey();
  bool _isScrolled = false;
  double _totalKcal = 0;
  Timer? _warmUpTimer;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    ConnectivityService.instance.addReconnectListener(_onReconnected);
    _warmUpTimer = Timer(const Duration(milliseconds: 350), () {
      if (mounted) {
        unawaited(CatalogRepository.instance.warmUpMemoryCache());
      }
    });
  }

  @override
  void dispose() {
    _warmUpTimer?.cancel();
    ConnectivityService.instance.removeReconnectListener(_onReconnected);
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _onReconnected() {
    if (!mounted) return;
    _refreshAllSections();
  }

  Future<void> _refreshAllSections() async {
    await Future.wait([
      _foodLogKey.currentState?.refresh(forceRefresh: true) ?? Future.value(),
      _waterIntakeKey.currentState?.refresh(forceRefresh: true) ?? Future.value(),
      _supplementKey.currentState?.refresh(forceRefresh: true) ?? Future.value(),
    ]);
  }

  void _onScroll() {
    final bool isScrolled = _scrollController.offset > 5;
    if (isScrolled != _isScrolled) {
      setState(() {
        _isScrolled = isScrolled;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final titleColor = isDark ? darkTextPrimary : lightTextPrimary;

    return Scaffold(
      resizeToAvoidBottomInset: false,
      body: CustomScrollView(
        controller: _scrollController,
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        slivers: [
          SliverAppBar(
            pinned: true,
            expandedHeight: 92.0,
            backgroundColor: _isScrolled
                ? AppPalette.pageTopColor(isDark)
                : Colors.transparent,
            surfaceTintColor: Colors.transparent,
            elevation: _isScrolled ? 0.5 : 0,
            scrolledUnderElevation: 0,
            automaticallyImplyLeading: false,
            actions: [
              AppHeaderActions(titleColor: titleColor),
            ],
            flexibleSpace: FlexibleSpaceBar(
              titlePadding: const EdgeInsets.only(left: 20, bottom: 16),
              centerTitle: false,
              title: Text(
                'Diet',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: titleColor,
                  fontSize: 22,
                  letterSpacing: -0.6,
                ),
              ),
            ),
          ),
          ModernSliverRefreshControl(onRefresh: _refreshAllSections),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 112),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 1. Card Kalori Hari Ini (Single focal gradient, clean Apple Health style)
                  _buildSummaryCard(_totalKcal),
                  const SizedBox(height: 28),

                  // 2. Daftar Makanan
                  DietFoodLogSection(
                    key: _foodLogKey,
                    onTotalKcalChanged: (value) {
                      if (_totalKcal == value) return;
                      setState(() {
                        _totalKcal = value;
                      });
                    },
                  ),
                  const SizedBox(height: 28),

                  // 3. Asupan Air (Urutan ke-3 sesuai permintaan)
                  DietWaterIntakeSection(key: _waterIntakeKey),
                  const SizedBox(height: 28),

                  // 4. Suplemen Saya
                  DietSupplementListSection(key: _supplementKey),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryCard(double totalKcal) {
    const double targetKcal = 2000;
    final double progress = (totalKcal / targetKcal).clamp(0.0, 1.0);
    final double remaining = (targetKcal - totalKcal).clamp(0, targetKcal);
    final int percent = (progress * 100).round();

    return Container(
      padding: const EdgeInsets.fromLTRB(22, 20, 22, 20),
      decoration: BoxDecoration(
        gradient: AppPalette.buttonGradient,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'KALORI HARI INI',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.78),
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.0,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text(
                        totalKcal.toStringAsFixed(0),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 38,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -1.5,
                          height: 1.0,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                      const SizedBox(width: 6),
                      const Text(
                        'kkal',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  const Text(
                    'Sisa target',
                    style: TextStyle(
                      color: Colors.white70,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${remaining.toStringAsFixed(0)} kkal',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 18,
                      letterSpacing: -0.4,
                      height: 1.0,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 18),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: progress,
              backgroundColor: Colors.white.withValues(alpha: 0.16),
              valueColor: const AlwaysStoppedAnimation<Color>(
                AppPalette.greenSoft,
              ),
              minHeight: 7,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '$percent% tercapai',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
              Text(
                'Target ${targetKcal.toStringAsFixed(0)} kkal',
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
