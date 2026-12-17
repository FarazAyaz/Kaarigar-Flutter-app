import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/localization/locale_provider.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/feedback_helpers.dart';
import '../../../core/widgets/widgets.dart';
import '../../bookings/models/booking_model.dart';
import '../../bookings/providers/booking_provider.dart';
import '../../chat/screens/chat_screen.dart';
import '../../voice_agent/models/voice_intent_model.dart';
import '../../voice_agent/providers/voice_agent_provider.dart';

/// Redesigned Worker Active Job Screen:
/// Deep Teal Active Status Banner, Customer Info + Call/Chat, ETA Selector,
/// 4-Digit Start Code Verification Card, and Mark Job Complete Sheet.
class WorkerActiveJobScreen extends StatefulWidget {
  const WorkerActiveJobScreen({super.key, required this.booking});

  final BookingModel booking;

  @override
  State<WorkerActiveJobScreen> createState() => _WorkerActiveJobScreenState();
}

class _WorkerActiveJobScreenState extends State<WorkerActiveJobScreen> {
  late BookingModel _booking;
  final TextEditingController _codeCtrl = TextEditingController();
  int _selectedEta = 15;
  String? _codeError;

  static final _numFmt = NumberFormat('#,##0');

  @override
  void initState() {
    super.initState();
    _booking = widget.booking;
  }

  @override
  void dispose() {
    _codeCtrl.dispose();
    super.dispose();
  }

  void _speak(LocaleProvider loc) {
    try {
      final voice = context.read<VoiceAgentProvider>();
      voice.setLocale(loc.isUrdu ? VoiceLocale.urdu : VoiceLocale.english);
      voice.speakConfirmation(
        loc.isUrdu
            ? 'جاری کام: ${_booking.customerName}، پتہ ${_booking.address}۔ کام شروع کرنے کے لیے گاہک سے 4 ہندسوں کا کوڈ حاصل کریں۔'
            : 'Active job for ${_booking.customerName} at ${_booking.address}. Ask the customer for the 4-digit start code when you arrive.',
      );
    } catch (_) {}
  }

  Future<void> _callCustomer() async {
    final phone = _booking.customerPhone.trim();
    if (phone.isEmpty) {
      showAppSnackBar(
        context,
        message: 'Customer phone not available.',
        type: AppSnackBarType.info,
      );
      return;
    }
    final uri = Uri(scheme: 'tel', path: phone);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    }
  }

  void _openChat() {
    Navigator.of(context).pushNamed(
      AppRoutes.bookingChat,
      arguments: ChatScreenArgs(
        bookingId: _booking.id,
        counterpartName: _booking.customerName,
        counterpartPhone: _booking.customerPhone,
        initialRate: _booking.effectivePrice,
      ),
    );
  }

  Future<void> _markOnTheWay() async {
    final provider = context.read<BookingProvider>();
    final updated = await provider.markOnTheWay(
      _booking.id,
      etaMinutes: _selectedEta,
    );
    if (!mounted) return;
    if (updated != null) {
      HapticFeedback.mediumImpact();
      setState(() => _booking = updated);
      showAppSnackBar(
        context,
        message: 'Customer notified: on the way (~$_selectedEta min).',
        type: AppSnackBarType.success,
      );
    } else if (provider.actionError != null) {
      showAppSnackBar(
        context,
        message: provider.actionError!,
        type: AppSnackBarType.error,
      );
    }
  }

  Future<void> _submitStartCode() async {
    final code = _codeCtrl.text.trim();
    if (!RegExp(r'^\d{4}$').hasMatch(code)) {
      setState(() => _codeError =
          'Enter the 4-digit code shown on customer\'s phone.');
      return;
    }
    setState(() => _codeError = null);
    FocusScope.of(context).unfocus();

    final provider = context.read<BookingProvider>();
    final updated = await provider.startJobWithCode(_booking.id, code);
    if (!mounted) return;
    if (updated != null) {
      HapticFeedback.heavyImpact();
      setState(() => _booking = updated);
      showAppSnackBar(
        context,
        message: 'Start code verified! Job is now in progress.',
        type: AppSnackBarType.success,
      );
    } else {
      setState(
        () => _codeError = provider.actionError ?? 'Incorrect start code.',
      );
    }
  }

  Future<void> _openConfirmComplete(LocaleProvider loc) async {
    int cash = _booking.effectivePrice;
    Uint8List? photoBytes;
    String? photoName;
    final picker = ImagePicker();

    final result =
        await showAppBottomSheet<({int cash, Uint8List? bytes, String? name})>(
      context,
      title: loc.t('Complete Job?', 'کیا کام مکمل ہو گیا؟'),
      subtitle: _booking.customerName,
      child: StatefulBuilder(
        builder: (ctx, setSheetState) {
          final sem = ctx.semanticColors;
          final colors = Theme.of(ctx).colorScheme;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                loc.t('Cash received (PKR)', 'وصول شدہ نقد رقم'),
                style: Theme.of(ctx).textTheme.labelLarge,
              ),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IconButton.filled(
                    onPressed: () => setSheetState(
                      () => cash = (cash - 100).clamp(0, 500000),
                    ),
                    style: IconButton.styleFrom(
                      backgroundColor: colors.primary,
                      foregroundColor: colors.onPrimary,
                    ),
                    icon: const Icon(Icons.remove_rounded),
                  ),
                  const SizedBox(width: 16),
                  Text(
                    'PKR ${_numFmt.format(cash)}',
                    style: Theme.of(ctx).textTheme.headlineMedium,
                  ),
                  const SizedBox(width: 16),
                  IconButton.filled(
                    onPressed: () => setSheetState(
                      () => cash = (cash + 100).clamp(0, 500000),
                    ),
                    style: IconButton.styleFrom(
                      backgroundColor: colors.primary,
                      foregroundColor: colors.onPrimary,
                    ),
                    icon: const Icon(Icons.add_rounded),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              OutlinedButton.icon(
                onPressed: () async {
                  try {
                    final picked = await picker.pickImage(
                      source: ImageSource.camera,
                      maxWidth: 1280,
                      imageQuality: 80,
                    );
                    if (picked != null) {
                      final bytes = await picked.readAsBytes();
                      setSheetState(() {
                        photoBytes = bytes;
                        photoName = picked.name;
                      });
                    }
                  } catch (_) {}
                },
                icon: Icon(
                  photoBytes != null
                      ? Icons.check_circle_rounded
                      : Icons.camera_alt_outlined,
                  color: photoBytes != null ? sem.success : null,
                ),
                label: Text(
                  photoBytes != null
                      ? loc.t(
                          'Completion photo attached',
                          'کام کی تصویر منسلک ہے',
                        )
                      : loc.t(
                          'Optional: Add completion photo',
                          'اختیاری: مکمل کام کی تصویر',
                        ),
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              AppButton(
                label: loc.t('Confirm Job Complete', 'کام مکمل کی تصدیق کریں'),
                icon: Icons.check_circle_outline_rounded,
                onPressed: () => Navigator.of(ctx).pop(
                  (cash: cash, bytes: photoBytes, name: photoName),
                ),
              ),
            ],
          );
        },
      ),
    );

    if (result == null || !mounted) return;
    final provider = context.read<BookingProvider>();
    final updated = await provider.completeIncomingBooking(
      _booking.id,
      cashReceived: result.cash,
      completionPhotoBytes: result.bytes,
      completionPhotoName: result.name,
    );
    if (!mounted) return;
    if (updated != null) {
      Navigator.of(context).pushReplacementNamed(
        AppRoutes.workerJobDone,
        arguments: updated,
      );
    } else if (provider.actionError != null) {
      showAppSnackBar(
        context,
        message: provider.actionError!,
        type: AppSnackBarType.error,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final sem = context.semanticColors;
    final loc = context.watch<LocaleProvider>();
    final bookingProvider = context.watch<BookingProvider>();
    final isBusy = bookingProvider.updatingBookingId == _booking.id;

    return Scaffold(
      appBar: AppBar(
        leading: const AppBackButton(),
        title: Text(loc.t('Active Job', 'جاری کام')),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Center(
              child: ListenButton(
                isUrdu: loc.isUrdu,
                onTap: () => _speak(loc),
              ),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.screenPadding),
        children: [
          // Deep Teal Busy Banner
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [AppColors.primary, AppColors.primaryDark],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: const Icon(
                    Icons.lock_clock_rounded,
                    color: AppColors.accent,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    loc.t(
                      'You are marked Busy — no overlapping requests until this job is done.',
                      'آپ مصروف (Busy) ہیں — یہ کام مکمل ہونے تک نئی درخواستیں نہیں آئیں گی۔',
                    ),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),

          // Customer & Job Details Card
          AppCard(
            borderRadius: 20,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        _booking.customerName,
                        style: theme.textTheme.headlineSmall,
                      ),
                    ),
                    StatusPill(status: _booking.status),
                  ],
                ),
                const SizedBox(height: 8),
                Text(_booking.description, style: theme.textTheme.bodyMedium),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Icon(
                      Icons.location_on_outlined,
                      size: 17,
                      color: colors.primary,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        _booking.address,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: sem.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  'PKR ${_numFmt.format(_booking.effectivePrice)} · ${loc.t('Cash after job', 'کام کے بعد نقد')}',
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: colors.primary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: [
                    Expanded(
                      child: AppButton(
                        label: loc.t('Call', 'کال کریں'),
                        icon: Icons.call_rounded,
                        variant: AppButtonVariant.outline,
                        size: AppButtonSize.medium,
                        onPressed: _callCustomer,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: AppButton(
                        label: loc.t('Chat & Price', 'چیٹ اور قیمت'),
                        icon: Icons.chat_bubble_outline_rounded,
                        size: AppButtonSize.medium,
                        onPressed: _openChat,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),

          // Step 1: On the way ETA selector
          if (_booking.status == BookingStatus.accepted) ...[
            AppCard(
              borderRadius: 20,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    loc.t(
                      'Step 1: Heading to customer?',
                      'مرحلہ 1: کیا آپ نکل رہے ہیں؟',
                    ),
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    children: [10, 15, 20, 30].map((min) {
                      final sel = _selectedEta == min;
                      return ChoiceChip(
                        label: Text('ETA $min min'),
                        selected: sel,
                        selectedColor: colors.primary,
                        labelStyle: TextStyle(
                          color: sel ? colors.onPrimary : sem.textPrimary,
                          fontWeight: FontWeight.w700,
                        ),
                        onSelected: (_) => setState(() => _selectedEta = min),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  AppButton(
                    label: loc.t(
                      'I\'m on the way (~$_selectedEta min)',
                      'میں راستے میں ہوں (~$_selectedEta منٹ)',
                    ),
                    icon: Icons.directions_bike_rounded,
                    isLoading: isBusy,
                    onPressed: isBusy ? null : _markOnTheWay,
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
          ],

          // Step 2: Enter 4-digit Start Code Card
          if (_booking.status == BookingStatus.accepted ||
              _booking.status == BookingStatus.onTheWay) ...[
            AppCard(
              borderRadius: 20,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    loc.t(
                      'Enter Start Code',
                      'گاہک کا 4 ہندسوں کا اسٹارٹ کوڈ درج کریں',
                    ),
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    loc.t(
                      'Ask ${_booking.customerName} for the 4-digit code displayed on their screen to unlock job start.',
                      'کام شروع کرنے کے لیے ${_booking.customerName} سے 4 ہندسوں کا کوڈ پوچھیں۔',
                    ),
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  TextField(
                    controller: _codeCtrl,
                    keyboardType: TextInputType.number,
                    maxLength: 4,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.headlineLarge?.copyWith(
                      letterSpacing: 16,
                      fontWeight: FontWeight.w800,
                      color: colors.primary,
                    ),
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: InputDecoration(
                      hintText: '• • • •',
                      counterText: '',
                      errorText: _codeError,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  AppButton(
                    label: loc.t(
                      'Verify Code & Start Job',
                      'کوڈ تصدیق کریں اور کام شروع کریں',
                    ),
                    icon: Icons.play_arrow_rounded,
                    isLoading: isBusy,
                    onPressed: isBusy ? null : _submitStartCode,
                  ),
                ],
              ),
            ),
          ],

          // Step 3: In progress -> Mark complete
          if (_booking.status == BookingStatus.inProgress) ...[
            AppCard(
              borderRadius: 20,
              backgroundColor: sem.successSurface,
              borderColor: sem.success.withValues(alpha: 0.35),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Icon(Icons.build_circle_rounded, color: sem.success),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          loc.t('Job is in progress', 'کام جاری ہے'),
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: sem.success,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  AppButton(
                    label: loc.t('Mark Job Complete', 'کام مکمل کریں'),
                    icon: Icons.check_circle_outline_rounded,
                    isLoading: isBusy,
                    onPressed: isBusy ? null : () => _openConfirmComplete(loc),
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
