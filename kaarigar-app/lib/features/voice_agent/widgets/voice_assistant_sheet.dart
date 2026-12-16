import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/widgets.dart';
import '../models/voice_intent_model.dart';
import '../providers/voice_agent_provider.dart';

enum VoiceAssistantActionType {
  searchAndPrefill,
  quickBook,
  bookSpecificWorker,
  openDiagnosis,
  openBookings,
  openWorkerJobs,
  openWorkerProfile,
  bookingCreated,
  bookingCancelled,
  availabilityUpdated,
}

class VoiceAssistantOutcome {
  const VoiceAssistantOutcome({
    required this.action,
    this.intent,
    this.workerId,
    this.diagnosisText,
    this.bookingId,
  });

  final VoiceAssistantActionType action;
  final VoiceBookingIntent? intent;
  final String? workerId;
  final String? diagnosisText;
  final String? bookingId;
}

class VoiceAssistantSheetContent extends StatefulWidget {
  const VoiceAssistantSheetContent({
    super.key,
    this.isWorkerMode = false,
  });

  final bool isWorkerMode;

  @override
  State<VoiceAssistantSheetContent> createState() =>
      _VoiceAssistantSheetContentState();
}

class _VoiceAssistantSheetContentState
    extends State<VoiceAssistantSheetContent>
    with SingleTickerProviderStateMixin {
  final _manualController = TextEditingController();
  final _descriptionController = TextEditingController();
  late final AnimationController _pulseController;
  VoiceAgentProvider? _providerRef;
  String? _syncedIntentTranscript;

  static final _dateFormat = DateFormat('EEE, dd MMM · hh:mm a');
  static final _rateFormat = NumberFormat('#,##0', 'en_US');

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1050),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _providerRef = context.read<VoiceAgentProvider>();
  }

  void _syncPulseAnimation(bool active) {
    if (active && !_pulseController.isAnimating) {
      _pulseController.repeat(reverse: true);
    } else if (!active && _pulseController.isAnimating) {
      _pulseController.stop();
      _pulseController.reset();
    }
  }

  @override
  void dispose() {
    // Always stop mic capture and TTS playback when sheet is dismissed.
    _providerRef?.stopActiveAudio();
    _pulseController.dispose();
    _manualController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  void _syncDescriptionController(VoiceBookingIntent intent) {
    final key = '${intent.transcript}|${intent.description}';
    if (_syncedIntentTranscript == key) return;
    _syncedIntentTranscript = key;
    _descriptionController.text = intent.description ?? intent.transcript;
  }

  void _submitText(VoiceAgentProvider provider, String raw) {
    final text = raw.trim();
    if (text.isEmpty) return;
    _manualController.clear();
    FocusScope.of(context).unfocus();
    provider.parseTranscript(text);
  }

  Future<void> _confirmAction(
    VoiceAgentProvider provider,
    VoiceAssistantActionType action, {
    String? workerId,
  }) async {
    final current = provider.intent;
    VoiceBookingIntent? updated = current;
    if (current != null) {
      updated = current.copyWith(
        description: _descriptionController.text.trim().isNotEmpty
            ? _descriptionController.text.trim()
            : current.description,
      );
      provider.setActivePrefill(updated.toBookingPrefill());
    }

    final isUrdu = provider.locale == VoiceLocale.urdu;
    final confirmationMsg = isUrdu
        ? (action == VoiceAssistantActionType.quickBook ||
                action == VoiceAssistantActionType.bookSpecificWorker
            ? 'تفصیلات بکنگ فارم میں بھر دی گئی ہیں۔'
            : 'تلاش کے نتائج اور تفصیلات تیار ہیں۔')
        : (action == VoiceAssistantActionType.quickBook ||
                action == VoiceAssistantActionType.bookSpecificWorker
            ? 'Opening a pre-filled booking form for you now.'
            : 'Showing matching verified Kaarigars for you now.');
    provider.speakConfirmation(confirmationMsg);

    if (!mounted) return;
    Navigator.of(context).pop(
      VoiceAssistantOutcome(
        action: action,
        intent: updated,
        workerId: workerId,
      ),
    );
  }

  Future<void> _handlePendingConfirmation(
    VoiceAgentProvider provider, {
    required bool confirm,
  }) async {
    HapticFeedback.mediumImpact();
    final res = await provider.confirmPendingAction(confirm: confirm);
    if (!mounted || res == null || !res.executed) return;

    if (res.actionType == 'create_booking') {
      Navigator.of(context).pop(
        VoiceAssistantOutcome(
          action: VoiceAssistantActionType.bookingCreated,
          intent: provider.intent,
          bookingId: res.booking?.id,
        ),
      );
    } else if (res.actionType == 'cancel_booking') {
      Navigator.of(context).pop(
        VoiceAssistantOutcome(
          action: VoiceAssistantActionType.bookingCancelled,
          intent: provider.intent,
          bookingId: res.booking?.id,
        ),
      );
    } else if (res.actionType == 'update_availability') {
      Navigator.of(context).pop(
        VoiceAssistantOutcome(
          action: VoiceAssistantActionType.availabilityUpdated,
          intent: provider.intent,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final semantic = context.semanticColors;
    final provider = context.watch<VoiceAgentProvider>();
    final isUrdu = provider.locale == VoiceLocale.urdu;
    final stage = provider.stage;
    final intent = provider.intent;
    final listening = provider.isListening;
    final processing = provider.isProcessing;
    final permissionDenied = stage == VoiceAgentStage.permissionDenied;

    _syncPulseAnimation(listening || provider.isSpeaking);

    if (intent != null) {
      _syncDescriptionController(intent);
    }

    final starterPrompts = widget.isWorkerMode
        ? (isUrdu
            ? const [
                'آنے والے کام بتاؤ',
                'میرا شیڈول بتاؤ',
                'میں اپنی دستیابی بدلنا چاہتا ہوں',
                'کام مکمل کیسے کروں؟',
              ]
            : const [
                'Explain my upcoming bookings',
                'Check my work schedule',
                'Help me update my availability',
                'Explain how to complete a job',
              ])
        : (isUrdu
            ? const [
                'مجھے الیکٹریشن چاہیے',
                'میرا اے سی خراب ہے',
                'بھائی پلمبر بھیج دو',
                'میری بکنگ کہاں تک پہنچی؟',
              ]
            : const [
                'I need a plumber',
                'My AC is not cooling',
                'Check my booking status',
                'I want to book a service',
              ]);

    final showCustomerBookingControls = !widget.isWorkerMode &&
        intent != null &&
        const {'book', 'search', 'diagnose'}.contains(intent.intent);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 1. Language Switcher (English / Urdu) + Reset button
        Row(
          children: [
            ...VoiceLocale.values.map((loc) {
              final selected = provider.locale == loc;
              return Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(right: AppSpacing.xs),
                  child: ChoiceChip(
                    label: Center(
                      child: Text(
                        loc == VoiceLocale.english
                            ? 'English (EN)'
                            : 'اردو (Urdu)',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    selected: selected,
                    selectedColor: colors.primary,
                    labelStyle: theme.textTheme.labelMedium?.copyWith(
                      color:
                          selected ? colors.onPrimary : semantic.textPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                    side: BorderSide(
                      color: selected ? colors.primary : semantic.border,
                    ),
                    onSelected: listening || processing
                        ? null
                        : (_) {
                            HapticFeedback.selectionClick();
                            provider.setLocale(loc);
                          },
                  ),
                ),
              );
            }),
            if (provider.messages.isNotEmpty)
              IconButton(
                tooltip: isUrdu ? 'نئی بات شروع کریں' : 'New conversation',
                onPressed: processing
                    ? null
                    : () {
                        _syncedIntentTranscript = null;
                        provider.resetSession(notifyServer: true);
                      },
                icon: const Icon(Icons.refresh_rounded, size: 20),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),

        // 2. Permission Denied Banner (with Open Settings CTA) or Error Banner
        if (permissionDenied) ...[
          Container(
            padding: const EdgeInsets.all(AppSpacing.sm + 4),
            decoration: BoxDecoration(
              color: semantic.warningSurface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: semantic.warning.withValues(alpha: 0.45),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.mic_off_rounded,
                        color: semantic.warning, size: 22),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Microphone Permission Needed',
                            style: theme.textTheme.labelLarge?.copyWith(
                              color: semantic.warning,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            provider.errorMessage ??
                                (isUrdu
                                    ? 'آواز کے لیے مائیکروفون کی اجازت دیں، یا نیچے لکھ کر بات کریں۔'
                                    : 'Allow microphone access in settings to speak, or type below.'),
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: semantic.textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (provider.permissionPermanentlyDenied) ...[
                  const SizedBox(height: AppSpacing.xs + 2),
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: FilledButton.tonalIcon(
                      onPressed: () => provider.openMicrophoneSettings(),
                      icon: const Icon(Icons.settings_rounded, size: 16),
                      label: Text(
                        isUrdu ? 'سیٹنگز کھولیں' : 'Open App Settings',
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
        ] else if (provider.errorMessage != null) ...[
          Container(
            padding: const EdgeInsets.all(AppSpacing.sm + 2),
            decoration: BoxDecoration(
              color: semantic.errorSurface,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Icon(Icons.info_outline_rounded,
                    size: 18, color: semantic.error),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    provider.errorMessage!,
                    style:
                        theme.textTheme.bodySmall?.copyWith(color: semantic.error),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
        ],

        // 3. Large Accessible Mic Hero Card + Speaking/Listening Status & Controls
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: semantic.tealSurface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: colors.primary.withValues(alpha: 0.16)),
          ),
          child: Column(
            children: [
              // Live State Pill (overflow-safe)
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                decoration: BoxDecoration(
                  color: listening
                      ? semantic.errorSurface
                      : provider.isSpeaking
                          ? semantic.successSurface
                          : semantic.surfaceElevated,
                  borderRadius: AppSpacing.borderRadiusPill,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      listening
                          ? Icons.graphic_eq_rounded
                          : provider.isSpeaking
                              ? Icons.volume_up_rounded
                              : processing
                                  ? Icons.hourglass_top_rounded
                                  : Icons.assistant_rounded,
                      size: 15,
                      color: listening
                          ? semantic.error
                          : provider.isSpeaking
                              ? semantic.success
                              : colors.primary,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        listening
                            ? (isUrdu
                                ? 'سن رہا ہے... رکنے کے لیے دبائیں'
                                : 'Listening... Tap to stop')
                            : processing
                                ? (isUrdu
                                    ? 'آپ کی بات سمجھ رہا ہے...'
                                    : 'Understanding your request...')
                                : provider.isSpeaking
                                    ? (isUrdu ? 'بول رہا ہے...' : 'Speaking...')
                                    : (isUrdu
                                        ? 'مائیک دبائیں اور آرام سے بولیں'
                                        : 'Tap the microphone and speak'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: listening
                              ? semantic.error
                              : provider.isSpeaking
                                  ? semantic.success
                                  : colors.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),

              // Big Accessible Mic Button (84px)
              Center(
                child: AnimatedBuilder(
                  animation: _pulseController,
                  builder: (context, child) {
                    final scale = listening
                        ? 1.0 + (_pulseController.value * 0.12)
                        : 1.0;
                    return Transform.scale(scale: scale, child: child);
                  },
                  child: Material(
                    color: listening
                        ? semantic.error
                        : processing
                            ? colors.primaryContainer
                            : colors.primary,
                    shape: const CircleBorder(),
                    elevation: listening ? 8 : 4,
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: processing
                          ? null
                          : () {
                              HapticFeedback.mediumImpact();
                              if (listening) {
                                provider.stopListeningAndParse();
                              } else {
                                provider.startListening();
                              }
                            },
                      child: SizedBox(
                        width: 84,
                        height: 84,
                        child: Center(
                          child: processing
                              ? CircularProgressIndicator(
                                  color: colors.onPrimaryContainer,
                                  strokeWidth: 3,
                                )
                              : Icon(
                                  listening
                                      ? Icons.stop_rounded
                                      : Icons.mic_rounded,
                                  size: 38,
                                  color: colors.onPrimary,
                                ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                listening && provider.liveTranscript.isNotEmpty
                    ? '"${provider.liveTranscript}"'
                    : (provider.messages.isEmpty
                        ? provider.locale.sampleHint
                        : (isUrdu
                            ? 'مزید بات کرنے کے لیے دوبارہ مائیک دبائیں'
                            : 'Tap the mic again to continue the conversation')),
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: listening && provider.liveTranscript.isNotEmpty
                      ? semantic.textPrimary
                      : semantic.textSecondary,
                  fontStyle: listening && provider.liveTranscript.isNotEmpty
                      ? FontStyle.italic
                      : FontStyle.normal,
                ),
              ),

              // Audio Quick Controls: Stop Listening / Repeat Last / Stop Speaking
              if (listening ||
                  provider.lastAssistantReply.isNotEmpty ||
                  provider.isSpeaking) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  alignment: WrapAlignment.center,
                  children: [
                    if (listening)
                      OutlinedButton.icon(
                        onPressed: () => provider.stopListeningOnly(),
                        icon: const Icon(Icons.close_rounded, size: 16),
                        label: Text(isUrdu ? 'روکیں' : 'Stop Listening'),
                        style: OutlinedButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                        ),
                      ),
                    if (provider.lastAssistantReply.isNotEmpty &&
                        !provider.isSpeaking)
                      OutlinedButton.icon(
                        onPressed: () => provider.repeatLastResponse(),
                        icon: const Icon(Icons.replay_rounded, size: 16),
                        label: Text(isUrdu ? 'دوبارہ سنیں' : 'Repeat Reply'),
                        style: OutlinedButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                        ),
                      ),
                    if (provider.isSpeaking)
                      FilledButton.tonalIcon(
                        onPressed: () => provider.stopSpeaking(),
                        icon: const Icon(Icons.volume_off_rounded, size: 16),
                        label: Text(isUrdu ? 'آواز بند کریں' : 'Stop Speaking'),
                        style: FilledButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                        ),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.sm),

        // 3b. Always-Visible Typing Input Bar (immediately reachable right below Mic)
        Row(
          children: [
            Expanded(
              child: TextField(
                key: const ValueKey('voice_manual_input'),
                controller: _manualController,
                enabled: !processing,
                textInputAction: TextInputAction.send,
                onSubmitted: (val) => _submitText(provider, val),
                decoration: InputDecoration(
                  hintText: widget.isWorkerMode
                      ? (isUrdu
                          ? 'یا لکھیں: آنے والے کام بتاؤ / دستیابی بدلو'
                          : 'Or type: Check my schedule or update availability')
                      : (isUrdu
                          ? 'یا لکھیں: مجھے G-10 میں الیکٹریشن چاہیے'
                          : 'Or type: Electrician in G-10 tomorrow at 11am'),
                  isDense: true,
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            IconButton.filled(
              tooltip: isUrdu ? 'بھیجیں' : 'Send message',
              onPressed: processing
                  ? null
                  : () => _submitText(provider, _manualController.text),
              icon: const Icon(Icons.auto_awesome_rounded),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),

        // 4. Low-Confidence Notice (preserved for existing test & clarity)
        if (intent != null && intent.lowConfidence) ...[
          Container(
            padding: const EdgeInsets.all(AppSpacing.sm + 2),
            decoration: BoxDecoration(
              color: semantic.warningSurface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: semantic.warning.withValues(alpha: 0.4),
              ),
            ),
            child: Row(
              children: [
                Icon(Icons.warning_amber_rounded,
                    size: 19, color: semantic.warning),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Low Confidence (${(intent.confidence * 100).round()}%) — ${isUrdu ? 'براہ کرم تفصیل چیک کریں یا دوبارہ بولیں' : 'Please review or speak again'}',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: semantic.warning,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
        ],

        // 5. Multi-Turn Conversation History Bubbles
        if (provider.messages.isNotEmpty) ...[
          Container(
            constraints: const BoxConstraints(maxHeight: 220),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: semantic.surfaceSubtle,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: semantic.border),
            ),
            child: ListView.separated(
              shrinkWrap: true,
              itemCount: provider.messages.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (_, idx) {
                final msg = provider.messages[idx];
                return Align(
                  alignment: msg.isUser
                      ? AlignmentDirectional.centerEnd
                      : AlignmentDirectional.centerStart,
                  child: Container(
                    constraints: const BoxConstraints(maxWidth: 290),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 9,
                    ),
                    decoration: BoxDecoration(
                      color: msg.isUser
                          ? colors.primary
                          : semantic.surfaceElevated,
                      borderRadius: BorderRadius.circular(14),
                      border: msg.isUser
                          ? null
                          : Border.all(color: semantic.border),
                    ),
                    child: Text(
                      msg.text,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: msg.isUser
                            ? colors.onPrimary
                            : semantic.textPrimary,
                        height: 1.55,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
        ],

        // 6. Explicit Confirmation Card (Booking Create / Cancel / Worker Availability)
        if (provider.pendingAction != null) ...[
          _PendingConfirmationCard(
            action: provider.pendingAction!,
            isUrdu: isUrdu,
            isLoading: provider.isConfirmingAction,
            onConfirm: () =>
                _handlePendingConfirmation(provider, confirm: true),
            onCancel: () =>
                _handlePendingConfirmation(provider, confirm: false),
          ),
          const SizedBox(height: AppSpacing.sm),
        ],

        // 7. Quick-Reply Suggestion Chips (or Starter Examples on first turn)
        if ((provider.quickReplies.isNotEmpty || provider.messages.isEmpty) &&
            !processing) ...[
          Text(
            provider.messages.isEmpty
                ? (isUrdu ? 'مثال کے طور پر دبائیں:' : 'Try saying or tapping:')
                : (isUrdu ? 'فوری جواب:' : 'Quick replies:'),
            style: theme.textTheme.labelMedium?.copyWith(
              color: semantic.textSecondary,
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: (provider.quickReplies.isNotEmpty
                    ? provider.quickReplies
                    : starterPrompts)
                .map((chipText) {
              return ActionChip(
                label: Text(chipText),
                backgroundColor: semantic.surfaceElevated,
                side: BorderSide(color: colors.primary.withValues(alpha: 0.25)),
                onPressed: () {
                  HapticFeedback.selectionClick();
                  _submitText(provider, chipText);
                },
              );
            }).toList(),
          ),
          const SizedBox(height: AppSpacing.sm),
        ],

        // 8. Real DB Bookings Returned by Agent (Status / Worker Schedule)
        if (provider.bookings.isNotEmpty) ...[
          for (final b in provider.bookings.take(2)) ...[
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: semantic.surfaceElevated,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: semantic.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          widget.isWorkerMode ? b.customerName : b.workerName,
                          style: theme.textTheme.titleSmall,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      StatusPill(status: b.status),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${b.category?.label ?? 'Service'} · ${b.address}',
                    style: theme.textTheme.bodySmall,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (!widget.isWorkerMode &&
                      b.startCode != null &&
                      b.startCode!.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      isUrdu
                          ? 'اسٹارٹ کوڈ: ${b.startCode}'
                          : 'Start Code: ${b.startCode}',
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: colors.primary,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 6),
          ],
          const SizedBox(height: AppSpacing.xs),
        ],

        // 9. Real DB Workers Returned by Agent (Customer Search / Booking)
        if (!widget.isWorkerMode && provider.workers.isNotEmpty) ...[
          Text(
            isUrdu ? 'دستیاب تصدیق شدہ کاریگر:' : 'Verified Kaarigars Found:',
            style: theme.textTheme.labelMedium,
          ),
          const SizedBox(height: 6),
          for (final w in provider.workers.take(3)) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: semantic.surfaceElevated,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: semantic.border),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                w.name,
                                style: theme.textTheme.titleSmall,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (w.isVerified) ...[
                              const SizedBox(width: 4),
                              const VerifiedBadge(compact: true),
                            ],
                          ],
                        ),
                        Text(
                          '${w.area} · PKR ${_rateFormat.format(w.rate)} · ★ ${w.avgRating.toStringAsFixed(1)}',
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  FilledButton(
                    onPressed: () => _confirmAction(
                      provider,
                      VoiceAssistantActionType.bookSpecificWorker,
                      workerId: w.id,
                    ),
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      minimumSize: const Size(0, 34),
                    ),
                    child: Text(isUrdu ? 'بک کریں' : 'Book'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 6),
          ],
          const SizedBox(height: AppSpacing.xs),
        ],

        // 10. Context-Aware UI Action Buttons (AI Diagnosis / Bookings / Worker Jobs)
        if (provider.uiAction?.type == 'open_diagnosis' &&
            !widget.isWorkerMode) ...[
          AppButton(
            label: isUrdu ? 'AI تشخیص کھولیں' : 'Open AI Diagnosis',
            icon: Icons.medical_services_outlined,
            variant: AppButtonVariant.secondary,
            onPressed: () {
              Navigator.of(context).pop(
                VoiceAssistantOutcome(
                  action: VoiceAssistantActionType.openDiagnosis,
                  intent: provider.intent,
                  diagnosisText: provider.uiAction?.initialText ??
                      provider.intent?.description ??
                      provider.liveTranscript,
                ),
              );
            },
          ),
          const SizedBox(height: AppSpacing.sm),
        ] else if (provider.uiAction?.type == 'open_bookings' &&
            !widget.isWorkerMode) ...[
          AppButton(
            label: isUrdu ? 'میری بکنگز دیکھیں' : 'View My Bookings',
            icon: Icons.calendar_month_rounded,
            onPressed: () {
              Navigator.of(context).pop(
                VoiceAssistantOutcome(
                  action: VoiceAssistantActionType.openBookings,
                  intent: provider.intent,
                ),
              );
            },
          ),
          const SizedBox(height: AppSpacing.sm),
        ] else if (provider.uiAction?.type == 'open_worker_jobs' &&
            widget.isWorkerMode) ...[
          AppButton(
            label: isUrdu ? 'میرے کام کھولیں' : 'Open My Jobs',
            icon: Icons.work_rounded,
            onPressed: () {
              Navigator.of(context).pop(
                VoiceAssistantOutcome(
                  action: VoiceAssistantActionType.openWorkerJobs,
                  intent: provider.intent,
                ),
              );
            },
          ),
          const SizedBox(height: AppSpacing.sm),
        ],

        // 11. Editable Customer Booking Summary & Pre-fill Controls (when booking/searching)
        if (showCustomerBookingControls) ...[
          Divider(color: semantic.border, height: 1),
          const SizedBox(height: AppSpacing.sm),
          Text(
            isUrdu ? 'سروس منتخب کریں' : 'Service Category',
            style: theme.textTheme.labelMedium,
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: ServiceCategory.values.map((cat) {
              final selected = intent.category == cat;
              return ChoiceChip(
                avatar: Icon(
                  cat.icon,
                  size: 15,
                  color: selected ? colors.onPrimary : colors.primary,
                ),
                label: Text(isUrdu ? cat.urduLabel : cat.label),
                selected: selected,
                selectedColor: colors.primary,
                labelStyle: theme.textTheme.labelSmall?.copyWith(
                  color: selected ? colors.onPrimary : semantic.textPrimary,
                  fontWeight: FontWeight.w600,
                ),
                onSelected: (_) => provider.updateIntent(
                  category: selected ? null : cat,
                  clearCategory: selected,
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: AppSpacing.xs + 2),
          Text(
            isUrdu ? 'علاقہ (اسلام آباد / راولپنڈی)' : 'Area (Islamabad / Rawalpindi)',
            style: theme.textTheme.labelMedium,
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final area in AppConstants.serviceAreas)
                ChoiceChip(
                  label: Text(area),
                  selected: intent.area?.toLowerCase() == area.toLowerCase(),
                  selectedColor: colors.primary,
                  labelStyle: theme.textTheme.labelSmall?.copyWith(
                    color: intent.area?.toLowerCase() == area.toLowerCase()
                        ? colors.onPrimary
                        : semantic.textPrimary,
                  ),
                  onSelected: (isSelected) => provider.updateIntent(
                    area: isSelected ? area : null,
                    clearArea: !isSelected,
                  ),
                ),
            ],
          ),
          if (intent.scheduledDate != null) ...[
            const SizedBox(height: AppSpacing.xs + 2),
            Row(
              children: [
                Icon(Icons.schedule_rounded, size: 16, color: colors.primary),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    '${isUrdu ? 'وقت:' : 'Preferred time:'} ${_dateFormat.format(intent.scheduledDate!)}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: semantic.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () => provider.updateIntent(clearDate: true),
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                  ),
                  child: Text(isUrdu ? 'ہٹائیں' : 'Clear'),
                ),
              ],
            ),
          ],
          const SizedBox(height: AppSpacing.xs + 2),
          AppTextField(
            label: isUrdu ? 'کام کی تفصیل' : 'Work Description',
            hint: isUrdu ? 'مسئلہ لکھیں' : 'Describe the job needed',
            controller: _descriptionController,
            maxLines: 2,
          ),
          const SizedBox(height: AppSpacing.sm),
          AppButton(
            label: isUrdu
                ? 'تصدیق شدہ کاریگر دیکھیں'
                : 'Show Matching Kaarigars',
            icon: Icons.search_rounded,
            onPressed: () => _confirmAction(
              provider,
              VoiceAssistantActionType.searchAndPrefill,
            ),
          ),
          const SizedBox(height: AppSpacing.xs + 2),
          AppButton(
            label: 'Pre-fill Booking',
            icon: Icons.calendar_month_rounded,
            variant: AppButtonVariant.secondary,
            size: AppButtonSize.medium,
            onPressed: intent.category == null
                ? null
                : () => _confirmAction(
                      provider,
                      VoiceAssistantActionType.quickBook,
                    ),
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
      ],
    );
  }
}

class _PendingConfirmationCard extends StatelessWidget {
  const _PendingConfirmationCard({
    required this.action,
    required this.isUrdu,
    required this.isLoading,
    required this.onConfirm,
    required this.onCancel,
  });

  final VoicePendingAction action;
  final bool isUrdu;
  final bool isLoading;
  final VoidCallback onConfirm;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final semantic = context.semanticColors;
    final isDestructive = action.type == 'cancel_booking';

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: isDestructive ? semantic.errorSurface : semantic.tealSurface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: (isDestructive ? semantic.error : colors.primary)
              .withValues(alpha: 0.35),
          width: 1.4,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                isDestructive
                    ? Icons.warning_amber_rounded
                    : Icons.verified_rounded,
                color: isDestructive ? semantic.error : colors.primary,
                size: 22,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  action.title(isUrdu),
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          if (action.summary(isUrdu).isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              action.summary(isUrdu),
              style: theme.textTheme.bodySmall?.copyWith(
                color: semantic.textPrimary,
                height: 1.5,
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.sm + 2),
          Row(
            children: [
              Expanded(
                child: AppButton(
                  label: action.cancelLabel(isUrdu),
                  variant: AppButtonVariant.outline,
                  size: AppButtonSize.medium,
                  onPressed: isLoading ? null : onCancel,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: AppButton(
                  label: action.confirmLabel(isUrdu),
                  variant: isDestructive
                      ? AppButtonVariant.danger
                      : AppButtonVariant.primary,
                  size: AppButtonSize.medium,
                  isLoading: isLoading,
                  onPressed: isLoading ? null : onConfirm,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
