import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';

/// Compact EN | اردو language toggle pill (supports both light surface and teal hero header).
class LanguageTogglePill extends StatelessWidget {
  const LanguageTogglePill({
    super.key,
    required this.isUrdu,
    required this.onChanged,
    this.onDarkHeader = false,
  });

  final bool isUrdu;
  final ValueChanged<bool> onChanged;
  final bool onDarkHeader;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: onDarkHeader
            ? Colors.white.withValues(alpha: 0.16)
            : (isDark ? AppColors.slate800 : Colors.white),
        borderRadius: AppSpacing.borderRadiusPill,
        border: Border.all(
          color: onDarkHeader
              ? Colors.white.withValues(alpha: 0.28)
              : (isDark ? const Color(0xFF283548) : AppColors.slate200),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _Segment(
            label: 'EN',
            selected: !isUrdu,
            onDarkHeader: onDarkHeader,
            onTap: () {
              HapticFeedback.selectionClick();
              onChanged(false);
            },
          ),
          _Segment(
            label: 'اردو',
            selected: isUrdu,
            onDarkHeader: onDarkHeader,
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
    required this.onDarkHeader,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final bool onDarkHeader;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    final Color activeBg = onDarkHeader ? Colors.white : colors.primary;
    final Color activeFg = onDarkHeader ? AppColors.primaryDark : colors.onPrimary;
    final Color inactiveFg = onDarkHeader
        ? Colors.white.withValues(alpha: 0.85)
        : context.semanticColors.textSecondary;

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: selected ? activeBg : Colors.transparent,
          borderRadius: AppSpacing.borderRadiusPill,
        ),
        child: Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            color: selected ? activeFg : inactiveFg,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}
