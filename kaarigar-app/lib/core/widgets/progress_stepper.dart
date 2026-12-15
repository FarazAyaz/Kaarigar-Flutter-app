import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';

/// Compact horizontal progress bar stepper (Deep Teal done, Warm Amber active, Slate todo).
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
    final colors = theme.colorScheme;
    final semantic = context.semanticColors;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: List.generate(steps.length, (i) {
            Color barColor;
            if (isDeclined) {
              barColor = i == 0 ? semantic.error : semantic.border;
            } else if (i < currentIndex) {
              barColor = colors.primary;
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
                          ? colors.primary
                          : semantic.textMuted,
                  fontWeight:
                      isActive || isDone ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            );
          }),
        ),
      ],
    );
  }
}

/// Vertical milestone tracker matching the Live Booking Tracker reference UI:
/// Requested -> Accepted -> On Way -> Working -> Completed.
class VerticalBookingTimeline extends StatelessWidget {
  const VerticalBookingTimeline({
    super.key,
    required this.steps,
    required this.currentIndex,
    this.subtitles = const [],
    this.isCancelledOrDeclined = false,
  });

  final List<String> steps;
  final List<String?> subtitles;
  final int currentIndex;
  final bool isCancelledOrDeclined;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final semantic = context.semanticColors;

    return Column(
      children: List.generate(steps.length, (i) {
        final isLast = i == steps.length - 1;
        final isDone = !isCancelledOrDeclined && i < currentIndex;
        final isActive = !isCancelledOrDeclined && i == currentIndex;
        final isFailedStep = isCancelledOrDeclined && i == 0;

        final Color dotBg = isFailedStep
            ? semantic.error
            : isDone
                ? colors.primary
                : isActive
                    ? AppColors.accent
                    : semantic.surfaceSubtle;

        final Color dotBorder = isFailedStep
            ? semantic.error
            : isDone
                ? colors.primary
                : isActive
                    ? AppColors.accent
                    : semantic.border;

        final Color lineColor = isDone ? colors.primary : semantic.border;
        final String? sub = i < subtitles.length ? subtitles[i] : null;

        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                width: 28,
                child: Column(
                  children: [
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      width: 24,
                      height: 24,
                      decoration: BoxDecoration(
                        color: dotBg,
                        shape: BoxShape.circle,
                        border: Border.all(color: dotBorder, width: 2),
                        boxShadow: isActive
                            ? [
                                BoxShadow(
                                  color: AppColors.accent.withValues(alpha: 0.35),
                                  blurRadius: 8,
                                  spreadRadius: 1,
                                ),
                              ]
                            : null,
                      ),
                      child: Icon(
                        isFailedStep
                            ? Icons.close_rounded
                            : isDone
                                ? Icons.check_rounded
                                : isActive
                                    ? Icons.radio_button_checked_rounded
                                    : Icons.circle,
                        size: isDone || isFailedStep ? 14 : (isActive ? 13 : 6),
                        color: isDone || isActive || isFailedStep
                            ? Colors.white
                            : semantic.textMuted,
                      ),
                    ),
                    if (!isLast)
                      Expanded(
                        child: Container(
                          width: 2.5,
                          margin: const EdgeInsets.symmetric(vertical: 2),
                          decoration: BoxDecoration(
                            color: lineColor,
                            borderRadius: AppSpacing.borderRadiusPill,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Padding(
                  padding: EdgeInsets.only(bottom: isLast ? 0 : 16, top: 2),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        steps[i],
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: isActive || isDone || isFailedStep
                              ? semantic.textPrimary
                              : semantic.textMuted,
                          fontWeight:
                              isActive ? FontWeight.w800 : FontWeight.w600,
                        ),
                      ),
                      if (sub != null && sub.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          sub,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: isActive
                                ? colors.primary
                                : semantic.textMuted,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      }),
    );
  }
}
