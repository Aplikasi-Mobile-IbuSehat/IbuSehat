import 'dart:async';

import 'package:app_settings/app_settings.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:intl/intl.dart';
import 'package:mobile/pages/auth/auth_page.dart';
import 'package:mobile/pages/beranda/widgets/dashboard_style.dart';
import 'package:mobile/pages/settings/bmi_calculator/bmi_calculator_page.dart';
import 'package:mobile/pages/settings/edit_health_data_page.dart';
import 'package:mobile/pages/skincare/skincare_page.dart';
import 'package:mobile/providers/progress_provider.dart';
import 'package:mobile/providers/sleep_provider.dart';
import 'package:mobile/services/api_cache_manager.dart';
import 'package:mobile/services/auth_service.dart';
import 'package:mobile/services/streak_service.dart';
import 'package:mobile/theme/app_colors.dart';
import 'package:mobile/theme/app_theme.dart';
import 'package:mobile/widgets/app_page_background.dart';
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

  /// Pilihan tema yang ditampilkan di kontrol segmen. Berpindah seketika;
  /// tema aplikasi baru diterapkan sesudah gerak segmen selesai supaya dua
  /// pekerjaan berat tidak menumpuk di frame yang sama (sumber kedipan).
  AppThemePreference _themeChoice = appThemeController.preference;
  Timer? _themeApplyTimer;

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
    _themeApplyTimer?.cancel();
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
    // Hangatkan cache dari penyimpanan lokal dulu (cepat, tanpa jaringan).
    unawaited(ApiCacheManager.instance.getCached('user_health_profile'));
    try {
      final data = await AuthService.instance.fetchProfile();
      // Simpan di cache memori: halaman Data Kesehatan terbuka langsung terisi.
      ApiCacheManager.instance.set('user_health_profile', data);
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
    final healthComplete = _user?.healthDataComplete == true;

    return AppPageBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          bottom: false,
          child: ListView(
            padding: EdgeInsets.fromLTRB(16, 8, 16, navbarInset + 24),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 8, 4, 18),
                child: Text(
                  'Pengaturan',
                  style: TextStyle(
                    fontSize: 32,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -1,
                    color: s.ink,
                  ),
                ),
              ),
              _profileCard(s),
              const SizedBox(height: 26),
              const _SectionLabel('Kesehatan'),
              _Group(
                children: [
                  _MenuRow(
                    icon: 'heart',
                    color: AppPalette.rose,
                    title: 'Data Kesehatan & Nifas',
                    value: healthComplete ? 'Lengkap' : 'Belum lengkap',
                    valueColor: healthComplete
                        ? AppPalette.green
                        : (s.isDark ? AppPalette.amber : AppPalette.amberDeep),
                    onTap: _openHealthData,
                  ),
                  _MenuRow(
                    icon: 'calculator',
                    color: AppPalette.sky,
                    title: 'Kalkulator Berat Badan Ideal',
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const BMICalculatorPage(),
                      ),
                    ),
                  ),
                  _MenuRow(
                    icon: 'sparkles',
                    color: AppPalette.purple,
                    title: 'Perawatan & Skincare Ibu',
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const SkincarePage()),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 26),
              const _SectionLabel('Preferensi'),
              _Group(
                children: [
                  _MenuRow(
                    icon: 'bell',
                    color: AppPalette.amber,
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
              const SizedBox(height: 26),
              _Group(
                tint: s.isDark ? _danger.withValues(alpha: 0.12) : _dangerSoft,
                children: [
                  _MenuRow(
                    icon: 'log_out',
                    color: _danger,
                    title: 'Keluar',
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

  /// Kartu profil: gradasi pink-biru lembut, foto bercincin, lalu tiga
  /// angka ringkas berwarna.
  Widget _profileCard(DashboardStyle s) {
    final name = _user?.name ?? (_profileLoading ? 'Memuat…' : 'Pengguna');
    final email = _user?.email ?? '';
    String kg(double? v) => v == null ? '–' : _kg.format(v);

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
          InkWell(
            onTap: _openHealthData,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 18, 12, 14),
              child: Row(
                children: [
                  Container(
                    width: 66,
                    height: 66,
                    padding: const EdgeInsets.all(2.5),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: AppPalette.rose, width: 2),
                    ),
                    child: ClipOval(
                      child: Image.network(
                        _avatarUrl(),
                        fit: BoxFit.cover,
                        gaplessPlayback: true,
                        cacheWidth: 200,
                        cacheHeight: 200,
                        errorBuilder: (context, error, stack) => Container(
                          color: AppPalette.roseSoft,
                          child: const Icon(
                            Icons.person_rounded,
                            size: 30,
                            color: AppPalette.rose,
                          ),
                        ),
                      ),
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
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.3,
                            color: s.ink,
                          ),
                        ),
                        if (email.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            email,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 13.5, color: s.muted),
                          ),
                        ],
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_right_rounded, size: 22, color: s.muted),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 14),
            child: Row(
              children: [
                _StatTile(
                  label: 'Berat',
                  value: kg(_weight),
                  unit: 'kg',
                  isDark: s.isDark,
                ),
                const SizedBox(width: 8),
                _StatTile(
                  label: 'Target',
                  value: kg(_targetWeight),
                  unit: 'kg',
                  isDark: s.isDark,
                ),
                const SizedBox(width: 8),
                _StatTile(
                  label: 'Streak',
                  value: _streak == null ? '–' : '$_streak',
                  unit: _streak == null ? '' : 'hari',
                  isDark: s.isDark,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Baris "Tema Tampilan" dengan kontrol segmen ala iOS.
  Widget _themeRow(DashboardStyle s) {
    const labels = {
      AppThemePreference.light: 'Terang',
      AppThemePreference.dark: 'Gelap',
      AppThemePreference.system: 'Sistem',
    };

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const _IconTile(icon: 'moon', color: AppPalette.lavender),
              const SizedBox(width: 12),
              Text(
                'Tema Tampilan',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                  color: s.ink,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: CupertinoSlidingSegmentedControl<AppThemePreference>(
              groupValue: _themeChoice,
              backgroundColor: s.isDark ? s.track : const Color(0xFFF1F1F5),
              thumbColor: s.isDark ? const Color(0xFF3A3A44) : Colors.white,
              onValueChanged: (pref) {
                if (pref == null || pref == _themeChoice) return;
                setState(() => _themeChoice = pref);
                _themeApplyTimer?.cancel();
                _themeApplyTimer = Timer(
                  const Duration(milliseconds: 230),
                  () => appThemeController.setPreference(pref),
                );
              },
              children: {
                for (final e in labels.entries)
                  e.key: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 7),
                    child: Text(
                      e.value,
                      style: TextStyle(
                        fontFamily: AppTheme.defaultFontFamily,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: _themeChoice == e.key ? s.ink : s.muted,
                      ),
                    ),
                  ),
              },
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
      padding: const EdgeInsets.only(left: 16, bottom: 7),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 13.5,
          fontWeight: FontWeight.w600,
          color: s.muted,
        ),
      ),
    );
  }
}

/// Kelompok baris bergaya iOS: kartu membulat dengan pemisah tipis yang
/// dimulai dari tepi teks.
class _Group extends StatelessWidget {
  const _Group({required this.children, this.tint});

  final List<Widget> children;

  /// Warna kartu; bawaan putih (kartu tema).
  final Color? tint;

  @override
  Widget build(BuildContext context) {
    final s = DashboardStyle.of(context);
    return Container(
      decoration: BoxDecoration(
        color: tint ?? s.card,
        borderRadius: BorderRadius.circular(18),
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
                height: 0.5,
                thickness: 0.5,
                indent: 62,
                color: s.isDark ? s.hairline : const Color(0xFFEDE8EE),
              ),
            children[i],
          ],
        ],
      ),
    );
  }
}

/// Ikon bulat-lembut dalam kotak berwarna tipis (gaya sama dengan navbar).
class _IconTile extends StatelessWidget {
  const _IconTile({required this.icon, required this.color});

  final String icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final s = DashboardStyle.of(context);
    return Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        color: color.withValues(alpha: s.isDark ? 0.22 : 0.13),
        borderRadius: BorderRadius.circular(11),
      ),
      alignment: Alignment.center,
      child: SvgPicture.asset(
        'assets/icons/settings/$icon.svg',
        width: 20,
        height: 20,
        colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
      ),
    );
  }
}

class _MenuRow extends StatelessWidget {
  const _MenuRow({
    required this.icon,
    required this.color,
    required this.title,
    this.onTap,
    this.trailing,
    this.value,
    this.valueColor,
    this.danger = false,
  });

  final String icon;
  final Color color;
  final String title;
  final VoidCallback? onTap;
  final Widget? trailing;
  final String? value;
  final Color? valueColor;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final s = DashboardStyle.of(context);
    final vertical = trailing != null ? 9.0 : 11.0;

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: EdgeInsets.fromLTRB(14, vertical, 12, vertical),
        child: Row(
          children: [
            _IconTile(icon: icon, color: color),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: danger ? FontWeight.w600 : FontWeight.w500,
                  color: danger ? _danger : s.ink,
                ),
              ),
            ),
            if (value != null) ...[
              Text(
                value!,
                style: TextStyle(
                  fontSize: 14,
                  color: valueColor ?? s.muted,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(width: 4),
            ],
            if (trailing != null)
              Padding(padding: const EdgeInsets.only(right: 4), child: trailing)
            else if (onTap != null && !danger)
              Icon(Icons.chevron_right_rounded, size: 22, color: s.faint),
          ],
        ),
      ),
    );
  }
}

/// Satu angka ringkas di kartu profil, berlatar warna tipis.
class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.label,
    required this.value,
    required this.unit,
    required this.isDark,
  });

  final String label;
  final String value;
  final String unit;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final s = DashboardStyle.of(context);
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 6),
        decoration: BoxDecoration(
          color: isDark ? s.track : const Color(0xFFF6F6F8),
          borderRadius: BorderRadius.circular(15),
        ),
        child: Column(
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: value,
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.4,
                        color: s.ink,
                      ),
                    ),
                    if (unit.isNotEmpty)
                      TextSpan(
                        text: ' $unit',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: s.muted,
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 2),
            Text(label, style: TextStyle(fontSize: 12.5, color: s.muted)),
          ],
        ),
      ),
    );
  }
}
