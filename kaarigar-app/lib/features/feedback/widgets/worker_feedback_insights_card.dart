import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/localization/locale_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/widgets.dart';
import '../models/review_analysis_model.dart';

/// Displays review sentiment distribution, praised strengths, improvement areas,
/// and practical coaching suggestions for the authenticated worker.
class WorkerFeedbackInsightsCard extends StatelessWidget {
  const WorkerFeedbackInsightsCard({
    super.key,
    required this.insights,
    required this.isLoading,
    required this.error,
    required this.isOffline,
    required this.onRetry,
  });

  final WorkerReviewInsightsModel? insights;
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
                Icon(Icons.insights_rounded, size: 20, color: AppColors.accent),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Text(
                    isUrdu ? 'آراء کا ذہین تجزیہ' : 'Feedback Insights',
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
                      color: (insights!.usedFallback
                              ? colors.surfaceSubtle
                              : AppColors.primarySoftLight)
                          .withValues(alpha: 0.7),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      insights!.usedFallback
                          ? (isUrdu ? 'قواعد پر مبنی' : 'Rule-based')
                          : (isUrdu ? 'AI خلاصہ' : 'AI Summary'),
                      style: theme.textTheme.labelSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: colors.textSecondary,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            if (isLoading && insights == null)
              ShimmerLoader.box(height: 110)
            else if (error != null && insights == null)
              _InlineErrorBox(
                message: isOffline
                    ? (isUrdu
                        ? 'سرور سے رابطہ نہیں ہو سکا۔'
                        : 'Server unavailable right now.')
                    : error!,
                retryLabel: isUrdu ? 'دوبارہ کوشش کریں' : 'Retry',
                onRetry: onRetry,
              )
            else if (insights == null || insights!.totalReviews == 0)
              _InfoNoticeBox(
                icon: Icons.rate_review_outlined,
                message: insights?.insufficientMessage(isUrdu: isUrdu) ??
                    (isUrdu
                        ? 'ابھی تک کوئی رائے موجود نہیں۔'
                        : 'No customer reviews yet. Insights will appear once feedback arrives.'),
              )
            else ...[
              if (insights!.hasSufficientData) ...[
                Text(
                  insights!.summary(isUrdu: isUrdu),
                  style: theme.textTheme.bodyMedium,
                ),
                const SizedBox(height: AppSpacing.sm),
              ],
              _SentimentRow(
                distribution: insights!.sentimentDistribution,
                isUrdu: isUrdu,
              ),
              if (!insights!.hasSufficientData) ...[
                const SizedBox(height: AppSpacing.sm),
                _InfoNoticeBox(
                  icon: Icons.info_outline_rounded,
                  message: insights!.insufficientMessage(isUrdu: isUrdu) ??
                      (isUrdu
                          ? 'مکمل رجحانات کے لیے مزید آراء درکار ہیں۔'
                          : 'More reviews are needed before reliable trends appear.'),
                ),
              ],
              if (insights!.praisedQualities.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.md),
                _ThemeChipSection(
                  title: isUrdu ? 'زیادہ تعریف شدہ خوبیاں' : 'Frequently praised qualities',
                  items: insights!.praisedQualities,
                  isPositive: true,
                  isUrdu: isUrdu,
                ),
              ],
              if (insights!.commonComplaints.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.md),
                _ThemeChipSection(
                  title: isUrdu ? 'توجہ طلب پہلو' : 'Areas needing improvement',
                  items: insights!.commonComplaints,
                  isPositive: false,
                  isUrdu: isUrdu,
                ),
              ],
              if (insights!.improvementSuggestions.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.md),
                Text(
                  isUrdu ? 'عملی تجاویز' : 'Improvement suggestions',
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                for (final tip in insights!.improvementSuggestions)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.lightbulb_outline_rounded,
                          size: 16,
                          color: colors.warning,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            tip.text(isUrdu: isUrdu),
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colors.textSecondary,
                            ),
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

class _SentimentRow extends StatelessWidget {
  const _SentimentRow({
    required this.distribution,
    required this.isUrdu,
  });

  final SentimentDistributionModel distribution;
  final bool isUrdu;

  @override
  Widget build(BuildContext context) {
    final colors = context.semanticColors;
    return Row(
      children: [
        Expanded(
          child: _SentimentStatTile(
            label: isUrdu ? 'مثبت' : 'Positive',
            count: distribution.positive,
            color: colors.success,
          ),
        ),
        const SizedBox(width: AppSpacing.xs),
        Expanded(
          child: _SentimentStatTile(
            label: isUrdu ? 'غیر جانبدار' : 'Neutral',
            count: distribution.neutral,
            color: colors.warning,
          ),
        ),
        const SizedBox(width: AppSpacing.xs),
        Expanded(
          child: _SentimentStatTile(
            label: isUrdu ? 'منفی' : 'Negative',
            count: distribution.negative,
            color: colors.error,
          ),
        ),
      ],
    );
  }
}

class _SentimentStatTile extends StatelessWidget {
  const _SentimentStatTile({
    required this.label,
    required this.count,
    required this.color,
  });

  final String label;
  final int count;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Column(
        children: [
          Text(
            '$count',
            style: theme.textTheme.titleMedium?.copyWith(
              color: color,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelSmall?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _ThemeChipSection extends StatelessWidget {
  const _ThemeChipSection({
    required this.title,
    required this.items,
    required this.isPositive,
    required this.isUrdu,
  });

  final String title;
  final List<ReviewThemeCountModel> items;
  final bool isPositive;
  final bool isUrdu;

  @override
  Widget build(BuildContext context) {
    final colors = context.semanticColors;
    final theme = Theme.of(context);
    final chipColor = isPositive ? colors.success : colors.error;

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
            for (final item in items)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: chipColor.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: chipColor.withValues(alpha: 0.3)),
                ),
                child: Text(
                  '${item.label(isUrdu: isUrdu)} (${item.count})',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: chipColor,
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

class _InfoNoticeBox extends StatelessWidget {
  const _InfoNoticeBox({required this.icon, required this.message});

  final IconData icon;
  final String message;

  @override
  Widget build(BuildContext context) {
    final colors = context.semanticColors;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: colors.surfaceSubtle,
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: colors.textSecondary),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Text(
              message,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: colors.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _InlineErrorBox extends StatelessWidget {
  const _InlineErrorBox({
    required this.message,
    required this.retryLabel,
    required this.onRetry,
  });

  final String message;
  final String retryLabel;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final colors = context.semanticColors;
    return Container(
      width: double.infinity,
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
              message,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
          TextButton(onPressed: onRetry, child: Text(retryLabel)),
        ],
      ),
    );
  }
}
