import 'package:flutter/material.dart';

// ============================================================
//  Gradient — Card & Tombol
// ============================================================

// Gradient untuk Card (pink muda → pink, palet Progres)
const LinearGradient cardGradient = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xFFF27BA4), Color(0xFFE8487F)],
);

// Gradient untuk Tombol (sama dengan AppPalette.buttonGradient)
const LinearGradient buttonGradient = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xFFF27BA4), Color(0xFFE8487F), Color(0xFFD93A72)],
);

// ============================================================
//  Mode Terang
// ============================================================

const Color lightBackground    = Color(0xFFF5F5F5); // abu sangat terang
const Color lightSurface       = Color(0xFFFFFFFF); // putih untuk card & container
const Color lightTextPrimary   = Color(0xFF111111); // hitam pekat untuk judul
const Color lightTextSecondary = Color(0xFF757575); // abu untuk teks sub/keterangan
const Color lightBorder        = Color(0xFFE0E0E0); // border netral
const Color lightIcon          = Color(0xFF424242); // ikon abu gelap

// ============================================================
//  Mode Gelap
// ============================================================

const Color darkBackground    = Color(0xFF121212); // standar Material dark
const Color darkSurface       = Color(0xFF1E1E1E); // surface card/container
const Color darkTextPrimary   = Color(0xFFEEEEEE); // putih lembut untuk judul
const Color darkTextSecondary = Color(0xFF9E9E9E); // abu untuk teks sub/keterangan
const Color darkBorder        = Color(0xFF2C2C2C); // border gelap
const Color darkIcon          = Color(0xFFBDBDBD); // ikon abu terang

// ============================================================
//  Palet IbuSehat — Pink Pastel & Biru Langit
//  Dipakai halaman Beranda, Streak, Progress, Workout, dan Catat Tidur.
//  Pola nama: <warna> = warna utama (ikon, teks, tombol),
//  <warna>Soft = latar lembut (lingkaran ikon, pil, chip),
//  <warna>Deep = versi gelap untuk teks di atas latar lembut / grafik.
// ============================================================

abstract final class AppPalette {
  // --- Pink (warna utama aplikasi) ---------------------------
  static const Color rose = Color(0xFFE8487F); // tombol, aksen, streak
  static const Color roseLight = Color(0xFFF27BA4); // awal gradasi tombol
  static const Color roseDeep = Color(0xFFD93A72); // akhir gradasi tombol
  static const Color roseGlow = Color(0xFFFF8DB3); // aksen di atas latar gelap
  static const Color roseSoft = Color(0xFFFFE6EF); // latar ikon, pil, chip
  static const Color roseFaint = Color(0xFFFFF1F6); // latar sangat lembut
  // Merah tua: angka & teks di atas latar pink.
  static const Color maroon = Color(0xFFA3325E);

  // --- Biru langit ---------------------------------------------
  static const Color sky = Color(0xFF3FA4E8); // ikon & aksen biru
  static const Color skySoft = Color(0xFFE3F2FD); // latar ikon biru
  static const Color skyDeep = Color(0xFF1B6E99); // biru tua lembut
  // Biru tegas: grafik "tercapai target", langkah.
  static const Color skyStrong = Color(0xFF1479C9);

  // --- Ungu / lavender ------------------------------------------
  static const Color purple = Color(0xFF8B5CF6); // tidur, level Berpengalaman
  static const Color lavender = Color(0xFF7C5CE6); // teks ungu (subjudul)
  static const Color lavenderSoft = Color(0xFFEDE7FF); // latar pil ungu
  static const Color lavenderTrack = Color(0xFFF1EDFA); // latar tab / segmen

  // --- Hijau (berhasil, nutrisi) -------------------------------
  static const Color green = Color(0xFF22A45D);
  // Teks hijau di atas greenSoft.
  static const Color greenDeep = Color(0xFF1E9E5A);
  static const Color greenSoft = Color(0xFFE2F5EA);

  // --- Kuning / oranye (rekor, bangun pagi, kalori) -------------
  static const Color amber = Color(0xFFE0A100);
  static const Color amberDeep = Color(0xFFB7791F); // teks di atas amberSoft
  static const Color amberSoft = Color(0xFFFFF3D6);
  static const Color orange = Color(0xFFF08A24); // ikon api kalori
  static const Color orangeDeep = Color(0xFFC2620E); // teks oranye

  // --- Permukaan ------------------------------------------------
  static const Color sheet = Color(0xFFFFF8FB); // latar lembar konten
  static const Color cardBorder = Color(0xFFF2E6EC); // garis tepi kartu putih
  static const Color track = Color(0xFFF1EFF4); // latar bilah progres

  // --- Gradasi --------------------------------------------------
  /// Latar halaman utama: pink pucat → putih keunguan → biru langit pucat.
  static const LinearGradient pageGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFFFFF4F8), Color(0xFFF8F5FB), Color(0xFFF1F6FC)],
    stops: [0, 0.55, 1],
  );

  /// Tombol utama (mis. "Mulai Latihan Sekarang", "Hitung Skor Tidur").
  static const LinearGradient buttonGradient = LinearGradient(
    colors: [roseLight, rose, roseDeep],
  );

  /// Kartu gelap (kartu streak di halaman Streak Pemulihan).
  static const LinearGradient nightGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF231C3F), Color(0xFF2D2150), Color(0xFF3A1F48)],
  );

  /// Latar halaman mode gelap: satu warna polos yang SAMA di semua halaman
  /// (sama dengan latar Pengaturan), bukan gradasi ungu.
  static const LinearGradient darkPageGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [darkBackground, darkBackground],
  );

  /// Latar semua halaman: terang = [pageGradient], gelap = [darkPageGradient].
  static LinearGradient backgroundGradient(bool isDark) =>
      isDark ? darkPageGradient : pageGradient;

  static Color pageTopColor(bool isDark) =>
      isDark ? darkBackground : pageGradient.colors.first;

  static Color pageBottomColor(bool isDark) =>
      isDark ? darkBackground : pageGradient.colors.last;
}
