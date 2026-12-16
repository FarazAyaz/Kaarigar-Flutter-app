import 'package:flutter/material.dart';
import '../../../core/localization/locale_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../models/verification_model.dart';

/// Prominent notice shown to unverified workers explaining that the Verified
/// badge appears only after admin approval.
class UnverifiedNoticeBanner extends StatelessWidget {
  const UnverifiedNoticeBanner({
    super.key,
    required this.hasProfile,
    required this.status,
    this.onActionTap,
  });

  final bool hasProfile;
  final VerificationStatusType status;
  final VoidCallback? onActionTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = context.semanticColors;
    final isUrdu = context.isUrduLocale;

    final isPending = status == VerificationStatusType.pending;
    final isRejected = status == VerificationStatusType.rejected;

    final title = !hasProfile
        ? (isUrdu
            ? 'تصدیق کے لیے اپنی پروفائل مکمل کریں'
            : 'Complete Your Profile to Get Verified')
        : isPending
            ? (isUrdu
                ? 'آپ کی تصدیق ایڈمن کے جائزے میں ہے'
                : 'Verification Under Admin Review')
            : isRejected
                ? (isUrdu
                    ? 'تصدیق میں تصحیح درکار ہے'
                    : 'Verification Needs Attention')
                : (isUrdu
                    ? 'ابھی آپ تصدیق شدہ ظاہر نہیں ہو رہے'
                    : 'Not Yet Visible as Verified');

    final description = !hasProfile
        ? (isUrdu
            ? 'پہلے اپنی پروفائل بنائیں، پھر تصدیق کے لیے درخواست دیں۔ ایڈمن کی منظوری کے بعد ہی صارفین کو آپ کا تصدیق شدہ بیج نظر آئے گا۔'
            : 'Set up your trade profile first, then apply for verification. Customers only see the Verified badge once an admin approves you.')
        : isPending
            ? (isUrdu
                ? 'آپ کی درخواست ایڈمن کے پاس زیر غور ہے۔ منظوری تک تصدیق شدہ بیج ظاہر نہیں ہوگا۔'
                : 'Your request is queued for admin review. You will not appear with the Verified badge until approval is complete.')
            : isRejected
                ? (isUrdu
                    ? 'آپ کی پچھلی درخواست مسترد ہوئی تھی۔ نیچے ایڈمن کی رائے پڑھ کر درست تفصیلات دوبارہ جمع کروائیں۔'
                    : 'Your previous submission was rejected. Check the admin remark below and submit updated details to earn your Verified badge.')
                : (isUrdu
                    ? 'ایڈمن کی جانب سے شناخت اور مہارت کی منظوری تک آپ صارفین کو تصدیق شدہ نظر نہیں آئیں گے۔'
                    : 'You are not visible as Verified to customers until an admin approves your identity and skill verification.');

    final actionLabel = !hasProfile
        ? (isUrdu ? 'پروفائل بنائیں' : 'Setup Profile')
        : isRejected
            ? (isUrdu ? 'دوبارہ جمع کروائیں' : 'Resubmit')
            : isPending
                ? null
                : (isUrdu ? 'ابھی درخواست دیں' : 'Apply Now');

    final accentColor = isRejected ? semantic.error : semantic.warning;
    final surfaceColor =
        isRejected ? semantic.errorSurface : semantic.warningSurface;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: AppSpacing.borderRadiusLg,
        border: Border.all(color: accentColor.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: accentColor.withValues(alpha: 0.14),
              borderRadius: AppSpacing.borderRadiusSm,
            ),
            child: Icon(
              isRejected
                  ? Icons.gpp_bad_outlined
                  : isPending
                      ? Icons.hourglass_top_rounded
                      : Icons.verified_user_outlined,
              color: accentColor,
              size: 22,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: accentColor,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  description,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: semantic.textPrimary,
                    height: 1.4,
                  ),
                ),
                if (actionLabel != null && onActionTap != null) ...[
                  const SizedBox(height: AppSpacing.xs),
                  TextButton.icon(
                    onPressed: onActionTap,
                    style: TextButton.styleFrom(
                      foregroundColor: accentColor,
                      padding: EdgeInsets.zero,
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    icon: const Icon(Icons.arrow_forward_rounded, size: 16),
                    label: Text(
                      actionLabel,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: accentColor,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
