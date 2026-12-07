import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:mobile/pages/settings/edit_health_data_page.dart';
import 'package:mobile/repositories/health_profile_repository.dart';
import 'package:mobile/services/api_cache_manager.dart';
import 'package:mobile/services/auth_service.dart';
import 'package:mobile/theme/app_colors.dart';

/// Gerbang fitur yang memakai data kesehatan (Chatbot AI, program latihan).
///
/// Data lengkap → langsung lanjut. Belum lengkap → popup penjelasan dengan
/// tombol ke halaman Data Kesehatan; simpan valid → lanjut ke fitur,
/// batal → tetap tertutup.
class HealthGate {
  HealthGate._();

  /// Fitur yang terbuka setelah data kesehatan diisi (ditampilkan di popup).
  static const List<({IconData icon, String? svg, String title, String subtitle})>
      _unlockedFeatures = [
    (
      icon: Icons.chat_bubble_outline_rounded,
      // Ikon chatbot yang sama dengan tombol chat di halaman Diet.
      svg: 'assets/icons/message_circle.svg',
      title: 'IbuSehat AI',
      subtitle: 'Tanya jawab seputar nutrisi dan pemulihan',
    ),
    (
      icon: Icons.fitness_center_rounded,
      svg: null,
      title: 'Program Latihan',
      subtitle: 'Latihan yang disesuaikan dengan kondisimu',
    ),
  ];

  /// [showIntro] false: lewati popup dan langsung buka Data Kesehatan
  /// (dipakai saat layar pemanggil sudah menjelaskan sendiri).
  static Future<bool> ensure(
    BuildContext context, {
    bool showIntro = true,
  }) async {
    final auth = AuthService.instance;
    if (auth.healthDataCompleteSync) return true;

    final user = await auth.currentUser;
    if (user != null) {
      final localProfile =
          await HealthProfileRepository.instance.getProfile(user.effectiveId);
      if (localProfile != null && localProfile.isComplete) {
        await auth.setHealthDataComplete(true);
        return true;
      }
    }

    if (!ConnectivityService.instance.isOffline) {
      try {
        await auth.syncUserFromApi().timeout(const Duration(seconds: 3));
      } catch (_) {}
      if (auth.healthDataCompleteSync) return true;
    }
    if (!context.mounted) return false;

    if (showIntro) {
      final proceed = await _showIntroDialog(context);
      if (proceed != true || !context.mounted) return false;
    }

    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => const EditHealthDataPage()),
    );
    return saved == true && auth.healthDataCompleteSync;
  }

  /// Buka [builder] hanya jika data kesehatan sudah/baru saja dilengkapi.
  static Future<void> open(BuildContext context, WidgetBuilder builder) async {
    if (!await ensure(context)) return;
    if (!context.mounted) return;
    await Navigator.of(context).push(MaterialPageRoute(builder: builder));
  }

  static Future<bool?> _showIntroDialog(BuildContext context) {
    return showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        final isDark = Theme.of(dialogContext).brightness == Brightness.dark;
        final surface = isDark ? darkSurface : lightSurface;
        final subtleBg =
            isDark ? const Color(0xFF262626) : lightBackground;
        final borderColor = isDark ? darkBorder : AppPalette.cardBorder;
        final textPrimary = isDark ? darkTextPrimary : lightTextPrimary;
        final textSecondary = isDark ? darkTextSecondary : lightTextSecondary;
        final iconColor = isDark ? darkIcon : lightIcon;

        return Dialog(
          backgroundColor: surface,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          insetPadding: const EdgeInsets.symmetric(horizontal: 24),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
            side: BorderSide(color: borderColor),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 380),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 28, 24, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Hanya logo: tanpa kotak, latar, atau garis tepi.
                  Image.asset(
                    'assets/logo/ibusehat_logo_transparent.webp',
                    width: 72,
                    height: 72,
                    fit: BoxFit.contain,
                  ),
                  const SizedBox(height: 18),
                  Text(
                    'Isi data kesehatan dulu, yuk',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w700,
                      color: textPrimary,
                      letterSpacing: -0.4,
                      height: 1.2,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Lengkapi profil kesehatanmu agar rekomendasi dan fitur berikut sesuai dengan kondisimu:',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13.5,
                      height: 1.45,
                      color: textSecondary,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Container(
                    decoration: BoxDecoration(
                      color: subtleBg,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: borderColor),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (int i = 0; i < _unlockedFeatures.length; i++) ...[
                          _FeatureRow(
                            icon: _unlockedFeatures[i].icon,
                            svg: _unlockedFeatures[i].svg,
                            title: _unlockedFeatures[i].title,
                            subtitle: _unlockedFeatures[i].subtitle,
                            surface: surface,
                            borderColor: borderColor,
                            iconColor: iconColor,
                            textPrimary: textPrimary,
                            textSecondary: textSecondary,
                          ),
                          if (i < _unlockedFeatures.length - 1)
                            Divider(
                              height: 1,
                              thickness: 1,
                              indent: 16,
                              endIndent: 16,
                              color: borderColor,
                            ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 22),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () => Navigator.pop(dialogContext, true),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppPalette.rose,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shadowColor: Colors.transparent,
                        minimumSize: const Size(double.infinity, 48),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: const Text(
                        'Isi Data Kesehatan',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  SizedBox(
                    width: double.infinity,
                    child: TextButton(
                      onPressed: () => Navigator.pop(dialogContext, false),
                      style: TextButton.styleFrom(
                        minimumSize: const Size(double.infinity, 44),
                        foregroundColor: textSecondary,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: Text(
                        'Nanti saja',
                        style: TextStyle(
                          fontSize: 14,
                          color: textSecondary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _FeatureRow extends StatelessWidget {
  const _FeatureRow({
    required this.icon,
    required this.svg,
    required this.title,
    required this.subtitle,
    required this.surface,
    required this.borderColor,
    required this.iconColor,
    required this.textPrimary,
    required this.textSecondary,
  });

  final IconData icon;
  final String? svg;
  final String title;
  final String subtitle;
  final Color surface;
  final Color borderColor;
  final Color iconColor;
  final Color textPrimary;
  final Color textSecondary;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: surface,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: borderColor),
            ),
            child: Center(
              child: svg != null
                  ? SvgPicture.asset(
                      svg!,
                      width: 18,
                      height: 18,
                      colorFilter: ColorFilter.mode(iconColor, BlendMode.srcIn),
                    )
                  : Icon(icon, color: iconColor, size: 18),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 12.5,
                    height: 1.35,
                    color: textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
