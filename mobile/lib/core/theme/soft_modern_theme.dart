import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class SoftModernTheme {
  // Brand Palette
  static const Color forestGreen     = Color(0xFF2D6A4F); // Primary brand
  static const Color sageGreen       = Color(0xFFD8F3DC); // Accent / mint
  static const Color creamBackground = Color(0xFFF7F9F7); // App background
  static const Color surfaceWhite    = Colors.white;

  // Text
  static const Color textDark        = Color(0xFF1B4332); // Headings
  static const Color textSub         = Color(0xFF4F7068); // Body / secondary
  static const Color textMuted       = Color(0xFF6B8C82); // Timestamps, hints
  // Keep legacy alias so existing references don't break
  static const Color textGrey        = textMuted;

  // Semantic / Status
  static const Color dangerText      = Color(0xFF991B1B);
  static const Color dangerBg        = Color(0xFFFEF2F2);
  static const Color cautionText     = Color(0xFFB45309);
  static const Color cautionBg       = Color(0xFFFFFBEB);
  static const Color dangerRed       = Color(0xFFE63946);

  // Font helpers
  /// Display — Bitter slab serif. Botanical, authoritative, distinctive.
  static TextStyle display({
    double fontSize = 42,
    FontWeight fontWeight = FontWeight.bold,
    Color color = textDark,
    double height = 1.1,
    FontStyle fontStyle = FontStyle.normal,
  }) =>
      GoogleFonts.bitter(
        fontSize: fontSize,
        fontWeight: fontWeight,
        color: color,
        height: height,
        fontStyle: fontStyle,
      );

  /// Body / UI copy — Lexend. Designed for reading fluency and accessibility.
  static TextStyle body({
    double fontSize = 14,
    FontWeight fontWeight = FontWeight.w400,
    Color color = textSub,
    double? height,
    double? letterSpacing,
    FontStyle fontStyle = FontStyle.normal,
  }) =>
      GoogleFonts.lexend(
        fontSize: fontSize,
        fontWeight: fontWeight,
        color: color,
        height: height,
        letterSpacing: letterSpacing,
        fontStyle: fontStyle,
      );

  static ThemeData get themeData {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      scaffoldBackgroundColor: creamBackground,
      primaryColor: forestGreen,

      colorScheme: const ColorScheme.light(
        primary: forestGreen,
        secondary: sageGreen,
        surface: surfaceWhite,
        error: dangerRed,
        onPrimary: Colors.white,
        onSurface: textDark,
      ),

      textTheme: GoogleFonts.lexendTextTheme().apply(
        bodyColor: textDark,
        displayColor: textDark,
      ),

      appBarTheme: AppBarTheme(
        backgroundColor: creamBackground,
        elevation: 0,
        centerTitle: true,
        iconTheme: const IconThemeData(color: textDark),
        titleTextStyle: GoogleFonts.lexend(
          color: textDark,
          fontSize: 18,
          fontWeight: FontWeight.w600,
        ),
      ),

      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: surfaceWhite,
        indicatorColor: sageGreen,
        labelTextStyle: WidgetStateProperty.all(
          GoogleFonts.lexend(fontSize: 12, fontWeight: FontWeight.w500),
        ),
      ),

      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: forestGreen,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 24),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          textStyle: GoogleFonts.lexend(
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
          elevation: 0,
        ),
      ),
    );
  }
}
