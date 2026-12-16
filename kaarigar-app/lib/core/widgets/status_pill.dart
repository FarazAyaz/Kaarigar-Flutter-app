import 'package:flutter/material.dart';
import '../constants/app_constants.dart';
import '../localization/locale_provider.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';

/// Semantic pill badge for BookingStatus across Customer, Worker, and Admin screens.
class StatusPill extends StatelessWidget {
  const StatusPill({
    super.key,
    required this.status,
  });

  final BookingStatus status;

  @override
  Widget build(BuildContext context) {
    final semantic = context.semanticColors;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final isUrdu = context.isUrduLocale;

    final ({Color fg, Color bg, IconData icon}) palette = switch (status) {
      BookingStatus.pending => (
          fg: semantic.warning,
          bg: semantic.warningSurface,
          icon: Icons.schedule_rounded,
        ),
      BookingStatus.accepted => (
          fg: semantic.info,
          bg: semantic.infoSurface,
          icon: Icons.check_circle_outline_rounded,
        ),
      BookingStatus.onTheWay => (
          fg: isDark ? AppColors.accent : AppColors.accentDark,
          bg: isDark ? AppColors.accentSoftDark : AppColors.accentSoftLight,
          icon: Icons.directions_bike_rounded,
        ),
      BookingStatus.inProgress => (
          fg: isDark ? AppColors.primaryDarkMode : AppColors.primary,
          bg: isDark ? AppColors.primaryContainerDark : AppColors.primarySoftLight,
          icon: Icons.build_circle_outlined,
        ),
      BookingStatus.completed => (
          fg: semantic.success,
          bg: semantic.successSurface,
          icon: Icons.verified_rounded,
        ),
      BookingStatus.declined => (
          fg: semantic.error,
          bg: semantic.errorSurface,
          icon: Icons.cancel_outlined,
        ),
      BookingStatus.cancelled => (
          fg: semantic.error,
          bg: semantic.errorSurface,
          icon: Icons.block_rounded,
        ),
      BookingStatus.expired => (
          fg: semantic.textSecondary,
          bg: semantic.surfaceSubtle,
          icon: Icons.timer_off_outlined,
        ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: palette.bg,
        borderRadius: AppSpacing.borderRadiusPill,
        border: Border.all(
          color: palette.fg.withValues(alpha: 0.22),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(palette.icon, size: 13, color: palette.fg),
          const SizedBox(width: 4),
          Text(
            status.localizedLabel(isUrdu),
            style: theme.textTheme.labelSmall?.copyWith(
              color: palette.fg,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.1,
            ),
          ),
        ],
      ),
    );
  }
}
