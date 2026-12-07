import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:mobile/theme/app_colors.dart';

/// Navigasi bawah melayang gaya Instagram: pil lebar, rendah, hanya ikon.
/// Tab aktif memakai ikon terisi (filled); tab lain ikon garis lembut.
///
/// Dipasang sebagai `bottomNavigationBar` Scaffold: area di sekitar pil
/// transparan, jadi isi halaman terlihat di sisinya, dan toast keluar-masuk
/// dari belakang pil ini.
class AppNavbar extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;

  const AppNavbar({
    super.key,
    required this.currentIndex,
    required this.onTap,
  });

  static const double _barHeight = 56;
  static const double _sideMargin = 18;
  static const double _bottomMargin = 4;

  static const List<({String line, String filled, String label})> _items = [
    (
      line: 'assets/icons/nav/home.svg',
      filled: 'assets/icons/nav/home_filled.svg',
      label: 'Beranda',
    ),
    (
      line: 'assets/icons/nav/chart.svg',
      filled: 'assets/icons/nav/chart_filled.svg',
      label: 'Progress',
    ),
    (
      line: 'assets/icons/nav/utensils.svg',
      filled: 'assets/icons/nav/utensils_filled.svg',
      label: 'Diet',
    ),
    (
      line: 'assets/icons/nav/dumbbell.svg',
      filled: 'assets/icons/nav/dumbbell_filled.svg',
      label: 'Workout',
    ),
    (
      line: 'assets/icons/nav/settings.svg',
      filled: 'assets/icons/nav/settings_filled.svg',
      label: 'Setting',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? darkSurface : lightSurface;
    final border = isDark ? darkBorder : AppPalette.cardBorder;

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          _sideMargin,
          4,
          _sideMargin,
          _bottomMargin,
        ),
        child: Container(
          height: _barHeight,
          padding: const EdgeInsets.symmetric(horizontal: 6),
          decoration: BoxDecoration(
            color: surface,
            borderRadius: BorderRadius.circular(_barHeight / 2),
            border: Border.all(color: border),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.40 : 0.10),
                blurRadius: 22,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Row(
            children: [
              for (int i = 0; i < _items.length; i++)
                Expanded(
                  child: _NavIcon(
                    line: _items[i].line,
                    filled: _items[i].filled,
                    label: _items[i].label,
                    active: currentIndex == i,
                    isDark: isDark,
                    onTap: () => onTap(i),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavIcon extends StatelessWidget {
  const _NavIcon({
    required this.line,
    required this.filled,
    required this.label,
    required this.active,
    required this.isDark,
    required this.onTap,
  });

  final String line;
  final String filled;
  final String label;
  final bool active;
  final bool isDark;
  final VoidCallback onTap;

  static const Duration _fade = Duration(milliseconds: 140);

  @override
  Widget build(BuildContext context) {
    final inactive = isDark ? darkTextSecondary : lightTextSecondary;
    // Warna sorotan selalu sama; hanya opasitasnya yang beranimasi, supaya
    // tidak ada "kedip" akibat interpolasi dari transparan hitam.
    final highlight = isDark
        ? AppPalette.rose.withValues(alpha: 0.22)
        : AppPalette.roseSoft;

    return Semantics(
      button: true,
      selected: active,
      label: label,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Center(
          child: SizedBox(
            width: 60,
            height: 40,
            child: Stack(
              alignment: Alignment.center,
              children: [
                AnimatedOpacity(
                  duration: _fade,
                  opacity: active ? 1 : 0,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: highlight,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const SizedBox.expand(),
                  ),
                ),
                // Kedua varian selalu ada di pohon widget (sudah dimuat),
                // hanya ditukar lewat opasitas: tidak ada jeda muat ikon.
                AnimatedOpacity(
                  duration: _fade,
                  opacity: active ? 0 : 1,
                  child: _icon(line, inactive),
                ),
                AnimatedOpacity(
                  duration: _fade,
                  opacity: active ? 1 : 0,
                  child: _icon(filled, AppPalette.rose),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _icon(String asset, Color color) {
    return SvgPicture.asset(
      asset,
      width: 25,
      height: 25,
      colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
    );
  }
}
