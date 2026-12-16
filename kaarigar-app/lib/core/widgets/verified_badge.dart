import 'package:flutter/material.dart';
import '../localization/locale_provider.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';

/// Emerald-Teal Verified Pro trust badge matching the redesigned Kaarigar screens.
class VerifiedBadge extends StatelessWidget {
  const VerifiedBadge({
    super.key,
    this.compact = false,
  });

  final bool compact;

  @override
  Widget build(BuildContext context) {
    final semantic = context.semanticColors;

    if (compact) {
      return Icon(
        Icons.verified_rounded,
        size: 16,
        color: semantic.success,
        semanticLabel: context.tr('Verified Kaarigar', 'تصدیق شدہ کاریگر'),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 10,
        vertical: 4,
      ),
      decoration: BoxDecoration(
        color: semantic.successSurface,
        borderRadius: AppSpacing.borderRadiusPill,
        border: Border.all(
          color: semantic.success.withValues(alpha: 0.28),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.verified_rounded,
            size: 14,
            color: semantic.success,
          ),
          const SizedBox(width: 4),
          Text(
            context.tr('Verified', 'تصدیق شدہ'),
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: semantic.success,
                  fontWeight: FontWeight.w700,
                ),
          ),
        ],
      ),
    );
  }
}
