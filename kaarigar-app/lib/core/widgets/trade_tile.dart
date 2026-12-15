import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../constants/app_constants.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';

/// Clean elevated service category card matching the 6-trade Home Dashboard grid.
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
    final isDark = theme.brightness == Brightness.dark;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      decoration: BoxDecoration(
        color: isSelected ? colors.primary : semantic.surfaceElevated,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isSelected ? colors.primary : semantic.border,
          width: isSelected ? 1.5 : 1,
        ),
        boxShadow: isSelected
            ? [
                BoxShadow(
                  color: colors.primary.withValues(alpha: 0.24),
                  blurRadius: 14,
                  offset: const Offset(0, 6),
                ),
              ]
            : AppSpacing.cardShadow(theme.brightness),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap == null
              ? null
              : () {
                  HapticFeedback.selectionClick();
                  onTap!();
                },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: isSelected
                        ? Colors.white.withValues(alpha: 0.18)
                        : isDark
                            ? category.tileFg.withValues(alpha: 0.18)
                            : category.tileBg,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    category.icon,
                    size: 23,
                    color: isSelected ? colors.onPrimary : category.tileFg,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  isUrdu ? category.urduLabel : category.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: isSelected ? colors.onPrimary : semantic.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
