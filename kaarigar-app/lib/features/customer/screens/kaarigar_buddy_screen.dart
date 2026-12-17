import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:provider/provider.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/localization/locale_provider.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/widgets.dart';
import '../../auth/providers/auth_provider.dart';
import '../../voice_agent/data/voice_agent_repository.dart';
import '../models/public_worker_model.dart';
import '../widgets/kaarigar_buddy_icon.dart';

class _BuddyChatMessage {
  const _BuddyChatMessage({
    required this.isUser,
    required this.text,
    this.requiresAuth = false,
    this.suggestedCategory,
    this.workers = const [],
    this.quickReplies = const [],
    this.source,
    this.isError = false,
    this.retryPrompt,
  });

  final bool isUser;
  final String text;
  final bool requiresAuth;
  final ServiceCategory? suggestedCategory;
  final List<PublicWorkerModel> workers;
  final List<String> quickReplies;
  final String? source;
  final bool isError;
  final String? retryPrompt;
}

/// Public text-based guest assistant ("Kaarigar Buddy").
///
/// Reuses [VoiceAgentRepository.sendGuestBuddyMessage] (`POST /agent/guest`, no JWT).
/// Never accesses private bookings, chats, or account data, and prompts guests
/// to Sign In or Create Account whenever they request a protected action.
class KaarigarBuddyScreen extends StatefulWidget {
  const KaarigarBuddyScreen({super.key});

  @override
  State<KaarigarBuddyScreen> createState() => _KaarigarBuddyScreenState();
}

class _KaarigarBuddyScreenState extends State<KaarigarBuddyScreen> {
  final TextEditingController _inputCtrl = TextEditingController();
  final ScrollController _scrollCtrl = ScrollController();

  final List<_BuddyChatMessage> _messages = [];
  bool _isLoading = false;

  static final _rateFmt = NumberFormat('#,##0', 'en_US');

  static const _englishStarterChips = [
    'I need an electrician.',
    'How can I book a worker?',
    'What services does Kaarigar offer?',
    'How can I find a verified worker?',
    'How does worker verification work?',
    'How can I contact a worker?',
    'How does Kaarigar work?',
  ];

  static const _urduStarterChips = [
    'مجھے الیکٹریشن چاہیے۔',
    'میں کاریگر کیسے بک کروں؟',
    'کاریگر کون سی سروسز فراہم کرتا ہے؟',
    'تصدیق شدہ کاریگر کیسے تلاش کروں؟',
    'کاریگر کی تصدیق کیسے ہوتی ہے؟',
    'میں کاریگر سے کیسے رابطہ کروں؟',
    'کاریگر کیسے کام کرتا ہے؟',
  ];

  @override
  void dispose() {
    _inputCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _scrollToBottomSoon() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollCtrl.hasClients) return;
      _scrollCtrl.animateTo(
        _scrollCtrl.position.maxScrollExtent + 180,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
      );
    });
  }

  Future<void> _sendMessage(String rawText) async {
    final text = rawText.trim();
    if (text.isEmpty || _isLoading) return;

    _inputCtrl.clear();
    FocusScope.of(context).unfocus();
    HapticFeedback.lightImpact();

    final isUrdu = context.readIsUrdu;
    final repo = context.read<VoiceAgentRepository>();

    setState(() {
      _messages.add(_BuddyChatMessage(isUser: true, text: text));
      _isLoading = true;
    });
    _scrollToBottomSoon();

    try {
      final reply = await repo.sendGuestBuddyMessage(
        message: text,
        locale: isUrdu ? 'ur' : 'en',
      );
      if (!mounted) return;
      setState(() {
        _messages.add(
          _BuddyChatMessage(
            isUser: false,
            text: reply.replyText,
            requiresAuth: reply.requiresAuth,
            suggestedCategory: reply.suggestedCategory,
            workers: reply.workers,
            quickReplies: reply.quickReplies,
            source: reply.source,
          ),
        );
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _messages.add(
          _BuddyChatMessage(
            isUser: false,
            text: e.localizedMessage(isUrdu),
            isError: true,
            retryPrompt: text,
          ),
        );
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _messages.add(
          _BuddyChatMessage(
            isUser: false,
            text: isUrdu
                ? 'اس وقت جواب موصول نہیں ہو سکا۔ براہ کرم دوبارہ کوشش کریں۔'
                : 'Could not get a response right now. Please try again.',
            isError: true,
            retryPrompt: text,
          ),
        );
      });
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
        _scrollToBottomSoon();
      }
    }
  }

  void _resetConversation() {
    setState(() {
      _messages.clear();
      _isLoading = false;
    });
  }

  void _openAuthRoute(String route, {Object? arguments}) {
    context.read<AuthProvider?>()?.clearPendingBooking();
    Navigator.of(context).pushNamed(route, arguments: arguments);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final semantic = context.semanticColors;
    final loc = context.watch<LocaleProvider>();
    final isUrdu = loc.isUrdu;
    final isAuthenticated =
        context.watch<AuthProvider?>()?.isAuthenticated ?? false;
    final starterChips = isUrdu ? _urduStarterChips : _englishStarterChips;

    return Scaffold(
      resizeToAvoidBottomInset: true,
      appBar: AppBar(
        leading: const AppBackButton(fallbackRoute: AppRoutes.customerHome),
        titleSpacing: 0,
        title: Row(
          children: [
            const KaarigarBuddyIcon(size: 34),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    loc.t('Kaarigar Buddy', 'کاریگر بڈی'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    loc.t(
                      'Your Friendly Service Assistant',
                      'آپ کا دوستانہ سروس اسسٹنٹ',
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: semantic.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          if (_messages.isNotEmpty)
            IconButton(
              tooltip: loc.t('New chat', 'نئی گفتگو'),
              onPressed: _isLoading ? null : _resetConversation,
              icon: const Icon(Icons.refresh_rounded),
            ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(height: 1, color: semantic.border),
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              controller: _scrollCtrl,
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.screenPadding,
                AppSpacing.md,
                AppSpacing.screenPadding,
                AppSpacing.md,
              ),
              children: [
                // Welcome card + greeting bubble
                _BuddyWelcomeBubble(
                  isUrdu: isUrdu,
                  isAuthenticated: isAuthenticated,
                  showStarterChips: _messages.isEmpty,
                  starterChips: starterChips,
                  onChipTap: _sendMessage,
                ),
                const SizedBox(height: AppSpacing.md),

                // Conversation messages
                for (final msg in _messages) ...[
                  if (msg.isUser)
                    _UserBubble(text: msg.text)
                  else
                    _AssistantBubble(
                      message: msg,
                      isUrdu: isUrdu,
                      isAuthenticated: isAuthenticated,
                      rateFmt: _rateFmt,
                      onQuickReply: _sendMessage,
                      onRetry: msg.retryPrompt != null
                          ? () => _sendMessage(msg.retryPrompt!)
                          : null,
                      onBrowseCategory: msg.suggestedCategory != null
                          ? () => Navigator.of(context)
                              .pop<ServiceCategory>(msg.suggestedCategory)
                          : null,
                      onOpenWorker: (worker) => Navigator.of(context)
                          .pushNamed('/customer/workers/${worker.id}'),
                      onOpenBookings: () =>
                          Navigator.of(context).pop<String>('open_bookings'),
                      onOpenAiAssistant: () => Navigator.of(context)
                          .pushNamed(AppRoutes.customerAssistant),
                      onSignIn: () => _openAuthRoute(AppRoutes.login),
                      onRegister: () => _openAuthRoute(
                        '${AppRoutes.register}?role=${UserRole.customer.apiValue}',
                        arguments: UserRole.customer,
                      ),
                    ),
                  const SizedBox(height: AppSpacing.sm),
                ],

                if (_isLoading) ...[
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: Container(
                      key: const ValueKey('buddy_loading_indicator'),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: semantic.surfaceElevated,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: semantic.border),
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
                            loc.t(
                              'Kaarigar Buddy is replying...',
                              'کاریگر بڈی جواب لکھ رہا ہے...',
                            ),
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: semantic.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),

          // Text input bar (text-only for guests — no voice booking)
          Container(
            decoration: BoxDecoration(
              color: semantic.surfaceElevated,
              border: Border(top: BorderSide(color: semantic.border)),
            ),
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  AppSpacing.sm,
                  AppSpacing.md,
                  AppSpacing.sm,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        key: const ValueKey('buddy_input_field'),
                        controller: _inputCtrl,
                        enabled: !_isLoading,
                        textInputAction: TextInputAction.send,
                        maxLength: 400,
                        buildCounter: (_, {required currentLength, required isFocused, maxLength}) =>
                            null,
                        onSubmitted: _sendMessage,
                        decoration: InputDecoration(
                          hintText: loc.t(
                            'Ask about services, verified workers, booking...',
                            'سروسز، تصدیق شدہ کاریگر یا بکنگ کے بارے میں پوچھیں...',
                          ),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 11,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.filled(
                      key: const ValueKey('buddy_send_btn'),
                      tooltip: loc.t('Send', 'بھیجیں'),
                      onPressed: _isLoading
                          ? null
                          : () => _sendMessage(_inputCtrl.text),
                      style: IconButton.styleFrom(
                        backgroundColor: colors.primary,
                        foregroundColor: colors.onPrimary,
                        minimumSize: const Size(46, 46),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      icon: const Icon(Icons.send_rounded, size: 20),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BuddyWelcomeBubble extends StatelessWidget {
  const _BuddyWelcomeBubble({
    required this.isUrdu,
    required this.isAuthenticated,
    required this.showStarterChips,
    required this.starterChips,
    required this.onChipTap,
  });

  final bool isUrdu;
  final bool isAuthenticated;
  final bool showStarterChips;
  final List<String> starterChips;
  final ValueChanged<String> onChipTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final semantic = context.semanticColors;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppCard(
          key: const ValueKey('buddy_welcome_card'),
          borderRadius: 18,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const KaarigarBuddyIcon(size: 42, showBadgeRing: true),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isUrdu
                          ? 'السلام علیکم! کاریگر میں خوش آمدید۔ میں آپ کی کیا مدد کر سکتا ہوں؟'
                          : 'Assalam-o-Alaikum! Welcome to Kaarigar. Main aapki kya madad kar sakta hoon?',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                        height: 1.45,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      isAuthenticated
                          ? (isUrdu
                              ? 'سروسز، تصدیق شدہ کاریگروں یا بکنگ کے مراحل کے بارے میں فوری رہنمائی حاصل کریں۔'
                              : 'Ask about our home services, verified workers, or get quick guidance on your booking journey.')
                          : (isUrdu
                              ? 'بغیر اکاؤنٹ کے سروسز، تصدیق شدہ کاریگروں اور بکنگ کے طریقے کے بارے میں پوچھیں۔'
                              : 'Ask anything about our home services, verified workers, or how booking works — no login required.'),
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
        if (showStarterChips) ...[
          const SizedBox(height: AppSpacing.md),
          Text(
            isUrdu ? 'تجویز کردہ سوالات' : 'Suggested questions',
            style: theme.textTheme.labelMedium?.copyWith(
              color: semantic.textSecondary,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: starterChips.map((chip) {
              return ActionChip(
                backgroundColor: semantic.surfaceElevated,
                side: BorderSide(color: colors.primary.withValues(alpha: 0.28)),
                label: Text(
                  chip,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: semantic.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                onPressed: () => onChipTap(chip),
              );
            }).toList(),
          ),
        ],
      ],
    );
  }
}

class _UserBubble extends StatelessWidget {
  const _UserBubble({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Align(
      alignment: AlignmentDirectional.centerEnd,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 310),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: colors.primary,
            borderRadius: const BorderRadiusDirectional.only(
              topStart: Radius.circular(16),
              topEnd: Radius.circular(16),
              bottomStart: Radius.circular(16),
              bottomEnd: Radius.circular(4),
            ),
          ),
          child: Text(
            text,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: colors.onPrimary,
                  height: 1.4,
                ),
          ),
        ),
      ),
    );
  }
}

class _AssistantBubble extends StatelessWidget {
  const _AssistantBubble({
    required this.message,
    required this.isUrdu,
    required this.isAuthenticated,
    required this.rateFmt,
    required this.onQuickReply,
    required this.onOpenWorker,
    required this.onOpenBookings,
    required this.onOpenAiAssistant,
    required this.onSignIn,
    required this.onRegister,
    this.onRetry,
    this.onBrowseCategory,
  });

  final _BuddyChatMessage message;
  final bool isUrdu;
  final bool isAuthenticated;
  final NumberFormat rateFmt;
  final ValueChanged<String> onQuickReply;
  final ValueChanged<PublicWorkerModel> onOpenWorker;
  final VoidCallback onOpenBookings;
  final VoidCallback onOpenAiAssistant;
  final VoidCallback onSignIn;
  final VoidCallback onRegister;
  final VoidCallback? onRetry;
  final VoidCallback? onBrowseCategory;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final semantic = context.semanticColors;

    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 340),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: message.isError
                ? semantic.errorSurface
                : semantic.surfaceElevated,
            borderRadius: const BorderRadiusDirectional.only(
              topStart: Radius.circular(16),
              topEnd: Radius.circular(16),
              bottomStart: Radius.circular(4),
              bottomEnd: Radius.circular(16),
            ),
            border: Border.all(
              color: message.isError ? semantic.error : semantic.border,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 6,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  const KaarigarBuddyIcon(size: 20),
                  Text(
                    isUrdu ? 'کاریگر بڈی' : 'Kaarigar Buddy',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: colors.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (message.source == 'rule_based')
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: semantic.surfaceSubtle,
                        borderRadius: AppSpacing.borderRadiusPill,
                      ),
                      child: Text(
                        isUrdu ? 'فوری رہنمائی' : 'Instant Guide',
                        style: theme.textTheme.labelSmall?.copyWith(
                          fontSize: 10,
                          color: semantic.textMuted,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                message.text,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: message.isError
                      ? semantic.error
                      : semantic.textPrimary,
                  height: 1.45,
                ),
              ),

              // Real public verified worker cards when returned for a service query
              if (message.workers.isNotEmpty) ...[
                const SizedBox(height: 10),
                for (final worker in message.workers) ...[
                  InkWell(
                    onTap: () => onOpenWorker(worker),
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 6),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: semantic.surfaceSubtle,
                        borderRadius: BorderRadius.circular(12),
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
                                        worker.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: theme.textTheme.labelLarge
                                            ?.copyWith(
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                    if (worker.isVerified) ...[
                                      const SizedBox(width: 4),
                                      Icon(
                                        Icons.verified_rounded,
                                        size: 15,
                                        color: colors.primary,
                                      ),
                                    ],
                                  ],
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${worker.area} · PKR ${rateFmt.format(worker.rate)}${worker.avgRating > 0 ? ' · ${worker.avgRating.toStringAsFixed(1)}★' : ''}',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: semantic.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Icon(
                            Icons.chevron_right_rounded,
                            color: colors.primary,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],

              // Browse category shortcut
              if (onBrowseCategory != null &&
                  message.suggestedCategory != null) ...[
                const SizedBox(height: 6),
                OutlinedButton.icon(
                  onPressed: onBrowseCategory,
                  icon: Icon(message.suggestedCategory!.icon, size: 16),
                  label: Text(
                    isUrdu
                        ? '${message.suggestedCategory!.urduLabel} دیکھیں'
                        : 'Browse ${message.suggestedCategory!.label}s',
                  ),
                ),
              ],

              // Inline authentication prompt for guests, or safe shortcuts for signed-in customers
              if (message.requiresAuth && !isAuthenticated) ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: AppButton(
                        key: const ValueKey('buddy_auth_sign_in_btn'),
                        label: isUrdu ? 'سائن ان' : 'Sign In',
                        size: AppButtonSize.medium,
                        onPressed: onSignIn,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: AppButton(
                        key: const ValueKey('buddy_auth_register_btn'),
                        label: isUrdu ? 'اکاؤنٹ بنائیں' : 'Create Account',
                        size: AppButtonSize.medium,
                        variant: AppButtonVariant.outline,
                        onPressed: onRegister,
                      ),
                    ),
                  ],
                ),
              ] else if (message.requiresAuth && isAuthenticated) ...[
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton.tonalIcon(
                      key: const ValueKey('buddy_customer_bookings_btn'),
                      onPressed: onOpenBookings,
                      icon: const Icon(Icons.calendar_today_rounded, size: 16),
                      label: Text(isUrdu ? 'میری بکنگز' : 'My Bookings'),
                    ),
                    OutlinedButton.icon(
                      key: const ValueKey('buddy_customer_ai_assistant_btn'),
                      onPressed: onOpenAiAssistant,
                      icon: const Icon(Icons.forum_outlined, size: 16),
                      label: Text(
                        isUrdu ? 'AI اسسٹنٹ کھولیں' : 'Open AI Assistant',
                      ),
                    ),
                  ],
                ),
              ],

              // Retry button on network/server error
              if (message.isError && onRetry != null) ...[
                const SizedBox(height: 8),
                TextButton.icon(
                  onPressed: onRetry,
                  icon: const Icon(Icons.refresh_rounded, size: 16),
                  label: Text(isUrdu ? 'دوبارہ کوشش کریں' : 'Try Again'),
                ),
              ],

              // Follow-up quick replies
              if (message.quickReplies.isNotEmpty) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: message.quickReplies.map((q) {
                    return ActionChip(
                      visualDensity: VisualDensity.compact,
                      backgroundColor: semantic.surfaceSubtle,
                      side: BorderSide(color: semantic.border),
                      label: Text(
                        q,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: semantic.textPrimary,
                        ),
                      ),
                      onPressed: () => onQuickReply(q),
                    );
                  }).toList(),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
