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
          primaryContainer: AppColors.lavender,
          onPrimaryContainer: AppColors.primaryDark,
          secondary: AppColors.accent,
          onSecondary: AppColors.primaryDark,
          secondaryContainer: AppColors.accentSoftLight,
          onSecondaryContainer: AppColors.accentDark,
          tertiary: AppColors.info,
          onTertiary: Colors.white,
          error: AppColors.error,
          onError: Colors.white,
          errorContainer: AppColors.errorSoftLight,
          onErrorContainer: AppColors.error,
          surface: AppColors.cream,
          onSurface: AppColors.primaryDark,
          surfaceContainerLowest: Colors.white,
          surfaceContainerLow: Colors.white,
          surfaceContainer: AppColors.creamSoft,
          surfaceContainerHigh: AppColors.lavender,
          surfaceContainerHighest: AppColors.warmBeige,
          onSurfaceVariant: AppColors.slate600,
          outline: AppColors.warmBeige,
          outlineVariant: AppColors.warmBeige,
          shadow: AppColors.primaryDark,
          scrim: Color(0x8A0E1130),
          inverseSurface: AppColors.primaryDark,
          onInverseSurface: AppColors.cream,
          inversePrimary: AppColors.accent,
        ),
        semantic: AppSemanticColors.light,
        scaffoldBackground: AppColors.cream,
      );

  static ThemeData darkFor({bool isUrdu = false}) => _buildTheme(
        isUrdu: isUrdu,
        brightness: Brightness.dark,
        colorScheme: const ColorScheme(
          brightness: Brightness.dark,
          primary: AppColors.accent,
          onPrimary: AppColors.primaryDark,
          primaryContainer: AppColors.primaryContainerDark,
          onPrimaryContainer: Color(0xFFF8F9FF),
          secondary: AppColors.primaryDarkMode,
          onSecondary: AppColors.primaryDark,
          secondaryContainer: AppColors.accentSoftDark,
          onSecondaryContainer: AppColors.accentSoftLight,
          tertiary: AppColors.infoDarkMode,
          onTertiary: AppColors.primaryDark,
          error: AppColors.errorDarkMode,
          onError: AppColors.primaryDark,
          errorContainer: AppColors.errorSoftDark,
          onErrorContainer: AppColors.errorDarkMode,
          surface: AppColors.slate950,
          onSurface: Color(0xFFF8F9FF),
          surfaceContainerLowest: AppColors.slate950,
          surfaceContainerLow: AppColors.primaryDark,
          surfaceContainer: AppColors.slate800,
          surfaceContainerHigh: AppColors.slate700,
          surfaceContainerHighest: AppColors.slate700,
          onSurfaceVariant: Color(0xFFC5C7DC),
          outline: AppColors.slate700,
          outlineVariant: AppColors.slate700,
          shadow: Colors.black,
          scrim: Colors.black87,
          inverseSurface: AppColors.cream,
          onInverseSurface: AppColors.primaryDark,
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
        backgroundColor: scaffoldBackground,
        foregroundColor: semantic.textPrimary,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: textTheme.headlineSmall,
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
          vertical: AppSpacing.md,
        ),
        hintStyle: textTheme.bodyMedium?.copyWith(color: semantic.textMuted),
        errorStyle: textTheme.bodySmall?.copyWith(
          color: semantic.error,
          fontWeight: FontWeight.w600,
        ),
        border: OutlineInputBorder(
          borderRadius: AppSpacing.borderRadiusMd,
          borderSide: BorderSide(color: semantic.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: AppSpacing.borderRadiusMd,
          borderSide: BorderSide(color: semantic.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: AppSpacing.borderRadiusMd,
          borderSide: BorderSide(color: colorScheme.primary, width: 1.6),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: AppSpacing.borderRadiusMd,
          borderSide: BorderSide(color: semantic.error, width: 1.2),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: AppSpacing.borderRadiusMd,
          borderSide: BorderSide(color: semantic.error, width: 1.6),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: semantic.surfaceElevated,
        surfaceTintColor: Colors.transparent,
        modalBarrierColor: const Color(0x880E1130),
        showDragHandle: true,
        dragHandleColor: semantic.border,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(28),
          ),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        elevation: 4,
        shape: RoundedRectangleBorder(
          borderRadius: AppSpacing.borderRadiusMd,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: semantic.surfaceElevated,
        surfaceTintColor: Colors.transparent,
        indicatorColor: colorScheme.primaryContainer,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return textTheme.labelSmall?.copyWith(
            color: selected ? colorScheme.primary : semantic.textMuted,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            color: selected ? colorScheme.primary : semantic.textMuted,
          );
        }),
      ),
    );
  }
}
