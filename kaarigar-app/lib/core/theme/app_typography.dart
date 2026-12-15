import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Typography scale:
/// - Headings & Titles: Plus Jakarta Sans
/// - Body & Labels: Inter
/// - Urdu RTL mode: Noto Nastaliq Urdu with generous >=1.88 line height
class AppTypography {
  AppTypography._();

  static TextTheme textTheme({
    required Color primaryColor,
    required Color secondaryColor,
    bool isUrdu = false,
  }) {
    final headingFont = isUrdu
        ? GoogleFonts.notoNastaliqUrdu
        : GoogleFonts.plusJakartaSans;
    final bodyFont = isUrdu
        ? GoogleFonts.notoNastaliqUrdu
        : GoogleFonts.inter;
    final lhBoost = isUrdu ? 1.88 : 1.0;

    return TextTheme(
      displayLarge: headingFont(
        fontSize: isUrdu ? 26 : 32,
        fontWeight: FontWeight.w800,
        height: isUrdu ? lhBoost : 1.18,
        letterSpacing: isUrdu ? 0 : -0.8,
        color: primaryColor,
      ),
      displayMedium: headingFont(
        fontSize: isUrdu ? 22 : 28,
        fontWeight: FontWeight.w800,
        height: isUrdu ? lhBoost : 1.2,
        letterSpacing: isUrdu ? 0 : -0.6,
        color: primaryColor,
      ),
      headlineLarge: headingFont(
        fontSize: isUrdu ? 20 : 24,
        fontWeight: FontWeight.w800,
        height: isUrdu ? lhBoost : 1.22,
        letterSpacing: isUrdu ? 0 : -0.5,
        color: primaryColor,
      ),
      headlineMedium: headingFont(
        fontSize: isUrdu ? 17 : 20,
        fontWeight: FontWeight.w700,
        height: isUrdu ? lhBoost : 1.28,
        letterSpacing: isUrdu ? 0 : -0.3,
        color: primaryColor,
      ),
      headlineSmall: headingFont(
        fontSize: isUrdu ? 15 : 18,
        fontWeight: FontWeight.w700,
        height: isUrdu ? lhBoost : 1.3,
        letterSpacing: isUrdu ? 0 : -0.2,
        color: primaryColor,
      ),
      titleLarge: headingFont(
        fontSize: isUrdu ? 14 : 16,
        fontWeight: FontWeight.w700,
        height: isUrdu ? lhBoost : 1.35,
        letterSpacing: isUrdu ? 0 : -0.15,
        color: primaryColor,
      ),
      titleMedium: headingFont(
        fontSize: isUrdu ? 13 : 15,
        fontWeight: FontWeight.w600,
        height: isUrdu ? lhBoost : 1.35,
        color: primaryColor,
      ),
      titleSmall: headingFont(
        fontSize: isUrdu ? 12 : 13.5,
        fontWeight: FontWeight.w600,
        height: isUrdu ? lhBoost : 1.35,
        color: primaryColor,
      ),
      bodyLarge: bodyFont(
        fontSize: isUrdu ? 14 : 15.5,
        fontWeight: FontWeight.w400,
        height: isUrdu ? lhBoost : 1.5,
        color: primaryColor,
      ),
      bodyMedium: bodyFont(
        fontSize: isUrdu ? 13 : 14,
        fontWeight: FontWeight.w400,
        height: isUrdu ? lhBoost : 1.5,
        color: secondaryColor,
      ),
      bodySmall: bodyFont(
        fontSize: isUrdu ? 11 : 12.5,
        fontWeight: FontWeight.w400,
        height: isUrdu ? lhBoost : 1.45,
        color: secondaryColor,
      ),
      labelLarge: bodyFont(
        fontSize: isUrdu ? 13 : 14,
        fontWeight: FontWeight.w600,
        height: isUrdu ? lhBoost : 1.25,
        color: primaryColor,
      ),
      labelMedium: bodyFont(
        fontSize: isUrdu ? 11 : 12.5,
        fontWeight: FontWeight.w600,
        height: isUrdu ? lhBoost : 1.25,
        color: primaryColor,
      ),
      labelSmall: bodyFont(
        fontSize: isUrdu ? 10 : 11.5,
        fontWeight: FontWeight.w600,
        height: isUrdu ? lhBoost : 1.2,
        color: secondaryColor,
      ),
    );
  }
}
