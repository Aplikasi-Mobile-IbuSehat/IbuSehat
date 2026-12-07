import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:mobile/models/streak_models.dart';
import 'package:mobile/pages/beranda/welcome_dialog.dart';
import 'package:mobile/pages/beranda/widgets/dashboard_style.dart';
import 'package:mobile/pages/beranda/widgets/progress_today_section.dart';
import 'package:mobile/pages/beranda/widgets/weekly_activity_card.dart';
import 'package:mobile/providers/progress_provider.dart';
import 'package:mobile/providers/sleep_provider.dart';
import 'package:mobile/services/api_cache_manager.dart';
import 'package:mobile/services/auth_service.dart';
import 'package:mobile/services/streak_service.dart';
import 'package:mobile/widgets/app_avatar_button.dart';
import 'package:mobile/widgets/app_header_actions.dart';
import 'package:mobile/widgets/app_page_background.dart';
import 'package:provider/provider.dart';
import 'package:mobile/theme/app_colors.dart';

const _pink = AppPalette.rose;
const _pinkSoft = AppPalette.roseSoft;

class BerandaPage extends StatefulWidget {
  const BerandaPage({
    super.key,
    this.onTabSelected,
    this.scrollController,
    this.refreshToken = 0,
  });

  final void Function(int)? onTabSelected;
  final ScrollController? scrollController;
  final int refreshToken;

  @override
  State<BerandaPage> createState() => _BerandaPageState();
}

class _BerandaPageState extends State<BerandaPage> with WidgetsBindingObserver {
  static bool _hasShownWelcomeDialog = false;
  late final ScrollController _scrollController;

  StreakData? _streakData;
  bool _isLoadingStreak = false;

  /// Tanggal melahirkan dari profil, untuk label "Postpartum W4".
  DateTime? _deliveryDate;

  @override
  void initState() {
    super.initState();
    _scrollController = widget.scrollController ?? ScrollController();
    WidgetsBinding.instance.addObserver(this);
    AuthService.instance.profileRevision.addListener(_fetchProfile);
    ConnectivityService.instance.addReconnectListener(_refreshAll);

    final cachedStreak = ApiCacheManager.instance.getCachedSync('streak_data');
    if (cachedStreak is StreakData) {
      _streakData = cachedStreak;
    }

    // Ditunda sampai frame pertama selesai: provider memanggil notifyListeners
    // sinkron, dan itu tidak boleh terjadi saat widget masih dirakit.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _refreshAll();
    });

    if (!_hasShownWelcomeDialog) {
      _hasShownWelcomeDialog = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (context) => const WelcomeDialog(),
        );
      });
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    if (state == AppLifecycleState.resumed) _refreshAll();
  }

  @override
  void didUpdateWidget(BerandaPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.refreshToken != oldWidget.refreshToken) _refreshAll();
  }

  void _refreshAll() {
    _fetchStreakData();
    _fetchSleepData();
    _fetchProgressData();
    _fetchProfile();
  }

  Future<void> _fetchProgressData() async {
    try {
      await context.read<ProgressProvider>().fetchSummary();
    } catch (e) {
      debugPrint('Error fetching progress data: $e');
    }
  }

  Future<void> _fetchSleepData() async {
    try {
      await context.read<SleepProvider>().fetchWeeklySummary();
    } catch (e) {
      debugPrint('Error fetching sleep data: $e');
    }
  }

  Future<void> _fetchProfile() async {
    try {
      final data = await AuthService.instance.fetchProfile();
      final date = DateTime.tryParse(data['delivery_date']?.toString() ?? '');
      if (mounted) setState(() => _deliveryDate = date);
    } catch (_) {
      // Label minggu postpartum hanya disembunyikan.
    }
  }

  Future<void> _fetchStreakData() async {
    if (_isLoadingStreak) return;
    setState(() => _isLoadingStreak = true);

    try {
      final data = await ApiCacheManager.instance.getOrFetch(
        'streak_data',
        () => StreakService().getStreakData(),
      );
      if (mounted && data is StreakData) {
        setState(() {
          _streakData = data;
          _isLoadingStreak = false;
        });
      }
    } catch (e) {
      debugPrint('Error fetching streak data: $e');
      if (mounted) setState(() => _isLoadingStreak = false);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    AuthService.instance.profileRevision.removeListener(_fetchProfile);
    ConnectivityService.instance.removeReconnectListener(_refreshAll);
    if (widget.scrollController == null) _scrollController.dispose();
    super.dispose();
  }

  void resetScrollToTop() {
    if (_scrollController.hasClients) _scrollController.jumpTo(0);
  }

  void _goToTab(int index) => widget.onTabSelected?.call(index);

  /// Minggu ke berapa sejak melahirkan (minggu pertama = W1).
  int? get _postpartumWeek {
    final date = _deliveryDate;
    if (date == null) return null;
    final days = DateUtils.dateOnly(
      DateTime.now(),
    ).difference(DateUtils.dateOnly(date)).inDays;
    if (days < 0) return null;
    return days ~/ 7 + 1;
  }

  /// True bila hari ini sudah tercatat selesai di kalender streak.
  bool get _todayDone {
    final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
    return (_streakData?.calendar ?? const <CalendarDay>[]).any(
      (d) => d.date.startsWith(today) && d.status == 'completed',
    );
  }

  /// Pengingat yang masih perlu dilakukan, dihitung dari data nyata.
  List<_Reminder> _reminders(BuildContext context) {
    final weekly = context.watch<ProgressProvider>().summary?.weekly;
    final sleepPercent = context.watch<SleepProvider>().weeklyProgressPercent;
    return [
      if (_streakData != null && !_todayDone)
        const _Reminder(
          icon: Icons.local_fire_department_rounded,
          color: _pink,
          title: 'Jaga streak hari ini',
          body: 'Selesaikan latihan atau catat kesehatanmu hari ini.',
          tab: 3,
        ),
      if (weekly != null && weekly.workout.percent < 100)
        _Reminder(
          icon: Icons.directions_run_rounded,
          color: _pink,
          title: 'Olahraga ${weekly.workout.percent}% dari target',
          body:
              '${weekly.workout.totalMinutes} dari ${weekly.workout.targetMinutes} menit dalam 7 hari terakhir.',
          tab: 3,
        ),
      if (weekly != null && weekly.water.percent < 100)
        _Reminder(
          icon: Icons.water_drop_rounded,
          color: const Color(0xFF3FA4E8),
          title: 'Air putih ${weekly.water.percent}% dari target',
          body: 'Catat air putih yang sudah Bunda minum hari ini.',
          tab: 2,
        ),
      if (sleepPercent < 100)
        _Reminder(
          icon: Icons.bedtime_rounded,
          color: const Color(0xFF8B5CF6),
          title: 'Tidur $sleepPercent% dari target',
          body: 'Catat sesi tidur Bunda agar progres terpantau.',
          tab: 1,
        ),
    ];
  }

  void _showReminders(List<_Reminder> reminders) {
    final s = DashboardStyle.of(context);
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: s.card,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Pengingat',
                style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  color: s.ink,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                reminders.isEmpty
                    ? 'Semua target 7 hari terakhir sudah tercapai. Hebat, Bunda! 🎉'
                    : 'Dari catatan 7 hari terakhir.',
                style: TextStyle(fontSize: 13, color: s.muted),
              ),
              const SizedBox(height: 12),
              for (final r in reminders)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: r.color.withValues(alpha: s.isDark ? 0.22 : 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(r.icon, color: r.color, size: 21),
                  ),
                  title: Text(
                    r.title,
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: s.ink,
                    ),
                  ),
                  subtitle: Text(
                    r.body,
                    style: TextStyle(fontSize: 12.5, color: s.muted),
                  ),
                  trailing: Icon(Icons.chevron_right_rounded, color: s.muted),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _goToTab(r.tab);
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// Tinggi isi terkecil (sapaan, kartu streak, dan grid metrik) agar
  /// semua muat tanpa gulir. Di layar yang lebih pendek halaman boleh
  /// tergulir supaya tidak ada yang terpotong.
  static const double _minContentHeight = 640;

  @override
  Widget build(BuildContext context) {
    final s = DashboardStyle.of(context);
    // MainPage memakai extendBody, jadi isi halaman berada di belakang
    // navbar; tinggi navbar tersedia sebagai padding bawah MediaQuery.
    final navbarInset = MediaQuery.paddingOf(context).bottom;
    final reminders = _reminders(context);

    final content = Padding(
      padding: EdgeInsets.fromLTRB(20, 2, 20, navbarInset + 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Greeting(postpartumWeek: _postpartumWeek),
          const SizedBox(height: 10),
          WeeklyActivityCard(
            streakData: _streakData,
            onRefreshStreak: _fetchStreakData,
          ),
          const SizedBox(height: 8),
          // Grid metrik mengisi sisa layar sampai tepat di atas navbar.
          Expanded(child: ProgressTodaySection(onTabSelected: _goToTab)),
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
                height: 68,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 16, 0),
                  child: Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: s.isDark
                              ? _pink.withValues(alpha: 0.22)
                              : _pinkSoft,
                          borderRadius: BorderRadius.circular(13),
                        ),
                        child: const Icon(
                          Icons.favorite_rounded,
                          color: _pink,
                          size: 21,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Text(
                              'IBUSEHAT',
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1.2,
                                color: _pink,
                              ),
                            ),
                            Text(
                              'Beranda',
                              style: TextStyle(
                                fontSize: 19,
                                fontWeight: FontWeight.w800,
                                color: s.ink,
                                height: 1.15,
                              ),
                            ),
                          ],
                        ),
                      ),
                      AppHeaderActions(titleColor: s.ink, padRight: false),
                      _ReminderBell(
                        count: reminders.length,
                        color: s.ink,
                        onTap: () => _showReminders(reminders),
                      ),
                      const SizedBox(width: 4),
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
                      controller: _scrollController,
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

class _Reminder {
  const _Reminder({
    required this.icon,
    required this.color,
    required this.title,
    required this.body,
    required this.tab,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String body;

  /// Tab tujuan saat pengingat diketuk.
  final int tab;
}

/// Tanggal, sapaan "Hai, Bunda …", dan pil minggu postpartum.
class _Greeting extends StatelessWidget {
  const _Greeting({required this.postpartumWeek});

  final int? postpartumWeek;

  @override
  Widget build(BuildContext context) {
    final s = DashboardStyle.of(context);
    return ValueListenableBuilder<AuthUser?>(
      valueListenable: AuthService.instance.userNotifier,
      builder: (context, user, _) {
        final firstName = (user?.name.trim().split(RegExp(r'\s+')).first ?? '')
            .trim();
        return Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.calendar_today_rounded,
                        size: 13,
                        color: _pink,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        DateFormat('EEEE, d MMMM', 'id').format(DateTime.now()),
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: s.muted,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    firstName.isEmpty
                        ? 'Hai, Bunda 👋'
                        : 'Hai, Bunda $firstName 👋',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: s.ink,
                      letterSpacing: -0.3,
                    ),
                  ),
                ],
              ),
            ),
            if (postpartumWeek != null) ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: s.isDark
                      ? _pink.withValues(alpha: 0.2)
                      : const Color(0xFFFFF0F5),
                  borderRadius: BorderRadius.circular(99),
                  border: Border.all(color: _pink.withValues(alpha: 0.25)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: const BoxDecoration(
                        color: _pink,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'Postpartum W$postpartumWeek',
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: _pink,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

/// Lonceng pengingat; titik merah muncul bila masih ada pengingat.
class _ReminderBell extends StatelessWidget {
  const _ReminderBell({
    required this.count,
    required this.color,
    required this.onTap,
  });

  final int count;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: count == 0 ? 'Pengingat' : 'Pengingat ($count)',
      onPressed: onTap,
      icon: Stack(
        clipBehavior: Clip.none,
        children: [
          Icon(Icons.notifications_none_rounded, color: color, size: 25),
          if (count > 0)
            Positioned(
              right: 1,
              top: 1,
              child: Container(
                width: 9,
                height: 9,
                decoration: BoxDecoration(
                  color: _pink,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 1.5),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
