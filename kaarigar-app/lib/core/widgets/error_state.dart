import 'package:flutter/material.dart';
import '../localization/locale_provider.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import 'app_button.dart';

class ErrorState extends StatelessWidget {
  const ErrorState({
    super.key,
    required this.message,
    this.title = 'Something went wrong',
    this.isOffline = false,
    required this.onRetry,
    this.retryLabel = 'Try Again',
  });

  final String title;
  final String message;
  final bool isOffline;
  final VoidCallback onRetry;
  final String retryLabel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = context.semanticColors;
    final resolvedTitle = isOffline
        ? context.tr('Server Unreachable', 'سرور سے رابطہ نہیں ہو سکا')
        : (title == 'Something went wrong'
            ? context.tr('Something went wrong', 'کچھ غلط ہو گیا')
            : title);
    final resolvedRetry = retryLabel == 'Try Again'
        ? context.tr('Try Again', 'دوبارہ کوشش کریں')
        : retryLabel;

    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.xl,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 68,
              height: 68,
              decoration: BoxDecoration(
                color: semantic.errorSurface,
                shape: BoxShape.circle,
              ),
              child: Icon(
                isOffline
                    ? Icons.wifi_off_rounded
                    : Icons.error_outline_rounded,
                size: 32,
                color: semantic.error,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              resolvedTitle,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              message,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: semantic.textSecondary,
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            AppButton(
              label: resolvedRetry,
              icon: Icons.refresh_rounded,
              onPressed: onRetry,
              size: AppButtonSize.medium,
              fullWidth: false,
            ),
          ],
        ),
      ),
    );
  }
}
