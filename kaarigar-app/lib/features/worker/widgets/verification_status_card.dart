import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../../core/localization/locale_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/widgets.dart';
import '../../auth/providers/auth_provider.dart';
import '../models/verification_model.dart';

class VerificationStatusCard extends StatelessWidget {
  const VerificationStatusCard({
    super.key,
    required this.verification,
    required this.resolveDocumentUrl,
    this.onApplyTap,
  });

  final VerificationStatusResponse verification;
  final String Function(String relativeUrl) resolveDocumentUrl;
  final VoidCallback? onApplyTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = context.semanticColors;
    final isUrdu = context.isUrduLocale;
    final status = verification.status;
    final latest = verification.latestRequest;

    final statusLabel = switch (status) {
      VerificationStatusType.notSubmitted =>
        isUrdu ? 'جمع نہیں کروائی' : status.label,
      VerificationStatusType.pending => isUrdu ? 'زیر غور' : status.label,
      VerificationStatusType.approved => isUrdu ? 'منظور شدہ' : status.label,
      VerificationStatusType.rejected => isUrdu ? 'مسترد' : status.label,
    };

    final ({Color fg, Color bg, IconData icon}) badge = switch (status) {
      VerificationStatusType.notSubmitted => (
          fg: semantic.textSecondary,
          bg: semantic.surfaceSubtle,
          icon: Icons.radio_button_unchecked_rounded,
        ),
      VerificationStatusType.pending => (
          fg: semantic.warning,
          bg: semantic.warningSurface,
          icon: Icons.schedule_rounded,
        ),
      VerificationStatusType.approved => (
          fg: semantic.success,
          bg: semantic.successSurface,
          icon: Icons.verified_rounded,
        ),
      VerificationStatusType.rejected => (
          fg: semantic.error,
          bg: semantic.errorSurface,
          icon: Icons.cancel_outlined,
        ),
    };

    final activeStep = switch (status) {
      VerificationStatusType.notSubmitted => 0,
      VerificationStatusType.pending => 1,
      VerificationStatusType.rejected => 1,
      VerificationStatusType.approved => 2,
    };

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isUrdu ? 'تصدیق کی صورتحال' : 'Verification Status',
                      style: theme.textTheme.titleLarge,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      isUrdu
                          ? 'کاریگر تصدیق شدہ بیج حاصل کریں'
                          : 'Earn the Kaarigar Verified trust badge',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm,
                  vertical: AppSpacing.xxs + 2,
                ),
                decoration: BoxDecoration(
                  color: badge.bg,
                  borderRadius: AppSpacing.borderRadiusPill,
                  border: Border.all(color: badge.fg.withValues(alpha: 0.25)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(badge.icon, size: 14, color: badge.fg),
                    const SizedBox(width: 5),
                    Text(
                      statusLabel,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: badge.fg,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          _VerificationStepperBar(
            activeStep: activeStep,
            isRejected: status == VerificationStatusType.rejected,
          ),
          if (latest != null) ...[
            const SizedBox(height: AppSpacing.md),
            Divider(color: semantic.border, height: 1),
            const SizedBox(height: AppSpacing.sm),
            _DetailRow(
              label: isUrdu ? 'شناخت' : 'Identity',
              value: latest.identityDetails,
            ),
            const SizedBox(height: AppSpacing.xs),
            _DetailRow(
              label: isUrdu ? 'مہارتیں' : 'Skills',
              value: latest.skillDetails,
            ),
            const SizedBox(height: AppSpacing.xs),
            _DetailRow(
              label: isUrdu ? 'تاریخ جمع' : 'Submitted',
              value: DateFormat('dd MMM yyyy, hh:mm a').format(
                latest.createdAt.toLocal(),
              ),
            ),
            if (latest.documentUrl != null && latest.documentUrl!.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.sm),
              _DocumentPreviewTile(
                documentUrl: resolveDocumentUrl(latest.documentUrl!),
              ),
            ],
          ],
          if (verification.adminRemark != null &&
              verification.adminRemark!.trim().isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(AppSpacing.sm + 2),
              decoration: BoxDecoration(
                color: status == VerificationStatusType.rejected
                    ? semantic.errorSurface
                    : semantic.successSurface,
                borderRadius: AppSpacing.borderRadiusMd,
                border: Border.all(
                  color: (status == VerificationStatusType.rejected
                          ? semantic.error
                          : semantic.success)
                      .withValues(alpha: 0.3),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.admin_panel_settings_outlined,
                        size: 15,
                        color: status == VerificationStatusType.rejected
                            ? semantic.error
                            : semantic.success,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        isUrdu ? 'ایڈمن کی رائے' : 'Admin Remark',
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: status == VerificationStatusType.rejected
                              ? semantic.error
                              : semantic.success,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    verification.adminRemark!,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: semantic.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (verification.canSubmitRequest && onApplyTap != null) ...[
            const SizedBox(height: AppSpacing.md),
            AppButton(
              label: status == VerificationStatusType.rejected
                  ? (isUrdu
                      ? 'تصدیقی درخواست دوبارہ جمع کروائیں'
                      : 'Resubmit Verification Request')
                  : (isUrdu
                      ? 'تصدیق کے لیے درخواست دیں'
                      : 'Apply for Verification'),
              icon: Icons.verified_user_outlined,
              size: AppButtonSize.medium,
              onPressed: onApplyTap,
            ),
          ] else if (status == VerificationStatusType.pending) ...[
            const SizedBox(height: AppSpacing.md),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.sm,
                vertical: AppSpacing.xs + 2,
              ),
              decoration: BoxDecoration(
                color: semantic.surfaceSubtle,
                borderRadius: AppSpacing.borderRadiusSm,
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.info_outline_rounded,
                    size: 16,
                    color: semantic.textSecondary,
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: Text(
                      isUrdu
                          ? 'ایک درخواست پہلے سے زیر غور ہے۔ دوسری درخواست فی الحال نہیں دی جا سکتی۔'
                          : 'A request is already pending review. Duplicate requests are disabled.',
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _VerificationStepperBar extends StatelessWidget {
  const _VerificationStepperBar({
    required this.activeStep,
    required this.isRejected,
  });

  final int activeStep;
  final bool isRejected;

  @override
  Widget build(BuildContext context) {
    final semantic = context.semanticColors;
    final primary = Theme.of(context).colorScheme.primary;
    final isUrdu = context.isUrduLocale;
    final labels = isUrdu
        ? ['جمع شدہ', 'جائزہ', 'تصدیق شدہ']
        : ['Submitted', 'Review', 'Verified'];

    return Row(
      children: List.generate(labels.length * 2 - 1, (idx) {
        if (idx.isOdd) {
          final stepBefore = idx ~/ 2;
          final completed = activeStep > stepBefore;
          return Expanded(
            child: Container(
              height: 3,
              margin: const EdgeInsets.symmetric(horizontal: 4),
              decoration: BoxDecoration(
                color: completed ? primary : semantic.border,
                borderRadius: AppSpacing.borderRadiusPill,
              ),
            ),
          );
        }

        final stepIndex = idx ~/ 2;
        final isReached = activeStep >= stepIndex &&
            !(stepIndex == 0 && activeStep == 0 && !isRejected);
        final isCurrentRejected = isRejected && stepIndex == 1;
        final dotColor = isCurrentRejected
            ? semantic.error
            : isReached
                ? (stepIndex == 2 ? semantic.success : primary)
                : semantic.border;

        return Column(
          children: [
            Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                color: isReached || isCurrentRejected
                    ? dotColor
                    : semantic.surfaceSubtle,
                shape: BoxShape.circle,
                border: Border.all(color: dotColor, width: 1.5),
              ),
              child: Icon(
                isCurrentRejected
                    ? Icons.close_rounded
                    : isReached
                        ? Icons.check_rounded
                        : Icons.circle,
                size: isReached || isCurrentRejected ? 14 : 6,
                color: isReached || isCurrentRejected
                    ? Colors.white
                    : semantic.textMuted,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              labels[stepIndex],
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: isReached || isCurrentRejected
                        ? semantic.textPrimary
                        : semantic.textMuted,
                  ),
            ),
          ],
        );
      }),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final semantic = context.semanticColors;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 78,
          child: Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: semantic.textMuted,
                ),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: semantic.textPrimary,
                ),
          ),
        ),
      ],
    );
  }
}

class _DocumentPreviewTile extends StatelessWidget {
  const _DocumentPreviewTile({required this.documentUrl});

  final String documentUrl;

  bool get _isPdf => documentUrl.toLowerCase().endsWith('.pdf');

  @override
  Widget build(BuildContext context) {
    final semantic = context.semanticColors;

    if (_isPdf) {
      return Container(
        padding: const EdgeInsets.all(AppSpacing.sm),
        decoration: BoxDecoration(
          color: semantic.surfaceSubtle,
          borderRadius: AppSpacing.borderRadiusMd,
          border: Border.all(color: semantic.border),
        ),
        child: Row(
          children: [
            Icon(Icons.picture_as_pdf_outlined, color: semantic.error),
            const SizedBox(width: AppSpacing.xs),
            Expanded(
              child: Text(
                'ID Document Attached (PDF)',
                style: Theme.of(context).textTheme.labelMedium,
              ),
            ),
          ],
        ),
      );
    }

    String? token;
    try {
      token = context.read<AuthProvider>().token;
    } catch (_) {}
    final headers =
        (token != null && token.isNotEmpty) ? {'Authorization': 'Bearer $token'} : null;

    return ClipRRect(
      borderRadius: AppSpacing.borderRadiusMd,
      child: Container(
        height: 120,
        width: double.infinity,
        color: semantic.surfaceSubtle,
        child: Image.network(
          documentUrl,
          headers: headers,
          fit: BoxFit.cover,
          loadingBuilder: (context, child, loadingProgress) {
            if (loadingProgress == null) return child;
            return Center(child: ShimmerLoader.box(height: 120));
          },
          errorBuilder: (_, _, _) => Center(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.badge_outlined, color: semantic.textSecondary),
                const SizedBox(width: AppSpacing.xs),
                Text(
                  'ID Document Uploaded',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
