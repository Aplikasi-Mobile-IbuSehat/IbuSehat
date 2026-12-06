import 'package:flutter/material.dart';
import 'package:mobile/pages/beranda/widgets/dashboard_style.dart';
import 'package:mobile/pages/catat_tidur_page.dart';
import 'package:mobile/widgets/update_weight_sheet.dart';

/// Tombol + di Beranda. Diketuk → menu cepat di atas latar gelap:
/// sesi tidur, berat badan, dan aktivitas.
class QuickAddFab extends StatelessWidget {
  const QuickAddFab({super.key, required this.onAddActivity});

  /// Dipanggil untuk "Tambah aktivitas" (mis. pindah ke tab Workout).
  final VoidCallback onAddActivity;

  static const double _size = 56;

  Future<void> _open(BuildContext context) async {
    final box = context.findRenderObject() as RenderBox?;
    if (box == null) return;
    final rect = box.localToGlobal(Offset.zero) & box.size;

    final action = await showGeneralDialog<_QuickAction>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Tutup menu',
      barrierColor: Colors.black.withValues(alpha: 0.72),
      transitionDuration: const Duration(milliseconds: 200),
      pageBuilder: (context, animation, _) =>
          _QuickAddMenu(fabRect: rect, animation: animation),
    );
    if (action == null || !context.mounted) return;

    switch (action) {
      case _QuickAction.sleep:
        Navigator.push(
          context,
          MaterialPageRoute<void>(builder: (_) => const CatatTidurPage()),
        );
      case _QuickAction.weight:
        showUpdateWeightSheet(context);
      case _QuickAction.activity:
        onAddActivity();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Tambah catatan',
      child: SizedBox(
        width: _size,
        height: _size,
        child: Material(
          color: DashboardStyle.rose,
          shape: const CircleBorder(),
          elevation: 6,
          shadowColor: DashboardStyle.rose.withValues(alpha: 0.5),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: () => _open(context),
            child: const Icon(Icons.add_rounded, color: Colors.white, size: 30),
          ),
        ),
      ),
    );
  }
}

enum _QuickAction { sleep, weight, activity }

class _QuickAddMenu extends StatelessWidget {
  const _QuickAddMenu({required this.fabRect, required this.animation});

  final Rect fabRect;
  final Animation<double> animation;

  static const _items = [
    (_QuickAction.sleep, 'Tambahkan sesi tidur', Icons.bedtime_rounded),
    (
      _QuickAction.weight,
      'Tambahkan berat badan',
      Icons.monitor_weight_outlined,
    ),
    (_QuickAction.activity, 'Tambah aktivitas', Icons.edit_rounded),
  ];

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context);
    final curved = CurvedAnimation(
      parent: animation,
      curve: Curves.easeOutCubic,
    );

    return Stack(
      children: [
        Positioned(
          right: screen.width - fabRect.right,
          bottom: screen.height - fabRect.bottom,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (var i = 0; i < _items.length; i++) ...[
                // Item muncul bergantian dari bawah ke atas.
                FadeTransition(
                  opacity: curved,
                  child: SlideTransition(
                    position: Tween(
                      begin: Offset(0, 0.35 * (_items.length - i)),
                      end: Offset.zero,
                    ).animate(curved),
                    child: _MenuItem(
                      label: _items[i].$2,
                      icon: _items[i].$3,
                      onTap: () => Navigator.pop(context, _items[i].$1),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
              ],
              const SizedBox(height: 4),
              // Tombol tutup tepat di posisi tombol +.
              SizedBox(
                width: fabRect.width,
                height: fabRect.height,
                child: Material(
                  color: const Color(0xFF3A3A42),
                  shape: const CircleBorder(),
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: () => Navigator.pop(context),
                    child: RotationTransition(
                      turns: Tween(begin: -0.125, end: 0.0).animate(curved),
                      child: const Icon(
                        Icons.close_rounded,
                        color: Colors.white,
                        size: 28,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _MenuItem extends StatelessWidget {
  const _MenuItem({
    required this.label,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 15.5,
                fontWeight: FontWeight.w600,
                decoration: TextDecoration.none,
              ),
            ),
            const SizedBox(width: 14),
            // Lebar kolom ikon = lebar tombol + agar sejajar di tengahnya.
            SizedBox(
              width: QuickAddFab._size,
              child: Center(
                child: Container(
                  width: 48,
                  height: 48,
                  decoration: const BoxDecoration(
                    color: Color(0xFF26263A),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, color: const Color(0xFFFF8DB3), size: 24),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
