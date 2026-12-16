import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/localization/locale_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/widgets.dart';
import '../../feedback/models/review_analysis_model.dart';

/// Displays marketplace-wide sentiment distribution, common positive/negative themes,
/// reported issues, and trade category insights for admins.
class AdminReviewInsightsCard extends StatelessWidget {
  const AdminReviewInsightsCard({
    super.key,
    required this.insights,
    required this.isLoading,
    required this.error,
    required this.isOffline,
    required this.onRetry,
  });

  final AdminReviewInsightsModel? insights;
  final bool isLoading;
  final String? error;
  final bool isOffline;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final isUrdu = context.select<LocaleProvider?, bool>(
      (provider) => provider?.isUrdu ?? false,
    );
    final colors = context.semanticColors;
    final theme = Theme.of(context);

    return Directionality(
      textDirection: isUrdu ? TextDirection.rtl : TextDirection.ltr,
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.analytics_outlined, size: 20, color: AppColors.accent),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Text(
                    isUrdu ? 'مارکیٹ پلیس آراء کا تجزیہ' : 'Marketplace Review Insights',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (insights != null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: colors.surfaceSubtle,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      insights!.usedFallback
                          ? (isUrdu ? 'قواعد پر مبنی' : 'Rule-based')
                          : (isUrdu ? 'AI تجزیہ' : 'AI Insights'),
                      style: theme.textTheme.labelSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            if (isLoading && insights == null)
              ShimmerLoader.box(height: 130)
            else if (error != null && insights == null)
              Container(
                padding: const EdgeInsets.all(AppSpacing.sm),
                decoration: BoxDecoration(
                  color: colors.errorSurface,
                  borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                ),
                child: Row(
                  children: [
                    Icon(Icons.error_outline_rounded, size: 18, color: colors.error),
                    const SizedBox(width: AppSpacing.xs),
                    Expanded(
                      child: Text(
                        isOffline
                            ? (isUrdu
                                ? 'سرور دستیاب نہیں ہے۔'
                                : 'Server unavailable.')
                            : error!,
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                    TextButton(
                      onPressed: onRetry,
                      child: Text(isUrdu ? 'دوبارہ کوشش' : 'Retry'),
                    ),
                  ],
                ),
              )
            else if (insights == null || insights!.totalReviews == 0)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(AppSpacing.sm),
                decoration: BoxDecoration(
                  color: colors.surfaceSubtle,
                  borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                ),
                child: Text(
                  insights?.insufficientMessage(isUrdu: isUrdu) ??
                      (isUrdu
                          ? 'ابھی تک تجزیہ کے لیے کوئی رائے موجود نہیں۔'
                          : 'No customer reviews in the marketplace yet.'),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
              )
            else ...[
              Text(
                insights!.summary(isUrdu: isUrdu),
                style: theme.textTheme.bodyMedium,
              ),
              const SizedBox(height: AppSpacing.sm),
              Row(
                children: [
                  Expanded(
                    child: _AdminSentimentBadge(
                      label: isUrdu ? 'مثبت' : 'Positive',
                      value: insights!.sentimentDistribution.positive,
                      color: colors.success,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: _AdminSentimentBadge(
                      label: isUrdu ? 'غیر جانبدار' : 'Neutral',
                      value: insights!.sentimentDistribution.neutral,
                      color: colors.warning,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: _AdminSentimentBadge(
                      label: isUrdu ? 'منفی' : 'Negative',
                      value: insights!.sentimentDistribution.negative,
                      color: colors.error,
                    ),
                  ),
                ],
              ),
              if (!insights!.hasSufficientData) ...[
                const SizedBox(height: AppSpacing.sm),
                Text(
                  insights!.insufficientMessage(isUrdu: isUrdu) ?? '',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
              ],
              if (insights!.commonPositiveThemes.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.md),
                _ThemePillGroup(
                  title: isUrdu ? 'عام مثبت موضوعات' : 'Common positive themes',
                  themes: insights!.commonPositiveThemes,
                  color: colors.success,
                  isUrdu: isUrdu,
                ),
              ],
              if (insights!.commonNegativeThemes.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.md),
                _ThemePillGroup(
                  title: isUrdu ? 'عام منفی موضوعات' : 'Common negative themes',
                  themes: insights!.commonNegativeThemes,
                  color: colors.error,
                  isUrdu: isUrdu,
                ),
              ],
              if (insights!.categoryInsights.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.md),
                Text(
                  isUrdu ? 'شعبہ وار جائزہ' : 'Category breakdown',
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                for (final cat in insights!.categoryInsights)
                  if (cat.totalReviews > 0)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              cat.label(isUrdu: isUrdu),
                              style: theme.textTheme.bodySmall?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          Text(
                            cat.hasSufficientData
                                ? '${cat.totalReviews} ${isUrdu ? 'آراء' : 'reviews'}'
                                    ' · ${cat.averageRating?.toStringAsFixed(1) ?? '-'} ★'
                                : '${cat.totalReviews} ${isUrdu ? 'آراء (کم ڈیٹا)' : 'reviews (low data)'}',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
              ],
              const SizedBox(height: AppSpacing.xs),
              Text(
                insights!.modeNotice(isUrdu: isUrdu),
                style: theme.textTheme.labelSmall?.copyWith(
                  color: colors.textMuted,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _AdminSentimentBadge extends StatelessWidget {
  const _AdminSentimentBadge({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final int value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
      ),
      child: Column(
        children: [
          Text(
            '$value',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: color,
              fontWeight: FontWeight.w800,
            ),
          ),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelSmall,
          ),
        ],
      ),
    );
  }
}

class _ThemePillGroup extends StatelessWidget {
  const _ThemePillGroup({
    required this.title,
    required this.themes,
    required this.color,
    required this.isUrdu,
  });

  final String title;
  final List<ReviewThemeCountModel> themes;
  final Color color;
  final bool isUrdu;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: theme.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: AppSpacing.xs),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final item in themes)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  '${item.label(isUrdu: isUrdu)} (${item.count})',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: color,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}
