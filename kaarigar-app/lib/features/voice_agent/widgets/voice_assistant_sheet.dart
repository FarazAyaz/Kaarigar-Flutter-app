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
}

class VoiceAssistantOutcome {
  const VoiceAssistantOutcome({
    required this.action,
    required this.intent,
  });

  final VoiceAssistantActionType action;
  final VoiceBookingIntent intent;
}

class VoiceAssistantSheetContent extends StatefulWidget {
  const VoiceAssistantSheetContent({super.key});

  @override
  State<VoiceAssistantSheetContent> createState() =>
      _VoiceAssistantSheetContentState();
}

class _VoiceAssistantSheetContentState extends State<VoiceAssistantSheetContent>
    with SingleTickerProviderStateMixin {
  final _manualController = TextEditingController();
  final _descriptionController = TextEditingController();
  late final AnimationController _pulseController;
  String? _syncedIntentTranscript;

  static final _dateFormat = DateFormat('EEE, dd MMM · hh:mm a');

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    );
  }

  void _syncPulseAnimation(bool listening) {
    if (listening && !_pulseController.isAnimating) {
      _pulseController.repeat(reverse: true);
    } else if (!listening && _pulseController.isAnimating) {
      _pulseController.stop();
      _pulseController.reset();
    }
  }

  @override
  void dispose() {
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

  Future<void> _confirmAction(
    VoiceAgentProvider provider,
    VoiceAssistantActionType action,
  ) async {
    final current = provider.intent;
    if (current == null) return;

    final updated = current.copyWith(
      description: _descriptionController.text.trim().isNotEmpty
          ? _descriptionController.text.trim()
          : current.description,
    );
    provider.setActivePrefill(updated.toBookingPrefill());

    // Speak short voice confirmation via TTS.
    final confirmationMsg = provider.locale == VoiceLocale.urdu
        ? (action == VoiceAssistantActionType.quickBook
            ? 'تفصیلات بکنگ فارم میں بھر دی گئی ہیں۔'
            : 'تلاش کے نتائج اور بکنگ کی تفصیلات تیار ہیں۔')
        : (action == VoiceAssistantActionType.quickBook
            ? 'Opening a pre-filled booking form for you now.'
            : 'Showing matching verified Kaarigars with your booking details ready.');
    provider.speakConfirmation(confirmationMsg);

    if (!mounted) return;
    Navigator.of(context).pop(
      VoiceAssistantOutcome(action: action, intent: updated),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final semantic = context.semanticColors;
    final provider = context.watch<VoiceAgentProvider>();
    final stage = provider.stage;
    final intent = provider.intent;
    _syncPulseAnimation(provider.isListening);

    if (intent != null) {
      _syncDescriptionController(intent);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Locale switcher: English / Urdu
        Row(
          children: VoiceLocale.values.map((loc) {
            final selected = provider.locale == loc;
            return Expanded(
              child: Padding(
                padding: EdgeInsets.only(
                  right: loc == VoiceLocale.english ? AppSpacing.xs : 0,
                ),
                child: ChoiceChip(
                  label: Center(
                    child: Text(
                      loc == VoiceLocale.english ? 'English (EN)' : 'اردو (Urdu)',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  selected: selected,
                  selectedColor: colors.primary,
                  labelStyle: theme.textTheme.labelMedium?.copyWith(
                    color: selected ? colors.onPrimary : semantic.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                  side: BorderSide(
                    color: selected ? colors.primary : semantic.border,
                  ),
                  onSelected: provider.isListening || provider.isProcessing
                      ? null
                      : (_) {
                          HapticFeedback.selectionClick();
                          provider.setLocale(loc);
                        },
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: AppSpacing.md),

        if (stage == VoiceAgentStage.review && intent != null)
          _buildReviewSection(context, provider, intent)
        else
          _buildCaptureSection(context, provider),
      ],
    );
  }

  Widget _buildCaptureSection(
    BuildContext context,
    VoiceAgentProvider provider,
  ) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final semantic = context.semanticColors;
    final stage = provider.stage;
    final listening = stage == VoiceAgentStage.listening;
    final processing = stage == VoiceAgentStage.processing;
    final permissionDenied = stage == VoiceAgentStage.permissionDenied;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (permissionDenied) ...[
          Container(
            padding: const EdgeInsets.all(AppSpacing.sm + 2),
            decoration: BoxDecoration(
              color: semantic.warningSurface,
              borderRadius: AppSpacing.borderRadiusMd,
              border: Border.all(
                color: semantic.warning.withValues(alpha: 0.4),
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.mic_off_rounded, color: semantic.warning, size: 22),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Microphone Permission Needed',
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: semantic.warning,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        provider.errorMessage ??
                            'Allow microphone access in settings to use voice booking, or type your request below.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: semantic.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
        ] else if (provider.errorMessage != null) ...[
          Container(
            padding: const EdgeInsets.all(AppSpacing.sm),
            decoration: BoxDecoration(
              color: semantic.errorSurface,
              borderRadius: AppSpacing.borderRadiusMd,
            ),
            child: Text(
              provider.errorMessage!,
              style: theme.textTheme.bodySmall?.copyWith(color: semantic.error),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
        ],

        // Animated Mic Button
        Center(
          child: AnimatedBuilder(
            animation: _pulseController,
            builder: (context, child) {
              final scale =
                  listening ? 1.0 + (_pulseController.value * 0.14) : 1.0;
              return Transform.scale(scale: scale, child: child);
            },
            child: Material(
              color: listening
                  ? semantic.error
                  : processing
                      ? colors.primaryContainer
                      : colors.primary,
              shape: const CircleBorder(),
              elevation: listening ? 8 : 3,
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: processing
                    ? null
                    : () {
                        HapticFeedback.lightImpact();
                        if (listening) {
                          provider.stopListeningAndParse();
                        } else {
                          provider.startListening();
                        }
                      },
                child: SizedBox(
                  width: 82,
                  height: 82,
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
                            size: 36,
                            color: colors.onPrimary,
                          ),
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          listening
              ? 'Listening... Tap stop when finished'
              : processing
                  ? 'Understanding your request...'
                  : 'Tap the microphone and speak',
          textAlign: TextAlign.center,
          style: theme.textTheme.titleSmall,
        ),
        const SizedBox(height: 4),
        Text(
          provider.liveTranscript.isNotEmpty
              ? '"${provider.liveTranscript}"'
              : provider.locale.sampleHint,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall?.copyWith(
            color: provider.liveTranscript.isNotEmpty
                ? semantic.textPrimary
                : semantic.textMuted,
            fontStyle: provider.liveTranscript.isNotEmpty
                ? FontStyle.italic
                : FontStyle.normal,
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        Divider(color: semantic.border, height: 1),
        const SizedBox(height: AppSpacing.md),

        // Fallback typed input (especially helpful on permission denial or quiet environments)
        Text(
          'Or type what you need',
          style: theme.textTheme.labelMedium?.copyWith(
            color: semantic.textSecondary,
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _manualController,
                enabled: !processing,
                textInputAction: TextInputAction.send,
                onSubmitted: (val) {
                  if (val.trim().isNotEmpty) {
                    provider.parseTranscript(val);
                  }
                },
                decoration: InputDecoration(
                  hintText: provider.locale == VoiceLocale.urdu
                      ? 'مثلاً: کل G-10 میں الیکٹریشن چاہیے'
                      : 'e.g. Electrician in G-10 tomorrow at 11am',
                  isDense: true,
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            IconButton.filled(
              tooltip: 'Parse request',
              onPressed: processing
                  ? null
                  : () {
                      final text = _manualController.text.trim();
                      if (text.isNotEmpty) {
                        provider.parseTranscript(text);
                      }
                    },
              icon: const Icon(Icons.auto_awesome_rounded),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildReviewSection(
    BuildContext context,
    VoiceAgentProvider provider,
    VoiceBookingIntent intent,
  ) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final semantic = context.semanticColors;
    final confidencePct = (intent.confidence * 100).round();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Low-confidence warning OR High-confidence confirmation banner
        Container(
          padding: const EdgeInsets.all(AppSpacing.sm + 2),
          decoration: BoxDecoration(
            color: intent.lowConfidence
                ? semantic.warningSurface
                : semantic.successSurface,
            borderRadius: AppSpacing.borderRadiusMd,
            border: Border.all(
              color: (intent.lowConfidence
                      ? semantic.warning
                      : semantic.success)
                  .withValues(alpha: 0.4),
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                intent.lowConfidence
                    ? Icons.warning_amber_rounded
                    : Icons.check_circle_outline_rounded,
                size: 20,
                color: intent.lowConfidence
                    ? semantic.warning
                    : semantic.success,
              ),
              const SizedBox(width: AppSpacing.xs + 2),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      intent.lowConfidence
                          ? 'Low Confidence ($confidencePct%) — Please Review'
                          : 'Understood ($confidencePct% confidence)',
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: intent.lowConfidence
                            ? semantic.warning
                            : semantic.success,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      intent.replyText,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: semantic.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Replay voice confirmation',
                visualDensity: VisualDensity.compact,
                onPressed: () => provider.speakConfirmation(intent.replyText),
                icon: Icon(
                  provider.isSpeaking
                      ? Icons.volume_up_rounded
                      : Icons.volume_up_outlined,
                  size: 20,
                  color: colors.primary,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),

        // Category selector (editable)
        Text('Service Category', style: theme.textTheme.labelMedium),
        const SizedBox(height: AppSpacing.xs),
        Wrap(
          spacing: AppSpacing.xs,
          runSpacing: AppSpacing.xs,
          children: ServiceCategory.values.map((cat) {
            final selected = intent.category == cat;
            return ChoiceChip(
              avatar: Icon(
                cat.icon,
                size: 16,
                color: selected ? colors.onPrimary : colors.primary,
              ),
              label: Text(cat.label),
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
        const SizedBox(height: AppSpacing.sm),

        // Area chips (editable)
        Text('Area (Islamabad / Rawalpindi)', style: theme.textTheme.labelMedium),
        const SizedBox(height: AppSpacing.xs),
        Wrap(
          spacing: AppSpacing.xs,
          runSpacing: AppSpacing.xs,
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
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              Icon(Icons.schedule_rounded, size: 16, color: colors.primary),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Preferred time: ${_dateFormat.format(intent.scheduledDate!)}',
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
                child: const Text('Clear'),
              ),
            ],
          ),
        ],
        const SizedBox(height: AppSpacing.sm),
        AppTextField(
          label: 'Work Description',
          hint: 'Describe the job needed',
          controller: _descriptionController,
          maxLines: 2,
        ),
        const SizedBox(height: AppSpacing.md),

        AppButton(
          label: 'Show Matching Kaarigars',
          icon: Icons.search_rounded,
          onPressed: () => _confirmAction(
            provider,
            VoiceAssistantActionType.searchAndPrefill,
          ),
        ),
        const SizedBox(height: AppSpacing.xs + 2),
        Row(
          children: [
            Expanded(
              child: AppButton(
                label: 'Pre-fill Booking',
                icon: Icons.calendar_month_rounded,
                variant: AppButtonVariant.secondary,
                size: AppButtonSize.medium,
                onPressed: () => _confirmAction(
                  provider,
                  VoiceAssistantActionType.quickBook,
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            Expanded(
              child: AppButton(
                label: 'Speak Again',
                icon: Icons.mic_rounded,
                variant: AppButtonVariant.outline,
                size: AppButtonSize.medium,
                onPressed: () {
                  _syncedIntentTranscript = null;
                  provider.resetSession();
                },
              ),
            ),
          ],
        ),
      ],
    );
  }
}
