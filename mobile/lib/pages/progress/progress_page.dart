import 'package:flutter/material.dart';
import 'package:mobile/pages/progress/widgets/langkah_card.dart';
import 'package:mobile/pages/progress/widgets/score_tidur_card.dart';
import 'package:mobile/pages/progress/widgets/berat_card.dart';
import 'package:mobile/pages/progress/widgets/waktu_latihan_card.dart';
import 'package:mobile/pages/progress/widgets/kalori_makanan_card.dart';
import 'package:mobile/pages/progress/widgets/air_putih_card.dart';
import 'package:provider/provider.dart';
import 'package:mobile/providers/progress_provider.dart';
import 'package:mobile/services/api_cache_manager.dart';
import 'package:mobile/theme/app_colors.dart';
import 'package:mobile/widgets/app_header_actions.dart';
import 'package:mobile/widgets/modern_sliver_refresh.dart';

class ProgressPage extends StatefulWidget {
  const ProgressPage({super.key, this.refreshToken = 0});

  final int refreshToken;

  @override
  State<ProgressPage> createState() => _ProgressPageState();
}

class _ProgressPageState extends State<ProgressPage> {
  final ScrollController _scrollController = ScrollController();
  bool _isScrolled = false;
  int _localRefreshSeed = 0;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    ConnectivityService.instance.addReconnectListener(_onReconnected);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<ProgressProvider>().fetchSummary();
      }
    });
  }

  void _onReconnected() {
    if (mounted) {
      _refreshAll();
    }
  }

  Future<void> _refreshAll() async {
    setState(() => _localRefreshSeed++);
    await context.read<ProgressProvider>().fetchSummary(forceRefresh: true);
  }

  @override
  void didUpdateWidget(ProgressPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshToken != widget.refreshToken) {
      setState(() => _localRefreshSeed++);
    }
  }

  @override
  void dispose() {
    ConnectivityService.instance.removeReconnectListener(_onReconnected);
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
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
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final titleColor = isDark ? darkTextPrimary : lightTextPrimary;
    final combinedSeed = widget.refreshToken + _localRefreshSeed;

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
                'Progress',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: titleColor,
                  fontSize: 22,
                  letterSpacing: -0.6,
                ),
              ),
            ),
          ),
          ModernSliverRefreshControl(onRefresh: _refreshAll),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 6, 20, 110),
              child: Column(
                children: [
                  IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: LangkahCard(
                            key: ValueKey('langkah_$combinedSeed'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: ScoreTidurCard(
                            key: ValueKey('tidur_$combinedSeed'),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  const BeratCard(),
                  const SizedBox(height: 16),
                  const WaktuLatihanCard(),
                  const SizedBox(height: 16),
                  const KaloriMakananCard(),
                  const SizedBox(height: 16),
                  const AirPutihCard(),
                  const SizedBox(height: 16),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
