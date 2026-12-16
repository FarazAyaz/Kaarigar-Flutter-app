import 'dart:async';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../core/localization/locale_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../models/chat_message_model.dart';

class ChatBubble extends StatelessWidget {
  const ChatBubble({
    super.key,
    required this.message,
    required this.isMine,
    required this.resolveUrl,
    this.pendingOffer,
    this.priceMin,
    this.priceMax,
    this.currentUserRole,
    this.onAcceptOffer,
    this.onCounterOffer,
    this.isUrdu = false,
  });

  final ChatMessageModel message;
  final bool isMine;
  final String Function(String path) resolveUrl;
  final PriceOfferModel? pendingOffer;
  final int? priceMin;
  final int? priceMax;
  final String? currentUserRole;
  final VoidCallback? onAcceptOffer;
  final VoidCallback? onCounterOffer;
  final bool isUrdu;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final sem = context.semanticColors;
    final timeStr = DateFormat('h:mm a').format(message.createdAt);

    if (message.type == ChatMessageType.system) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
            decoration: BoxDecoration(
              color: sem.lavenderSurface,
              borderRadius: AppSpacing.borderRadiusPill,
            ),
            child: Text(
              message.body ?? '',
              textAlign: TextAlign.center,
              style: theme.textTheme.labelMedium?.copyWith(
                color: sem.textPrimary,
              ),
            ),
          ),
        ),
      );
    }

    if (message.type == ChatMessageType.offer) {
      return _OfferMessageCard(
        message: message,
        timeStr: timeStr,
        pendingOffer: pendingOffer,
        priceMin: priceMin,
        priceMax: priceMax,
        currentUserRole: currentUserRole,
        onAcceptOffer: onAcceptOffer,
        onCounterOffer: onCounterOffer,
        isUrdu: isUrdu,
      );
    }

    if (message.type == ChatMessageType.voice && message.audioUrl != null) {
      return _VoiceMessageBubble(
        message: message,
        isMine: isMine,
        timeStr: timeStr,
        audioUrl: resolveUrl(message.audioUrl!),
      );
    }

    final bubbleColor = isMine ? AppColors.primary : sem.surfaceElevated;
    final textColor = isMine ? Colors.white : sem.textPrimary;

    return Align(
      alignment: isMine
          ? AlignmentDirectional.centerEnd
          : AlignmentDirectional.centerStart,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 5),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.78,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: bubbleColor,
          borderRadius: BorderRadiusDirectional.only(
            topStart: const Radius.circular(18),
            topEnd: const Radius.circular(18),
            bottomStart: Radius.circular(isMine ? 18 : 4),
            bottomEnd: Radius.circular(isMine ? 4 : 18),
          ),
          border: isMine ? null : Border.all(color: sem.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (message.body != null && message.body!.isNotEmpty)
              Text(
                message.body!,
                style: theme.textTheme.bodyMedium?.copyWith(color: textColor),
              ),
            if (message.translatedBody != null &&
                message.translatedBody!.isNotEmpty) ...[
              const SizedBox(height: 6),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                    color: isMine
                        ? Colors.white.withValues(alpha: 0.14)
                        : sem.tealSurface,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.translate_rounded,
                            size: 13,
                            color: isMine
                                ? AppColors.accent
                                : theme.colorScheme.primary,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            isUrdu ? 'ترجمہ شدہ' : 'Translated',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: isMine
                                  ? AppColors.accent
                                  : theme.colorScheme.primary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        message.translatedBody!,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: isMine ? Colors.white : sem.textPrimary,
                        ),
                      ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 4),
            Align(
              alignment: Alignment.centerRight,
              child: Text(
                timeStr,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: isMine
                      ? Colors.white.withValues(alpha: 0.65)
                      : sem.textMuted,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _VoiceMessageBubble extends StatefulWidget {
  const _VoiceMessageBubble({
    required this.message,
    required this.isMine,
    required this.timeStr,
    required this.audioUrl,
  });

  final ChatMessageModel message;
  final bool isMine;
  final String timeStr;
  final String audioUrl;

  @override
  State<_VoiceMessageBubble> createState() => _VoiceMessageBubbleState();
}

class _VoiceMessageBubbleState extends State<_VoiceMessageBubble> {
  final AudioPlayer _player = AudioPlayer();
  bool _isPlaying = false;
  Duration _position = Duration.zero;
  Duration _duration = const Duration(seconds: 5);
  StreamSubscription<PlayerState>? _stateSub;
  StreamSubscription<Duration>? _posSub;
  StreamSubscription<Duration>? _durSub;

  @override
  void initState() {
    super.initState();
    _stateSub = _player.onPlayerStateChanged.listen((state) {
      if (!mounted) return;
      setState(() => _isPlaying = state == PlayerState.playing);
    });
    _posSub = _player.onPositionChanged.listen((pos) {
      if (!mounted) return;
      setState(() => _position = pos);
    });
    _durSub = _player.onDurationChanged.listen((dur) {
      if (!mounted || dur.inMilliseconds <= 0) return;
      setState(() => _duration = dur);
    });
  }

  @override
  void dispose() {
    _stateSub?.cancel();
    _posSub?.cancel();
    _durSub?.cancel();
    unawaited(_player.dispose());
    super.dispose();
  }

  Future<void> _toggle() async {
    try {
      if (_isPlaying) {
        await _player.pause();
      } else {
        await _player.play(UrlSource(widget.audioUrl));
      }
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.trRead(
              'Could not play voice note.',
              'وائس نوٹ نہیں چلایا جا سکا۔',
            ),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final sem = context.semanticColors;
    final bg = widget.isMine ? AppColors.primary : sem.surfaceElevated;
    final fg = widget.isMine ? Colors.white : sem.textPrimary;
    final totalMs = _duration.inMilliseconds.clamp(1, 3600000);
    final progress = (_position.inMilliseconds / totalMs).clamp(0.0, 1.0);
    final sec = _duration.inSeconds;

    return Align(
      alignment: widget.isMine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 5),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.80,
        ),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(18),
          border: widget.isMine ? null : Border.all(color: sem.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Material(
                  color: widget.isMine ? AppColors.accent : AppColors.primary,
                  shape: const CircleBorder(),
                  child: InkWell(
                    onTap: _toggle,
                    customBorder: const CircleBorder(),
                    child: SizedBox(
                      width: 38,
                      height: 38,
                      child: Icon(
                        _isPlaying
                            ? Icons.pause_rounded
                            : Icons.play_arrow_rounded,
                        color: widget.isMine ? AppColors.primary : Colors.white,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(99),
                        child: LinearProgressIndicator(
                          value: _isPlaying ? progress : 0.0,
                          minHeight: 6,
                          backgroundColor: fg.withValues(alpha: 0.18),
                          valueColor: AlwaysStoppedAnimation<Color>(
                            widget.isMine
                                ? AppColors.accent
                                : AppColors.primary,
                          ),
                        ),
                      ),
                      const SizedBox(height: 5),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            context.isUrduLocale
                                ? '0:${sec.toString().padLeft(2, '0')} وائس نوٹ'
                                : '0:${sec.toString().padLeft(2, '0')} voice note',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: fg.withValues(alpha: 0.78),
                            ),
                          ),
                          Text(
                            widget.timeStr,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: fg.withValues(alpha: 0.65),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (widget.message.body != null &&
                widget.message.body!.isNotEmpty) ...[
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                decoration: BoxDecoration(
                  color: widget.isMine
                      ? Colors.white.withValues(alpha: 0.12)
                      : sem.creamCard,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.message.body!,
                      style: theme.textTheme.bodySmall?.copyWith(color: fg),
                    ),
                    if (widget.message.translatedBody != null &&
                        widget.message.translatedBody!.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        widget.message.translatedBody!,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: widget.isMine
                              ? AppColors.accent
                              : (theme.brightness == Brightness.dark
                                  ? AppColors.aiPinkInkDark
                                  : AppColors.aiPinkInk),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _OfferMessageCard extends StatelessWidget {
  const _OfferMessageCard({
    required this.message,
    required this.timeStr,
    required this.pendingOffer,
    required this.priceMin,
    required this.priceMax,
    required this.currentUserRole,
    required this.onAcceptOffer,
    required this.onCounterOffer,
    required this.isUrdu,
  });

  final ChatMessageModel message;
  final String timeStr;
  final PriceOfferModel? pendingOffer;
  final int? priceMin;
  final int? priceMax;
  final String? currentUserRole;
  final VoidCallback? onAcceptOffer;
  final VoidCallback? onCounterOffer;
  final bool isUrdu;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final sem = context.semanticColors;
    final canRespond = pendingOffer != null &&
        pendingOffer!.isPending &&
        pendingOffer!.proposedByRole != currentUserRole;
    final amountText = pendingOffer != null
        ? 'Rs ${NumberFormat('#,##0').format(pendingOffer!.amount)}'
        : (message.body ?? 'Price offer');
    final withinFair = pendingOffer != null &&
        priceMin != null &&
        priceMax != null &&
        pendingOffer!.amount >= priceMin! &&
        pendingOffer!.amount <= priceMax!;

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: sem.surfaceElevated,
        borderRadius: AppSpacing.borderRadiusLg,
        border: Border.all(
          color: theme.colorScheme.primary.withValues(alpha: 0.35),
          width: 1.5,
        ),
        boxShadow: AppSpacing.cardShadow(theme.brightness),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.local_offer_rounded,
                size: 16,
                color: theme.colorScheme.primary,
              ),
              const SizedBox(width: 6),
              Text(
                isUrdu ? 'قیمت کی تجویز' : 'Price offer',
                style: theme.textTheme.labelMedium?.copyWith(
                  color: theme.colorScheme.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              if (withinFair)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: sem.successSurface,
                    borderRadius: AppSpacing.borderRadiusPill,
                  ),
                  child: Text(
                    isUrdu ? 'مناسب قیمت' : 'Within fair range',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: sem.success,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            amountText,
            style: theme.textTheme.headlineLarge?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          if (message.body != null && message.body!.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              message.body!,
              style: theme.textTheme.bodySmall?.copyWith(color: sem.textMuted),
            ),
          ],
          if (canRespond) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton(
                    onPressed: onAcceptOffer,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      minimumSize: const Size.fromHeight(44),
                    ),
                    child: Text(isUrdu ? 'منظور کریں' : 'Accept'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton(
                    onPressed: onCounterOffer,
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(44),
                    ),
                    child: Text(isUrdu ? 'نئی قیمت' : 'Counter'),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 4),
          Align(
            alignment: Alignment.centerRight,
            child: Text(
              timeStr,
              style: theme.textTheme.labelSmall?.copyWith(color: sem.textMuted),
            ),
          ),
        ],
      ),
    );
  }
}
