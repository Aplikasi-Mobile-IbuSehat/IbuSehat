import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// Memulai animasi pindah halaman DULU, baru membangun isi halaman.
///
/// Tanpa ini, frame pertama harus membangun seluruh halaman tujuan sebelum
/// animasi geser sempat berjalan, sehingga terasa tertahan lalu melompat.
/// Di sini:
///  1. Frame pertama hanya memuat kerangka kosong (murah), jadi animasi geser
///     langsung mulai tanpa jeda;
///  2. Isi halaman dibangun pada frame berikutnya dan ikut bergeser bersama
///     animasi, jadi gerakan masuk tetap terlihat penuh.
///
/// Dipasang sekali di pembangun transisi halaman (`app_theme.dart`), jadi
/// berlaku untuk SEMUA perpindahan halaman tanpa mengubah tiap pemanggil.
class DeferredPageBody extends StatefulWidget {
  const DeferredPageBody({
    super.key,
    required this.animation,
    required this.child,
    this.label,
  });

  final Animation<double> animation;
  final Widget child;

  /// Nama halaman untuk log pengukuran (hanya mode debug).
  final String? label;

  @override
  State<DeferredPageBody> createState() => _DeferredPageBodyState();
}

class _DeferredPageBodyState extends State<DeferredPageBody> {
  late bool _ready;
  final Stopwatch _sinceMount = Stopwatch();

  @override
  void initState() {
    super.initState();
    // Halaman yang sudah menetap (mis. dibangun ulang karena ganti tema)
    // langsung ditampilkan penuh.
    _ready = widget.animation.status == AnimationStatus.completed;
    if (!_ready) {
      _sinceMount.start();
      // Frame pertama = kerangka kosong; isi dibangun pada frame berikutnya.
      WidgetsBinding.instance.addPostFrameCallback((_) => _show());
    }
  }

  void _show() {
    if (_ready || !mounted) return;
    final firstFrameMs = _sinceMount.elapsedMilliseconds;
    final build = Stopwatch()..start();
    setState(() => _ready = true);
    if (!kReleaseMode) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        debugPrint(
          '[NAV] ${widget.label ?? 'halaman'}: animasi mulai $firstFrameMs ms, '
          'isi halaman dibangun ${build.elapsedMilliseconds} ms',
        );
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready) return const SizedBox.expand();
    return widget.child;
  }
}
