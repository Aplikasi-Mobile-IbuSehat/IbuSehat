import 'package:flutter/material.dart';
import 'package:mobile/pages/beranda/widgets/dashboard_style.dart';
import 'package:mobile/theme/app_colors.dart';

/// Latar halaman yang diam di belakang konten (tidak ikut tergulir).
///
/// Satu latar untuk SEMUA halaman: gradasi pink-biru pucat di mode terang,
/// warna polos yang sama di mode gelap. Struktur widget-nya tetap sama di
/// kedua mode, jadi berganti tema tidak membangun ulang isi halaman (posisi
/// gulir tidak kembali ke atas).
class AppPageBackground extends StatelessWidget {
  const AppPageBackground({super.key, required this.child, this.soft = true});

  final Widget child;

  /// Dipertahankan agar pemanggil lama tetap valid; tidak lagi berpengaruh.
  final bool soft;

  /// Warna app bar saat halaman digulir: putih solid (isi di belakangnya
  /// tidak membayang), warna latar biasa di mode gelap.
  static Color scrolledBarColor(BuildContext context) {
    final s = DashboardStyle.of(context);
    return s.isDark ? s.pageBackground : Colors.white;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return DecoratedBox(
      decoration: BoxDecoration(gradient: AppPalette.backgroundGradient(isDark)),
      child: child,
    );
  }
}
