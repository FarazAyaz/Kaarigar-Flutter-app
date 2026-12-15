import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../../core/localization/locale_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/widgets.dart';
import '../../bookings/models/booking_model.dart';
import '../../voice_agent/models/voice_intent_model.dart';
import '../../voice_agent/providers/voice_agent_provider.dart';

/// WM6-style 2x2 icon grid decline reason sheet. Returns chosen reason string.
class DeclineReasonSheetContent extends StatefulWidget {
  const DeclineReasonSheetContent({super.key, required this.customerName});

  final String customerName;

  @override
  State<DeclineReasonSheetContent> createState() =>
      _DeclineReasonSheetContentState();
}

class _DeclineReasonSheetContentState extends State<DeclineReasonSheetContent> {
  static const _reasons = [
    (
      'Too far away',
      'بہت دور ہے',
      Icons.directions_car_outlined,
      AppColors.plumberBg,
      AppColors.plumberFg,
    ),
    (
      'Busy right now',
      'ابھی مصروف ہوں',
      Icons.schedule_rounded,
      AppColors.carpenterBg,
      AppColors.carpenterFg,
    ),
    (
      'Not my trade',
      'یہ کام نہیں کرتا',
      Icons.work_outline_rounded,
      Color(0xFFF3E8FF),
      Color(0xFF7E22CE),
    ),
    (
      'Budget too low',
      'قیمت کم ہے',
      Icons.payments_outlined,
      AppColors.electricBg,
      AppColors.electricFg,
    ),
  ];

  String? _selected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final semantic = context.semanticColors;
    final loc = context.watch<LocaleProvider>();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                loc.t(
                  'One tap — reason is shared with ${widget.customerName}',
                  'ایک ٹیپ کریں — وجہ گاہک کو بتائی جائے گی',
                ),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: semantic.textSecondary,
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            ListenButton(
              isUrdu: loc.isUrdu,
              onTap: () {
                try {
                  final voice = context.read<VoiceAgentProvider>();
                  voice.setLocale(
                    loc.isUrdu ? VoiceLocale.urdu : VoiceLocale.english,
                  );
                  voice.speakConfirmation(
                    loc.isUrdu
                        ? 'کام سے انکار کی وجہ منتخب کریں: بہت دور ہے، ابھی مصروف ہوں، یہ کام نہیں کرتا، یا قیمت کم ہے۔'
                        : 'Choose why you are declining this request: too far away, busy right now, not my trade, or budget too low.',
                  );
                } catch (_) {}
              },
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        GridView.count(
          crossAxisCount: 2,
          mainAxisSpacing: AppSpacing.sm,
          crossAxisSpacing: AppSpacing.sm,
          childAspectRatio: 1.25,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          children: _reasons.map((item) {
            final label = item.$1;
            final urdu = item.$2;
            final selected = _selected == label;
            return Material(
              color: selected ? semantic.tealSurface : semantic.surfaceElevated,
              borderRadius: AppSpacing.borderRadiusLg,
              child: InkWell(
                borderRadius: AppSpacing.borderRadiusLg,
                onTap: () => setState(() => _selected = label),
                child: Container(
                  padding: const EdgeInsets.all(AppSpacing.sm),
                  decoration: BoxDecoration(
                    borderRadius: AppSpacing.borderRadiusLg,
                    border: Border.all(
                      color: selected ? colors.primary : semantic.border,
                      width: selected ? 2 : 1,
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: item.$4,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(item.$3, color: item.$5, size: 22),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        loc.t(label, urdu),
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelMedium,
                      ),
                    ],
                  ),
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: AppSpacing.md),
        Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.sm + 2,
            vertical: AppSpacing.xs + 2,
          ),
          decoration: BoxDecoration(
            color: semantic.surfaceSubtle,
            borderRadius: AppSpacing.borderRadiusMd,
          ),
          child: Row(
            children: [
              Icon(Icons.lock_outline_rounded, size: 16, color: semantic.textMuted),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  loc.t(
                    'Declining a pending request does not affect your rating.',
                    'انکار سے آپ کی ریٹنگ پر اثر نہیں پڑے گا۔',
                  ),
                  style: theme.textTheme.bodySmall,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        AppButton(
          label: loc.t('Decline', 'انکار کریں'),
          icon: Icons.close_rounded,
          onPressed: _selected == null
              ? () => Navigator.of(context).pop('Declined by worker')
              : () => Navigator.of(context).pop(_selected),
        ),
      ],
    );
  }
}

/// WM5-style Confirm Job Complete bottom sheet.
class ConfirmJobCompleteSheetContent extends StatelessWidget {
  const ConfirmJobCompleteSheetContent({super.key, required this.booking});

  final BookingModel booking;

  static final _rateFormat = NumberFormat('#,##0', 'en_US');

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = context.semanticColors;
    final loc = context.watch<LocaleProvider>();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: ListenButton(
            isUrdu: loc.isUrdu,
            onTap: () {
              try {
                final voice = context.read<VoiceAgentProvider>();
                voice.setLocale(
                  loc.isUrdu ? VoiceLocale.urdu : VoiceLocale.english,
                );
                voice.speakConfirmation(
                  loc.isUrdu
                      ? 'کیا کام مکمل ہو گیا؟ تصدیق کے بعد گاہک آپ کو ریٹنگ دے سکیں گے۔'
                      : 'Confirm that you have completed the job for ${booking.customerName}. They will then be able to leave a verified rating.',
                );
              } catch (_) {}
            },
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: semantic.tealSurface,
            borderRadius: AppSpacing.borderRadiusMd,
            border: Border.all(
              color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.16),
            ),
          ),
          child: Row(
            children: [
              Icon(Icons.payments_outlined, color: Theme.of(context).colorScheme.primary),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  loc.t('Collect cash from ${booking.customerName}', 'نقد وصول کریں'),
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: semantic.textPrimary,
                  ),
                ),
              ),
              Text(
                'Rs ${_rateFormat.format(booking.workerRate)}',
                style: theme.textTheme.titleLarge,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        AppButton(
          label: loc.t('Mark Complete', 'جی ہاں، مکمل'),
          icon: Icons.check_rounded,
          onPressed: () => Navigator.of(context).pop(true),
        ),
        const SizedBox(height: AppSpacing.xs + 2),
        AppButton(
          label: loc.t('Not yet', 'ابھی نہیں'),
          variant: AppButtonVariant.outline,
          onPressed: () => Navigator.of(context).pop(false),
        ),
      ],
    );
  }
}
