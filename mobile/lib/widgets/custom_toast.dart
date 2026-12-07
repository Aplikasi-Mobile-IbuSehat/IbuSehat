import 'package:flutter/material.dart';
import 'package:mobile/theme/app_colors.dart';

/// Notifikasi singkat bergaya IbuSehat untuk seluruh aplikasi.
///
/// Dipasang lewat [ScaffoldMessenger], sehingga perilakunya sama dengan
/// SnackBar bawaan Flutter yang tepat untuk UX:
///  - terlukis DI BELAKANG `bottomNavigationBar`/`persistentFooterButtons`
///    (navbar melayang, kolom input) dan keluar-masuk dari belakangnya,
///    bukan menimpa di depannya;
///  - berhenti di atas bar bawah dan tombol aksi melayang, bukan menutupinya;
///  - ikut naik bila keyboard terbuka.
///
/// Letakkan kolom/tombol bawah halaman pada `bottomNavigationBar` Scaffold
/// supaya toast otomatis muncul dari belakangnya.
class CustomToast {
  CustomToast._();

  static const Duration _defaultDuration = Duration(milliseconds: 2800);

  /// Tampilkan toast. Toast sebelumnya diganti.
  static void show(
    BuildContext context,
    String message, {
    bool isError = false,
    Duration duration = _defaultDuration,
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    showOn(
      messenger,
      message,
      isError: isError,
      duration: duration,
      actionLabel: actionLabel,
      onAction: onAction,
    );
  }

  /// Sama seperti [show] untuk pemanggil yang menyimpan `ScaffoldMessenger`
  /// sebelum menutup halaman.
  static void showOn(
    ScaffoldMessengerState messenger,
    String message, {
    bool isError = false,
    Duration duration = _defaultDuration,
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    messenger
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: Colors.transparent,
          elevation: 0,
          padding: EdgeInsets.zero,
          margin: const EdgeInsets.fromLTRB(24, 0, 24, 10),
          duration: duration,
          content: CustomToastWidget(
            message: message,
            isError: isError,
            actionLabel: actionLabel,
            onAction: onAction == null
                ? null
                : () {
                    messenger.hideCurrentSnackBar();
                    onAction();
                  },
          ),
        ),
      );
  }
}

/// Tampilan kartu toast (tanpa animasi; animasi masuk/keluar dari SnackBar).
class CustomToastWidget extends StatelessWidget {
  const CustomToastWidget({
    super.key,
    required this.message,
    this.isError = false,
    this.actionLabel,
    this.onAction,
  });

  final String message;
  final bool isError;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final bg = isError
        ? const Color(0xFFD64545)
        : (isDark ? darkSurface : lightSurface);
    final fg = isError
        ? Colors.white
        : (isDark ? darkTextPrimary : lightTextPrimary);
    final border = isError
        ? const Color(0xFFD64545)
        : (isDark ? darkBorder : AppPalette.cardBorder);

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 16),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.10),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          Icon(
            isError
                ? Icons.error_outline_rounded
                : Icons.check_circle_outline_rounded,
            color: isError ? Colors.white : AppPalette.rose,
            size: 19,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                color: fg,
                fontWeight: FontWeight.w600,
                fontSize: 13.5,
                height: 1.3,
                letterSpacing: -0.1,
              ),
            ),
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(width: 8),
            GestureDetector(
              onTap: onAction,
              behavior: HitTestBehavior.opaque,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
                child: Text(
                  actionLabel!,
                  style: TextStyle(
                    color: isError ? Colors.white : AppPalette.rose,
                    fontWeight: FontWeight.w800,
                    fontSize: 13.5,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
