import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Typography scale using Plus Jakarta Sans across all headings, labels, and body copy.
class AppTypography {
  AppTypography._();

  static TextTheme textTheme({
    required Color primaryColor,
    required Color secondaryColor,
    bool isUrdu = false,
  }) {
    final font = isUrdu
        ? GoogleFonts.notoNastaliqUrdu
        : GoogleFonts.plusJakartaSans;
    final lhBoost = isUrdu ? 1.88 : 1.0;

    return TextTheme(
      displayLarge: font(
        fontSize: isUrdu ? 26 : 32,
        fontWeight: FontWeight.w800,
        height: isUrdu ? lhBoost : 1.18,
        letterSpacing: isUrdu ? 0 : -0.8,
        color: primaryColor,
      ),
      displayMedium: font(
        fontSize: isUrdu ? 22 : 28,
        fontWeight: FontWeight.w800,
        height: isUrdu ? lhBoost : 1.2,
        letterSpacing: isUrdu ? 0 : -0.6,
        color: primaryColor,
      ),
      headlineLarge: font(
        fontSize: isUrdu ? 20 : 24,
        fontWeight: FontWeight.w800,
        height: isUrdu ? lhBoost : 1.22,
        letterSpacing: isUrdu ? 0 : -0.5,
        color: primaryColor,
      ),
      headlineMedium: font(
        fontSize: isUrdu ? 17 : 20,
        fontWeight: FontWeight.w800,
        height: isUrdu ? lhBoost : 1.28,
        letterSpacing: isUrdu ? 0 : -0.3,
        color: primaryColor,
      ),
      headlineSmall: font(
        fontSize: isUrdu ? 15 : 18,
        fontWeight: FontWeight.w700,
        height: isUrdu ? lhBoost : 1.3,
        letterSpacing: isUrdu ? 0 : -0.2,
        color: primaryColor,
      ),
      titleLarge: font(
        fontSize: isUrdu ? 14 : 16,
        fontWeight: FontWeight.w700,
        height: isUrdu ? lhBoost : 1.35,
        letterSpacing: isUrdu ? 0 : -0.1,
        color: primaryColor,
      ),
      titleMedium: font(
        fontSize: isUrdu ? 13 : 15,
        fontWeight: FontWeight.w700,
        height: isUrdu ? lhBoost : 1.35,
        color: primaryColor,
      ),
      titleSmall: font(
        fontSize: isUrdu ? 12 : 13,
        fontWeight: FontWeight.w700,
        height: isUrdu ? lhBoost : 1.35,
        color: primaryColor,
      ),
      bodyLarge: font(
        fontSize: isUrdu ? 14 : 16,
        fontWeight: FontWeight.w500,
        height: isUrdu ? lhBoost : 1.5,
        color: primaryColor,
      ),
      bodyMedium: font(
        fontSize: isUrdu ? 13 : 14,
        fontWeight: FontWeight.w500,
        height: isUrdu ? lhBoost : 1.5,
        color: secondaryColor,
      ),
      bodySmall: font(
        fontSize: isUrdu ? 11 : 12,
        fontWeight: FontWeight.w500,
        height: isUrdu ? lhBoost : 1.45,
        color: secondaryColor,
      ),
      labelLarge: font(
        fontSize: isUrdu ? 13 : 14,
        fontWeight: FontWeight.w700,
        height: isUrdu ? lhBoost : 1.25,
        color: primaryColor,
      ),
      labelMedium: font(
        fontSize: isUrdu ? 11 : 12,
        fontWeight: FontWeight.w700,
        height: isUrdu ? lhBoost : 1.25,
        color: primaryColor,
      ),
      labelSmall: font(
        fontSize: isUrdu ? 10 : 11,
        fontWeight: FontWeight.w700,
        height: isUrdu ? lhBoost : 1.2,
        color: secondaryColor,
      ),
    );
  }
}
