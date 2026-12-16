import 'package:flutter/material.dart';

abstract final class AppColors {
  static const navy = Color(0xFF193B63);
  static const teal = Color(0xFF17A6A0);
  static const background = Color(0xFFF5F7FA);
  static const success = Color(0xFF249B69);
  static const warning = Color(0xFFE8A23B);
  static const error = Color(0xFFD9534F);
}

abstract final class AppTheme {
  static ThemeData get light => _build(Brightness.light);

  static ThemeData get dark => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final isLight = brightness == Brightness.light;
    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.navy,
      brightness: brightness,
      primary: AppColors.navy,
      secondary: AppColors.teal,
      error: AppColors.error,
      surface: isLight ? Colors.white : const Color(0xFF182331),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: isLight
          ? AppColors.background
          : const Color(0xFF101923),
      appBarTheme: AppBarTheme(
        backgroundColor: isLight
            ? AppColors.background
            : const Color(0xFF101923),
        foregroundColor: scheme.onSurface,
        elevation: 0,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        color: scheme.surface,
        elevation: isLight ? 1 : 0,
        shadowColor: Colors.black.withValues(alpha: 0.08),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        margin: EdgeInsets.zero,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(48, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: scheme.surface,
        indicatorColor: AppColors.teal.withValues(alpha: 0.15),
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      ),
    );
  }
}
