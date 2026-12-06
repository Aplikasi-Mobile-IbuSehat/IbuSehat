import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/material.dart';
import 'package:mobile/theme/app_colors.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum AppThemePreference { system, light, dark }

class AppThemeController extends ChangeNotifier {
  static const _prefKey = 'app_theme_preference';

  AppThemePreference _preference = AppThemePreference.system;
  AppThemePreference get preference => _preference;

  ThemeMode get themeMode {
    switch (_preference) {
      case AppThemePreference.light:
        return ThemeMode.light;
      case AppThemePreference.dark:
        return ThemeMode.dark;
      case AppThemePreference.system:
        return ThemeMode.system;
    }
  }

  bool get isSystemMode => _preference == AppThemePreference.system;
  bool get isDarkManual => _preference == AppThemePreference.dark;
  bool get isLightManual => _preference == AppThemePreference.light;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_prefKey);
    _preference = AppThemePreference.values.firstWhere(
      (value) => value.name == raw,
      orElse: () => AppThemePreference.system,
    );
    notifyListeners();
  }

  Future<void> setSystemMode(bool enabled) async {
    _preference = enabled
        ? AppThemePreference.system
        : (_preference == AppThemePreference.system
            ? AppThemePreference.light
            : _preference);
    notifyListeners();
    _persist();
  }

  Future<void> setManualDark(bool isDark) async {
    _preference = isDark ? AppThemePreference.dark : AppThemePreference.light;
    notifyListeners();
    _persist();
  }

  Future<void> setPreference(AppThemePreference preference) async {
    if (_preference == preference) return;
    _preference = preference;
    notifyListeners();
    _persist();
  }

  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefKey, _preference.name);
  }
}

class AppTheme {
  const AppTheme._();

  static const String defaultFontFamily = 'Roboto';

  static final ThemeData light = _buildLight();
  static final ThemeData dark = _buildDark();

  static const PageTransitionsTheme _applePageTransitions =
      PageTransitionsTheme(
    builders: {
      TargetPlatform.android: _GradientCupertinoPageTransitionsBuilder(),
      TargetPlatform.iOS: _GradientCupertinoPageTransitionsBuilder(),
      TargetPlatform.windows: _GradientCupertinoPageTransitionsBuilder(),
      TargetPlatform.macOS: _GradientCupertinoPageTransitionsBuilder(),
      TargetPlatform.linux: _GradientCupertinoPageTransitionsBuilder(),
    },
  );

  static ThemeData _buildLight() {
    final base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      fontFamily: defaultFontFamily,
      scaffoldBackgroundColor: Colors.transparent,
      colorScheme: ColorScheme.fromSeed(
        seedColor: AppPalette.rose,
        brightness: Brightness.light,
        surface: lightSurface,
      ),
    );

    return base.copyWith(
      cardColor: lightSurface,
      pageTransitionsTheme: _applePageTransitions,
      splashFactory: InkSparkle.splashFactory,
      dividerTheme: const DividerThemeData(
        color: lightBorder,
        thickness: 0.5,
        space: 1,
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: lightSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
      dialogTheme: const DialogThemeData(
        backgroundColor: lightSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
      ),
      snackBarTheme: const SnackBarThemeData(
        backgroundColor: lightSurface,
        contentTextStyle: TextStyle(color: lightTextPrimary),
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: lightSurface,
        foregroundColor: lightTextPrimary,
        elevation: 2,
      ),
      inputDecorationTheme: InputDecorationTheme(
        fillColor: lightSurface,
        filled: true,
        hintStyle: const TextStyle(color: lightTextSecondary),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: lightBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: lightBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppPalette.rose, width: 1.5),
        ),
        disabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: lightBorder),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFFEF4444)),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFFEF4444), width: 1.5),
        ),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        foregroundColor: lightTextPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      textTheme: base.textTheme.apply(
        bodyColor: lightTextPrimary,
        displayColor: lightTextPrimary,
      ),
      iconTheme: const IconThemeData(color: lightIcon),
    );
  }

  static ThemeData _buildDark() {
    final base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      fontFamily: defaultFontFamily,
      scaffoldBackgroundColor: Colors.transparent,
      colorScheme: ColorScheme.fromSeed(
        seedColor: AppPalette.rose,
        brightness: Brightness.dark,
        surface: darkSurface,
      ),
    );

    return base.copyWith(
      cardColor: darkSurface,
      pageTransitionsTheme: _applePageTransitions,
      splashFactory: InkSparkle.splashFactory,
      dividerTheme: const DividerThemeData(
        color: darkBorder,
        thickness: 0.5,
        space: 1,
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: darkSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
      dialogTheme: const DialogThemeData(
        backgroundColor: darkSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
      ),
      snackBarTheme: const SnackBarThemeData(
        backgroundColor: darkSurface,
        contentTextStyle: TextStyle(color: darkTextPrimary),
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: darkSurface,
        foregroundColor: darkTextPrimary,
        elevation: 2,
      ),
      inputDecorationTheme: InputDecorationTheme(
        fillColor: darkSurface,
        filled: true,
        hintStyle: const TextStyle(color: darkTextSecondary),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: darkBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: darkBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppPalette.rose, width: 1.5),
        ),
        disabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: darkBorder),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFFEF4444)),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFFEF4444), width: 1.5),
        ),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        foregroundColor: darkTextPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      textTheme: base.textTheme.apply(
        bodyColor: darkTextPrimary,
        displayColor: darkTextPrimary,
      ),
      iconTheme: const IconThemeData(color: darkIcon),
    );
  }
}

class _GradientCupertinoPageTransitionsBuilder
    extends CupertinoPageTransitionsBuilder {
  const _GradientCupertinoPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return super.buildTransitions(
      route,
      context,
      animation,
      secondaryAnimation,
      DecoratedBox(
        decoration: BoxDecoration(
          gradient: AppPalette.backgroundGradient(isDark),
        ),
        child: child,
      ),
    );
  }
}

final AppThemeController appThemeController = AppThemeController();
