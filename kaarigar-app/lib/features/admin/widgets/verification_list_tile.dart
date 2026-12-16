import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../core/localization/locale_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/verified_badge.dart';
import '../../worker/models/verification_model.dart';
import '../models/admin_verification_model.dart';

class VerificationListTile extends StatelessWidget {
  const VerificationListTile({
    super.key,
    required this.item,
    required this.onTap,
  });

  final AdminVerificationItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final semantic = context.semanticColors;
    final isUrdu = context.isUrduLocale;

    final statusLabel = switch (item.status) {
      VerificationStatusType.notSubmitted =>
        isUrdu ? 'جمع نہیں کروائی' : item.status.label,
      VerificationStatusType.pending => isUrdu ? 'زیر غور' : item.status.label,
      VerificationStatusType.approved => isUrdu ? 'منظور شدہ' : item.status.label,
      VerificationStatusType.rejected => isUrdu ? 'مسترد' : item.status.label,
    };

    final ({Color fg, Color bg, IconData icon}) pill = switch (item.status) {
      VerificationStatusType.pending => (
          fg: semantic.warning,
          bg: semantic.warningSurface,
          icon: Icons.schedule_rounded,
        ),
      VerificationStatusType.approved => (
          fg: semantic.success,
          bg: semantic.successSurface,
          icon: Icons.check_circle_outline_rounded,
        ),
      VerificationStatusType.rejected => (
          fg: semantic.error,
          bg: semantic.errorSurface,
          icon: Icons.cancel_outlined,
        ),
      VerificationStatusType.notSubmitted => (
          fg: semantic.textSecondary,
          bg: semantic.surfaceSubtle,
          icon: Icons.help_outline_rounded,
        ),
    };

    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: semantic.tealSurface,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: colors.primary.withValues(alpha: 0.16),
                  ),
                ),
                alignment: Alignment.center,
                child: Text(
                  (item.workerName.isNotEmpty ? item.workerName[0] : 'W')
                      .toUpperCase(),
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: colors.primary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm + 2),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            item.workerName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleMedium,
                          ),
                        ),
                        if (item.isWorkerVerified) ...[
                          const SizedBox(width: 6),
                          const VerifiedBadge(compact: true),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${item.category.localizedLabel(isUrdu)} · ${item.area}',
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
                  horizontal: 10,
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
                      statusLabel,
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
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: semantic.surfaceSubtle,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.identityDetails,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: semantic.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  item.skillDetails,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              Icon(
                Icons.access_time_rounded,
                size: 13,
                color: semantic.textMuted,
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  DateFormat('dd MMM yyyy · hh:mm a')
                      .format(item.createdAt.toLocal()),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: semantic.textMuted,
                    fontSize: 11.5,
                  ),
                ),
              ),
              if (item.documentUrl != null && item.documentUrl!.isNotEmpty) ...[
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: semantic.tealSurface,
                    borderRadius: AppSpacing.borderRadiusPill,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.badge_outlined,
                        size: 13,
                        color: colors.primary,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        isUrdu ? 'شناختی تصویر' : 'ID Photo',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colors.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
              ],
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: item.isPending ? colors.primary : semantic.surfaceSubtle,
                  borderRadius: AppSpacing.borderRadiusPill,
                ),
                child: Text(
                  item.isPending
                      ? (isUrdu ? 'جائزہ لیں' : 'Review')
                      : (isUrdu ? 'دیکھیں' : 'View'),
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: item.isPending
                        ? Colors.white
                        : semantic.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
