import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';

/// Warm amber star rating display or interactive rating selector.
class RatingStars extends StatelessWidget {
  const RatingStars({
    super.key,
    required this.rating,
    this.reviewCount,
    this.starSize = 16,
    this.showNumeric = true,
    this.onRatingChanged,
  });

  final double rating;
  final int? reviewCount;
  final double starSize;
  final bool showNumeric;
  final ValueChanged<int>? onRatingChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = context.semanticColors;
    final clamped = rating.clamp(0.0, 5.0);

    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: AlignmentDirectional.centerStart,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (int i = 1; i <= 5; i++)
            _buildStar(i, clamped, semantic.textMuted),
          if (showNumeric) ...[
            const SizedBox(width: AppSpacing.xxs + 2),
            Text(
              clamped.toStringAsFixed(1),
              style: theme.textTheme.labelMedium?.copyWith(
                color: semantic.textPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
          if (reviewCount != null) ...[
            const SizedBox(width: 3),
            Text(
              '($reviewCount)',
              style: theme.textTheme.bodySmall?.copyWith(
                color: semantic.textSecondary,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildStar(int index, double value, Color emptyColor) {
    IconData icon;
    Color color;
    if (value >= index) {
      icon = Icons.star_rounded;
      color = AppColors.accent;
    } else if (value >= index - 0.5) {
      icon = Icons.star_half_rounded;
      color = AppColors.accent;
    } else {
      icon = Icons.star_outline_rounded;
      color = emptyColor;
    }

    final star = Icon(icon, size: starSize, color: color);

    if (onRatingChanged == null) {
      return Padding(
        padding: const EdgeInsets.only(right: 1),
        child: star,
      );
    }

    return InkWell(
      onTap: () {
        HapticFeedback.selectionClick();
        onRatingChanged!(index);
      },
      borderRadius: AppSpacing.borderRadiusPill,
      child: Padding(
        padding: const EdgeInsets.all(3),
        child: star,
      ),
    );
  }
}
