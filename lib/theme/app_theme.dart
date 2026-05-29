import 'package:flutter/material.dart';

class AppTheme {
  static const Color background = Color(0xFF0B1020);
  static const Color surface = Color(0xFF11182A);
  static const Color surfaceAlt = Color(0xFF172033);

  static const Color primary = Color(0xFF4F8BFF);
  static const Color accent = Color(0xFF78A6FF);
  static const Color error = Color(0xFFFF6B6B);

  static const Color textMain = Colors.white;
  static const Color textMuted = Colors.white70;
  static const Color textFaint = Colors.white54;
  static const Color divider = Color(0xFF2B354D);

  static const double radius = 14;

  static ThemeData get darkTheme {
    return ThemeData(
      brightness: Brightness.dark,
      useMaterial3: true,
      scaffoldBackgroundColor: background,
      colorScheme: ColorScheme.fromSeed(
        seedColor: primary,
        brightness: Brightness.dark,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: background,
        foregroundColor: textMain,
        elevation: 0,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        color: surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surfaceAlt,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radius),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }
}