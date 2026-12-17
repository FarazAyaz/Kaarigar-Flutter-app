import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:provider/provider.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/localization/locale_provider.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/widgets.dart';
import '../../auth/providers/auth_provider.dart';
import '../../customer/models/public_worker_model.dart';
import '../models/voice_intent_model.dart';
import '../providers/voice_agent_provider.dart';
import '../widgets/voice_assistant_sheet.dart';

/// Full-screen conversational AI Marketplace Assistant for Customers & Workers.
///
/// Reuses [VoiceAgentProvider] and the existing `/agent/parse`, `/agent/confirm`,
/// and `/agent/reset` backend endpoints so typing and voice share one unified
/// session, role guard, confirmation flow, and real PostgreSQL data source.
class MarketplaceAssistantScreen extends StatefulWidget {
  const MarketplaceAssistantScreen({
    super.key,
    this.isWorkerMode,
  });

  final bool? isWorkerMode;

  @override
  State<MarketplaceAssistantScreen> createState() =>
      _MarketplaceAssistantScreenState();
}

class _MarketplaceAssistantScreenState
    extends State<MarketplaceAssistantScreen> {
  final TextEditingController _inputCtrl = TextEditingController();
  final ScrollController _scrollCtrl = ScrollController();

  VoiceAgentProvider? _providerRef;
  bool _autoSpeakReplies = false;
  int _lastRenderedMsgCount = 0;

  static final _rateFmt = NumberFormat('#,##0', 'en_US');
  static final _timeFmt = DateFormat('hh:mm a');
  static final _urduScriptRegex = RegExp(r'[\u0600-\u06FF]');

  bool _resolveWorkerMode(BuildContext context) {
    if (widget.isWorkerMode != null) return widget.isWorkerMode!;
    try {
      return context.read<AuthProvider>().role == UserRole.worker;
    } catch (_) {
      return false;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_providerRef == null) {
      final voice = context.read<VoiceAgentProvider>();
      final loc = context.read<LocaleProvider>();
      _providerRef = voice;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        voice.setLocale(loc.isUrdu ? VoiceLocale.urdu : VoiceLocale.english);
      });
    }
  }

  @override
  void dispose() {
    _providerRef?.stopActiveAudio();
    _inputCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _scrollToBottomSoon() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollCtrl.hasClients) return;
      _scrollCtrl.animateTo(
        _scrollCtrl.position.maxScrollExtent + 180,
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOutCubic,
      );
    });
  }

  Future<void> _sendTypedMessage(
    VoiceAgentProvider provider,
    String rawText,
  ) async {
    final text = rawText.trim();
    if (text.isEmpty || provider.isProcessing) return;
    _inputCtrl.clear();
    FocusScope.of(context).unfocus();
    HapticFeedback.lightImpact();
    _scrollToBottomSoon();
    await provider.parseTranscript(text, speakReply: _autoSpeakReplies);
    _scrollToBottomSoon();
  }

  Future<void> _toggleMic(VoiceAgentProvider provider) async {
    HapticFeedback.mediumImpact();
    if (provider.isListening) {
      await provider.stopListeningAndParse();
    } else {
      FocusScope.of(context).unfocus();
      await provider.startListening();
    }
    _scrollToBottomSoon();
  }

  Future<void> _handleConfirmation(
    VoiceAgentProvider provider, {
    required bool confirm,
  }) async {
    HapticFeedback.mediumImpact();
    await provider.confirmPendingAction(confirm: confirm);
    _scrollToBottomSoon();
  }

  List<String> _starterSuggestions({
    required bool isWorker,
    required bool isUrdu,
  }) {
    if (isWorker) {
      return isUrdu
          ? const [
              'میرے آنے والے کام بتاؤ',
              'میری تصدیق اور پروفائل کا اسٹیٹس کیا ہے؟',
              'میری دستیابی (Availability) بدلو',
              'کام مکمل کرنے کا طریقہ بتاؤ',
              'بکنگ اسٹیٹس کا کیا مطلب ہے؟',
            ]
          : const [
              'Show my upcoming bookings',
              'Check my profile & verification status',
              'Help me update my availability',
              'How do I complete a job?',
              'Explain booking statuses',
            ];
    }

    return isUrdu
        ? const [
            'G-10 میں تصدیق شدہ الیکٹریشن دکھاؤ',
            'میرا اے سی ٹھنڈا نہیں کر رہا',
            'اے سی مرمت پر کتنا خرچہ آئے گا؟',
            'میری بکنگ کہاں تک پہنچی؟',
            'بکنگ اسٹیٹس اور اسٹارٹ کوڈ سمجھاؤ',
            'ایپ استعمال کرنے کا طریقہ بتاؤ',
          ]
        : const [
            'Find verified electricians in G-10',
            'My AC is not cooling',
            'Estimate fair price for AC repair',
            'Check my booking status',
            'Explain booking statuses & start code',
            'How do I use Kaarigar?',
          ];
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final sem = context.semanticColors;
    final loc = context.watch<LocaleProvider>();
    final provider = context.watch<VoiceAgentProvider>();
    final isWorker = _resolveWorkerMode(context);
    final isUrdu = provider.locale == VoiceLocale.urdu;

    if (provider.messages.length != _lastRenderedMsgCount) {
      _lastRenderedMsgCount = provider.messages.length;
      _scrollToBottomSoon();
    }

    final latestIntent = provider.intent;
    final starterChips =
        _starterSuggestions(isWorker: isWorker, isUrdu: isUrdu);

    return Scaffold(
      appBar: AppBar(
        leading: const AppBackButton(),
        titleSpacing: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              isWorker
                  ? (isUrdu ? 'کاریگر AI اسسٹنٹ' : 'Worker AI Assistant')
                  : (isUrdu ? 'Kaarigar AI اسسٹنٹ' : 'Kaarigar AI Assistant'),
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            Text(
              isWorker
                  ? (isUrdu
                      ? 'کام، دستیابی اور تصدیق میں مدد'
                      : 'Jobs, availability & verification help')
                  : (isUrdu
                      ? 'کاریگر تلاش، تشخیص، قیمت اور بکنگ مدد'
                      : 'Search, diagnosis, fair price & booking help'),
              style: theme.textTheme.labelSmall?.copyWith(
                color: sem.textSecondary,
              ),
            ),
          ],
        ),
        actions: [
          // Language switch (syncs Assistant + App locale)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: LanguageTogglePill(
              isUrdu: isUrdu,
              onChanged: (ur) {
                loc.setUrdu(ur);
                provider.setLocale(ur ? VoiceLocale.urdu : VoiceLocale.english);
              },
            ),
          ),
          IconButton(
            key: const ValueKey('assistant_autospeak_btn'),
            tooltip: _autoSpeakReplies
                ? (isUrdu ? 'آواز بند کریں' : 'Mute voice replies')
                : (isUrdu ? 'جواب سنیں' : 'Auto-speak replies'),
            onPressed: () {
              if (_autoSpeakReplies) {
                provider.stopSpeaking();
              }
              setState(() => _autoSpeakReplies = !_autoSpeakReplies);
            },
            icon: Icon(
              _autoSpeakReplies
                  ? Icons.volume_up_rounded
                  : Icons.volume_off_outlined,
              size: 20,
            ),
          ),
          IconButton(
            key: const ValueKey('assistant_reset_btn'),
            tooltip: isUrdu ? 'نئی گفتگو' : 'New conversation',
            onPressed: provider.isProcessing
                ? null
                : () => provider.resetSession(notifyServer: true),
            icon: const Icon(Icons.refresh_rounded, size: 20),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Honest AI / Grounded Mode Strip
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(
                color: sem.surfaceSubtle,
                border: Border(bottom: BorderSide(color: sem.border)),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.verified_outlined,
                    size: 15,
                    color: colors.primary,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      latestIntent == null || latestIntent.source == 'fallback'
                          ? (isUrdu
                              ? 'براہ راست Kaarigar ڈیٹا بیس سے منسلک (رول بیسڈ اسسٹنٹ — کوئی فرضی معلومات نہیں)'
                              : 'Connected to live Kaarigar database (rule-based mode — no live LLM key set)')
                          : (isUrdu
                              ? 'لائیو AI + تصدیق شدہ Kaarigar ڈیٹا بیس سے منسلک'
                              : 'Connected to live AI + verified Kaarigar database'),
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: sem.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Main Chat Scroll Area
            Expanded(
              child: ListView(
                controller: _scrollCtrl,
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.screenPadding,
                  AppSpacing.md,
                  AppSpacing.screenPadding,
                  AppSpacing.lg,
                ),
                children: [
                  if (provider.messages.isEmpty && !provider.isProcessing)
                    _buildWelcomeCard(
                      context,
                      provider: provider,
                      isWorker: isWorker,
                      isUrdu: isUrdu,
                      starterChips: starterChips,
                    ),

                  // Conversation History Bubbles
                  for (final msg in provider.messages)
                    _buildMessageBubble(
                      context,
                      msg: msg,
                      provider: provider,
                      defaultUrdu: isUrdu,
                    ),

                  // Typing / Loading Indicator
                  if (provider.isProcessing)
                    _buildTypingIndicator(context, isUrdu: isUrdu),

                  // Error + Retry Banner
                  if (provider.errorMessage != null && !provider.isProcessing)
                    _buildErrorBanner(context, provider, isUrdu: isUrdu),

                  // Grounded Inline Marketplace Cards for latest turn
                  if (!provider.isProcessing) ...[
                    if (provider.pendingAction != null)
                      _buildPendingConfirmationCard(
                        context,
                        provider,
                        provider.pendingAction!,
                        isUrdu: isUrdu,
                      ),
                    if (latestIntent?.diagnosis != null && !isWorker)
                      _buildInlineDiagnosisCard(
                        context,
                        latestIntent!.diagnosis!,
                        isUrdu: isUrdu,
                      ),
                    if (latestIntent?.priceEstimate != null && !isWorker)
                      _buildInlinePriceCard(
                        context,
                        latestIntent!.priceEstimate!,
                        isUrdu: isUrdu,
                      ),
                    if (provider.workers.isNotEmpty && !isWorker)
                      _buildWorkersSection(
                        context,
                        provider,
                        provider.workers,
                        isUrdu: isUrdu,
                      ),
                    if (provider.bookings.isNotEmpty)
                      _buildBookingsSection(
                        context,
                        provider.bookings,
                        isWorker: isWorker,
                        isUrdu: isUrdu,
                      ),
                    if (latestIntent?.workerProfileSummary != null && isWorker)
                      _buildWorkerProfileCard(
                        context,
                        latestIntent!.workerProfileSummary!,
                        isUrdu: isUrdu,
                      ),
                  ],
                ],
              ),
            ),

            // Live Voice Listening Bar (when mic is active)
            if (provider.isListening)
              Container(
                key: const ValueKey('assistant_listening_bar'),
                width: double.infinity,
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: sem.errorSurface,
                  border: Border(
                    top: BorderSide(color: sem.error.withValues(alpha: 0.35)),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(Icons.mic_rounded, color: sem.error, size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        provider.liveTranscript.trim().isNotEmpty
                            ? provider.liveTranscript
                            : (isUrdu
                                ? 'سن رہے ہیں... اردو یا انگلش میں بولیں'
                                : 'Listening... speak in Urdu or English'),
                        textDirection: isUrdu
                            ? TextDirection.rtl
                            : TextDirection.ltr,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: sem.error,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: provider.stopListeningOnly,
                      child: Text(isUrdu ? 'روکیں' : 'Cancel'),
                    ),
                    FilledButton(
                      onPressed: provider.stopListeningAndParse,
                      style: FilledButton.styleFrom(backgroundColor: sem.error),
                      child: Text(isUrdu ? 'بھیجیں' : 'Send'),
                    ),
                  ],
                ),
              ),

            // Quick-Reply Suggestions Strip
            if (provider.quickReplies.isNotEmpty && !provider.isListening)
              Container(
                key: const ValueKey('assistant_quick_replies'),
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
                decoration: BoxDecoration(
                  color: sem.surfaceElevated,
                  border: Border(top: BorderSide(color: sem.border)),
                ),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final chip in provider.quickReplies)
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ActionChip(
                            label: Text(
                              chip,
                              textDirection: _urduScriptRegex.hasMatch(chip)
                                  ? TextDirection.rtl
                                  : TextDirection.ltr,
                              style: theme.textTheme.labelSmall?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            onPressed: provider.isProcessing
                                ? null
                                : () => _sendTypedMessage(provider, chip),
                          ),
                        ),
                    ],
                  ),
                ),
              ),

            // Text + Voice Input Composer
            _buildComposer(context, provider, isUrdu: isUrdu),
          ],
        ),
      ),
    );
  }

  Widget _buildWelcomeCard(
    BuildContext context, {
    required VoiceAgentProvider provider,
    required bool isWorker,
    required bool isUrdu,
    required List<String> starterChips,
  }) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final sem = context.semanticColors;

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: AppCard(
        key: const ValueKey('assistant_welcome_card'),
        borderRadius: 20,
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Directionality(
          textDirection: isUrdu ? TextDirection.rtl : TextDirection.ltr,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: sem.tealSurface,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      Icons.smart_toy_outlined,
                      color: colors.primary,
                      size: 23,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      isWorker
                          ? (isUrdu
                              ? 'السلام علیکم! میں آپ کا کاریگر اسسٹنٹ ہوں۔'
                              : 'Salam! I am your Kaarigar Worker Assistant.')
                          : (isUrdu
                              ? 'السلام علیکم! میں آپ کی کیا مدد کر سکتا ہوں؟'
                              : 'Salam! How can I help you today?'),
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                isWorker
                    ? (isUrdu
                        ? 'آپ اردو، رومن اردو یا انگلش میں لکھ کر یا بول کر اپنے آنے والے کام، دستیابی، پروفائل اور شناختی تصدیق کے بارے میں پوچھ سکتے ہیں۔'
                        : 'Type or speak in Urdu, Roman Urdu, or English to check your jobs, manage availability, or review your verification status.')
                    : (isUrdu
                        ? 'آپ اردو، رومن اردو یا انگلش میں لکھ کر یا بول کر تصدیق شدہ کاریگر تلاش کر سکتے ہیں، خرابی کی تشخیص، متوقع قیمت (PKR) اور بکنگ کا حال پوچھ سکتے ہیں۔'
                        : 'Type or speak in Urdu, Roman Urdu, or English to find verified workers, understand a problem, get a fair PKR estimate, or manage your bookings.'),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: sem.textSecondary,
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final s in starterChips)
                    ActionChip(
                      label: Text(s, style: theme.textTheme.labelSmall),
                      onPressed: () => _sendTypedMessage(provider, s),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMessageBubble(
    BuildContext context, {
    required VoiceChatMessage msg,
    required VoiceAgentProvider provider,
    required bool defaultUrdu,
  }) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final sem = context.semanticColors;
    final isUser = msg.isUser;
    final isRtl = _urduScriptRegex.hasMatch(msg.text);

    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.82,
        ),
        child: Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
          decoration: BoxDecoration(
            color: isUser ? colors.primary : sem.surfaceElevated,
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(18),
              topRight: const Radius.circular(18),
              bottomLeft: Radius.circular(isUser ? 18 : 4),
              bottomRight: Radius.circular(isUser ? 4 : 18),
            ),
            border: isUser ? null : Border.all(color: sem.border),
          ),
          child: Column(
            crossAxisAlignment:
                isRtl ? CrossAxisAlignment.end : CrossAxisAlignment.start,
            children: [
              Text(
                msg.text,
                textDirection: isRtl ? TextDirection.rtl : TextDirection.ltr,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: isUser ? colors.onPrimary : sem.textPrimary,
                  height: isRtl ? 1.55 : 1.38,
                ),
              ),
              const SizedBox(height: 4),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (msg.timestamp != null)
                    Text(
                      _timeFmt.format(msg.timestamp!),
                      style: theme.textTheme.labelSmall?.copyWith(
                        fontSize: 10.5,
                        color: isUser
                            ? colors.onPrimary.withValues(alpha: 0.75)
                            : sem.textMuted,
                      ),
                    ),
                  if (!isUser) ...[
                    const SizedBox(width: 6),
                    InkWell(
                      onTap: () => provider.speakConfirmation(
                        msg.text,
                        overrideLocale:
                            isRtl ? VoiceLocale.urdu : VoiceLocale.english,
                      ),
                      borderRadius: BorderRadius.circular(12),
                      child: Padding(
                        padding: const EdgeInsets.all(2),
                        child: Icon(
                          Icons.volume_up_outlined,
                          size: 15,
                          color: colors.primary,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTypingIndicator(BuildContext context, {required bool isUrdu}) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final sem = context.semanticColors;

    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        key: const ValueKey('assistant_typing_indicator'),
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: sem.surfaceElevated,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: sem.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: colors.primary,
              ),
            ),
            const SizedBox(width: 10),
            Text(
              isUrdu ? 'جواب تیار کیا جا رہا ہے...' : 'Assistant is thinking...',
              style: theme.textTheme.bodySmall?.copyWith(
                color: sem.textSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorBanner(
    BuildContext context,
    VoiceAgentProvider provider, {
    required bool isUrdu,
  }) {
    final theme = Theme.of(context);
    final sem = context.semanticColors;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AppCard(
        key: const ValueKey('assistant_error_banner'),
        borderRadius: 16,
        backgroundColor: sem.errorSurface,
        borderColor: sem.error.withValues(alpha: 0.4),
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.error_outline_rounded, color: sem.error, size: 19),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    provider.errorMessage!,
                    textDirection:
                        _urduScriptRegex.hasMatch(provider.errorMessage!)
                            ? TextDirection.rtl
                            : TextDirection.ltr,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: sem.error,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              alignment: WrapAlignment.end,
              children: [
                if (provider.permissionPermanentlyDenied)
                  OutlinedButton.icon(
                    onPressed: provider.openMicrophoneSettings,
                    icon: const Icon(Icons.settings_outlined, size: 16),
                    label: Text(isUrdu ? 'سیٹنگز کھولیں' : 'Open Settings'),
                  ),
                if (provider.lastFailedTranscript != null)
                  OutlinedButton.icon(
                    key: const ValueKey('assistant_retry_btn'),
                    onPressed: () => provider.retryLastFailedTurn(
                      speakReply: _autoSpeakReplies,
                    ),
                    icon: const Icon(Icons.refresh_rounded, size: 16),
                    label: Text(isUrdu ? 'دوبارہ کوشش کریں' : 'Retry'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPendingConfirmationCard(
    BuildContext context,
    VoiceAgentProvider provider,
    VoicePendingAction pending, {
    required bool isUrdu,
  }) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final sem = context.semanticColors;
    final isDestructive = pending.type == 'cancel_booking';

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AppCard(
        key: const ValueKey('assistant_confirm_card'),
        borderRadius: 18,
        backgroundColor:
            isDestructive ? sem.errorSurface : sem.warningSurface,
        borderColor: (isDestructive ? sem.error : sem.warning)
            .withValues(alpha: 0.45),
        padding: const EdgeInsets.all(14),
        child: Directionality(
          textDirection: isUrdu ? TextDirection.rtl : TextDirection.ltr,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(
                    isDestructive
                        ? Icons.warning_amber_rounded
                        : Icons.fact_check_outlined,
                    color: isDestructive ? sem.error : colors.primary,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      pending.title(isUrdu),
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
              if (pending.summary(isUrdu).isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  pending.summary(isUrdu),
                  style: theme.textTheme.bodySmall,
                ),
              ],
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      key: const ValueKey('assistant_confirm_no'),
                      onPressed: provider.isConfirmingAction
                          ? null
                          : () => _handleConfirmation(provider, confirm: false),
                      child: Text(pending.cancelLabel(isUrdu)),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton(
                      key: const ValueKey('assistant_confirm_yes'),
                      onPressed: provider.isConfirmingAction
                          ? null
                          : () => _handleConfirmation(provider, confirm: true),
                      style: FilledButton.styleFrom(
                        backgroundColor:
                            isDestructive ? sem.error : colors.primary,
                      ),
                      child: provider.isConfirmingAction
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : Text(pending.confirmLabel(isUrdu)),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildWorkersSection(
    BuildContext context,
    VoiceAgentProvider provider,
    List<VoiceWorkerMatch> workers, {
    required bool isUrdu,
  }) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final sem = context.semanticColors;

    return Padding(
      key: const ValueKey('assistant_workers_section'),
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final w in workers.take(3))
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: AppCard(
                borderRadius: 16,
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        CircleAvatar(
                          radius: 18,
                          backgroundColor: sem.tealSurface,
                          child: Text(
                            w.name.isNotEmpty ? w.name[0].toUpperCase() : 'K',
                            style: TextStyle(
                              color: colors.primary,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      w.name,
                                      overflow: TextOverflow.ellipsis,
                                      style:
                                          theme.textTheme.titleSmall?.copyWith(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  if (w.isVerified) ...[
                                    const SizedBox(width: 6),
                                    const VerifiedBadge(compact: true),
                                  ],
                                ],
                              ),
                              Text(
                                '${isUrdu ? (w.category?.urduLabel ?? '') : (w.category?.label ?? '')} · ${w.area}, ${w.city}',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: sem.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              'PKR ${_rateFmt.format(w.rate)}',
                              style: theme.textTheme.titleSmall?.copyWith(
                                color: colors.primary,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              '★ ${w.avgRating.toStringAsFixed(1)} (${w.reviewCount})',
                              style: theme.textTheme.labelSmall,
                            ),
                          ],
                        ),
                      ],
                    ),
                    if (w.skills.isNotEmpty || w.experienceYears > 0) ...[
                      const SizedBox(height: 6),
                      Text(
                        [
                          if (w.experienceYears > 0)
                            isUrdu
                                ? '${w.experienceYears} سال تجربہ'
                                : '${w.experienceYears} yrs exp',
                          if (w.skills.isNotEmpty) w.skills.take(3).join(' · '),
                        ].join(' • '),
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: sem.textSecondary,
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: w.isAvailable
                                  ? sem.successSurface
                                  : sem.surfaceSubtle,
                              borderRadius: AppSpacing.borderRadiusPill,
                            ),
                            child: Text(
                              w.isAvailable
                                  ? (isUrdu ? 'ابھی دستیاب' : 'Available now')
                                  : (isUrdu ? 'شیڈول بکنگ' : 'Schedule'),
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: w.isAvailable
                                    ? sem.success
                                    : sem.textSecondary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              TextButton(
                                style: TextButton.styleFrom(
                                  visualDensity: VisualDensity.compact,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                  ),
                                ),
                                onPressed: () {
                                  Navigator.of(context)
                                      .pushNamed('/customer/workers/${w.id}');
                                },
                                child: Text(isUrdu ? 'پروفائل' : 'Profile'),
                              ),
                              const SizedBox(width: 4),
                              FilledButton.tonal(
                                key: ValueKey('assistant_book_worker_${w.id}'),
                                style: FilledButton.styleFrom(
                                  visualDensity: VisualDensity.compact,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                  ),
                                ),
                                onPressed: () {
                                  if (provider.intent != null) {
                                    provider.setActivePrefill(
                                      provider.intent!.toBookingPrefill(),
                                    );
                                  }
                                  Navigator.of(context).pop(
                                    VoiceAssistantOutcome(
                                      action: VoiceAssistantActionType
                                          .bookSpecificWorker,
                                      intent: provider.intent,
                                      workerId: w.id,
                                    ),
                                  );
                                },
                                child: Text(isUrdu ? 'بک کریں' : 'Book'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildBookingsSection(
    BuildContext context,
    List<VoiceBookingSummary> bookings, {
    required bool isWorker,
    required bool isUrdu,
  }) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final sem = context.semanticColors;

    return Padding(
      key: const ValueKey('assistant_bookings_section'),
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final b in bookings.take(3))
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: AppCard(
                borderRadius: 16,
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            isWorker ? b.customerName : b.workerName,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        StatusPill(status: b.status),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${b.category?.label ?? 'Service'} · ${b.address}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: sem.textSecondary,
                      ),
                    ),
                    if (!isWorker &&
                        b.startCode != null &&
                        b.startCode!.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: sem.tealSurface,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          isUrdu
                              ? 'اسٹارٹ کوڈ: ${b.startCode} (کاریگر کے آنے پر دیں)'
                              : 'Start Code: ${b.startCode} (share upon arrival)',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: colors.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: () {
                Navigator.of(context).pop(
                  VoiceAssistantOutcome(
                    action: isWorker
                        ? VoiceAssistantActionType.openWorkerJobs
                        : VoiceAssistantActionType.openBookings,
                  ),
                );
              },
              icon: const Icon(Icons.open_in_new_rounded, size: 16),
              label: Text(
                isWorker
                    ? (isUrdu ? 'میرے کام کھولیں' : 'Open My Jobs')
                    : (isUrdu ? 'میری بکنگز کھولیں' : 'Open My Bookings'),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInlineDiagnosisCard(
    BuildContext context,
    AiDiagnosisModel diag, {
    required bool isUrdu,
  }) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final sem = context.semanticColors;
    final dangerous = diag.safetyAlert.isDangerous;
    final causes = diag.localizedCauses(isUrdu);
    final safeChecks = diag.localizedSafeChecks(isUrdu);

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AppCard(
        key: const ValueKey('assistant_diagnosis_card'),
        borderRadius: 18,
        backgroundColor: dangerous ? sem.errorSurface : sem.surfaceElevated,
        borderColor: dangerous ? sem.error : sem.border,
        padding: const EdgeInsets.all(12),
        child: Directionality(
          textDirection: isUrdu ? TextDirection.rtl : TextDirection.ltr,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    dangerous
                        ? Icons.warning_amber_rounded
                        : Icons.health_and_safety_outlined,
                    size: 19,
                    color: dangerous ? sem.error : colors.primary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      diag.localizedTitle(isUrdu),
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: dangerous ? sem.error : sem.textPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              if (causes.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  '${isUrdu ? 'ممکنہ وجہ: ' : 'Possible cause: '}${causes.first}',
                  style: theme.textTheme.bodySmall,
                ),
              ],
              if (!dangerous && safeChecks.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  '${isUrdu ? 'محفوظ چیک: ' : 'Safe check: '}${safeChecks.first}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: sem.textSecondary,
                  ),
                ),
              ],
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: () {
                    Navigator.of(context).pushNamed(
                      AppRoutes.customerAiDiagnosis,
                      arguments: {'initialText': diag.localizedTitle(false)},
                    );
                  },
                  icon: const Icon(Icons.auto_awesome_rounded, size: 16),
                  label: Text(
                    isUrdu ? 'مکمل AI تشخیص کھولیں' : 'Open Full AI Diagnosis',
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildInlinePriceCard(
    BuildContext context,
    FairPriceEstimateModel est, {
    required bool isUrdu,
  }) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final sem = context.semanticColors;
    if (!est.canEstimate || est.minPrice == null || est.maxPrice == null) {
      return const SizedBox.shrink();
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AppCard(
        key: const ValueKey('assistant_price_card'),
        borderRadius: 18,
        backgroundColor: sem.tealSurface,
        borderColor: colors.primary.withValues(alpha: 0.3),
        padding: const EdgeInsets.all(12),
        child: Directionality(
          textDirection: isUrdu ? TextDirection.rtl : TextDirection.ltr,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.payments_outlined, size: 18, color: colors.primary),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      isUrdu
                          ? 'متوقع قیمت کا ابتدائی اندازہ'
                          : 'Preliminary Fair Price Estimate',
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: colors.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Text(
                    est.localizedConfidenceLabel(isUrdu),
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                est.expectedRangeLabel ??
                    'PKR ${_rateFmt.format(est.minPrice)} – ${_rateFmt.format(est.maxPrice)}',
                style: theme.textTheme.titleLarge?.copyWith(
                  color: colors.primary,
                  fontWeight: FontWeight.w800,
                ),
              ),
              if (est.laborCost != null) ...[
                const SizedBox(height: 4),
                Text(
                  '${isUrdu ? 'مزدوری: ' : 'Labor: '}PKR ${_rateFmt.format(est.laborCost!.min)}–${_rateFmt.format(est.laborCost!.max)}${est.materialCost != null ? ' · ${isUrdu ? 'ممکنہ سامان: ' : 'Parts: '}PKR ${_rateFmt.format(est.materialCost!.min)}–${_rateFmt.format(est.materialCost!.max)}' : ''}',
                  style: theme.textTheme.bodySmall,
                ),
              ],
              const SizedBox(height: 4),
              Text(
                est.localizedDisclaimer(isUrdu),
                style: theme.textTheme.labelSmall?.copyWith(
                  color: sem.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildWorkerProfileCard(
    BuildContext context,
    Map<String, dynamic> summary, {
    required bool isUrdu,
  }) {
    final theme = Theme.of(context);
    final sem = context.semanticColors;
    final verified = summary['isVerified'] == true;
    final verStatus = summary['verificationStatus']?.toString() ?? 'not_submitted';

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AppCard(
        key: const ValueKey('assistant_worker_profile_card'),
        borderRadius: 16,
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Icon(
              verified ? Icons.verified_rounded : Icons.badge_outlined,
              color: verified ? sem.success : sem.warning,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                isUrdu
                    ? 'تصدیق کا اسٹیٹس: $verStatus'
                    : 'Verification status: $verStatus',
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            TextButton(
              onPressed: () {
                Navigator.of(context).pop(
                  const VoiceAssistantOutcome(
                    action: VoiceAssistantActionType.openWorkerProfile,
                  ),
                );
              },
              child: Text(isUrdu ? 'پروفائل کھولیں' : 'Open Profile'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildComposer(
    BuildContext context,
    VoiceAgentProvider provider, {
    required bool isUrdu,
  }) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final sem = context.semanticColors;

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
      decoration: BoxDecoration(
        color: sem.surfaceElevated,
        border: Border(top: BorderSide(color: sem.border)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          // Voice Agent Microphone Button (seamless switch between voice & text)
          IconButton.filledTonal(
            key: const ValueKey('assistant_mic_btn'),
            tooltip: isUrdu ? 'بول کر پوچھیں' : 'Speak with microphone',
            onPressed: provider.isProcessing ? null : () => _toggleMic(provider),
            style: IconButton.styleFrom(
              backgroundColor:
                  provider.isListening ? sem.error : sem.tealSurface,
              foregroundColor:
                  provider.isListening ? Colors.white : colors.primary,
            ),
            icon: Icon(
              provider.isListening ? Icons.stop_rounded : Icons.mic_rounded,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              key: const ValueKey('assistant_chat_input'),
              controller: _inputCtrl,
              minLines: 1,
              maxLines: 4,
              textDirection: isUrdu ? TextDirection.rtl : TextDirection.ltr,
              textInputAction: TextInputAction.send,
              onSubmitted: (val) => _sendTypedMessage(provider, val),
              decoration: InputDecoration(
                isDense: true,
                hintText: isUrdu
                    ? 'اردو، رومن اردو یا انگلش میں لکھیں...'
                    : 'Type in English, Roman Urdu, or Urdu...',
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 11,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(22),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          IconButton.filled(
            key: const ValueKey('assistant_send_btn'),
            tooltip: isUrdu ? 'بھیجیں' : 'Send',
            onPressed: provider.isProcessing
                ? null
                : () => _sendTypedMessage(provider, _inputCtrl.text),
            style: IconButton.styleFrom(
              backgroundColor: colors.primary,
              foregroundColor: colors.onPrimary,
            ),
            icon: const Icon(Icons.send_rounded, size: 19),
          ),
        ],
      ),
    );
  }
}
