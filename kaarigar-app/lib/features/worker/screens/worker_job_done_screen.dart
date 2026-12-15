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
import '../providers/worker_provider.dart';

/// Redesigned Job Completed celebration screen matching the reference Worker Complete UI.
class WorkerJobDoneScreen extends StatelessWidget {
  const WorkerJobDoneScreen({super.key, required this.booking});

  final BookingModel booking;

  static final _rateFormat = NumberFormat('#,##0', 'en_US');

  void _speakDone(BuildContext context, LocaleProvider loc) {
    try {
      final voice = context.read<VoiceAgentProvider>();
      voice.setLocale(loc.isUrdu ? VoiceLocale.urdu : VoiceLocale.english);
      voice.speakConfirmation(
        loc.isUrdu
            ? 'شاباش! کام مکمل ہو گیا۔ ${booking.customerName} اب آپ کو ریٹنگ دے سکتے ہیں۔'
            : 'Well done! Your job for ${booking.customerName} is marked complete. They can now leave a verified rating.',
      );
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final semantic = context.semanticColors;
    final loc = context.watch<LocaleProvider>();

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.screenPadding),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: ListenButton(
                      isUrdu: loc.isUrdu,
                      onTap: () => _speakDone(context, loc),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Center(
                    child: Container(
                      width: 90,
                      height: 90,
                      decoration: BoxDecoration(
                        color: semantic.successSurface,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: semantic.success.withValues(alpha: 0.22),
                            blurRadius: 20,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      child: Center(
                        child: Container(
                          width: 68,
                          height: 68,
                          decoration: BoxDecoration(
                            color: semantic.success,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.check_rounded,
                            color: Colors.white,
                            size: 40,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Text(
                    loc.t('Well done! Job completed', 'شاباش! کام مکمل ہو گیا'),
                    textAlign: TextAlign.center,
                    style: theme.textTheme.displayMedium,
                  ),
                  const SizedBox(height: 8),
                  Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: semantic.tealSurface,
                        borderRadius: AppSpacing.borderRadiusPill,
                      ),
                      child: Text(
                        'PKR ${_rateFormat.format(booking.effectivePrice)} Earned · ${loc.t('Cash received', 'نقد وصول')}',
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: colors.primary,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  AppCard(
                    borderRadius: 20,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                booking.customerName,
                                style: theme.textTheme.titleMedium,
                              ),
                            ),
                            StatusPill(status: booking.status),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          booking.description,
                          style: theme.textTheme.bodyMedium,
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(AppSpacing.sm),
                          decoration: BoxDecoration(
                            color: semantic.warningSurface,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.star_rounded,
                                color: AppColors.accent,
                                size: 22,
                              ),
                              const SizedBox(width: AppSpacing.xs),
                              Expanded(
                                child: Text(
                                  booking.hasReview
                                      ? loc.t(
                                          'Customer has submitted a verified review — view it in Reviews.',
                                          'گاہک نے ریٹنگ دے دی ہے — ریویوز ٹیب میں دیکھیں۔',
                                        )
                                      : loc.t(
                                          'Customer can now rate your work from My Bookings.',
                                          'گاہک اب آپ کے کام پر ریٹنگ دے سکتے ہیں۔',
                                        ),
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: semantic.textPrimary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  AppButton(
                    label: loc.t('Go available again', 'دوبارہ دستیاب ہوں'),
                    icon: Icons.bolt_rounded,
                    onPressed: () async {
                      await context
                          .read<WorkerProvider>()
                          .toggleAvailability(true);
                      if (context.mounted) {
                        Navigator.of(context).pop();
                      }
                    },
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  AppButton(
                    label: loc.t('Back to Home', 'گھر جائیں'),
                    icon: Icons.home_outlined,
                    variant: AppButtonVariant.outline,
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
