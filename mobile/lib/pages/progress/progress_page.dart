import 'package:flutter/material.dart';
import 'package:mobile/pages/progress/widgets/langkah_card.dart';
import 'package:mobile/pages/progress/widgets/score_tidur_card.dart';
import 'package:mobile/pages/progress/widgets/berat_card.dart';
import 'package:mobile/pages/progress/widgets/weekly_bar_card.dart';
import 'package:provider/provider.dart';
import 'package:mobile/providers/progress_provider.dart';
import 'package:mobile/services/api_cache_manager.dart';
import 'package:mobile/pages/beranda/widgets/dashboard_style.dart';
import 'package:mobile/widgets/app_avatar_button.dart';
import 'package:mobile/widgets/app_page_background.dart';
import 'package:mobile/widgets/app_header_actions.dart';

/// Halaman Progress dalam satu layar tanpa gulir: kartu langkah & tidur,
/// berat badan, lalu grafik mingguan yang mengisi sisa layar. Di layar yang
/// sangat pendek halaman boleh tergulir supaya tidak ada yang terpotong.
class ProgressPage extends StatefulWidget {
  const ProgressPage({super.key, this.refreshToken = 0});

  final int refreshToken;

  @override
  State<ProgressPage> createState() => _ProgressPageState();
}

class _ProgressPageState extends State<ProgressPage> {
  /// Tinggi isi terkecil (kartu atas, berat, dan grafik minimum).
  static const double _minContentHeight = 650;

  /// Dinaikkan saat internet kembali agar kartu memuat ulang datanya.
  int _localRefreshSeed = 0;

  @override
  void initState() {
    super.initState();
    ConnectivityService.instance.addReconnectListener(_onReconnected);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<ProgressProvider>().fetchSummary();
      }
    });
  }

  void _onReconnected() {
    if (!mounted) return;
    setState(() => _localRefreshSeed++);
    context.read<ProgressProvider>().fetchSummary(forceRefresh: true);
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
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = DashboardStyle.of(context);
    // MainPage memakai extendBody; tinggi navbar = padding bawah MediaQuery.
    final navbarInset = MediaQuery.paddingOf(context).bottom;

    final content = Padding(
      padding: EdgeInsets.fromLTRB(20, 2, 20, navbarInset + 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: LangkahCard(key: ValueKey('langkah_${widget.refreshToken + _localRefreshSeed}')),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ScoreTidurCard(
                    key: ValueKey('tidur_${widget.refreshToken + _localRefreshSeed}'),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          const BeratCard(),
          const SizedBox(height: 12),
          const Expanded(child: WeeklyActivityCard()),
        ],
      ),
    );

    return AppPageBackground(
      soft: true,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          bottom: false,
          child: Column(
            children: [
              SizedBox(
                height: 66,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Progress',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            color: s.ink,
                            fontSize: 24,
                            letterSpacing: -0.8,
                          ),
                        ),
                      ),
                      // Tombol chat dalam lingkaran putih.
                      Container(
                        decoration: BoxDecoration(
                          color: s.card,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: s.isDark
                                ? s.hairline
                                : const Color(0xFFF1E4EA),
                          ),
                        ),
                        child: AppHeaderActions(
                          titleColor: s.ink,
                          padRight: false,
                        ),
                      ),
                      const SizedBox(width: 10),
                      const AppAvatarButton(),
                    ],
                  ),
                ),
              ),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final needed = _minContentHeight + navbarInset + 14;
                    if (constraints.maxHeight >= needed) return content;
                    return SingleChildScrollView(
                      child: SizedBox(height: needed, child: content),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
