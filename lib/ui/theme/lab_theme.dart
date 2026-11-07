import 'package:flutter/material.dart';

class LabTheme {
  static const Color background = Color(0xFF0B0F19);
  static const Color cardSurface = Color(0xFF131C2E);
  static const Color cardSurfaceLight = Color(0xFF1A263D);
  static const Color border = Color(0xFF22314E);
  static const Color borderLight = Color(0xFF2E4166);

  static const Color primaryCyan = Color(0xFF0EA5E9);
  static const Color accentIndigo = Color(0xFF6366F1);
  static const Color accentPurple = Color(0xFF8B5CF6);

  // Semantic Zone Colors
  static const Color optimalGreen = Color(0xFF10B981);
  static const Color optimalGreenBg = Color(0xFF064E3B);
  static const Color monitorAmber = Color(0xFFF59E0B);
  static const Color monitorAmberBg = Color(0xFF78350F);
  static const Color actionRed = Color(0xFFEF4444);
  static const Color actionRedBg = Color(0xFF7F1D1D);

  static const Color textPrimary = Color(0xFFF8FAFC);
  static const Color textSecondary = Color(0xFF94A3B8);
  static const Color textMuted = Color(0xFF64748B);

  static ThemeData get darkTheme {
    return ThemeData(
      brightness: Brightness.dark,
      scaffoldBackgroundColor: background,
      primaryColor: primaryCyan,
      canvasColor: background,
      cardColor: cardSurface,
      dividerColor: border,
      fontFamily: 'Roboto',
      colorScheme: const ColorScheme.dark(
        primary: primaryCyan,
        secondary: accentIndigo,
        surface: cardSurface,
        error: actionRed,
      ),
      textTheme: const TextTheme(
        headlineLarge: TextStyle(color: textPrimary, fontWeight: FontWeight.bold, letterSpacing: -0.5),
        headlineMedium: TextStyle(color: textPrimary, fontWeight: FontWeight.bold, letterSpacing: -0.3),
        titleLarge: TextStyle(color: textPrimary, fontWeight: FontWeight.w600, fontSize: 18),
        titleMedium: TextStyle(color: textPrimary, fontWeight: FontWeight.w600, fontSize: 15),
        bodyLarge: TextStyle(color: textPrimary, fontSize: 14),
        bodyMedium: TextStyle(color: textSecondary, fontSize: 13),
        bodySmall: TextStyle(color: textMuted, fontSize: 11),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: background,
        elevation: 0,
        centerTitle: false,
      ),
    );
  }
}
