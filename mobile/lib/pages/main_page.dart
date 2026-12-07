import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:mobile/pages/beranda/beranda_page.dart';
import 'package:mobile/pages/diet/diet_page.dart';
import 'package:mobile/pages/progress/progress_page.dart';
import 'package:mobile/pages/settings/settings.dart';
import 'package:mobile/pages/workout/workout_page.dart';
import 'package:mobile/widgets/app_navbar.dart';
import 'package:mobile/pages/beranda/quick_add_fab.dart';
import 'package:mobile/utils/main_tab_request.dart';
import 'package:mobile/services/auth_service.dart';
import 'package:mobile/services/prefetch_service.dart';
import 'package:mobile/services/sync_service.dart';
import 'package:mobile/widgets/custom_toast.dart';

class MainPage extends StatefulWidget {
  const MainPage({
    super.key,
    this.initialIndex = 0,
    this.progressRefreshToken = 0,
  });

  /// Bottom tab:
  /// 0 = Beranda
  /// 1 = Progress
  /// 2 = Diet
  /// 3 = Workout
  /// 4 = Profile
  final int initialIndex;

  final int progressRefreshToken;

  @override
  State<MainPage> createState() => _MainPageState();
}

class _MainPageState extends State<MainPage> with WidgetsBindingObserver {
  late int _currentIndex;
  int _berandaRefreshToken = 0;
  final ScrollController _berandaScrollController = ScrollController();
  DateTime? _lastPressedAt;

  /// Tab yang sudah pernah dibuka. Tab lain belum dibangun, jadi ganti tema
  /// dan buka aplikasi lebih ringan (IndexedStack tetap menjaga state tab
  /// yang sudah dibuka).
  final Set<int> _visited = {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    // Sinkronisasi non-kritis ditunda sampai tampilan pertama selesai, agar
    // tidak berebut CPU/jaringan dengan frame pertama.
    Future<void>.delayed(const Duration(milliseconds: 1200), () {
      if (!mounted) return;
      AuthService.instance.syncUserFromApi();
      SyncService.instance.onSessionStarted();
    });

    _currentIndex = widget.initialIndex.clamp(0, 4);
    Prefetch.onTab(_currentIndex);

    // Permintaan pindah tab dari halaman lain (mis. "Ke Beranda").
    mainTabRequest.addListener(_onTabRequest);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      SyncService.instance.syncAll(includeCatalog: true);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    mainTabRequest.removeListener(_onTabRequest);
    _berandaScrollController.dispose();
    super.dispose();
  }

  void _onTabRequest() {
    final index = mainTabRequest.value;
    if (index == null || !mounted) return;
    mainTabRequest.value = null;
    _onTabSelected(index.clamp(0, 4));
  }

  void _onTabSelected(int index) {
    setState(() {
      if (index == 0 && _currentIndex != 0) {
        _berandaRefreshToken++;
      }
      _currentIndex = index;
    });
    Prefetch.onTab(index);
  }

  Widget _tab(int index, Widget Function() build) =>
      _visited.contains(index) ? build() : const SizedBox.shrink();

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    _visited.add(_currentIndex);

    return WillPopScope(
      onWillPop: () async {
        if (_currentIndex != 0) {
          setState(() {
            _currentIndex = 0;
          });
          return false;
        }

        final now = DateTime.now();
        if (_lastPressedAt == null ||
            now.difference(_lastPressedAt!) > const Duration(seconds: 2)) {
          _lastPressedAt = now;
          CustomToast.show(context, 'Ketuk sekali lagi untuk keluar');
          return false;
        }
        return true;
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: (isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark)
            .copyWith(statusBarColor: Colors.transparent),
        child: Scaffold(
          extendBody: true,
          resizeToAvoidBottomInset: false,
          body: IndexedStack(
            index: _currentIndex,
            children: [
              _tab(
                0,
                () => BerandaPage(
                  refreshToken: _berandaRefreshToken,
                  scrollController: _berandaScrollController,
                  onTabSelected: _onTabSelected,
                ),
              ),
              _tab(
                1,
                () => ProgressPage(refreshToken: widget.progressRefreshToken),
              ),
              _tab(2, () => const DietPage()),
              _tab(3, () => const WorkoutPage()),
              _tab(4, () => const SettingsPage()),
            ],
          ),
          // Navbar melayang; toast keluar-masuk dari belakangnya.
          bottomNavigationBar: AppNavbar(
            currentIndex: _currentIndex,
            onTap: _onTabSelected,
          ),
          floatingActionButton: _currentIndex == 0
              ? QuickAddFab(onAddActivity: () => _onTabSelected(3))
              : null,
        ),
      ),
    );
  }
}
