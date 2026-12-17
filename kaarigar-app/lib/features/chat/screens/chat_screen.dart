import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/localization/locale_provider.dart';
import '../../../core/network/api_client.dart';
import '../../../core/services/polling_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_back_button.dart';
import '../../../core/widgets/status_pill.dart';
import '../../auth/providers/auth_provider.dart';
import '../providers/chat_provider.dart';
import '../widgets/chat_bubble.dart';
import '../widgets/counter_price_sheet.dart';
import '../widgets/voice_record_sheet.dart';

class ChatScreenArgs {
  const ChatScreenArgs({
    required this.bookingId,
    required this.counterpartName,
    this.counterpartPhone,
    this.initialRate = 1000,
  });

  final String bookingId;
  final String counterpartName;
  final String? counterpartPhone;
  final int initialRate;
}

/// Polling-based Booking Chat with Auto-Translation, Voice Notes,
/// Quick Replies, and Counter-Price Offers — styled in the Deep Teal commercial system.
class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key, required this.args});

  final ChatScreenArgs args;

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final TextEditingController _inputCtrl = TextEditingController();
  final ScrollController _scrollCtrl = ScrollController();
  late final PollingService _poller;
  int _lastMsgCount = 0;

  static const _workerUrduQuickReplies = [
    'جی میں آ رہا ہوں',
    '15 منٹ میں پہنچ جاؤں گا',
    'میں پہنچ گیا ہوں',
    'آپ کا پتہ بھیج دیں',
  ];

  static const _customerQuickReplies = [
    'Can you come today?',
    'Please share your ETA.',
    'What is the final price?',
    'Thank you!',
  ];

  @override
  void initState() {
    super.initState();
    final provider = context.read<ChatProvider>();
    _poller = PollingService(
      baseInterval: const Duration(seconds: 3),
      onPoll: () => provider.pollNewMessages(widget.args.bookingId),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final auth = context.read<AuthProvider?>();
      if (auth != null && !auth.isAuthenticated) return;
      await provider.loadInitial(widget.args.bookingId);
      if (mounted) {
        _scrollToBottom();
        _poller.start();
      }
    });
  }

  @override
  void dispose() {
    _poller.dispose();
    _inputCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    if (!_scrollCtrl.hasClients) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _callCounterpart() async {
    final phone = widget.args.counterpartPhone?.trim();
    if (phone == null || phone.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Phone number is not available.')),
      );
      return;
    }
    final uri = Uri(scheme: 'tel', path: phone);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    } else if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Call $phone')),
      );
    }
  }

  Future<void> _sendText([String? preset]) async {
    final text = (preset ?? _inputCtrl.text).trim();
    if (text.isEmpty) return;
    if (preset == null) _inputCtrl.clear();
    HapticFeedback.lightImpact();
    final ok = await context
        .read<ChatProvider>()
        .sendText(widget.args.bookingId, text);
    if (ok && mounted) {
      _scrollToBottom();
    }
  }

  Future<void> _recordVoice(bool isUrdu) async {
    final recorded = await VoiceRecordSheet.show(context, isUrdu: isUrdu);
    if (recorded == null || !mounted) return;
    final ok = await context.read<ChatProvider>().sendVoice(
          widget.args.bookingId,
          audioBytes: recorded.bytes,
          fileName: recorded.fileName,
          durationSec: recorded.durationSec,
        );
    if (ok && mounted) {
      _scrollToBottom();
    }
  }

  Future<void> _openCounterPrice(ChatProvider chat, bool isUrdu) async {
    final baseAmount = chat.pendingOffer?.amount ??
        chat.agreedPrice ??
        chat.priceMin ??
        widget.args.initialRate;
    final amount = await CounterPriceSheet.show(
      context,
      initialAmount: baseAmount,
      priceMin: chat.priceMin,
      priceMax: chat.priceMax,
      isUrdu: isUrdu,
    );
    if (amount == null || !mounted) return;
    final ok = await chat.sendPriceOffer(widget.args.bookingId, amount);
    if (ok && mounted) {
      _scrollToBottom();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final sem = context.semanticColors;
    final auth = context.watch<AuthProvider>();
    final locale = context.watch<LocaleProvider>();
    final apiClient = context.read<ApiClient>();
    final chat = context.watch<ChatProvider>();
    final isUrdu = locale.isUrdu;
    final isWorker = auth.role == UserRole.worker;
    final currentUserId = auth.user?.id;
    final currentUserRole = auth.role?.apiValue;

    if (chat.messages.length != _lastMsgCount) {
      _lastMsgCount = chat.messages.length;
      _scrollToBottom();
    }

    final status = BookingStatus.fromApi(chat.bookingStatus);
    final quickReplies =
        isWorker ? _workerUrduQuickReplies : _customerQuickReplies;

    return Scaffold(
      appBar: AppBar(
        leading: const AppBackButton(),
        titleSpacing: 0,
        title: Row(
          children: [
            CircleAvatar(
              radius: 19,
              backgroundColor: sem.tealSurface,
              child: Text(
                widget.args.counterpartName.isNotEmpty
                    ? widget.args.counterpartName[0].toUpperCase()
                    : 'K',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: colors.primary,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.args.counterpartName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  StatusPill(status: status),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: isUrdu ? 'کال کریں' : 'Call',
            onPressed: _callCounterpart,
            icon: Icon(Icons.call_rounded, color: colors.primary),
          ),
        ],
      ),
      body: Column(
        children: [
          if (chat.priceMin != null || chat.agreedPrice != null)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: sem.tealSurface,
                border: Border(
                  top: BorderSide(color: sem.border),
                  bottom: BorderSide(color: sem.border),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.auto_awesome_rounded,
                    size: 16,
                    color: colors.primary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      chat.agreedPrice != null
                          ? (isUrdu
                              ? 'طے شدہ قیمت: PKR ${NumberFormat('#,##0').format(chat.agreedPrice)}'
                              : 'Agreed price: PKR ${NumberFormat('#,##0').format(chat.agreedPrice)}')
                          : (isUrdu
                              ? 'مناسب قیمت: PKR ${NumberFormat('#,##0').format(chat.priceMin)} – ${NumberFormat('#,##0').format(chat.priceMax ?? chat.priceMin)}'
                              : 'Fair range: PKR ${NumberFormat('#,##0').format(chat.priceMin)} – ${NumberFormat('#,##0').format(chat.priceMax ?? chat.priceMin)}'),
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: colors.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  FilledButton.tonal(
                    onPressed: () => _openCounterPrice(chat, isUrdu),
                    style: FilledButton.styleFrom(
                      backgroundColor: colors.primary,
                      foregroundColor: colors.onPrimary,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 4,
                      ),
                      minimumSize: const Size(0, 32),
                    ),
                    child: Text(
                      isUrdu ? 'قیمت بھیجیں' : 'Offer price',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          if (chat.error != null)
            Container(
              width: double.infinity,
              color: sem.errorSurface,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Text(
                chat.error!,
                style: theme.textTheme.bodySmall?.copyWith(color: sem.error),
              ),
            ),
          Expanded(
            child: chat.isLoading
                ? const Center(child: CircularProgressIndicator())
                : chat.messages.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 64,
                                height: 64,
                                decoration: BoxDecoration(
                                  color: sem.tealSurface,
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  Icons.chat_bubble_outline_rounded,
                                  size: 30,
                                  color: colors.primary,
                                ),
                              ),
                              const SizedBox(height: 12),
                              Text(
                                isUrdu
                                    ? 'گفتگو شروع کریں — پیغامات خودکار ترجمہ ہوتے ہیں'
                                    : 'Start chatting — messages auto-translate between English and Urdu.',
                                textAlign: TextAlign.center,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: sem.textMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                    : ListView.builder(
                        controller: _scrollCtrl,
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                        itemCount: chat.messages.length,
                        itemBuilder: (context, index) {
                          final msg = chat.messages[index];
                          final isMine = msg.senderId == currentUserId;
                          return ChatBubble(
                            message: msg,
                            isMine: isMine,
                            resolveUrl: apiClient.resolveUrl,
                            pendingOffer: chat.pendingOffer,
                            priceMin: chat.priceMin,
                            priceMax: chat.priceMax,
                            currentUserRole: currentUserRole,
                            isUrdu: isUrdu,
                            onAcceptOffer: chat.pendingOffer == null
                                ? null
                                : () => chat.respondOffer(
                                      widget.args.bookingId,
                                      chat.pendingOffer!.id,
                                      'accept',
                                    ),
                            onCounterOffer: () =>
                                _openCounterPrice(chat, isUrdu),
                          );
                        },
                      ),
          ),
          // Quick reply strip
          SizedBox(
            height: 44,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              itemCount: quickReplies.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final label = quickReplies[index];
                return ActionChip(
                  label: Text(label),
                  onPressed: chat.isSending ? null : () => _sendText(label),
                  backgroundColor: sem.surfaceElevated,
                  side: BorderSide(color: sem.border),
                  labelStyle: theme.textTheme.labelSmall?.copyWith(
                    color: sem.textPrimary,
                  ),
                );
              },
            ),
          ),
          // Rounded Composer Bar
          SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
              decoration: BoxDecoration(
                color: sem.surfaceElevated,
                border: Border(
                  top: BorderSide(color: sem.border),
                ),
              ),
              child: Row(
                children: [
                  IconButton(
                    tooltip: isUrdu ? 'قیمت کی تجویز' : 'Suggest price',
                    onPressed: () => _openCounterPrice(chat, isUrdu),
                    icon: Icon(
                      Icons.local_offer_outlined,
                      color: colors.primary,
                    ),
                  ),
                  Expanded(
                    child: TextField(
                      controller: _inputCtrl,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _sendText(),
                      decoration: InputDecoration(
                        hintText: isUrdu
                            ? 'اردو یا انگلش میں لکھیں...'
                            : 'Type a message...',
                        isDense: true,
                        filled: true,
                        fillColor: sem.surfaceSubtle,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: BorderSide.none,
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: BorderSide.none,
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: BorderSide(color: colors.primary),
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 11,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  IconButton.filledTonal(
                    tooltip: isUrdu ? 'آواز ریکارڈ کریں' : 'Voice note',
                    style: IconButton.styleFrom(
                      backgroundColor: sem.tealSurface,
                      foregroundColor: colors.primary,
                    ),
                    onPressed:
                        chat.isSending ? null : () => _recordVoice(isUrdu),
                    icon: const Icon(Icons.mic_rounded),
                  ),
                  const SizedBox(width: 6),
                  IconButton.filled(
                    tooltip: isUrdu ? 'بھیجیں' : 'Send',
                    onPressed: chat.isSending ? null : () => _sendText(),
                    style: IconButton.styleFrom(
                      backgroundColor: colors.primary,
                      foregroundColor: colors.onPrimary,
                    ),
                    icon: chat.isSending
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.send_rounded, size: 20),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
