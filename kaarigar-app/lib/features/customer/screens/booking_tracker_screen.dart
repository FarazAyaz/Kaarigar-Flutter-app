import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/feedback_helpers.dart';
import '../../../core/widgets/widgets.dart';
import '../../bookings/models/booking_model.dart';
import '../../bookings/providers/booking_provider.dart';
import '../../feedback/providers/feedback_provider.dart';
import '../../feedback/widgets/complaint_bottom_sheet.dart';
import '../../feedback/widgets/review_bottom_sheet.dart';

/// M6-style Booking Status Tracker (Pending -> Accepted -> Completed, or Declined with reason).
/// Live GPS map is out of scope per proposal; focuses on clear status stepper & actions.
class BookingTrackerScreen extends StatefulWidget {
  const BookingTrackerScreen({super.key, required this.booking});

  final BookingModel booking;

  @override
  State<BookingTrackerScreen> createState() => _BookingTrackerScreenState();
}

class _BookingTrackerScreenState extends State<BookingTrackerScreen> {
  late BookingModel _booking;

  static final _dateFormat = DateFormat('EEE, dd MMM yyyy · hh:mm a');
  static final _rateFormat = NumberFormat('#,##0', 'en_US');

  @override
  void initState() {
    super.initState();
    _booking = widget.booking;
  }

  int get _stepIndex => switch (_booking.status) {
        BookingStatus.pending => 0,
        BookingStatus.accepted => 1,
        BookingStatus.onTheWay => 2,
        BookingStatus.inProgress => 3,
        BookingStatus.completed => 4,
        BookingStatus.declined ||
        BookingStatus.cancelled ||
        BookingStatus.expired =>
          0,
      };

  String get _headline => switch (_booking.status) {
        BookingStatus.pending => 'Waiting for ${_booking.workerName}',
        BookingStatus.accepted => '${_booking.workerName} accepted your request',
        BookingStatus.onTheWay => '${_booking.workerName} is on the way',
        BookingStatus.inProgress => 'Work is in progress',
        BookingStatus.completed => 'Job completed!',
        BookingStatus.declined => 'Request declined',
        BookingStatus.cancelled => 'Booking cancelled',
        BookingStatus.expired => 'Request expired',
      };

  Future<void> _handleCancel() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cancel Booking?'),
        content: const Text(
          'Cancel this pending request? You can book another verified Kaarigar anytime.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Keep Request'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            child: const Text('Cancel Booking'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final updated = await context
        .read<BookingProvider>()
        .cancelCustomerBooking(_booking.id);
    if (!mounted) return;
    if (updated != null) {
      setState(() => _booking = updated);
      showAppSnackBar(
        context,
        message: 'Booking cancelled.',
        type: AppSnackBarType.info,
      );
    }
  }

  Future<void> _openReview() async {
    context.read<FeedbackProvider>().clearActionError();
    final submitted = await showAppBottomSheet<bool>(
      context,
      title: 'Rate ${_booking.workerName}',
      subtitle: 'Your review helps the next household decide',
      child: ReviewFormSheetContent(
        bookingId: _booking.id,
        workerName: _booking.workerName,
      ),
    );
    if (submitted == true && mounted) {
      await context.read<BookingProvider>().loadCustomerBookings();
      if (!mounted) return;
      final refreshed = context
          .read<BookingProvider>()
          .customerBookings
          .where((b) => b.id == _booking.id)
          .firstOrNull;
      if (refreshed != null) {
        setState(() => _booking = refreshed);
      }
      showAppSnackBar(
        context,
        message: 'Thank you! Your verified review has been published.',
        type: AppSnackBarType.success,
      );
    }
  }

  Future<void> _openComplaint() async {
    context.read<FeedbackProvider>().clearActionError();
    final filed = await showAppBottomSheet<bool>(
      context,
      title: 'File a Complaint',
      subtitle: 'Report an issue with ${_booking.workerName}',
      child: ComplaintFormSheetContent(
        workerId: _booking.workerId,
        workerName: _booking.workerName,
      ),
    );
    if (filed == true && mounted) {
      showAppSnackBar(
        context,
        message: 'Complaint submitted for admin review.',
        type: AppSnackBarType.success,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = context.semanticColors;
    final bookingProvider = context.watch<BookingProvider>();
    final isBusy = bookingProvider.updatingBookingId == _booking.id;
    final initials = _booking.workerName.isNotEmpty
        ? _booking.workerName
            .trim()
            .split(RegExp(r'\s+'))
            .take(2)
            .map((e) => e[0].toUpperCase())
            .join()
        : 'K';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Booking Status'),
        actions: [
          IconButton(
            tooltip: 'Report an issue',
            icon: const Icon(Icons.flag_outlined),
            onPressed: _openComplaint,
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          await bookingProvider.loadCustomerBookings();
          if (!mounted) return;
          final refreshed = bookingProvider.customerBookings
              .where((b) => b.id == _booking.id)
              .firstOrNull;
          if (refreshed != null) setState(() => _booking = refreshed);
        },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(AppSpacing.screenPadding),
          children: [
            // M6 Status Header + Horizontal Progress Stepper
            AppCard(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          _headline,
                          style: theme.textTheme.headlineSmall,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      StatusPill(status: _booking.status),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  ProgressStepper(
                    steps: const ['Pending', 'Accepted', 'Completed'],
                    currentIndex: _stepIndex,
                    isDeclined: _booking.status == BookingStatus.declined,
                  ),
                  if (_booking.status == BookingStatus.declined &&
                      _booking.declineReason != null &&
                      _booking.declineReason!.trim().isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.md),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(AppSpacing.sm + 2),
                      decoration: BoxDecoration(
                        color: semantic.errorSurface,
                        borderRadius: AppSpacing.borderRadiusMd,
                        border: Border.all(
                          color: AppColors.error.withValues(alpha: 0.3),
                        ),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(
                            Icons.info_outline_rounded,
                            size: 18,
                            color: AppColors.error,
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          Expanded(
                            child: Text(
                              'Reason: ${_booking.declineReason}',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: AppColors.error,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),

            // Worker Summary Card (M6)
            AppCard(
              backgroundColor: semantic.creamCard,
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 26,
                    backgroundColor: AppColors.avatarBg,
                    child: Text(
                      initials,
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: AppColors.avatarText,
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
                                _booking.workerName,
                                style: theme.textTheme.titleMedium,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (_booking.isWorkerVerified) ...[
                              const SizedBox(width: 5),
                              const VerifiedBadge(compact: true),
                            ],
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${_booking.category.label} · Rs ${_rateFormat.format(_booking.workerRate)} cash',
                          style: theme.textTheme.bodySmall,
                        ),
                        if (_booking.workerPhone.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            _booking.workerPhone,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: AppColors.primary,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),

            // Job Details Card
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Job Details', style: theme.textTheme.titleMedium),
                  const SizedBox(height: AppSpacing.sm),
                  _InfoRow(
                    icon: Icons.build_outlined,
                    label: 'Work',
                    value: _booking.description,
                  ),
                  const SizedBox(height: AppSpacing.xs + 2),
                  _InfoRow(
                    icon: Icons.location_on_outlined,
                    label: 'Address',
                    value: _booking.address,
                  ),
                  const SizedBox(height: AppSpacing.xs + 2),
                  _InfoRow(
                    icon: Icons.schedule_rounded,
                    label: 'Scheduled',
                    value: _dateFormat.format(_booking.scheduledDate.toLocal()),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),

            if (_booking.status == BookingStatus.pending)
              AppButton(
                label: 'Cancel Booking',
                icon: Icons.close_rounded,
                variant: AppButtonVariant.outline,
                isLoading: isBusy,
                onPressed: isBusy ? null : _handleCancel,
              )
            else if (_booking.status == BookingStatus.completed &&
                !_booking.hasReview)
              AppButton(
                label: 'Leave a Review',
                icon: Icons.star_rounded,
                onPressed: _openReview,
              ),
          ],
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final semantic = context.semanticColors;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 17, color: semantic.textMuted),
        const SizedBox(width: AppSpacing.xs),
        SizedBox(
          width: 72,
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
