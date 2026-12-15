import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'app_colors.dart';
import 'app_spacing.dart';
import 'app_typography.dart';

class AppTheme {
  AppTheme._();

  static ThemeData get light => lightFor();
  static ThemeData get dark => darkFor();

  static ThemeData lightFor({bool isUrdu = false}) => _buildTheme(
        isUrdu: isUrdu,
        brightness: Brightness.light,
        colorScheme: const ColorScheme(
          brightness: Brightness.light,
          primary: AppColors.primary,
          onPrimary: Colors.white,
          primaryContainer: AppColors.primarySoftLight,
          onPrimaryContainer: AppColors.primaryDark,
          secondary: AppColors.accent,
          onSecondary: AppColors.slate900,
          secondaryContainer: AppColors.accentSoftLight,
          onSecondaryContainer: AppColors.accentDark,
          tertiary: AppColors.info,
          onTertiary: Colors.white,
          error: AppColors.errorDark,
          onError: Colors.white,
          errorContainer: AppColors.errorSoftLight,
          onErrorContainer: AppColors.errorDark,
          surface: AppColors.slate50,
          onSurface: AppColors.slate900,
          surfaceContainerLowest: Colors.white,
          surfaceContainerLow: Colors.white,
          surfaceContainer: AppColors.slate100,
          surfaceContainerHigh: AppColors.primarySurfaceLight,
          surfaceContainerHighest: AppColors.slate200,
          onSurfaceVariant: AppColors.slate500,
          outline: AppColors.slate200,
          outlineVariant: AppColors.slate200,
          shadow: AppColors.slate900,
          scrim: Color(0x8A0F172A),
          inverseSurface: AppColors.slate900,
          onInverseSurface: AppColors.slate50,
          inversePrimary: AppColors.primaryDarkMode,
        ),
        semantic: AppSemanticColors.light,
        scaffoldBackground: AppColors.slate50,
      );

  static ThemeData darkFor({bool isUrdu = false}) => _buildTheme(
        isUrdu: isUrdu,
        brightness: Brightness.dark,
        colorScheme: const ColorScheme(
          brightness: Brightness.dark,
          primary: AppColors.primaryDarkMode,
          onPrimary: AppColors.slate950,
          primaryContainer: AppColors.primaryContainerDark,
          onPrimaryContainer: AppColors.primarySoftLight,
          secondary: AppColors.accent,
          onSecondary: AppColors.slate950,
          secondaryContainer: AppColors.accentSoftDark,
          onSecondaryContainer: AppColors.accentSoftLight,
          tertiary: AppColors.infoDarkMode,
          onTertiary: AppColors.slate950,
          error: AppColors.errorDarkMode,
          onError: AppColors.slate950,
          errorContainer: AppColors.errorSoftDark,
          onErrorContainer: AppColors.errorDarkMode,
          surface: AppColors.slate950,
          onSurface: AppColors.slate50,
          surfaceContainerLowest: AppColors.slate950,
          surfaceContainerLow: Color(0xFF162032),
          surfaceContainer: AppColors.slate800,
          surfaceContainerHigh: AppColors.slate700,
          surfaceContainerHighest: AppColors.slate700,
          onSurfaceVariant: AppColors.slate300,
          outline: Color(0xFF283548),
          outlineVariant: Color(0xFF283548),
          shadow: Colors.black,
          scrim: Colors.black87,
          inverseSurface: AppColors.slate50,
          onInverseSurface: AppColors.slate900,
          inversePrimary: AppColors.primary,
        ),
        semantic: AppSemanticColors.dark,
        scaffoldBackground: AppColors.slate950,
      );

  static ThemeData _buildTheme({
    required Brightness brightness,
    required ColorScheme colorScheme,
    required AppSemanticColors semantic,
    required Color scaffoldBackground,
    bool isUrdu = false,
  }) {
    final textTheme = AppTypography.textTheme(
      primaryColor: semantic.textPrimary,
      secondaryColor: semantic.textSecondary,
      isUrdu: isUrdu,
    );

    final isDark = brightness == Brightness.dark;

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: scaffoldBackground,
      textTheme: textTheme,
      extensions: [semantic],
      appBarTheme: AppBarTheme(
        elevation: 0,
        scrolledUnderElevation: 0.5,
        centerTitle: false,
        backgroundColor: isDark ? scaffoldBackground : Colors.white,
        foregroundColor: semantic.textPrimary,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: textTheme.headlineSmall,
        iconTheme: IconThemeData(color: semantic.textPrimary, size: 22),
        systemOverlayStyle:
            isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      ),
      cardTheme: CardThemeData(
        color: semantic.surfaceElevated,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: AppSpacing.borderRadiusLg,
          side: BorderSide(color: semantic.border, width: 1),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: semantic.surfaceElevated,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
        ),
        titleTextStyle: textTheme.headlineSmall,
        contentTextStyle: textTheme.bodyMedium,
      ),
      dividerTheme: DividerThemeData(
        color: semantic.border,
        thickness: 1,
        space: 1,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: semantic.surfaceElevated,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: 14,
        ),
        hintStyle: textTheme.bodyMedium?.copyWith(color: semantic.textMuted),
        errorStyle: textTheme.bodySmall?.copyWith(
          color: semantic.error,
          fontWeight: FontWeight.w600,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: semantic.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: semantic.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: colorScheme.primary, width: 1.6),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: semantic.error, width: 1.2),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: semantic.error, width: 1.6),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: semantic.surfaceElevated,
        selectedColor: colorScheme.primary,
        side: BorderSide(color: semantic.border),
        shape: RoundedRectangleBorder(
          borderRadius: AppSpacing.borderRadiusPill,
        ),
        labelStyle: textTheme.labelSmall,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: semantic.surfaceElevated,
        surfaceTintColor: Colors.transparent,
        modalBarrierColor: const Color(0x880F172A),
        showDragHandle: true,
        dragHandleColor: semantic.border,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(26),
          ),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        elevation: 4,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 68,
        backgroundColor: semantic.surfaceElevated,
        surfaceTintColor: Colors.transparent,
        elevation: 6,
        shadowColor: Colors.black.withValues(alpha: isDark ? 0.4 : 0.08),
        indicatorColor: isDark
            ? AppColors.primaryContainerDark
            : AppColors.primarySurfaceLight,
        indicatorShape: RoundedRectangleBorder(
          borderRadius: AppSpacing.borderRadiusPill,
        ),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return textTheme.labelSmall?.copyWith(
            color: selected ? colorScheme.primary : semantic.textSecondary,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            size: 23,
            color: selected ? colorScheme.primary : semantic.textSecondary,
          );
        }),
      ),
    );
  }
}
