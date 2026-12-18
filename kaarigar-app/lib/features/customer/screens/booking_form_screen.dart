import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/localization/locale_provider.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/feedback_helpers.dart';
import '../../../core/widgets/widgets.dart';
import '../../auth/providers/auth_provider.dart';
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
  BookingUrgency _urgency = BookingUrgency.today;
  DateTime _selectedDate = DateTime.now().add(const Duration(days: 1));
  TimeOfDay _selectedTime = const TimeOfDay(hour: 11, minute: 0);
  String? _dateError;
  bool _prefilledFromVoice = false;
  AiDiagnosisModel? _diagnosis;
  FairPriceEstimateModel? _priceEstimate;

  static final _dateFormat = DateFormat('EEE, dd MMM yyyy');
  static final _rateFormat = NumberFormat('#,##0', 'en_US');

  @override
  void initState() {
    super.initState();
    _worker = widget.initialWorker;

    BookingPrefill? prefill;
    try {
      prefill = context.read<VoiceAgentProvider>().activePrefill;
    } catch (_) {
      prefill = null;
    }
    if (prefill != null) {
      if (prefill.description != null &&
          prefill.description!.trim().isNotEmpty) {
        _descriptionController.text = prefill.description!.trim();
        _prefilledFromVoice = true;
      }
      if (prefill.area != null && prefill.area!.trim().isNotEmpty) {
        _addressController.text =
            '${prefill.area!.trim()}, Islamabad / Rawalpindi';
        _prefilledFromVoice = true;
      }
      if (prefill.scheduledDate != null &&
          prefill.scheduledDate!.isAfter(DateTime.now())) {
        _selectedDate = prefill.scheduledDate!;
        _selectedTime = TimeOfDay.fromDateTime(prefill.scheduledDate!);
        _prefilledFromVoice = true;
      }
    }

    try {
      final cp = context.read<CustomerProvider>();
      final diag = cp.activeDiagnosis;
      if (diag != null) {
        _diagnosis = diag;
        _urgency = diag.urgencySuggestion;
        if (_descriptionController.text.trim().isEmpty) {
          final combined = '${diag.issueTitle}. ${diag.explanation}'.trim();
          _descriptionController.text =
              combined.length > 900 ? combined.substring(0, 900) : combined;
        }
      }
      final est = cp.activePriceEstimate;
      if (est != null && est.canEstimate && est.minPrice != null && est.maxPrice != null) {
        _priceEstimate = est;
      }
    } catch (_) {}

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

  Future<void> _submit({String? overrideWorkerId}) async {
    final bookingProvider = context.read<BookingProvider>();
    if (bookingProvider.isCreating) return;

    // Defense-in-depth: only authenticated customers can submit bookings (backend enforces this too).
    final auth = context.read<AuthProvider?>();
    if (auth != null &&
        (!auth.isAuthenticated || auth.role != UserRole.customer)) {
      showAppSnackBar(
        context,
        message: context.trRead(
          'Please sign in with a customer account to submit a booking.',
          'بکنگ جمع کرانے کے لیے کسٹمر اکاؤنٹ سے سائن ان کریں۔',
        ),
        type: AppSnackBarType.error,
      );
      return;
    }

    FocusScope.of(context).unfocus();
    final formValid = _formKey.currentState?.validate() ?? false;

    final scheduled = _urgency == BookingUrgency.now
        ? DateTime.now().add(const Duration(minutes: 20))
        : _scheduledDateTime;
    if (_urgency != BookingUrgency.now && !scheduled.isAfter(DateTime.now())) {
      setState(() {
        _dateError = context.trRead(
          'Please choose a future date and time.',
          'براہ کرم آنے والی تاریخ اور وقت منتخب کریں۔',
        );
      });
      return;
    }
    setState(() => _dateError = null);

    if (!formValid) return;

    final created = await bookingProvider.createBooking(
      workerId: overrideWorkerId ?? widget.workerId,
      description: _descriptionController.text,
      address: _addressController.text,
      scheduledDate: scheduled,
      urgency: _urgency,
      priceMin: _diagnosis?.priceMin,
      priceMax: _diagnosis?.priceMax,
      aiDiagnosis: _diagnosis?.issueTitle,
      photoUrls: _diagnosis?.photoUrls ?? const [],
    );

    if (!mounted) return;
    if (created != null) {
      try {
        context.read<VoiceAgentProvider>().clearActivePrefill();
        context.read<CustomerProvider>().clearActiveDiagnosis();
      } catch (_) {}
      Navigator.of(context).pushReplacementNamed(
        AppRoutes.customerBookingConfirmed,
        arguments: created,
      );
      return;
    }

    if (bookingProvider.busyAlternatives.isNotEmpty) {
      final picked = await _showPickAnotherWorkerSheet(
        bookingProvider.busyAlternatives,
      );
      if (picked != null && mounted) {
        setState(() => _worker = picked);
        await _submit(overrideWorkerId: picked.id);
      }
    }
  }

  Future<PublicWorkerModel?> _showPickAnotherWorkerSheet(
    List<PublicWorkerModel> alternatives,
  ) {
    final isUrdu = context.readIsUrdu;
    return showAppBottomSheet<PublicWorkerModel>(
      context,
      title: isUrdu ? 'کاریگر ابھی مصروف ہو گئے ہیں' : 'Worker just became busy',
      subtitle: isUrdu
          ? 'قریبی دستیاب اور تصدیق شدہ کاریگر منتخب کریں'
          : 'Pick another verified & available Kaarigar nearby',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: alternatives.map((alt) {
          return Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.xs),
            child: ListTile(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(color: context.semanticColors.border),
              ),
              leading: CircleAvatar(
                backgroundColor: AppColors.avatarBg,
                child: Text(
                  alt.name.isNotEmpty ? alt.name[0].toUpperCase() : 'K',
                  style: const TextStyle(
                    color: AppColors.avatarText,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              title: Text(alt.name),
              subtitle: Text(
                '${alt.area} · PKR ${_rateFormat.format(alt.rate)} · ${alt.avgRating > 0 ? '${alt.avgRating.toStringAsFixed(1)}★' : (isUrdu ? 'تصدیق شدہ' : 'Verified')}',
              ),
              trailing: FilledButton(
                onPressed: () => Navigator.of(context).pop(alt),
                child: Text(isUrdu ? 'منتخب کریں' : 'Select'),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final semantic = context.semanticColors;
    final isUrdu = context.isUrduLocale;
    final bookingProvider = context.watch<BookingProvider>();
    final worker = _worker;

    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: Scaffold(
        resizeToAvoidBottomInset: true,
        appBar: AppBar(
          leading: const AppBackButton(),
          title: Text(isUrdu ? 'بکنگ کی درخواست' : 'Request Booking'),
        ),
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
                      borderRadius: 18,
                      padding: const EdgeInsets.all(AppSpacing.md),
                      child: Row(
                        children: [
                          Container(
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
                              color: semantic.tealSurface,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Icon(
                              worker.category.icon,
                              color: colors.primary,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        worker.name,
                                        style: theme.textTheme.titleMedium
                                            ?.copyWith(
                                          fontWeight: FontWeight.w700,
                                        ),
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
                                  isUrdu
                                      ? '${worker.category.urduLabel} · ${worker.area} · PKR ${_rateFormat.format(worker.rate)}/وزٹ'
                                      : '${worker.category.label} · ${worker.area} · PKR ${_rateFormat.format(worker.rate)}/visit',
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
                  if (_priceEstimate != null &&
                      (worker == null ||
                          worker.category == _priceEstimate!.category)) ...[
                    Container(
                      key: const ValueKey('booking_price_estimate_ref'),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: semantic.infoSurface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: semantic.info.withValues(alpha: 0.35),
                        ),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.payments_outlined,
                            size: 18,
                            color: semantic.info,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  isUrdu
                                      ? 'ابتدائی تخمینہ: ${_priceEstimate!.expectedRangeLabel ?? 'PKR ${_rateFormat.format(_priceEstimate!.minPrice)} – ${_rateFormat.format(_priceEstimate!.maxPrice)}'}'
                                      : 'Preliminary Estimate: ${_priceEstimate!.expectedRangeLabel ?? 'PKR ${_rateFormat.format(_priceEstimate!.minPrice)} – ${_rateFormat.format(_priceEstimate!.maxPrice)}'}',
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  isUrdu
                                      ? 'صرف حوالہ — حتمی کوٹیشن نہیں۔ کاریگر معائنے کے بعد حتمی قیمت طے کریں گے۔'
                                      : 'Reference only — not a confirmed worker quote. Final price is agreed directly with the technician after inspection.',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: semantic.textSecondary,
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
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: colors.primaryContainer,
                        borderRadius: BorderRadius.circular(14),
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
                              isUrdu
                                  ? 'آپ کے وائس اسسٹنٹ کی تفصیلات خودکار شامل کی گئی ہیں۔ براہ کرم چیک کریں اور گھر کا پتہ لکھیں۔'
                                  : 'Pre-filled from your Voice Assistant request. Review and add your street/house address.',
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
                    borderRadius: 20,
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        AppTextField(
                          label: isUrdu
                              ? 'درکار کام کی تفصیل'
                              : 'Describe the Work Needed',
                          hint: isUrdu
                              ? 'مثلاً 3kW یو پی ایس لگوانا ہے اور بریکر چیک کروانا ہے'
                              : 'e.g. Install a 3kW UPS and check lounge circuit breaker',
                          controller: _descriptionController,
                          maxLines: 4,
                          enabled: !bookingProvider.isCreating,
                          validator: (v) {
                            if (v == null || v.trim().length < 10) {
                              return context.trRead(
                                'Describe the job in at least 10 characters',
                                'کم از کم 10 حروف میں کام کی تفصیل لکھیں',
                              );
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: AppSpacing.md),
                        AppTextField(
                          label: isUrdu
                              ? 'سروس کا پتہ (اسلام آباد / راولپنڈی)'
                              : 'Service Address (Islamabad / Rawalpindi)',
                          hint: isUrdu
                              ? 'مثلاً مکان 14، گلی 6، G-10/2، اسلام آباد'
                              : 'e.g. House 14, Street 6, G-10/2, Islamabad',
                          controller: _addressController,
                          prefixIcon: Icons.location_on_outlined,
                          maxLines: 2,
                          enabled: !bookingProvider.isCreating,
                          validator: (v) {
                            if (v == null || v.trim().length < 5) {
                              return context.trRead(
                                'Enter a complete service address',
                                'مکمل پتہ درج کریں',
                              );
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: AppSpacing.md),
                        Text(
                          isUrdu ? 'آپ کو کب مدد چاہیے؟' : 'When do you need help?',
                          style: theme.textTheme.labelLarge,
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: BookingUrgency.values.map((u) {
                            final sel = _urgency == u;
                            return ChoiceChip(
                              label: Text(u.localizedLabel(isUrdu)),
                              selected: sel,
                              selectedColor: colors.primary,
                              labelStyle: TextStyle(
                                color: sel
                                    ? colors.onPrimary
                                    : semantic.textPrimary,
                                fontWeight: FontWeight.w700,
                              ),
                              onSelected: bookingProvider.isCreating
                                  ? null
                                  : (_) => setState(() => _urgency = u),
                            );
                          }).toList(),
                        ),
                        if (_diagnosis != null) ...[
                          const SizedBox(height: AppSpacing.sm),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 9,
                            ),
                            decoration: BoxDecoration(
                              color: semantic.tealSurface,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.auto_awesome_rounded,
                                  size: 16,
                                  color: colors.primary,
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    isUrdu
                                        ? 'AI مناسب قیمت کا اندازہ: PKR ${_rateFormat.format(_diagnosis!.priceMin)} – ${_rateFormat.format(_diagnosis!.priceMax)}'
                                        : 'AI fair price estimate: PKR ${_rateFormat.format(_diagnosis!.priceMin)} – ${_rateFormat.format(_diagnosis!.priceMax)}',
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: colors.primary,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                        const SizedBox(height: AppSpacing.md),
                        Text(
                          isUrdu ? 'تاریخ اور وقت منتخب کریں' : 'Select Date & Time',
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
                                icon: Icon(
                                  Icons.calendar_today_outlined,
                                  size: 17,
                                  color: colors.primary,
                                ),
                                label: Text(
                                  _dateFormat.format(_selectedDate),
                                  overflow: TextOverflow.ellipsis,
                                ),
                                style: OutlinedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 14,
                                    horizontal: 10,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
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
                                icon: Icon(
                                  Icons.access_time_rounded,
                                  size: 17,
                                  color: colors.primary,
                                ),
                                label: Text(_selectedTime.format(context)),
                                style: OutlinedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 14,
                                    horizontal: 10,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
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
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  AppButton(
                    label: isUrdu ? 'بکنگ درخواست بھیجیں' : 'Confirm Booking Request',
                    trailingIcon: Icons.arrow_forward_rounded,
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
