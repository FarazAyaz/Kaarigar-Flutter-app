import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/widgets.dart';
import '../../bookings/models/booking_model.dart';

class BookingConfirmationScreen extends StatelessWidget {
  const BookingConfirmationScreen({
    super.key,
    required this.booking,
  });

  final BookingModel booking;

  static final _dateFormat = DateFormat('EEE, dd MMM yyyy · hh:mm a');

  String get _bookingRef {
    final clean = booking.id.replaceAll('-', '').toUpperCase();
    final tail = clean.length >= 4 ? clean.substring(clean.length - 4) : clean;
    return '#KRG$tail';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final semantic = context.semanticColors;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.screenPadding),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 84,
                      height: 84,
                      decoration: BoxDecoration(
                        color: semantic.successSurface,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: semantic.success.withValues(alpha: 0.2),
                            blurRadius: 18,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      child: Icon(
                        Icons.check_circle_rounded,
                        size: 50,
                        color: semantic.success,
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Text(
                    'Booking Request Sent!',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.displayMedium,
                  ),
                  const SizedBox(height: 6),
                  Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: semantic.tealSurface,
                        borderRadius: AppSpacing.borderRadiusPill,
                      ),
                      child: Text(
                        'Booking ID $_bookingRef',
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: colors.primary,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    'Your request has been sent to ${booking.workerName}. Track acceptance updates in My Bookings.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: semantic.textSecondary,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(18),
                    child: SizedBox(
                      height: 112,
                      width: double.infinity,
                      child: Image.asset(
                        'assets/images/home_illustration.jpg',
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => const SizedBox.shrink(),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  AppCard(
                    borderRadius: 20,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                booking.workerName,
                                style: theme.textTheme.titleLarge,
                              ),
                            ),
                            StatusPill(status: booking.status),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        Divider(color: semantic.border, height: 1),
                        const SizedBox(height: AppSpacing.sm),
                        _SummaryLine(
                          label: 'Service',
                          value: booking.category.label,
                        ),
                        const SizedBox(height: 6),
                        _SummaryLine(
                          label: 'Scheduled',
                          value: _dateFormat.format(
                            booking.scheduledDate.toLocal(),
                          ),
                        ),
                        const SizedBox(height: 6),
                        _SummaryLine(
                          label: 'Address',
                          value: booking.address,
                        ),
                        const SizedBox(height: 6),
                        _SummaryLine(
                          label: 'Details',
                          value: booking.description,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  AppButton(
                    label: 'View My Bookings',
                    icon: Icons.calendar_month_rounded,
                    onPressed: () => Navigator.of(context)
                        .pushNamedAndRemoveUntil(
                          '${AppRoutes.customerHome}?tab=bookings',
                          (_) => false,
                        ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  AppButton(
                    label: 'Track Booking',
                    variant: AppButtonVariant.secondary,
                    icon: Icons.track_changes_rounded,
                    onPressed: () => Navigator.of(context).pushReplacementNamed(
                      AppRoutes.customerBookingTracker,
                      arguments: booking,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  TextButton(
                    onPressed: () => Navigator.of(context)
                        .pushNamedAndRemoveUntil(
                          AppRoutes.customerHome,
                          (_) => false,
                        ),
                    child: Text(
                      'Back to Home',
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: semantic.textSecondary,
                      ),
                    ),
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

class _SummaryLine extends StatelessWidget {
  const _SummaryLine({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final semantic = context.semanticColors;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 82,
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
