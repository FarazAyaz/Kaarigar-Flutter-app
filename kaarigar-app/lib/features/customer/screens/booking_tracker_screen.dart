import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/services/polling_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/feedback_helpers.dart';
import '../../../core/widgets/widgets.dart';
import '../../bookings/models/booking_model.dart';
import '../../bookings/providers/booking_provider.dart';
import '../../chat/screens/chat_screen.dart';
import '../../feedback/providers/feedback_provider.dart';
import '../../feedback/widgets/complaint_bottom_sheet.dart';
import '../../feedback/widgets/review_bottom_sheet.dart';

/// M6 & CM7 — Live Polled Booking Status Tracker (5-step stepper, ETA pill,
/// 4-digit Start Code card, Call & Chat buttons, and CM7 Cancel reason sheet).
class BookingTrackerScreen extends StatefulWidget {
  const BookingTrackerScreen({super.key, required this.booking});

  final BookingModel booking;

  @override
  State<BookingTrackerScreen> createState() => _BookingTrackerScreenState();
}

class _BookingTrackerScreenState extends State<BookingTrackerScreen> {
  late BookingModel _booking;
  late final PollingService _poller;

  static final _dateFormat = DateFormat('EEE, dd MMM yyyy · hh:mm a');
  static final _rateFormat = NumberFormat('#,##0', 'en_US');

  static const _cancelReasons = [
    'Found another worker',
    'Worker taking too long',
    'Price too high',
    'Changed my mind / problem fixed',
  ];

  @override
  void initState() {
    super.initState();
    _booking = widget.booking;
    _poller = PollingService(
      baseInterval: const Duration(seconds: 4),
      onPoll: _refreshBooking,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_refreshBooking());
      if (_booking.isActive) {
        _poller.start();
      }
    });
  }

  @override
  void dispose() {
    _poller.dispose();
    super.dispose();
  }

  Future<void> _refreshBooking() async {
    if (!mounted) return;
    final fresh =
        await context.read<BookingProvider>().fetchBookingById(_booking.id);
    if (!mounted || fresh == null) return;
    setState(() => _booking = fresh);
    if (!fresh.isActive) {
      _poller.stop();
    }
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
        BookingStatus.onTheWay => _booking.etaMinutes != null
            ? '${_booking.workerName} is ~${_booking.etaMinutes} min away'
            : '${_booking.workerName} is on the way',
        BookingStatus.inProgress => 'Work is in progress',
        BookingStatus.completed => 'Job completed!',
        BookingStatus.declined => 'Request declined',
        BookingStatus.cancelled => 'Booking cancelled',
        BookingStatus.expired => 'Request expired',
      };

  bool get _canCancel =>
      _booking.status == BookingStatus.pending ||
      _booking.status == BookingStatus.accepted ||
      _booking.status == BookingStatus.onTheWay;

  bool get _showStartCode =>
      (_booking.status == BookingStatus.accepted ||
          _booking.status == BookingStatus.onTheWay) &&
      _booking.startCode != null &&
      _booking.startCode!.isNotEmpty;

  Future<void> _callWorker() async {
    final phone = _booking.workerPhone.trim();
    if (phone.isEmpty) {
      showAppSnackBar(
        context,
        message: 'Phone number not available.',
        type: AppSnackBarType.info,
      );
      return;
    }
    final uri = Uri(scheme: 'tel', path: phone);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    } else if (mounted) {
      showAppSnackBar(
        context,
        message: 'Call $phone',
        type: AppSnackBarType.info,
      );
    }
  }

  void _openChat() {
    Navigator.of(context).pushNamed(
      AppRoutes.bookingChat,
      arguments: ChatScreenArgs(
        bookingId: _booking.id,
        counterpartName: _booking.workerName,
        counterpartPhone: _booking.workerPhone,
        initialRate: _booking.effectivePrice,
      ),
    );
  }

  /// CM7 — Cancel Booking Sheet with reason chips
  Future<void> _handleCancel() async {
    String selectedReason = _cancelReasons.first;
    final reason = await showAppBottomSheet<String>(
      context,
      title: 'Cancel Booking?',
      subtitle: 'Tell us why so we can improve Kaarigar',
      child: StatefulBuilder(
        builder: (ctx, setSheetState) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _cancelReasons.map((r) {
                  final sel = selectedReason == r;
                  return ChoiceChip(
                    label: Text(r),
                    selected: sel,
                    selectedColor: AppColors.primary,
                    labelStyle: TextStyle(
                      color: sel
                          ? Colors.white
                          : ctx.semanticColors.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                    onSelected: (_) => setSheetState(() => selectedReason = r),
                  );
                }).toList(),
              ),
              const SizedBox(height: AppSpacing.lg),
              AppButton(
                label: 'Confirm Cancel',
                icon: Icons.close_rounded,
                onPressed: () => Navigator.of(ctx).pop(selectedReason),
              ),
              const SizedBox(height: AppSpacing.xs),
              AppButton(
                label: 'Keep Request',
                variant: AppButtonVariant.outline,
                onPressed: () => Navigator.of(ctx).pop(),
              ),
            ],
          );
        },
      ),
    );
    if (reason == null || !mounted) return;

    final updated = await context
        .read<BookingProvider>()
        .cancelCustomerBooking(_booking.id, reason: reason);
    if (!mounted) return;
    if (updated != null) {
      setState(() => _booking = updated);
      _poller.stop();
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
      await _refreshBooking();
      if (!mounted) return;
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
            tooltip: 'Chat with worker',
            icon: const Icon(Icons.chat_bubble_outline_rounded),
            onPressed: _openChat,
          ),
          IconButton(
            tooltip: 'Report an issue',
            icon: const Icon(Icons.flag_outlined),
            onPressed: _openComplaint,
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _refreshBooking,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(AppSpacing.screenPadding),
          children: [
            // M6 Status Header + 5-step Progress Stepper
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
                  if (_booking.status == BookingStatus.onTheWay &&
                      _booking.etaMinutes != null) ...[
                    const SizedBox(height: AppSpacing.sm),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.accentSoftLight,
                        borderRadius: AppSpacing.borderRadiusPill,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.directions_bike_rounded,
                            size: 16,
                            color: AppColors.accentDark,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'Arriving in ~${_booking.etaMinutes} min',
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: AppColors.accentDark,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.md),
                  ProgressStepper(
                    steps: const [
                      'Requested',
                      'Accepted',
                      'On way',
                      'Working',
                      'Done',
                    ],
                    currentIndex: _stepIndex,
                    isDeclined: _booking.isCancelledOrClosed,
                  ),
                  if (_booking.isCancelledOrClosed &&
                      (_booking.declineReason ?? _booking.cancelReason) != null) ...[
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
                              'Reason: ${_booking.declineReason ?? _booking.cancelReason}',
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

            // M6 Big 4-Digit Start Code Card (shown when Accepted / On the way)
            if (_showStartCode) ...[
              const SizedBox(height: AppSpacing.md),
              Container(
                padding: const EdgeInsets.all(AppSpacing.lg),
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: AppSpacing.borderRadiusLg,
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(
                          Icons.verified_user_outlined,
                          color: AppColors.accent,
                          size: 18,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'JOB START CODE',
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: AppColors.accent,
                            letterSpacing: 1.2,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: _booking.startCode!.split('').map((digit) {
                        return Container(
                          margin: const EdgeInsets.symmetric(horizontal: 5),
                          width: 48,
                          height: 54,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.14),
                            borderRadius: AppSpacing.borderRadiusSm,
                            border: Border.all(
                              color: AppColors.accent.withValues(alpha: 0.55),
                            ),
                          ),
                          child: Text(
                            digit,
                            style: theme.textTheme.headlineLarge?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Share this 4-digit code with ${_booking.workerName} when they arrive to begin work.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: Colors.white70,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextButton.icon(
                      onPressed: () {
                        Clipboard.setData(
                          ClipboardData(text: _booking.startCode!),
                        );
                        showAppSnackBar(
                          context,
                          message: 'Start code copied',
                          type: AppSnackBarType.info,
                        );
                      },
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.accent,
                      ),
                      icon: const Icon(Icons.copy_rounded, size: 16),
                      label: const Text('Copy code'),
                    ),
                  ],
                ),
              ),
            ],

            const SizedBox(height: AppSpacing.md),

            // Worker Summary Card + Call & Chat buttons
            AppCard(
              backgroundColor: semantic.creamCard,
              child: Column(
                children: [
                  Row(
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
                              '${_booking.category.label} · Rs ${_rateFormat.format(_booking.effectivePrice)} cash',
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
                  const SizedBox(height: AppSpacing.md),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _callWorker,
                          icon: const Icon(Icons.call_rounded, size: 18),
                          label: const Text('Call'),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: _openChat,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            foregroundColor: Colors.white,
                          ),
                          icon: const Icon(
                            Icons.chat_bubble_outline_rounded,
                            size: 18,
                          ),
                          label: const Text('Chat & Price'),
                        ),
                      ),
                    ],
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
                  if (_booking.priceMin != null && _booking.priceMax != null) ...[
                    const SizedBox(height: AppSpacing.xs + 2),
                    _InfoRow(
                      icon: Icons.auto_awesome_rounded,
                      label: 'Fair range',
                      value:
                          'Rs ${_rateFormat.format(_booking.priceMin)} – ${_rateFormat.format(_booking.priceMax)}',
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),

            if (_canCancel)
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
