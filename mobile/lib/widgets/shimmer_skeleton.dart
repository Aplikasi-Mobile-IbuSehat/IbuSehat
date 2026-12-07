import 'package:flutter/material.dart';

/// Skeleton berkilau (shimmer) yang sangat ringan untuk keadaan memuat data.
///
/// Prinsip performa:
///  - SATU animasi dan SATU shader untuk seluruh skeleton (bukan per kotak);
///  - kotak skeleton hanyalah `Container` polos, tidak ada blur/bayangan;
///  - dilukis dalam `RepaintBoundary`, jadi tidak ikut melukis ulang halaman;
///  - animasi otomatis berhenti saat halaman tidak terlihat (TickerMode).
///
/// Pemakaian: `Shimmer(child: Column(children: [SkeletonBox(...), ...]))`
/// atau langsung `SkeletonList()` / `SkeletonCard()`.
class Shimmer extends StatefulWidget {
  const Shimmer({super.key, required this.child});

  final Widget child;

  @override
  State<Shimmer> createState() => _ShimmerState();
}

class _ShimmerState extends State<Shimmer> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final base = isDark ? const Color(0xFF2A2A2F) : const Color(0xFFECEBF0);
    final glow = isDark ? const Color(0xFF3B3B42) : const Color(0xFFF8F7FA);

    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _controller,
        child: widget.child,
        builder: (context, child) {
          return ShaderMask(
            blendMode: BlendMode.srcATop,
            shaderCallback: (rect) {
              // Pita terang meluncur dari kiri ke kanan melintasi seluruh area.
              final t = _controller.value;
              final dx = rect.width * (t * 2.6 - 1.3);
              return LinearGradient(
                colors: [base, glow, base],
                stops: const [0.35, 0.5, 0.65],
                transform: _SlideTransform(dx),
              ).createShader(rect);
            },
            child: child,
          );
        },
      ),
    );
  }
}

class _SlideTransform extends GradientTransform {
  const _SlideTransform(this.dx);

  final double dx;

  @override
  Matrix4? transform(Rect bounds, {TextDirection? textDirection}) =>
      Matrix4.translationValues(dx, 0, 0);
}

/// Kotak abu polos; warnanya digantikan oleh shader [Shimmer].
class SkeletonBox extends StatelessWidget {
  const SkeletonBox({
    super.key,
    this.width,
    this.height = 14,
    this.radius = 8,
  });

  final double? width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(radius),
      ),
    );
  }
}

/// Lingkaran skeleton (avatar, ikon).
class SkeletonCircle extends StatelessWidget {
  const SkeletonCircle({super.key, this.size = 40});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: const BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
      ),
    );
  }
}

/// Satu kartu skeleton: ikon bulat di kiri, dua baris teks di kanan.
class SkeletonCard extends StatelessWidget {
  const SkeletonCard({super.key, this.height = 84});

  final double height;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      child: const Row(
        children: [
          SkeletonBox(width: 52, height: 52, radius: 16),
          SizedBox(width: 14),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SkeletonBox(width: 150, height: 14),
                SizedBox(height: 10),
                SkeletonBox(height: 11),
                SizedBox(height: 8),
                SkeletonBox(width: 90, height: 11),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Daftar kartu skeleton berkilau untuk halaman daftar.
class SkeletonList extends StatelessWidget {
  const SkeletonList({
    super.key,
    this.itemCount = 5,
    this.itemHeight = 84,
    this.padding = const EdgeInsets.fromLTRB(20, 12, 20, 20),
  });

  final int itemCount;
  final double itemHeight;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Shimmer(
      child: Padding(
        padding: padding,
        child: Column(
          children: [
            for (var i = 0; i < itemCount; i++) ...[
              if (i > 0) const SizedBox(height: 14),
              SkeletonCard(height: itemHeight),
            ],
          ],
        ),
      ),
    );
  }
}
