import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart' show timeDilation;
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

/// Mengukur perpindahan halaman (hanya mode debug/profile): berapa ms dari
/// `push` sampai frame pertama halaman baru tampil, dan sampai animasi
/// perpindahan selesai. Hasilnya dicetak ke log dengan awalan `[NAV]`.
class NavTimingObserver extends NavigatorObserver {
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (kReleaseMode || route is! PageRoute) return;

    final name = route.settings.name ?? route.runtimeType.toString();
    final sw = Stopwatch()..start();

    // Diagnosis: durasi rute dan apakah sistem mematikan animasi.
    debugPrint(
      '[NAV] diag $name: durasi rute=${route.transitionDuration.inMilliseconds} ms, '
      'status=${route.animation?.status}, '
      'disableAnimations=${SemanticsBinding.instance.disableAnimations}, '
      'timeDilation=$timeDilation',
    );

    WidgetsBinding.instance.addPostFrameCallback((_) {
      debugPrint('[NAV] push $name → frame pertama ${sw.elapsedMilliseconds} ms');
    });

    final animation = route.animation;
    if (animation != null && animation.status != AnimationStatus.completed) {
      void onStatus(AnimationStatus status) {
        if (status == AnimationStatus.completed) {
          animation.removeStatusListener(onStatus);
          debugPrint(
            '[NAV] push $name → animasi selesai ${sw.elapsedMilliseconds} ms',
          );
        }
      }

      animation.addStatusListener(onStatus);
    }
  }
}
