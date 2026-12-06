import 'package:flutter/material.dart';
import 'package:mobile/theme/app_colors.dart';

/// Token visual khusus dashboard (Beranda).
///
/// Prinsip: permukaan netral dan tenang; warna hanya dipakai untuk data
/// (rantai streak dan cincin progres), bukan untuk dekorasi.
class DashboardStyle {
  DashboardStyle._(this.isDark);

  factory DashboardStyle.of(BuildContext context) =>
      DashboardStyle._(Theme.of(context).brightness == Brightness.dark);

  final bool isDark;

  /// Aksen tombol/teks interaktif.
  static const Color iris = Color(0xFF7C5CE6);

  /// Kartu streak: gelap pekat keunguan, sama di mode terang & gelap.
  static const Color streakSurface = Color(0xFF1E1A2B);

  /// Satu-satunya aksen terang di kartu streak (rantai).
  static const Color streakAccent = Color(0xFFF27BA4);

  // Warna metrik, hanya untuk cincin progres & ikon.
  static const Color workout = Color(0xFF7C5CE6);
  static const Color water = Color(0xFF1479C9);
  static const Color nutrition = Color(0xFF1E9E5A);
  static const Color sleep = Color(0xFFE8487F);

  static const double radius = 22;

  // ---------------------------------------------------------------------------
  // Nuansa pink pastel (Beranda), selaras dengan halaman Diet.
  // ---------------------------------------------------------------------------

  /// Aksen pink utama: rantai streak, tombol, tautan.
  static const Color rose = AppPalette.rose;

  /// Latar halaman Beranda: putih kemerahmudaan yang sangat lembut.
  Color get blushPage => isDark ? darkBackground : const Color(0xFFFCF7F9);

  /// Kartu pink pastel (kartu utama Beranda).
  Color get blushCard =>
      isDark ? const Color(0xFF3A2230) : const Color(0xFFFFE6EF);

  /// Tombol/pil pink lembut, mis. "Lihat progress".
  Color get blushPill =>
      isDark ? const Color(0x33E8487F) : const Color(0xFFFFE6EF);

  Color get blushInk =>
      isDark ? const Color(0xFFFFE6EF) : const Color(0xFF3A1E2A);
  Color get blushMuted =>
      isDark ? const Color(0xFFCFA6B7) : const Color(0xFF94667A);
  Color get blushTrack =>
      isDark ? const Color(0x33FFFFFF) : const Color(0xFFFFE6EF);

  /// Kartu putih dengan bayangan pink sangat halus (tanpa garis tepi).
  BoxDecoration softCardDecoration() => BoxDecoration(
    color: card,
    borderRadius: BorderRadius.circular(radius),
    border: isDark ? Border.all(color: hairline) : null,
    boxShadow: isDark
        ? null
        : [
            BoxShadow(
              color: rose.withValues(alpha: 0.08),
              blurRadius: 20,
              offset: const Offset(0, 6),
            ),
          ],
  );

  Color get pageBackground => isDark ? darkBackground : const Color(0xFFF3F3F5);

  Color get card => isDark ? darkSurface : lightSurface;
  Color get hairline =>
      isDark ? const Color(0xFF2C2C30) : const Color(0xFFE8E8EC);
  Color get ink => isDark ? darkTextPrimary : const Color(0xFF17161C);
  Color get muted => isDark ? darkTextSecondary : const Color(0xFF6E6C78);
  Color get faint => isDark ? const Color(0xFF55545C) : const Color(0xFFC4C3CB);
  Color get track => isDark ? const Color(0xFF2C2C30) : const Color(0xFFEDEDF1);

  /// Kartu putih dengan garis tipis dan bayangan netral yang halus.
  BoxDecoration cardDecoration() => BoxDecoration(
    color: card,
    borderRadius: BorderRadius.circular(radius),
    border: Border.all(color: hairline),
    boxShadow: isDark
        ? null
        : [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 14,
              offset: const Offset(0, 4),
            ),
          ],
  );

  /// Teks kecil penanda bagian.
  TextStyle get eyebrow =>
      TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: ink);

  /// Angka besar dengan digit selebar seragam supaya tidak "melompat".
  TextStyle figure(double size, {Color? color}) => TextStyle(
    fontSize: size,
    fontWeight: FontWeight.w800,
    height: 1.0,
    letterSpacing: -size * 0.04,
    color: color ?? ink,
    fontFeatures: const [FontFeature.tabularFigures()],
  );
}
