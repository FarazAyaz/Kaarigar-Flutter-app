import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../constants/app_constants.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';

/// M1-style white trade card with pastel tinted icon square.
class TradeTile extends StatelessWidget {
  const TradeTile({
    super.key,
    required this.category,
    this.isSelected = false,
    this.isUrdu = false,
    this.onTap,
  });

  final ServiceCategory category;
  final bool isSelected;
  final bool isUrdu;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final semantic = context.semanticColors;

    return Material(
      color: isSelected ? colors.primary : semantic.surfaceElevated,
      borderRadius: AppSpacing.borderRadiusLg,
      child: InkWell(
        borderRadius: AppSpacing.borderRadiusLg,
        onTap: onTap == null
            ? null
            : () {
                HapticFeedback.selectionClick();
                onTap!();
              },
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.sm,
            vertical: AppSpacing.md,
          ),
          decoration: BoxDecoration(
            borderRadius: AppSpacing.borderRadiusLg,
            border: Border.all(
              color: isSelected ? colors.primary : semantic.border,
              width: isSelected ? 1.5 : 1,
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: isSelected
                      ? Colors.white.withValues(alpha: 0.16)
                      : category.tileBg,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  category.icon,
                  size: 24,
                  color: isSelected ? colors.onPrimary : category.tileFg,
                ),
              ),
              const SizedBox(height: AppSpacing.xs + 2),
              Text(
                isUrdu ? category.urduLabel : category.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelLarge?.copyWith(
                  color: isSelected ? colors.onPrimary : semantic.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
