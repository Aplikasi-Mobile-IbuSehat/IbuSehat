import 'package:flutter/material.dart';
import 'package:mobile/pages/beranda/widgets/dashboard_style.dart';
import 'package:mobile/theme/app_colors.dart';

/// Latar halaman utama yang diam di belakang konten (tidak ikut tergulir).
///
/// - Bawaan: gambar gelombang pastel pink-biru (dipakai halaman Progres).
/// - [soft]: gradasi polos pink pucat ke biru langit pucat, tanpa gambar,
///   agar kartu putih terlihat bersih (Beranda & Workout).
///
/// Mode gelap memakai warna latar biasa karena keduanya sangat terang.
class AppPageBackground extends StatelessWidget {
  const AppPageBackground({super.key, required this.child, this.soft = false});

  final Widget child;
  final bool soft;

  static const _asset = 'assets/images/backgrounds/pastel_waves.png';

  /// Warna app bar saat halaman digulir: putih solid (isi di belakangnya
  /// tidak membayang), warna latar biasa di mode gelap.
  static Color scrolledBarColor(BuildContext context) {
    final s = DashboardStyle.of(context);
    return s.isDark ? s.pageBackground : Colors.white;
  }

  @override
  Widget build(BuildContext context) {
    final s = DashboardStyle.of(context);
    if (s.isDark) return ColoredBox(color: s.pageBackground, child: child);

    if (soft) {
      return DecoratedBox(
        decoration: const BoxDecoration(gradient: AppPalette.pageGradient),
        child: child,
      );
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        // Warna dasar senada untuk tepi saat gambar dimuat.
        const ColoredBox(color: Color(0xFFFBF5FD)),
        Image.asset(
          _asset,
          fit: BoxFit.cover,
          alignment: Alignment.topCenter,
          filterQuality: FilterQuality.medium,
          gaplessPlayback: true,
        ),
        child,
      ],
    );
  }
}
