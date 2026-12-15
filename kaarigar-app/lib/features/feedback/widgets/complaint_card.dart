import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/widgets.dart';
import '../models/complaint_model.dart';

class ComplaintCard extends StatelessWidget {
  const ComplaintCard({
    super.key,
    required this.complaint,
    required this.isAdminView,
    this.isResolving = false,
    this.onResolve,
    this.onDismiss,
  });

  final ComplaintModel complaint;
  final bool isAdminView;
  final bool isResolving;
  final VoidCallback? onResolve;
  final VoidCallback? onDismiss;

  static final _dateFormat = DateFormat('dd MMM yyyy · hh:mm a');

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final semantic = context.semanticColors;

    final ({Color fg, Color bg, IconData icon}) pill = switch (complaint.status) {
      ComplaintStatusType.open => (
          fg: semantic.warning,
          bg: semantic.warningSurface,
          icon: Icons.report_problem_outlined,
        ),
      ComplaintStatusType.inReview => (
          fg: semantic.info,
          bg: semantic.infoSurface,
          icon: Icons.manage_search_rounded,
        ),
      ComplaintStatusType.resolved => (
          fg: semantic.success,
          bg: semantic.successSurface,
          icon: Icons.check_circle_outline_rounded,
        ),
      ComplaintStatusType.dismissed => (
          fg: semantic.error,
          bg: semantic.errorSurface,
          icon: Icons.cancel_outlined,
        ),
    };

    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: semantic.surfaceSubtle,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: semantic.border),
                          ),
                          child: Text(
                            '#CMP${complaint.id.length >= 3 ? complaint.id.substring(complaint.id.length - 3).toUpperCase() : complaint.id.toUpperCase()}',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: semantic.textSecondary,
                              fontWeight: FontWeight.w700,
                              fontSize: 10.5,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            isAdminView
                                ? 'Against ${complaint.workerName}'
                                : complaint.workerName,
                            style: theme.textTheme.titleMedium,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      isAdminView
                          ? 'Filed by ${complaint.customerName} · ${complaint.workerCategory.label} (${complaint.workerArea})'
                          : '${complaint.workerCategory.label} · ${complaint.workerArea}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.xs + 2,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: pill.bg,
                  borderRadius: AppSpacing.borderRadiusPill,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(pill.icon, size: 13, color: pill.fg),
                    const SizedBox(width: 4),
                    Text(
                      complaint.status.label,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: pill.fg,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: semantic.surfaceSubtle,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              complaint.description,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: semantic.textPrimary,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Filed on ${_dateFormat.format(complaint.createdAt.toLocal())}',
            style: theme.textTheme.bodySmall?.copyWith(
              color: semantic.textMuted,
              fontSize: 11.5,
            ),
          ),
          if (complaint.adminRemark != null &&
              complaint.adminRemark!.trim().isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(AppSpacing.sm),
              decoration: BoxDecoration(
                color: complaint.status == ComplaintStatusType.dismissed
                    ? semantic.errorSurface
                    : semantic.successSurface,
                borderRadius: AppSpacing.borderRadiusMd,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Admin Resolution Remark',
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: complaint.status == ComplaintStatusType.dismissed
                          ? semantic.error
                          : semantic.success,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    complaint.adminRemark!,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: semantic.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (isAdminView && complaint.status.isActionable) ...[
            const SizedBox(height: AppSpacing.md),
            Divider(color: semantic.border, height: 1),
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                Expanded(
                  child: AppButton(
                    label: 'Dismiss',
                    icon: Icons.close_rounded,
                    variant: AppButtonVariant.outline,
                    size: AppButtonSize.medium,
                    isLoading: isResolving,
                    onPressed: isResolving ? null : onDismiss,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: AppButton(
                    label: 'Resolve',
                    icon: Icons.check_circle_outline_rounded,
                    size: AppButtonSize.medium,
                    isLoading: isResolving,
                    onPressed: isResolving ? null : onResolve,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
