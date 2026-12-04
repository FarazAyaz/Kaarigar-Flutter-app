import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';

/// Blue verified shield badge matching M1, M3, M4 mockups.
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
        Icons.verified_user_outlined,
        size: 16,
        color: semantic.info,
        semanticLabel: 'Verified Kaarigar',
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.xs + 2,
        vertical: AppSpacing.xxs,
      ),
      decoration: BoxDecoration(
        color: semantic.infoSurface,
        borderRadius: AppSpacing.borderRadiusPill,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.verified_user_outlined,
            size: 14,
            color: semantic.info,
          ),
          const SizedBox(width: 4),
          Text(
            'Verified',
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: semantic.info,
                  fontWeight: FontWeight.w700,
                ),
          ),
        ],
      ),
    );
  }
}
