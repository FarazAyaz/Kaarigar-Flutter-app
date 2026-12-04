import 'package:flutter/material.dart';

/// Kaarigar v2 Design Tokens (measured from ./design mockups).
class AppColors {
  AppColors._();

  // Brand Primary — Deep Navy (buttons, hero, active nav)
  static const Color primary = Color(0xFF1B1F4B);
  static const Color primaryDark = Color(0xFF0E1130);
  static const Color primaryLight = Color(0xFF2D3370);
  static const Color primarySoftLight = Color(0xFFEAEAF5); // Lavender
  static const Color primarySurfaceLight = Color(0xFFF4F4FA);
  static const Color primaryDarkMode = Color(0xFF8E97F7);
  static const Color primaryContainerDark = Color(0xFF23285C);

  // Brand Accent — Warm Amber (ratings, active stepper, send CTA)
  static const Color accent = Color(0xFFFFB703);
  static const Color accentDark = Color(0xFFD98E00);
  static const Color accentSoftLight = Color(0xFFFFF3D1);
  static const Color accentSoftDark = Color(0xFF423007);

  // AI Highlight — Soft Pink (M2 diagnosis, CM2, A1/A4 AI badges)
  static const Color aiPink = Color(0xFFFDE7EF);
  static const Color aiPinkDark = Color(0xFF3E182B);
  static const Color aiPinkInk = Color(0xFFD6336C);
  static const Color aiPinkInkDark = Color(0xFFF9A8D4);

  // Warm Cream Surfaces & Borders (measured from M1-M8, W1-W9, A1-A5)
  static const Color cream = Color(0xFFFFF8EC);
  static const Color creamSoft = Color(0xFFFFF4DF);
  static const Color warmBeige = Color(0xFFE7E1D9);
  static const Color lavender = Color(0xFFEAEAF5);
  static const Color avatarBg = Color(0xFFFEF0C7);
  static const Color avatarText = Color(0xFFD95D14);

  // Trade Pastel Tints (6 trades — M1 / W1 / M8)
  static const Color electricBg = Color(0xFFFEF3C7);
  static const Color electricFg = Color(0xFFB45309);
  static const Color plumberBg = Color(0xFFE0F2FE);
  static const Color plumberFg = Color(0xFF1D4ED8);
  static const Color acBg = Color(0xFFFCE7F3);
  static const Color acFg = Color(0xFF9333EA);
  static const Color carpenterBg = Color(0xFFFFEDD5);
  static const Color carpenterFg = Color(0xFFC2410C);
  static const Color mechanicBg = Color(0xFFF1F5F9);
  static const Color mechanicFg = Color(0xFF334155);
  static const Color painterBg = Color(0xFFEAEAF5);
  static const Color painterFg = Color(0xFF1B1F4B);

  // Neutral Ink & Dark Navy Scale
  static const Color slate50 = Color(0xFFFFF8EC);
  static const Color slate100 = Color(0xFFF6F0E4);
  static const Color slate200 = Color(0xFFE7E1D9);
  static const Color slate300 = Color(0xFFD5CEC4);
  static const Color slate400 = Color(0xFF9896A6);
  static const Color slate500 = Color(0xFF6B6A7D);
  static const Color slate600 = Color(0xFF4D4D63);
  static const Color slate700 = Color(0xFF282C54);
  static const Color slate800 = Color(0xFF171B3D);
  static const Color slate900 = Color(0xFF0E1130);
  static const Color slate950 = Color(0xFF090B20);

  // Semantic Colors
  static const Color success = Color(0xFF15803D);
  static const Color successSoftLight = Color(0xFFDCFCE7);
  static const Color successSoftDark = Color(0xFF064E3B);
  static const Color successDarkMode = Color(0xFF4ADE80);

  static const Color warning = Color(0xFFD97706);
  static const Color warningSoftLight = Color(0xFFFEF3C7);
  static const Color warningSoftDark = Color(0xFF451A03);
  static const Color warningDarkMode = Color(0xFFFBBF24);

  static const Color error = Color(0xFFE5484D);
  static const Color errorSoftLight = Color(0xFFFDECEC);
  static const Color errorSoftDark = Color(0xFF4C1117);
  static const Color errorDarkMode = Color(0xFFF87171);

  static const Color info = Color(0xFF2563EB);
  static const Color infoSoftLight = Color(0xFFEFF6FF);
  static const Color infoSoftDark = Color(0xFF172554);
  static const Color infoDarkMode = Color(0xFF60A5FA);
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

  static const light = AppSemanticColors(
    surfaceElevated: Colors.white,
    surfaceSubtle: AppColors.lavender,
    border: AppColors.warmBeige,
    textPrimary: AppColors.primaryDark,
    textSecondary: AppColors.slate600,
    textMuted: AppColors.slate400,
    success: AppColors.success,
    successSurface: AppColors.successSoftLight,
    warning: AppColors.warning,
    warningSurface: AppColors.warningSoftLight,
    error: AppColors.error,
    errorSurface: AppColors.errorSoftLight,
    info: AppColors.info,
    infoSurface: AppColors.infoSoftLight,
    shimmerBase: AppColors.warmBeige,
    shimmerHighlight: AppColors.cream,
    heroNavy: AppColors.primary,
    lavenderSurface: AppColors.lavender,
    creamCard: AppColors.creamSoft,
  );

  static const dark = AppSemanticColors(
    surfaceElevated: AppColors.slate800,
    surfaceSubtle: AppColors.slate700,
    border: AppColors.slate700,
    textPrimary: Color(0xFFF8F9FF),
    textSecondary: Color(0xFFC5C7DC),
    textMuted: Color(0xFF8B8EA8),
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
    creamCard: Color(0xFF1F244D),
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
