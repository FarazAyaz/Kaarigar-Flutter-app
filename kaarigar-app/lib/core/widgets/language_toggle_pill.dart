import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';

/// M1 / W1 / W6 segmented EN | اردو language switcher pill.
class LanguageTogglePill extends StatelessWidget {
  const LanguageTogglePill({
    super.key,
    required this.isUrdu,
    required this.onChanged,
  });

  final bool isUrdu;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: isDark ? AppColors.slate800 : Colors.white,
        borderRadius: AppSpacing.borderRadiusPill,
        border: Border.all(
          color: isDark ? AppColors.slate700 : AppColors.warmBeige,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _Segment(
            label: 'EN',
            selected: !isUrdu,
            onTap: () {
              HapticFeedback.selectionClick();
              onChanged(false);
            },
          ),
          _Segment(
            label: 'اردو',
            selected: isUrdu,
            onTap: () {
              HapticFeedback.selectionClick();
              onChanged(true);
            },
          ),
        ],
      ),
    );
  }
}

class _Segment extends StatelessWidget {
  const _Segment({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        decoration: BoxDecoration(
          color: selected ? AppColors.primary : Colors.transparent,
          borderRadius: AppSpacing.borderRadiusPill,
        ),
        child: Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            color: selected ? Colors.white : AppColors.slate600,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}
