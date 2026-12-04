import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Typography scale using Plus Jakarta Sans across all headings, labels, and body copy.
class AppTypography {
  AppTypography._();

  static TextTheme textTheme({
    required Color primaryColor,
    required Color secondaryColor,
  }) {
    final font = GoogleFonts.plusJakartaSans;

    return TextTheme(
      displayLarge: font(
        fontSize: 32,
        fontWeight: FontWeight.w800,
        height: 1.18,
        letterSpacing: -0.8,
        color: primaryColor,
      ),
      displayMedium: font(
        fontSize: 28,
        fontWeight: FontWeight.w800,
        height: 1.2,
        letterSpacing: -0.6,
        color: primaryColor,
      ),
      headlineLarge: font(
        fontSize: 24,
        fontWeight: FontWeight.w800,
        height: 1.22,
        letterSpacing: -0.5,
        color: primaryColor,
      ),
      headlineMedium: font(
        fontSize: 20,
        fontWeight: FontWeight.w800,
        height: 1.28,
        letterSpacing: -0.3,
        color: primaryColor,
      ),
      headlineSmall: font(
        fontSize: 18,
        fontWeight: FontWeight.w700,
        height: 1.3,
        letterSpacing: -0.2,
        color: primaryColor,
      ),
      titleLarge: font(
        fontSize: 16,
        fontWeight: FontWeight.w700,
        height: 1.35,
        letterSpacing: -0.1,
        color: primaryColor,
      ),
      titleMedium: font(
        fontSize: 15,
        fontWeight: FontWeight.w700,
        height: 1.35,
        color: primaryColor,
      ),
      titleSmall: font(
        fontSize: 13,
        fontWeight: FontWeight.w700,
        height: 1.35,
        color: primaryColor,
      ),
      bodyLarge: font(
        fontSize: 16,
        fontWeight: FontWeight.w500,
        height: 1.5,
        color: primaryColor,
      ),
      bodyMedium: font(
        fontSize: 14,
        fontWeight: FontWeight.w500,
        height: 1.5,
        color: secondaryColor,
      ),
      bodySmall: font(
        fontSize: 12,
        fontWeight: FontWeight.w500,
        height: 1.45,
        color: secondaryColor,
      ),
      labelLarge: font(
        fontSize: 14,
        fontWeight: FontWeight.w700,
        height: 1.25,
        color: primaryColor,
      ),
      labelMedium: font(
        fontSize: 12,
        fontWeight: FontWeight.w700,
        height: 1.25,
        color: primaryColor,
      ),
      labelSmall: font(
        fontSize: 11,
        fontWeight: FontWeight.w700,
        height: 1.2,
        color: secondaryColor,
      ),
    );
  }
}
