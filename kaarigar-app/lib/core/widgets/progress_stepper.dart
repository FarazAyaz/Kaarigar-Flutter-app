import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';

/// M6-style horizontal progress bar stepper (Navy done, Amber active, Warm Beige todo).
class ProgressStepper extends StatelessWidget {
  const ProgressStepper({
    super.key,
    required this.steps,
    required this.currentIndex,
    this.isDeclined = false,
  });

  final List<String> steps;
  final int currentIndex;
  final bool isDeclined;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = context.semanticColors;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: List.generate(steps.length, (i) {
            Color barColor;
            if (isDeclined) {
              barColor = i == 0 ? AppColors.error : semantic.border;
            } else if (i < currentIndex) {
              barColor = AppColors.primary;
            } else if (i == currentIndex) {
              barColor = AppColors.accent;
            } else {
              barColor = semantic.border;
            }

            return Expanded(
              child: Padding(
                padding: EdgeInsets.only(right: i < steps.length - 1 ? 6 : 0),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  height: 6,
                  decoration: BoxDecoration(
                    color: barColor,
                    borderRadius: AppSpacing.borderRadiusPill,
                  ),
                ),
              ),
            );
          }),
        ),
        const SizedBox(height: AppSpacing.xs),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: List.generate(steps.length, (i) {
            final isActive = !isDeclined && i == currentIndex;
            final isDone = !isDeclined && i < currentIndex;
            return Flexible(
              child: Text(
                steps[i],
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: isActive
                      ? semantic.textPrimary
                      : isDone
                          ? AppColors.primary
                          : semantic.textMuted,
                  fontWeight: isActive || isDone ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            );
          }),
        ),
      ],
    );
  }
}
