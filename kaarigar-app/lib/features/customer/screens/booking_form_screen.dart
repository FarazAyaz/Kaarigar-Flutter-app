import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/widgets.dart';
import '../../auth/widgets/inline_error_banner.dart';
import '../../bookings/providers/booking_provider.dart';
import '../../voice_agent/models/voice_intent_model.dart';
import '../../voice_agent/providers/voice_agent_provider.dart';
import '../models/public_worker_model.dart';
import '../providers/customer_provider.dart';

class BookingFormScreen extends StatefulWidget {
  const BookingFormScreen({
    super.key,
    required this.workerId,
    this.initialWorker,
  });

  final String workerId;
  final PublicWorkerModel? initialWorker;

  @override
  State<BookingFormScreen> createState() => _BookingFormScreenState();
}

class _BookingFormScreenState extends State<BookingFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _descriptionController = TextEditingController();
  final _addressController = TextEditingController();

  PublicWorkerModel? _worker;
  DateTime _selectedDate = DateTime.now().add(const Duration(days: 1));
  TimeOfDay _selectedTime = const TimeOfDay(hour: 11, minute: 0);
  String? _dateError;
  bool _prefilledFromVoice = false;

  static final _dateFormat = DateFormat('EEE, dd MMM yyyy');
  static final _rateFormat = NumberFormat('#,##0', 'en_US');

  @override
  void initState() {
    super.initState();
    _worker = widget.initialWorker;

    // Apply any active voice-assistant booking draft cleanly.
    BookingPrefill? prefill;
    try {
      prefill = context.read<VoiceAgentProvider>().activePrefill;
    } catch (_) {
      prefill = null;
    }
    if (prefill != null) {
      if (prefill.description != null && prefill.description!.trim().isNotEmpty) {
        _descriptionController.text = prefill.description!.trim();
        _prefilledFromVoice = true;
      }
      if (prefill.area != null && prefill.area!.trim().isNotEmpty) {
        _addressController.text = '${prefill.area!.trim()}, Islamabad / Rawalpindi';
        _prefilledFromVoice = true;
      }
      if (prefill.scheduledDate != null &&
          prefill.scheduledDate!.isAfter(DateTime.now())) {
        _selectedDate = prefill.scheduledDate!;
        _selectedTime = TimeOfDay.fromDateTime(prefill.scheduledDate!);
        _prefilledFromVoice = true;
      }
    }

    if (_worker == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        try {
          final detail = await context
              .read<CustomerProvider>()
              .fetchWorkerDetail(widget.workerId);
          if (mounted) setState(() => _worker = detail.worker);
        } catch (_) {}
      });
    }
  }

  @override
  void dispose() {
    _descriptionController.dispose();
    _addressController.dispose();
    super.dispose();
  }

  DateTime get _scheduledDateTime => DateTime(
        _selectedDate.year,
        _selectedDate.month,
        _selectedDate.day,
        _selectedTime.hour,
        _selectedTime.minute,
      );

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate.isBefore(now) ? now : _selectedDate,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: now.add(const Duration(days: 90)),
    );
    if (picked != null) {
      setState(() {
        _selectedDate = picked;
        _dateError = null;
      });
    }
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _selectedTime,
    );
    if (picked != null) {
      setState(() {
        _selectedTime = picked;
        _dateError = null;
      });
    }
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    final formValid = _formKey.currentState?.validate() ?? false;

    final scheduled = _scheduledDateTime;
    if (!scheduled.isAfter(DateTime.now())) {
      setState(() {
        _dateError = 'Please choose a future date and time.';
      });
      return;
    }
    setState(() => _dateError = null);

    if (!formValid) return;

    final bookingProvider = context.read<BookingProvider>();
    final created = await bookingProvider.createBooking(
      workerId: widget.workerId,
      description: _descriptionController.text,
      address: _addressController.text,
      scheduledDate: scheduled,
    );

    if (!mounted) return;
    if (created != null) {
      try {
        context.read<VoiceAgentProvider>().clearActivePrefill();
      } catch (_) {}
      Navigator.of(context).pushReplacementNamed(
        AppRoutes.customerBookingConfirmed,
        arguments: created,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final semantic = context.semanticColors;
    final bookingProvider = context.watch<BookingProvider>();
    final worker = _worker;

    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: Scaffold(
        resizeToAvoidBottomInset: true,
        appBar: AppBar(title: const Text('Request Booking')),
        body: SafeArea(
          child: SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.screenPadding,
              AppSpacing.sm,
              AppSpacing.screenPadding,
              AppSpacing.xl,
            ),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (worker != null) ...[
                    AppCard(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 24,
                            backgroundColor: colors.primaryContainer,
                            child: Icon(
                              worker.category.icon,
                              color: colors.onPrimaryContainer,
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        worker.name,
                                        style: theme.textTheme.titleMedium,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    if (worker.isVerified) ...[
                                      const SizedBox(width: 6),
                                      const VerifiedBadge(compact: true),
                                    ],
                                  ],
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${worker.category.label} · ${worker.area} · Rs. ${_rateFormat.format(worker.rate)}/visit',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: colors.primary,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                  ],
                  InlineErrorBanner(
                    message: bookingProvider.actionError,
                    onDismiss: bookingProvider.clearActionError,
                  ),
                  if (_prefilledFromVoice) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.sm + 2,
                        vertical: AppSpacing.xs + 2,
                      ),
                      decoration: BoxDecoration(
                        color: colors.primaryContainer,
                        borderRadius: AppSpacing.borderRadiusMd,
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.graphic_eq_rounded,
                            size: 18,
                            color: colors.onPrimaryContainer,
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          Expanded(
                            child: Text(
                              'Pre-filled from your Voice Assistant request. Review and add your street/house address.',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colors.onPrimaryContainer,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                  ],
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        AppTextField(
                          label: 'Describe the Work Needed',
                          hint:
                              'e.g. Install a 3kW UPS and check lounge circuit breaker',
                          controller: _descriptionController,
                          maxLines: 4,
                          enabled: !bookingProvider.isCreating,
                          validator: (v) {
                            if (v == null || v.trim().length < 10) {
                              return 'Describe the job in at least 10 characters';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: AppSpacing.md),
                        AppTextField(
                          label: 'Service Address (Islamabad / Rawalpindi)',
                          hint: 'e.g. House 14, Street 6, G-10/2, Islamabad',
                          controller: _addressController,
                          prefixIcon: Icons.location_on_outlined,
                          maxLines: 2,
                          enabled: !bookingProvider.isCreating,
                          validator: (v) {
                            if (v == null || v.trim().length < 5) {
                              return 'Enter a complete service address';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: AppSpacing.md),
                        Text(
                          'Preferred Date & Time',
                          style: theme.textTheme.labelLarge,
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: bookingProvider.isCreating
                                    ? null
                                    : _pickDate,
                                icon: const Icon(
                                  Icons.calendar_today_outlined,
                                  size: 18,
                                ),
                                label: Text(
                                  _dateFormat.format(_selectedDate),
                                  overflow: TextOverflow.ellipsis,
                                ),
                                style: OutlinedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: AppSpacing.sm + 2,
                                    horizontal: AppSpacing.sm,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: AppSpacing.borderRadiusMd,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: bookingProvider.isCreating
                                    ? null
                                    : _pickTime,
                                icon: const Icon(
                                  Icons.access_time_rounded,
                                  size: 18,
                                ),
                                label: Text(_selectedTime.format(context)),
                                style: OutlinedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: AppSpacing.sm + 2,
                                    horizontal: AppSpacing.sm,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: AppSpacing.borderRadiusMd,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (_dateError != null) ...[
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            _dateError!,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: semantic.error,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  AppButton(
                    label: 'Confirm Booking Request',
                    icon: Icons.send_rounded,
                    isLoading: bookingProvider.isCreating,
                    onPressed: bookingProvider.isCreating ? null : _submit,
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
