import 'package:flutter/material.dart';
import '../constants/app_constants.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';

/// Semantic color pill for BookingStatus (Pending, Accepted, Declined, Completed).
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

    final ({Color fg, Color bg, IconData icon}) palette = switch (status) {
      BookingStatus.pending => (
          fg: semantic.warning,
          bg: semantic.warningSurface,
          icon: Icons.schedule_rounded,
        ),
      BookingStatus.accepted => (
          fg: semantic.info,
          bg: semantic.infoSurface,
          icon: Icons.handshake_outlined,
        ),
      BookingStatus.completed => (
          fg: semantic.success,
          bg: semantic.successSurface,
          icon: Icons.check_circle_outline_rounded,
        ),
      BookingStatus.declined => (
          fg: semantic.error,
          bg: semantic.errorSurface,
          icon: Icons.cancel_outlined,
        ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xxs + 2,
      ),
      decoration: BoxDecoration(
        color: palette.bg,
        borderRadius: AppSpacing.borderRadiusPill,
        border: Border.all(
          color: palette.fg.withValues(alpha: 0.25),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(palette.icon, size: 14, color: palette.fg),
          const SizedBox(width: 5),
          Text(
            status.label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: palette.fg,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.15,
            ),
          ),
        ],
      ),
    );
  }
}
