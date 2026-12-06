import 'dart:async';

import 'package:app_settings/app_settings.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:mobile/pages/auth/auth_page.dart';
import 'package:mobile/pages/beranda/widgets/dashboard_style.dart';
import 'package:mobile/pages/chatbot/chatbot_page.dart';
import 'package:mobile/pages/settings/bmi_calculator/bmi_calculator_page.dart';
import 'package:mobile/pages/settings/edit_health_data_page.dart';
import 'package:mobile/pages/skincare/skincare_page.dart';
import 'package:mobile/providers/progress_provider.dart';
import 'package:mobile/providers/sleep_provider.dart';
import 'package:mobile/services/auth_service.dart';
import 'package:mobile/services/streak_service.dart';
import 'package:mobile/theme/app_colors.dart';
import 'package:mobile/theme/app_theme.dart';
import 'package:mobile/widgets/app_page_background.dart';
import 'package:mobile/widgets/health_gate.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';

const _danger = Color(0xFFD64545);
const _dangerSoft = Color(0xFFFFF1F2);

/// Tab "Profil & Pengaturan": kartu profil (berat, target, streak), layanan
/// kesehatan nifas, preferensi aplikasi, serta bantuan & keluar akun.
class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage>
    with WidgetsBindingObserver {
  bool _isNotificationEnabled = false;
  AuthUser? _user;
  bool _profileLoading = true;

  double? _weight;
  double? _targetWeight;
  int? _streak;

  static final _kg = NumberFormat('0.0', 'id');

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Rebuild saat data user berubah (mis. setelah data kesehatan disimpan).
    AuthService.instance.userNotifier.addListener(_onUserChanged);
    AuthService.instance.profileRevision.addListener(_loadStats);
    _loadUser();
    _loadStats();
    _checkNotificationPermission();
  }

  void _onUserChanged() {
    final updatedUser = AuthService.instance.userNotifier.value;
    if (!mounted || updatedUser == null) return;
    setState(() {
      _user = updatedUser;
      _profileLoading = false;
    });
  }

  Future<void> _checkNotificationPermission() async {
    final status = await Permission.notification.status;
    if (mounted) {
      setState(() => _isNotificationEnabled = status.isGranted);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _checkNotificationPermission();
    }
  }

  @override
  void dispose() {
    AuthService.instance.userNotifier.removeListener(_onUserChanged);
    AuthService.instance.profileRevision.removeListener(_loadStats);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _loadUser() async {
    final cachedUser = await AuthService.instance.currentUser;
    if (!mounted) return;
    setState(() {
      _user = cachedUser;
      _profileLoading = false;
    });

    final avatar = _avatarUrl();
    if (avatar.isNotEmpty) {
      unawaited(precacheImage(NetworkImage(avatar), context));
    }

    if (await AuthService.instance.isLoggedIn) {
      await AuthService.instance.syncUserFromApi();
      final freshUser = await AuthService.instance.currentUser;
      if (!mounted || freshUser == null) return;
      setState(() => _user = freshUser);
      final freshAvatar = _avatarUrl();
      if (freshAvatar.isNotEmpty) {
        unawaited(precacheImage(NetworkImage(freshAvatar), context));
      }
    }
  }

  /// Berat, target, dan streak untuk tiga kotak di kartu profil.
  Future<void> _loadStats() async {
    try {
      final data = await AuthService.instance.fetchProfile();
      if (!mounted) return;
      setState(() {
        _weight = (data['weight'] as num?)?.toDouble();
        _targetWeight = (data['target_weight'] as num?)?.toDouble();
      });
    } catch (_) {
      // Kotak tampil "–" bila gagal dimuat.
    }
    try {
      final streak = await StreakService().getStreakData();
      if (mounted) setState(() => _streak = streak.streakActive);
    } catch (_) {}
  }

  String _avatarUrl() {
    final u = _user;
    if (u?.avatarUrl != null && u!.avatarUrl!.isNotEmpty) {
      return u.avatarUrl!;
    }
    final name = Uri.encodeComponent(u?.name ?? 'User');
    return 'https://ui-avatars.com/api/?name=$name&background=FFE6EF&color=E8487F&size=256';
  }

  void _openHealthData() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const EditHealthDataPage()),
    );
  }

  Future<void> _onNotificationChanged(bool val) async {
    if (val && !_isNotificationEnabled) {
      final result = await Permission.notification.request();
      if (result.isGranted) {
        setState(() => _isNotificationEnabled = true);
      } else if (result.isPermanentlyDenied) {
        await AppSettings.openAppSettings(type: AppSettingsType.notification);
      }
    } else if (!val && _isNotificationEnabled) {
      // Izin tidak bisa dicabut dari aplikasi; buka pengaturan sistem.
      await AppSettings.openAppSettings(type: AppSettingsType.notification);
    }
  }

  Future<bool?> _showLogoutBottomSheet() {
    final s = DashboardStyle.of(context);

    return showModalBottomSheet<bool>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (sheetContext) {
        return Container(
          decoration: BoxDecoration(
            color: s.card,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          ),
          padding: const EdgeInsets.only(bottom: 36),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 36,
                height: 4,
                margin: const EdgeInsets.symmetric(vertical: 12),
                decoration: BoxDecoration(
                  color: s.hairline,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 8),
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: s.isDark
                      ? _danger.withValues(alpha: 0.18)
                      : _dangerSoft,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Icon(
                  Icons.logout_rounded,
                  color: _danger,
                  size: 28,
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'Keluar dari akun?',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: s.ink,
                  letterSpacing: -0.3,
                ),
              ),
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 40),
                child: Text(
                  'Kamu akan keluar dari sesi ini. Data dan progres kamu tetap tersimpan.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 14, color: s.muted, height: 1.5),
                ),
              ),
              const SizedBox(height: 28),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: () => Navigator.pop(sheetContext, true),
                    icon: const Icon(Icons.logout_rounded, size: 18),
                    label: const Text('Ya, keluar sekarang'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _danger,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      textStyle: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: SizedBox(
                  width: double.infinity,
                  child: TextButton(
                    onPressed: () => Navigator.pop(sheetContext, false),
                    style: TextButton.styleFrom(
                      foregroundColor: s.muted,
                      backgroundColor: s.isDark
                          ? s.track
                          : const Color(0xFFF4F4F7),
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      textStyle: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    child: const Text('Batal'),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _handleLogout() async {
    final navigator = Navigator.of(context);
    final progressProvider = context.read<ProgressProvider>();
    final sleepProvider = context.read<SleepProvider>();
    final confirmed = await _showLogoutBottomSheet();
    if (confirmed != true || !mounted) return;

    await AuthService.instance.signOut();
    progressProvider.clear();
    sleepProvider.clear();
    navigator.pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const AuthPage()),
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = DashboardStyle.of(context);
    // MainPage memakai extendBody; tinggi navbar = padding bawah MediaQuery.
    final navbarInset = MediaQuery.paddingOf(context).bottom;

    return AppPageBackground(
      soft: true,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          bottom: false,
          child: ListView(
            padding: EdgeInsets.fromLTRB(20, 14, 20, navbarInset + 24),
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'IBUSEHAT',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.4,
                            color: AppPalette.rose,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Profil & Pengaturan',
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.6,
                            color: s.ink,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Tooltip(
                    message: 'Ubah data kesehatan',
                    child: Material(
                      color: s.card,
                      shape: CircleBorder(
                        side: BorderSide(
                          color: s.isDark ? s.hairline : AppPalette.cardBorder,
                        ),
                      ),
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: _openHealthData,
                        child: SizedBox(
                          width: 46,
                          height: 46,
                          child: Icon(
                            Icons.edit_outlined,
                            size: 21,
                            color: s.ink,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              _profileCard(s),
              const SizedBox(height: 22),
              const _SectionLabel('LAYANAN & KESEHATAN NIFAS'),
              _Group(
                children: [
                  _MenuRow(
                    icon: Icons.favorite_border_rounded,
                    color: AppPalette.rose,
                    bg: AppPalette.roseSoft,
                    title: 'Data Kesehatan & Nifas',
                    trailingBadge: _user?.healthDataComplete == true
                        ? 'Lengkap'
                        : 'Belum lengkap',
                    badgeComplete: _user?.healthDataComplete == true,
                    onTap: _openHealthData,
                  ),
                  _MenuRow(
                    icon: Icons.calculate_outlined,
                    color: AppPalette.sky,
                    bg: AppPalette.skySoft,
                    title: 'Kalkulator Berat Badan Ideal',
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const BMICalculatorPage(),
                      ),
                    ),
                  ),
                  _MenuRow(
                    icon: Icons.auto_awesome_outlined,
                    color: AppPalette.rose,
                    bg: AppPalette.roseSoft,
                    title: 'Perawatan & Skincare Ibu',
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const SkincarePage()),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 22),
              const _SectionLabel('PREFERENSI APLIKASI'),
              _Group(
                children: [
                  _MenuRow(
                    icon: Icons.notifications_none_rounded,
                    color: AppPalette.sky,
                    bg: AppPalette.skySoft,
                    title: 'Notifikasi Harian',
                    trailing: CupertinoSwitch(
                      activeTrackColor: AppPalette.rose,
                      value: _isNotificationEnabled,
                      onChanged: _onNotificationChanged,
                    ),
                  ),
                  _themeRow(s),
                ],
              ),
              const SizedBox(height: 22),
              const _SectionLabel('BANTUAN & AKUN'),
              _Group(
                children: [
                  _MenuRow(
                    icon: Icons.chat_bubble_outline_rounded,
                    color: AppPalette.sky,
                    bg: AppPalette.skySoft,
                    title: 'Konsultasi Bidan & Bantuan',
                    onTap: () =>
                        HealthGate.open(context, (_) => const ChatbotPage()),
                  ),
                  _MenuRow(
                    icon: Icons.logout_rounded,
                    color: _danger,
                    bg: _dangerSoft,
                    title: 'Keluar Akun',
                    danger: true,
                    onTap: _handleLogout,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Kartu profil: foto bercincin pink, nama, email, dan tiga statistik.
  Widget _profileCard(DashboardStyle s) {
    final name = _user?.name ?? (_profileLoading ? 'Memuat…' : 'Pengguna');
    final email = _user?.email ?? '';
    String kg(double? v) => v == null ? '–' : _kg.format(v);

    return Container(
      decoration: BoxDecoration(
        color: s.card,
        borderRadius: BorderRadius.circular(24),
        boxShadow: s.isDark
            ? null
            : [
                BoxShadow(
                  color: AppPalette.rose.withValues(alpha: 0.08),
                  blurRadius: 22,
                  offset: const Offset(0, 8),
                ),
              ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(height: 5, color: AppPalette.rose),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    SizedBox(
                      width: 76,
                      height: 76,
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Container(
                            width: 76,
                            height: 76,
                            padding: const EdgeInsets.all(3),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: AppPalette.rose,
                                width: 2,
                              ),
                            ),
                            child: ClipOval(
                              child: Image.network(
                                _avatarUrl(),
                                fit: BoxFit.cover,
                                gaplessPlayback: true,
                                cacheWidth: 240,
                                cacheHeight: 240,
                                errorBuilder: (context, error, stack) =>
                                    Container(
                                      color: AppPalette.roseSoft,
                                      child: const Icon(
                                        Icons.person_rounded,
                                        size: 36,
                                        color: AppPalette.rose,
                                      ),
                                    ),
                              ),
                            ),
                          ),
                          if (_user?.healthDataComplete == true)
                            Positioned(
                              right: -2,
                              bottom: -2,
                              child: Container(
                                width: 24,
                                height: 24,
                                decoration: BoxDecoration(
                                  color: AppPalette.skyStrong,
                                  shape: BoxShape.circle,
                                  border: Border.all(color: s.card, width: 2),
                                ),
                                child: const Icon(
                                  Icons.check_rounded,
                                  size: 14,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: s.ink,
                            ),
                          ),
                          if (email.isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(
                              email,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 13, color: s.muted),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Divider(
                  height: 1,
                  color: s.isDark ? s.hairline : AppPalette.cardBorder,
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: _StatBox(
                        label: 'Berat Saat Ini',
                        value: kg(_weight),
                        unit: 'kg',
                        labelColor: s.muted,
                        valueColor: s.ink,
                        bg: s.isDark ? s.track : const Color(0xFFF6F7FB),
                        border: s.isDark ? s.hairline : const Color(0xFFEDEEF4),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _StatBox(
                        label: 'Target Ideal',
                        value: kg(_targetWeight),
                        unit: 'kg',
                        labelColor: AppPalette.skyStrong,
                        valueColor: AppPalette.skyStrong,
                        bg: s.isDark
                            ? AppPalette.sky.withValues(alpha: 0.18)
                            : AppPalette.skySoft,
                        border: AppPalette.sky.withValues(alpha: 0.35),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _StatBox(
                        label: 'Streak Sehat',
                        value: _streak == null ? '–' : '$_streak Hari',
                        unit: _streak == null ? '' : '🔥',
                        labelColor: s.muted,
                        valueColor: AppPalette.rose,
                        bg: s.isDark
                            ? AppPalette.rose.withValues(alpha: 0.15)
                            : AppPalette.roseFaint,
                        border: AppPalette.rose.withValues(alpha: 0.2),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Baris "Tema Tampilan" dengan pilihan Terang / Gelap / Sistem.
  Widget _themeRow(DashboardStyle s) {
    const options = [
      (AppThemePreference.light, 'Terang', Icons.light_mode_outlined),
      (AppThemePreference.dark, 'Gelap', Icons.dark_mode_outlined),
      (AppThemePreference.system, 'Sistem', Icons.desktop_windows_outlined),
    ];

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const _IconTile(
                icon: Icons.cloud_outlined,
                color: AppPalette.rose,
                bg: AppPalette.roseSoft,
              ),
              const SizedBox(width: 14),
              Text(
                'Tema Tampilan',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: s.ink,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          AnimatedBuilder(
            animation: appThemeController,
            builder: (context, _) => Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: s.isDark ? s.track : const Color(0xFFF1F3F8),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  for (final (pref, label, icon) in options)
                    Expanded(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => appThemeController.setPreference(pref),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          padding: const EdgeInsets.symmetric(vertical: 9),
                          decoration: BoxDecoration(
                            color: appThemeController.preference == pref
                                ? s.card
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(11),
                            boxShadow: appThemeController.preference == pref
                                ? [
                                    BoxShadow(
                                      color: Colors.black.withValues(
                                        alpha: 0.06,
                                      ),
                                      blurRadius: 6,
                                      offset: const Offset(0, 2),
                                    ),
                                  ]
                                : null,
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                icon,
                                size: 16,
                                color: appThemeController.preference == pref
                                    ? AppPalette.rose
                                    : s.muted,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                label,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight:
                                      appThemeController.preference == pref
                                      ? FontWeight.w800
                                      : FontWeight.w600,
                                  color: appThemeController.preference == pref
                                      ? AppPalette.rose
                                      : s.muted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Komponen ──────────────────────────────────────────────────

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final s = DashboardStyle.of(context);
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 10),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w800,
          letterSpacing: 1,
          color: s.muted,
        ),
      ),
    );
  }
}

/// Kartu putih berisi beberapa baris dengan garis pemisah.
class _Group extends StatelessWidget {
  const _Group({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final s = DashboardStyle.of(context);
    return Container(
      decoration: BoxDecoration(
        color: s.card,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: s.isDark ? s.hairline : AppPalette.cardBorder,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0)
              Divider(
                height: 1,
                color: s.isDark ? s.hairline : const Color(0xFFF2EEF3),
              ),
            children[i],
          ],
        ],
      ),
    );
  }
}

class _IconTile extends StatelessWidget {
  const _IconTile({required this.icon, required this.color, required this.bg});

  final IconData icon;
  final Color color;
  final Color bg;

  @override
  Widget build(BuildContext context) {
    final s = DashboardStyle.of(context);
    return Container(
      width: 42,
      height: 42,
      decoration: BoxDecoration(
        color: s.isDark ? color.withValues(alpha: 0.2) : bg,
        borderRadius: BorderRadius.circular(13),
      ),
      child: Icon(icon, size: 21, color: color),
    );
  }
}

class _MenuRow extends StatelessWidget {
  const _MenuRow({
    required this.icon,
    required this.color,
    required this.bg,
    required this.title,
    this.onTap,
    this.trailing,
    this.trailingBadge,
    this.badgeComplete = false,
    this.danger = false,
  });

  final IconData icon;
  final Color color;
  final Color bg;
  final String title;
  final VoidCallback? onTap;
  final Widget? trailing;
  final String? trailingBadge;
  final bool badgeComplete;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final s = DashboardStyle.of(context);
    return Material(
      color: danger
          ? (s.isDark ? _danger.withValues(alpha: 0.1) : _dangerSoft)
          : Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              _IconTile(icon: icon, color: color, bg: bg),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: danger ? _danger : s.ink,
                  ),
                ),
              ),
              if (trailingBadge != null) ...[
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: badgeComplete
                        ? (s.isDark
                              ? AppPalette.sky.withValues(alpha: 0.2)
                              : AppPalette.skySoft)
                        : (s.isDark
                              ? AppPalette.amber.withValues(alpha: 0.2)
                              : AppPalette.amberSoft),
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text(
                    trailingBadge!,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: badgeComplete
                          ? AppPalette.skyStrong
                          : AppPalette.amberDeep,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
              ],
              trailing ??
                  Icon(
                    Icons.chevron_right_rounded,
                    color: danger ? _danger : s.muted,
                  ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatBox extends StatelessWidget {
  const _StatBox({
    required this.label,
    required this.value,
    required this.unit,
    required this.labelColor,
    required this.valueColor,
    required this.bg,
    required this.border,
  });

  final String label;
  final String value;
  final String unit;
  final Color labelColor;
  final Color valueColor;
  final Color bg;
  final Color border;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: border),
      ),
      child: Column(
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: labelColor,
            ),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: value,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: valueColor,
                    ),
                  ),
                  if (unit.isNotEmpty)
                    TextSpan(
                      text: ' $unit',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: valueColor.withValues(alpha: 0.75),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
