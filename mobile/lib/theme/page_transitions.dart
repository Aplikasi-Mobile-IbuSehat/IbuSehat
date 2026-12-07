import 'package:flutter/foundation.dart' show kReleaseMode;
import 'package:flutter/material.dart';
import 'package:mobile/theme/app_colors.dart';
import 'package:mobile/widgets/deferred_page_body.dart';

/// Transisi halaman halus bergaya Instagram, dipakai untuk SEMUA perpindahan
/// halaman di aplikasi:
///
///  - halaman baru meluncur dari kanan dengan kurva melambat (easeOutCubic);
///  - halaman di bawahnya ikut bergeser sedikit ke kiri (parallax) dan
///    meredup tipis, memberi rasa kedalaman;
///  - saat ditutup, gerakan yang sama berbalik;
///  - dialog layar penuh naik dari bawah.
///
/// Ringan: halaman dibungkus `RepaintBoundary`, jadi selama animasi GPU hanya
/// menggeser lapisan yang sudah jadi (tidak melukis ulang isi halaman setiap
/// frame). Isi halaman dibangun pada frame setelah animasi mulai
/// ([DeferredPageBody]) agar animasi tidak tertahan.
class SmoothPageTransitionsBuilder extends PageTransitionsBuilder {
  const SmoothPageTransitionsBuilder();

  @override
  Duration get transitionDuration => const Duration(milliseconds: 320);

  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 280);

  static final Animatable<Offset> _enter = Tween<Offset>(
    begin: const Offset(1, 0),
    end: Offset.zero,
  ).chain(CurveTween(curve: Curves.easeOutCubic));

  static final Animatable<Offset> _enterFromBottom = Tween<Offset>(
    begin: const Offset(0, 1),
    end: Offset.zero,
  ).chain(CurveTween(curve: Curves.easeOutCubic));

  static final Animatable<Offset> _parallax = Tween<Offset>(
    begin: Offset.zero,
    end: const Offset(-0.24, 0),
  ).chain(CurveTween(curve: Curves.easeOutCubic));

  static final Animatable<double> _dim = Tween<double>(
    begin: 0,
    end: 0.10,
  ).chain(CurveTween(curve: Curves.easeOutCubic));

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    // Nama halaman untuk log pengukuran (hanya debug).
    String? label;
    if (!kReleaseMode && route is MaterialPageRoute) {
      try {
        label = (route as dynamic).builder(context).runtimeType.toString();
      } catch (_) {}
    }

    final page = DecoratedBox(
      decoration: BoxDecoration(
        gradient: AppPalette.backgroundGradient(isDark),
      ),
      // Isi halaman dibangun sesudah animasi mulai (on-demand).
      child: DeferredPageBody(
        animation: animation,
        label: label,
        child: child,
      ),
    );

    final slideIn = route.fullscreenDialog ? _enterFromBottom : _enter;

    return SlideTransition(
      // Halaman ini bergeser sedikit saat halaman lain menumpuk di atasnya.
      position: secondaryAnimation.drive(_parallax),
      child: SlideTransition(
        position: animation.drive(slideIn),
        child: RepaintBoundary(
          child: Stack(
            fit: StackFit.passthrough,
            children: [
              page,
              // Peredupan tipis saat tertutup halaman baru.
              Positioned.fill(
                child: IgnorePointer(
                  child: FadeTransition(
                    opacity: secondaryAnimation.drive(_dim),
                    child: const ColoredBox(color: Colors.black),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
