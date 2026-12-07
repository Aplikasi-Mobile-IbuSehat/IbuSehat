import 'package:flutter/material.dart';
import 'package:mobile/theme/app_colors.dart';

/// Tombol aksi utama seluruh aplikasi (Simpan / Tambah): pil penuh lebar,
/// tinggi 54, warna merek, tanpa bayangan. Sama dengan tombol
/// "Simpan ke Catatan Makanan" di halaman tambah makanan.
class AppActionButton extends StatelessWidget {
  const AppActionButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.loading = false,
    this.loadingLabel,
    this.height = 54,
  });

  final String label;

  /// Null = nonaktif.
  final VoidCallback? onPressed;

  /// Tampilkan spinner dan blokir ketukan.
  final bool loading;

  /// Teks saat [loading]; bila null, hanya spinner.
  final String? loadingLabel;

  final double height;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !loading;

    return SizedBox(
      height: height,
      width: double.infinity,
      child: ElevatedButton(
        onPressed: enabled ? onPressed : null,
        style: ElevatedButton.styleFrom(
          backgroundColor: AppPalette.rose,
          foregroundColor: Colors.white,
          disabledBackgroundColor: AppPalette.rose.withValues(alpha: 0.4),
          disabledForegroundColor: Colors.white,
          elevation: 0,
          shadowColor: Colors.transparent,
          shape: const StadiumBorder(),
        ),
        child: loading
            ? Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.2,
                      color: Colors.white,
                    ),
                  ),
                  if (loadingLabel != null) ...[
                    const SizedBox(width: 10),
                    Text(loadingLabel!, style: _style),
                  ],
                ],
              )
            : Text(label, style: _style),
      ),
    );
  }

  static const TextStyle _style = TextStyle(
    fontSize: 15,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.2,
  );
}

/// Bar tombol aksi yang menempel di bawah layar (sticky floating): latar
/// memudar ke warna halaman, jarak mengikuti area aman. Memakai
/// `viewPadding`, jadi TIDAK ikut naik ketika keyboard terbuka.
///
/// Pasang sebagai `Positioned(left: 0, right: 0, bottom: 0)` di dalam Stack
/// (dengan `resizeToAvoidBottomInset: false`) atau di `bottomNavigationBar`.
class StickyActionBar extends StatelessWidget {
  const StickyActionBar({super.key, required this.child, this.fade = true});

  final Widget child;

  /// Pudarkan isi yang tergulir di belakang bar.
  final bool fade;

  /// Tinggi bar di luar area aman: dipakai halaman untuk memberi ruang di
  /// bawah daftar agar item terakhir tidak tertutup.
  static const double height = 14 + 54 + 12;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = AppPalette.pageBottomColor(isDark);
    final safe = MediaQuery.viewPaddingOf(context).bottom;

    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: fade
            ? LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [bg.withValues(alpha: 0), bg.withValues(alpha: 0.94)],
              )
            : null,
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 14, 20, 12 + safe),
        child: child,
      ),
    );
  }
}

/// Ruang kosong setinggi keyboard, ditaruh di akhir daftar: isi bisa digulir
/// di atas keyboard walau halaman memakai `resizeToAvoidBottomInset: false`.
/// Hanya widget ini yang dibangun ulang saat keyboard bergerak.
class KeyboardSpacer extends StatelessWidget {
  const KeyboardSpacer({super.key});

  @override
  Widget build(BuildContext context) =>
      SizedBox(height: MediaQuery.viewInsetsOf(context).bottom);
}
