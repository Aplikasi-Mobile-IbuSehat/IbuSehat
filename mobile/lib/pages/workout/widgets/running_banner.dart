import 'package:flutter/material.dart';
import 'package:mobile/screens/tracking_screen.dart';

/// Kartu "Mulai Melangkah" berupa satu gambar banner utuh
/// (assets/images/banners/mulai_melangkah.png). Desain, teks, dan warnanya
/// tidak diubah; seluruh kartu bisa diketuk untuk mulai melacak langkah.
class RunningBanner extends StatelessWidget {
  const RunningBanner({super.key});

  static const _asset = 'assets/images/banners/mulai_melangkah.png';

  // Ukuran file PNG (piksel).
  static const double _imageWidth = 1774;
  static const double _imageHeight = 887;

  // Area kartu di dalam PNG. Di luar area ini ada latar putih yang tidak
  // termasuk desain, jadi dipotong dan sudutnya dibulatkan mengikuti kartu.
  static const double _cardLeft = 17;
  static const double _cardTop = 16;
  static const double _cardWidth = 1745;
  static const double _cardHeight = 848;
  static const double _cardRadius = 96;

  void _open(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const TrackingScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        // Skala mengikuti lebar yang tersedia, rasio kartu tetap.
        final scale = constraints.maxWidth / _cardWidth;
        final radius = BorderRadius.circular(_cardRadius * scale);

        return Semantics(
          button: true,
          label: 'Siap untuk Melangkah? Lacak jarak, kecepatan, dan rutemu. '
              'Mulai Melangkah',
          excludeSemantics: true,
          child: Container(
            width: constraints.maxWidth,
            height: _cardHeight * scale,
            decoration: BoxDecoration(
              borderRadius: radius,
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFFE8487F).withValues(alpha: 0.22),
                  blurRadius: 18,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: radius,
              child: Stack(
                children: [
                  Positioned(
                    left: -_cardLeft * scale,
                    top: -_cardTop * scale,
                    width: _imageWidth * scale,
                    height: _imageHeight * scale,
                    child: Image.asset(
                      _asset,
                      fit: BoxFit.fill,
                      filterQuality: FilterQuality.medium,
                    ),
                  ),
                  Positioned.fill(
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(onTap: () => _open(context)),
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
