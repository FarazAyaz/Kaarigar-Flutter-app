import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/feedback_helpers.dart';
import '../../../core/widgets/widgets.dart';
import '../providers/admin_provider.dart';

/// A2 — Admin Workers Directory section (All / Waiting / Free / Busy / Suspended)
/// with live status badges and Suspend / Unsuspend controls.
class AdminWorkersDirectorySection extends StatelessWidget {
  const AdminWorkersDirectorySection({
    super.key,
    required this.onReviewVerification,
  });

  final void Function(String verificationId) onReviewVerification;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final sem = context.semanticColors;
    final admin = context.watch<AdminProvider>();

    const tabs = [
      ('all', 'All'),
      ('waiting', 'Waiting'),
      ('free', 'Free now'),
      ('busy', 'Busy'),
      ('suspended', 'Suspended'),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionHeader(
          title: 'Workers Directory',
          subtitle: 'Live availability, trust score, and account moderation',
        ),
        const SizedBox(height: AppSpacing.xs),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: tabs.map((t) {
              final sel = admin.workerTab == t.$1;
              return Padding(
                padding: const EdgeInsets.only(right: 6),
                child: ChoiceChip(
                  label: Text(t.$2),
                  selected: sel,
                  selectedColor: AppColors.primary,
                  labelStyle: TextStyle(
                    color: sel ? Colors.white : sem.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                  onSelected: (_) => admin.loadWorkers(tab: t.$1),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        if (admin.isLoadingWorkers && admin.workers.isEmpty)
          ShimmerLoader.workerCard()
        else if (admin.workers.isEmpty)
          const AppCard(
            child: EmptyState(
              icon: Icons.engineering_outlined,
              title: 'No workers in this filter',
              subtitle: 'Switch tabs or pull down to refresh.',
            ),
          )
        else
          for (final w in admin.workers) ...[
            AppCard(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Row(
                children: [
                  CircleAvatar(
                    backgroundColor: AppColors.avatarBg,
                    child: Text(
                      w.name.isNotEmpty ? w.name[0].toUpperCase() : 'W',
                      style: const TextStyle(
                        color: AppColors.avatarText,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                w.name,
                                style: theme.textTheme.titleSmall,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (w.isVerified) ...[
                              const SizedBox(width: 4),
                              const VerifiedBadge(compact: true),
                            ],
                          ],
                        ),
                        Text(
                          '${w.category.toUpperCase()} · ${w.area} · Trust ${w.trustScore}/100 · ${w.liveStatus.toUpperCase()}',
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  if (!w.isVerified && w.latestVerificationId != null)
                    TextButton(
                      onPressed: () =>
                          onReviewVerification(w.latestVerificationId!),
                      child: const Text('Review'),
                    )
                  else
                    TextButton(
                      onPressed: () async {
                        final ok = await admin.toggleWorkerSuspended(
                          w.id,
                          !w.isSuspended,
                        );
                        if (context.mounted) {
                          showAppSnackBar(
                            context,
                            message: ok
                                ? (w.isSuspended
                                    ? '${w.name} unsuspended.'
                                    : '${w.name} suspended.')
                                : (admin.actionError ?? 'Update failed.'),
                            type: ok
                                ? AppSnackBarType.info
                                : AppSnackBarType.error,
                          );
                        }
                      },
                      style: TextButton.styleFrom(
                        foregroundColor:
                            w.isSuspended ? sem.success : sem.error,
                      ),
                      child: Text(w.isSuspended ? 'Unsuspend' : 'Suspend'),
                    ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.xs + 2),
          ],
      ],
    );
  }
}
