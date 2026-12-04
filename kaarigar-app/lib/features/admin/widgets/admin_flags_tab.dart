import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/feedback_helpers.dart';
import '../../../core/widgets/widgets.dart';
import '../models/admin_console_models.dart';
import '../providers/admin_provider.dart';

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
    final sem = context.semanticColors;
    final admin = context.watch<AdminProvider>();
    final trust = admin.trust;

    return RefreshIndicator(
      onRefresh: () => admin.loadFlags(),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(AppSpacing.screenPadding),
        children: [
          const SectionHeader(
            title: 'Reviews & AI Flags',
            subtitle: 'AI checks every review and price offer before it affects trust scores',
          ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: 8,
            children: const [
              ('open', 'Open'),
              ('removed', 'Removed'),
              ('kept', 'Kept'),
              ('all', 'All'),
            ].map((item) {
              final selected = admin.flagFilter == item.$1;
              return ChoiceChip(
                label: Text(item.$2),
                selected: selected,
                selectedColor: AppColors.primary,
                labelStyle: TextStyle(
                  color: selected ? Colors.white : sem.textPrimary,
                  fontWeight: FontWeight.w700,
                ),
                onSelected: (_) => admin.loadFlags(status: item.$1),
              );
            }).toList(),
          ),
          const SizedBox(height: AppSpacing.md),

          if (trust != null) ...[
            AppCard(
              backgroundColor: sem.creamCard,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Trust Score & Moderation (This Week)',
                      style: theme.textTheme.titleMedium),
                  const SizedBox(height: AppSpacing.sm),
                  Row(
                    children: [
                      Expanded(
                        child: _MetricBox(
                          label: 'Reviews',
                          value: '${trust.reviewsThisWeek}',
                        ),
                      ),
                      Expanded(
                        child: _MetricBox(
                          label: 'Auto-approved',
                          value: '${trust.autoApproved}',
                        ),
                      ),
                      Expanded(
                        child: _MetricBox(
                          label: 'Flagged',
                          value: '${trust.flaggedForAdmin}',
                          highlight: trust.flaggedForAdmin > 0,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    'Workers by Trust Score:  90+ (${trust.high90Plus})  ·  70–89 (${trust.good70To89})  ·  Watch <70 (${trust.watchUnder70})',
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
            const AppCard(
              child: EmptyState(
                icon: Icons.verified_outlined,
                title: 'No flags in this queue',
                subtitle: 'AI moderation flags for fake reviews, abusive audio, or high prices appear here.',
              ),
            )
          else
            for (final flag in admin.flags) ...[
              AppCard(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          flag.type == 'price_too_high'
                              ? Icons.payments_outlined
                              : Icons.flag_outlined,
                          size: 18,
                          color: sem.error,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            flag.titleLabel,
                            style: theme.textTheme.titleMedium,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.aiPink,
                            borderRadius: AppSpacing.borderRadiusPill,
                          ),
                          child: Text(
                            'AI flagged',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: AppColors.aiPinkInk,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(flag.reason, style: theme.textTheme.bodyMedium),
                    if (flag.workerName != null || flag.customerName != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        [
                          if (flag.customerName != null)
                            'Customer: ${flag.customerName}',
                          if (flag.workerName != null)
                            'Worker: ${flag.workerName}',
                        ].join(' · '),
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                    if (flag.reviewComment != null &&
                        flag.reviewComment!.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: sem.creamCard,
                          borderRadius: AppSpacing.borderRadiusSm,
                        ),
                        child: Text(
                          '"${flag.reviewComment}"',
                          style: theme.textTheme.bodySmall,
                        ),
                      ),
                    ],
                    if (flag.status == 'open') ...[
                      const SizedBox(height: AppSpacing.sm),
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
                            ),
                            child: const Text('Remove'),
                          ),
                          OutlinedButton(
                            onPressed: () =>
                                _handleAction(context, flag, 'keep'),
                            child: const Text('Keep'),
                          ),
                          FilledButton.tonal(
                            onPressed: () =>
                                _handleAction(context, flag, 'message'),
                            child: const Text('Message user'),
                          ),
                        ],
                      ),
                    ] else ...[
                      const SizedBox(height: 6),
                      Text(
                        'Status: ${flag.status.toUpperCase()}',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: sem.textMuted,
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
    this.highlight = false,
  });

  final String label;
  final String value;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value,
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                color: highlight ? AppColors.error : null,
              ),
        ),
        Text(label, style: Theme.of(context).textTheme.labelSmall),
      ],
    );
  }
}
