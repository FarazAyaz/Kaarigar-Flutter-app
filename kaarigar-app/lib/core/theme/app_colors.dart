import 'package:flutter/material.dart';

/// Kaarigar Design System Color Tokens — Deep Teal (#0F766E), Warm Amber (#F59E0B),
/// Crisp Off-White (#F8FAFC), Slate Ink (#0F172A / #64748B), Pure White Surfaces (#FFFFFF).
class AppColors {
  AppColors._();

  // Brand Primary — Deep Teal
  static const Color primary = Color(0xFF0F766E);
  static const Color primaryDark = Color(0xFF0B4F4A);
  static const Color primaryDeeper = Color(0xFF0A3A37); // Admin sidebar / deep splash
  static const Color primaryLight = Color(0xFF14B8A6);
  static const Color primarySoftLight = Color(0xFFCCFBF1);
  static const Color primarySurfaceLight = Color(0xFFF0FDFA);
  static const Color primaryDarkMode = Color(0xFF2DD4BF);
  static const Color primaryContainerDark = Color(0xFF134E4A);

  // Brand Accent — Warm Amber (ratings, highlights, secondary CTAs)
  static const Color accent = Color(0xFFF59E0B);
  static const Color accentDark = Color(0xFFD97706);
  static const Color accentSoftLight = Color(0xFFFEF3C7);
  static const Color accentSoftDark = Color(0xFF451A03);

  // AI Highlight — Soft Mint-Teal (cohesive with Deep Teal brand)
  static const Color aiPink = Color(0xFFE6F7F5);
  static const Color aiPinkDark = Color(0xFF123B38);
  static const Color aiPinkInk = Color(0xFF0F766E);
  static const Color aiPinkInkDark = Color(0xFF5EEAD4);

  // Crisp Cool Off-White Surfaces & Borders
  static const Color cream = Color(0xFFF8FAFC);
  static const Color creamSoft = Color(0xFFF1F5F9);
  static const Color warmBeige = Color(0xFFE2E8F0);
  static const Color lavender = Color(0xFFEDF7F6);
  static const Color avatarBg = Color(0xFFE6F4F1);
  static const Color avatarText = Color(0xFF0F766E);

  // Trade Pastel Tints (6 trades — cohesive with Deep Teal & Warm Amber)
  static const Color electricBg = Color(0xFFFEF3C7);
  static const Color electricFg = Color(0xFFD97706);
  static const Color plumberBg = Color(0xFFE0F2FE);
  static const Color plumberFg = Color(0xFF0284C7);
  static const Color acBg = Color(0xFFCFFAFE);
  static const Color acFg = Color(0xFF0891B2);
  static const Color carpenterBg = Color(0xFFFFEDD5);
  static const Color carpenterFg = Color(0xFFC2410C);
  static const Color mechanicBg = Color(0xFFE2E8F0);
  static const Color mechanicFg = Color(0xFF334155);
  static const Color painterBg = Color(0xFFD1FAE5);
  static const Color painterFg = Color(0xFF047857);

  // Neutral Slate Ink & Dark Mode Scale
  static const Color slate50 = Color(0xFFF8FAFC);
  static const Color slate100 = Color(0xFFF1F5F9);
  static const Color slate200 = Color(0xFFE2E8F0);
  static const Color slate300 = Color(0xFFCBD5E1);
  static const Color slate400 = Color(0xFF94A3B8);
  static const Color slate500 = Color(0xFF64748B);
  static const Color slate600 = Color(0xFF475569);
  static const Color slate700 = Color(0xFF334155);
  static const Color slate800 = Color(0xFF1E293B);
  static const Color slate900 = Color(0xFF0F172A);
  static const Color slate950 = Color(0xFF0B1220);

  // Semantic Colors
  static const Color success = Color(0xFF10B981);
  static const Color successDark = Color(0xFF059669);
  static const Color successSoftLight = Color(0xFFDCFCE7);
  static const Color successSoftDark = Color(0xFF064E3B);
  static const Color successDarkMode = Color(0xFF34D399);

  static const Color warning = Color(0xFFD97706);
  static const Color warningSoftLight = Color(0xFFFEF3C7);
  static const Color warningSoftDark = Color(0xFF451A03);
  static const Color warningDarkMode = Color(0xFFFBBF24);

  static const Color error = Color(0xFFEF4444);
  static const Color errorDark = Color(0xFFDC2626);
  static const Color errorSoftLight = Color(0xFFFEE2E2);
  static const Color errorSoftDark = Color(0xFF450A0A);
  static const Color errorDarkMode = Color(0xFFF87171);

  static const Color info = Color(0xFF0284C7);
  static const Color infoSoftLight = Color(0xFFE0F2FE);
  static const Color infoSoftDark = Color(0xFF0C4A6E);
  static const Color infoDarkMode = Color(0xFF38BDF8);
}

@immutable
class AppSemanticColors extends ThemeExtension<AppSemanticColors> {
  const AppSemanticColors({
    required this.surfaceElevated,
    required this.surfaceSubtle,
    required this.border,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.success,
    required this.successSurface,
    required this.warning,
    required this.warningSurface,
    required this.error,
    required this.errorSurface,
    required this.info,
    required this.infoSurface,
    required this.shimmerBase,
    required this.shimmerHighlight,
    required this.heroNavy,
    required this.lavenderSurface,
    required this.creamCard,
  });

  final Color surfaceElevated;
  final Color surfaceSubtle;
  final Color border;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color success;
  final Color successSurface;
  final Color warning;
  final Color warningSurface;
  final Color error;
  final Color errorSurface;
  final Color info;
  final Color infoSurface;
  final Color shimmerBase;
  final Color shimmerHighlight;
  final Color heroNavy;
  final Color lavenderSurface;
  final Color creamCard;

  /// Semantic alias for the Deep Teal hero surface.
  Color get heroTeal => heroNavy;

  /// Semantic alias for soft teal tinted badges/containers.
  Color get tealSurface => lavenderSurface;

  /// Semantic alias for subtle neutral inset cards.
  Color get cardSubtle => creamCard;

  static const light = AppSemanticColors(
    surfaceElevated: Colors.white,
    surfaceSubtle: AppColors.slate100,
    border: AppColors.slate200,
    textPrimary: AppColors.slate900,
    textSecondary: AppColors.slate500,
    textMuted: AppColors.slate400,
    success: AppColors.successDark,
    successSurface: AppColors.successSoftLight,
    warning: AppColors.warning,
    warningSurface: AppColors.warningSoftLight,
    error: AppColors.errorDark,
    errorSurface: AppColors.errorSoftLight,
    info: AppColors.info,
    infoSurface: AppColors.infoSoftLight,
    shimmerBase: AppColors.slate200,
    shimmerHighlight: AppColors.slate50,
    heroNavy: AppColors.primary,
    lavenderSurface: AppColors.primarySurfaceLight,
    creamCard: AppColors.slate50,
  );

  static const dark = AppSemanticColors(
    surfaceElevated: Color(0xFF162032),
    surfaceSubtle: AppColors.slate800,
    border: Color(0xFF283548),
    textPrimary: AppColors.slate50,
    textSecondary: AppColors.slate300,
    textMuted: AppColors.slate400,
    success: AppColors.successDarkMode,
    successSurface: AppColors.successSoftDark,
    warning: AppColors.warningDarkMode,
    warningSurface: AppColors.warningSoftDark,
    error: AppColors.errorDarkMode,
    errorSurface: AppColors.errorSoftDark,
    info: AppColors.infoDarkMode,
    infoSurface: AppColors.infoSoftDark,
    shimmerBase: AppColors.slate800,
    shimmerHighlight: AppColors.slate700,
    heroNavy: AppColors.primaryDark,
    lavenderSurface: AppColors.primaryContainerDark,
    creamCard: Color(0xFF1A2639),
  );

  @override
  AppSemanticColors copyWith({
    Color? surfaceElevated,
    Color? surfaceSubtle,
    Color? border,
    Color? textPrimary,
    Color? textSecondary,
    Color? textMuted,
    Color? success,
    Color? successSurface,
    Color? warning,
    Color? warningSurface,
    Color? error,
    Color? errorSurface,
    Color? info,
    Color? infoSurface,
    Color? shimmerBase,
    Color? shimmerHighlight,
    Color? heroNavy,
    Color? lavenderSurface,
    Color? creamCard,
  }) {
    return AppSemanticColors(
      surfaceElevated: surfaceElevated ?? this.surfaceElevated,
      surfaceSubtle: surfaceSubtle ?? this.surfaceSubtle,
      border: border ?? this.border,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textMuted: textMuted ?? this.textMuted,
      success: success ?? this.success,
      successSurface: successSurface ?? this.successSurface,
      warning: warning ?? this.warning,
      warningSurface: warningSurface ?? this.warningSurface,
      error: error ?? this.error,
      errorSurface: errorSurface ?? this.errorSurface,
      info: info ?? this.info,
      infoSurface: infoSurface ?? this.infoSurface,
      shimmerBase: shimmerBase ?? this.shimmerBase,
      shimmerHighlight: shimmerHighlight ?? this.shimmerHighlight,
      heroNavy: heroNavy ?? this.heroNavy,
      lavenderSurface: lavenderSurface ?? this.lavenderSurface,
      creamCard: creamCard ?? this.creamCard,
    );
  }

  @override
  AppSemanticColors lerp(ThemeExtension<AppSemanticColors>? other, double t) {
    if (other is! AppSemanticColors) return this;
    return AppSemanticColors(
      surfaceElevated: Color.lerp(surfaceElevated, other.surfaceElevated, t)!,
      surfaceSubtle: Color.lerp(surfaceSubtle, other.surfaceSubtle, t)!,
      border: Color.lerp(border, other.border, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      textMuted: Color.lerp(textMuted, other.textMuted, t)!,
      success: Color.lerp(success, other.success, t)!,
      successSurface: Color.lerp(successSurface, other.successSurface, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      warningSurface: Color.lerp(warningSurface, other.warningSurface, t)!,
      error: Color.lerp(error, other.error, t)!,
      errorSurface: Color.lerp(errorSurface, other.errorSurface, t)!,
      info: Color.lerp(info, other.info, t)!,
      infoSurface: Color.lerp(infoSurface, other.infoSurface, t)!,
      shimmerBase: Color.lerp(shimmerBase, other.shimmerBase, t)!,
      shimmerHighlight: Color.lerp(shimmerHighlight, other.shimmerHighlight, t)!,
      heroNavy: Color.lerp(heroNavy, other.heroNavy, t)!,
      lavenderSurface: Color.lerp(lavenderSurface, other.lavenderSurface, t)!,
      creamCard: Color.lerp(creamCard, other.creamCard, t)!,
    );
  }
}

extension SemanticColorsX on BuildContext {
  AppSemanticColors get semanticColors =>
      Theme.of(this).extension<AppSemanticColors>() ?? AppSemanticColors.light;
}
