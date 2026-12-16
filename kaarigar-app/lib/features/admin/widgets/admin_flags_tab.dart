import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/localization/locale_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/feedback_helpers.dart';
import '../../../core/widgets/widgets.dart';
import '../models/admin_console_models.dart';
import '../providers/admin_provider.dart';
import 'admin_review_insights_card.dart';

/// A4 — Admin Reviews & AI Flags Tab with Remove / Keep / Message actions
/// plus Trust Score & weekly moderation summary.
class AdminFlagsTab extends StatelessWidget {
  const AdminFlagsTab({super.key});

  Future<void> _handleAction(
    BuildContext context,
    AdminFlagItem flag,
    String action,
  ) async {
    final admin = context.read<AdminProvider>();
    final ok = await admin.resolveFlag(flagId: flag.id, action: action);
    if (!context.mounted) return;
    showAppSnackBar(
      context,
      message: ok
          ? 'Flag updated ($action).'
          : (admin.actionError ?? 'Could not update flag.'),
      type: ok ? AppSnackBarType.success : AppSnackBarType.error,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final sem = context.semanticColors;
    final isUrdu = context.isUrduLocale;
    final admin = context.watch<AdminProvider>();
    final trust = admin.trust;

    final filterEntries = [
      ('open', isUrdu ? 'کھلے' : 'Open'),
      ('removed', isUrdu ? 'ہٹائے گئے' : 'Removed'),
      ('kept', isUrdu ? 'برقرار' : 'Kept'),
      ('all', isUrdu ? 'تمام' : 'All'),
    ];

    return RefreshIndicator(
      onRefresh: () => admin.loadFlags(),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(AppSpacing.screenPadding),
        children: [
          SectionHeader(
            title: isUrdu ? 'آراء اور AI الرٹس' : 'Reviews & AI Flags',
            subtitle: isUrdu
                ? 'ٹرسٹ اسکور متاثر ہونے سے پہلے AI ہر رائے اور قیمت کی پیشکش کی جانچ کرتا ہے'
                : 'AI checks every review and price offer before it affects trust scores',
          ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: filterEntries.map((item) {
              final selected = admin.flagFilter == item.$1;
              return ChoiceChip(
                label: Text(item.$2),
                selected: selected,
                selectedColor: colors.primary,
                labelStyle: theme.textTheme.labelMedium?.copyWith(
                  color: selected ? colors.onPrimary : sem.textPrimary,
                  fontWeight: FontWeight.w700,
                ),
                side: BorderSide(
                  color: selected ? colors.primary : sem.border,
                ),
                onSelected: (_) => admin.loadFlags(status: item.$1),
              );
            }).toList(),
          ),
          const SizedBox(height: AppSpacing.md),

          AdminReviewInsightsCard(
            insights: admin.reviewInsights,
            isLoading: admin.isLoadingReviewInsights,
            error: admin.reviewInsightsError,
            isOffline: admin.isReviewInsightsOffline,
            onRetry: admin.loadReviewInsights,
          ),
          const SizedBox(height: AppSpacing.md),

          if (trust != null) ...[
            AppCard(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: sem.tealSurface,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(
                          Icons.verified_user_outlined,
                          size: 18,
                          color: colors.primary,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          isUrdu
                              ? 'اعتماد اسکور اور نگرانی (اس ہفتے)'
                              : 'Trust Score & Moderation (This Week)',
                          style: theme.textTheme.titleMedium,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Row(
                    children: [
                      Expanded(
                        child: _MetricBox(
                          label: isUrdu ? 'آراء' : 'Reviews',
                          value: '${trust.reviewsThisWeek}',
                          tint: sem.surfaceSubtle,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _MetricBox(
                          label: isUrdu ? 'خودکار منظور' : 'Auto-approved',
                          value: '${trust.autoApproved}',
                          tint: sem.successSurface,
                          valueColor: sem.success,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _MetricBox(
                          label: isUrdu ? 'نشان زد' : 'Flagged',
                          value: '${trust.flaggedForAdmin}',
                          tint: trust.flaggedForAdmin > 0
                              ? sem.errorSurface
                              : sem.surfaceSubtle,
                          valueColor: trust.flaggedForAdmin > 0
                              ? sem.error
                              : null,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    isUrdu
                        ? 'اعتماد اسکور کے لحاظ سے کاریگر: 90+ (${trust.high90Plus}) · 70–89 (${trust.good70To89}) · توجہ طلب <70 (${trust.watchUnder70})'
                        : 'Workers by Trust Score:  90+ (${trust.high90Plus})  ·  70–89 (${trust.good70To89})  ·  Watch <70 (${trust.watchUnder70})',
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
          ],

          if (admin.isLoadingFlags && admin.flags.isEmpty)
            ShimmerLoader.workerCard()
          else if (admin.flags.isEmpty)
            AppCard(
              child: EmptyState(
                icon: Icons.verified_outlined,
                title: isUrdu ? 'اس قطار میں کوئی الرٹ نہیں' : 'No flags in this queue',
                subtitle: isUrdu
                    ? 'جعلی آراء، نامناسب آڈیو یا زیادہ قیمت سے متعلق AI الرٹس یہاں دکھائی دیں گے۔'
                    : 'AI moderation flags for fake reviews, abusive audio, or high prices appear here.',
              ),
            )
          else
            for (final flag in admin.flags) ...[
              AppCard(
                padding: const EdgeInsets.all(AppSpacing.md),
                borderColor: flag.status == 'open'
                    ? sem.error.withValues(alpha: 0.28)
                    : sem.border,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: sem.errorSurface,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(
                            flag.type == 'price_too_high'
                                ? Icons.payments_outlined
                                : Icons.flag_rounded,
                            size: 18,
                            color: sem.error,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            flag.titleLabel,
                            style: theme.textTheme.titleMedium,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: sem.tealSurface,
                            borderRadius: AppSpacing.borderRadiusPill,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.auto_awesome_rounded,
                                size: 12,
                                color: colors.primary,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                'AI flagged',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: colors.primary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(flag.reason, style: theme.textTheme.bodyMedium),
                    if (flag.workerName != null ||
                        flag.customerName != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        [
                          if (flag.customerName != null)
                            'Customer: ${flag.customerName}',
                          if (flag.workerName != null)
                            'Worker: ${flag.workerName}',
                        ].join(' · '),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: sem.textSecondary,
                        ),
                      ),
                    ],
                    if (flag.reviewComment != null &&
                        flag.reviewComment!.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: sem.surfaceSubtle,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: sem.border),
                        ),
                        child: Text(
                          '"${flag.reviewComment}"',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: sem.textPrimary,
                            fontStyle: FontStyle.italic,
                          ),
                        ),
                      ),
                    ],
                    if (flag.status == 'open') ...[
                      const SizedBox(height: AppSpacing.md),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          FilledButton(
                            onPressed: () =>
                                _handleAction(context, flag, 'remove'),
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.error,
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            child: Text(isUrdu ? 'ہٹائیں' : 'Remove'),
                          ),
                          OutlinedButton(
                            onPressed: () =>
                                _handleAction(context, flag, 'keep'),
                            style: OutlinedButton.styleFrom(
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            child: Text(isUrdu ? 'برقرار رکھیں' : 'Keep'),
                          ),
                          FilledButton.tonal(
                            onPressed: () =>
                                _handleAction(context, flag, 'message'),
                            style: FilledButton.styleFrom(
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            child: Text(isUrdu ? 'صارف کو پیغام' : 'Message user'),
                          ),
                        ],
                      ),
                    ] else ...[
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: sem.surfaceSubtle,
                          borderRadius: AppSpacing.borderRadiusPill,
                        ),
                        child: Text(
                          'Status: ${flag.status.toUpperCase()}',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: sem.textMuted,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
            ],
        ],
      ),
    );
  }
}

class _MetricBox extends StatelessWidget {
  const _MetricBox({
    required this.label,
    required this.value,
    required this.tint,
    this.valueColor,
  });

  final String label;
  final String value;
  final Color tint;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: tint,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: theme.textTheme.headlineSmall?.copyWith(
              color: valueColor,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelSmall,
          ),
        ],
      ),
    );
  }
}
