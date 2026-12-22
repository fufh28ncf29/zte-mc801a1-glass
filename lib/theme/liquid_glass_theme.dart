import 'package:flutter/material.dart';

/// Apple Liquid Glass (iOS 26 inspired) visual tokens for Light & Dark adaptive surfaces.
class LiquidGlassPalette {
  final bool isDark;
  final List<Color> meshStops;
  final Color baseCanvas;
  final Color glassFillTop;
  final Color glassFillBottom;
  final Color glassHighlight;
  final Color glassBorderTop;
  final Color glassBorderBottom;
  final Color glassShadow;
  final Color textPrimary;
  final Color textSecondary;
  final Color textTertiary;
  final Color accentBlue;
  final Color accentCyan;
  final Color accentMint;
  final Color accentAmber;
  final Color accentCoral;
  final Color accentViolet;
  final Color divider;
  final Color inputFill;

  const LiquidGlassPalette({
    required this.isDark,
    required this.meshStops,
    required this.baseCanvas,
    required this.glassFillTop,
    required this.glassFillBottom,
    required this.glassHighlight,
    required this.glassBorderTop,
    required this.glassBorderBottom,
    required this.glassShadow,
    required this.textPrimary,
    required this.textSecondary,
    required this.textTertiary,
    required this.accentBlue,
    required this.accentCyan,
    required this.accentMint,
    required this.accentAmber,
    required this.accentCoral,
    required this.accentViolet,
    required this.divider,
    required this.inputFill,
  });

  static const dark = LiquidGlassPalette(
    isDark: true,
    baseCanvas: Color(0xFF060A14),
    meshStops: [
      Color(0xFF0B2248),
      Color(0xFF0E3A5C),
      Color(0xFF1D1546),
      Color(0xFF082E3A),
    ],
    glassFillTop: Color(0x28FFFFFF),
    glassFillBottom: Color(0x0EFFFFFF),
    glassHighlight: Color(0x42FFFFFF),
    glassBorderTop: Color(0x52FFFFFF),
    glassBorderBottom: Color(0x14FFFFFF),
    glassShadow: Color(0x55000000),
    textPrimary: Color(0xFFF6F8FF),
    textSecondary: Color(0xB8DDE8FF),
    textTertiary: Color(0x78B0C4E8),
    accentBlue: Color(0xFF38A1FF),
    accentCyan: Color(0xFF4BE8FF),
    accentMint: Color(0xFF34E89E),
    accentAmber: Color(0xFFFFC145),
    accentCoral: Color(0xFFFF5E7E),
    accentViolet: Color(0xFFA27BFF),
    divider: Color(0x1FFFFFFF),
    inputFill: Color(0x1AFFFFFF),
  );

  static const light = LiquidGlassPalette(
    isDark: false,
    baseCanvas: Color(0xFFEAF2FC),
    meshStops: [
      Color(0xFFC5E3FF),
      Color(0xFFD9D4FF),
      Color(0xFFC6F4EE),
      Color(0xFFF7E4F5),
    ],
    glassFillTop: Color(0xA6FFFFFF),
    glassFillBottom: Color(0x5CFFFFFF),
    glassHighlight: Color(0xE6FFFFFF),
    glassBorderTop: Color(0xF0FFFFFF),
    glassBorderBottom: Color(0x55FFFFFF),
    glassShadow: Color(0x18102A54),
    textPrimary: Color(0xFF0E172A),
    textSecondary: Color(0xB81E2E4A),
    textTertiary: Color(0x803B4E70),
    accentBlue: Color(0xFF007AFF),
    accentCyan: Color(0xFF00A8C6),
    accentMint: Color(0xFF10B981),
    accentAmber: Color(0xFFD97706),
    accentCoral: Color(0xFFE11D48),
    accentViolet: Color(0xFF7C3AED),
    divider: Color(0x180F172A),
    inputFill: Color(0x80FFFFFF),
  );

  static LiquidGlassPalette of(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark ? dark : light;
  }

  ThemeData toThemeData() {
    final brightness = isDark ? Brightness.dark : Brightness.light;
    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      scaffoldBackgroundColor: baseCanvas,
      fontFamily: '.SF Pro Display',
      colorScheme: ColorScheme.fromSeed(
        seedColor: accentBlue,
        brightness: brightness,
        primary: accentBlue,
        secondary: accentCyan,
        surface: baseCanvas,
      ),
      textTheme: TextTheme(
        headlineMedium: TextStyle(
          fontSize: 28,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.6,
          color: textPrimary,
        ),
        titleLarge: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.35,
          color: textPrimary,
        ),
        titleMedium: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.2,
          color: textPrimary,
        ),
        bodyMedium: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w400,
          color: textPrimary,
        ),
        bodySmall: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w500,
          color: textSecondary,
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        backgroundColor: isDark ? const Color(0xE6152238) : const Color(0xF0FFFFFF),
        contentTextStyle: TextStyle(color: textPrimary, fontWeight: FontWeight.w500),
      ),
    );
  }
}
