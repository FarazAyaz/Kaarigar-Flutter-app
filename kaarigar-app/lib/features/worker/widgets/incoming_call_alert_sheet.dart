import 'dart:async';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../../core/localization/locale_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../bookings/models/booking_model.dart';
import '../../voice_agent/models/voice_intent_model.dart';
import '../../voice_agent/providers/voice_agent_provider.dart';

enum IncomingAlertChoice { accept, decline, dismissed }

/// Urgent Incoming Job Call Alert in rich Deep Teal with 45s countdown ring,
/// bundled ringtone, Urdu/English TTS read-out, and high-contrast Accept / Decline actions.
class IncomingCallAlertSheet extends StatefulWidget {
  const IncomingCallAlertSheet({super.key, required this.booking});

  final BookingModel booking;

  static Future<IncomingAlertChoice?> show(
    BuildContext context, {
    required BookingModel booking,
  }) {
    return showGeneralDialog<IncomingAlertChoice>(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.black.withValues(alpha: 0.78),
      transitionDuration: const Duration(milliseconds: 240),
      pageBuilder: (_, _, _) => IncomingCallAlertSheet(booking: booking),
    );
  }

  @override
  State<IncomingCallAlertSheet> createState() => _IncomingCallAlertSheetState();
}

class _IncomingCallAlertSheetState extends State<IncomingCallAlertSheet> {
  final AudioPlayer _ringPlayer = AudioPlayer();
  Timer? _countdownTimer;
  late int _secondsLeft;

  static final _numFmt = NumberFormat('#,##0');

  @override
  void initState() {
    super.initState();
    final expires = widget.booking.requestExpiresAt;
    if (expires != null) {
      final diff = expires.difference(DateTime.now()).inSeconds;
      _secondsLeft = diff.clamp(5, 45);
    } else {
      _secondsLeft = 45;
    }

    unawaited(_startRingAndSpeak());
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      if (_secondsLeft <= 1) {
        _countdownTimer?.cancel();
        _stopRing();
        Navigator.of(context).pop(IncomingAlertChoice.dismissed);
        return;
      }
      setState(() => _secondsLeft -= 1);
    });
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _stopRing();
    unawaited(_ringPlayer.dispose());
    super.dispose();
  }

  Future<void> _startRingAndSpeak() async {
    HapticFeedback.heavyImpact();
    try {
      await _ringPlayer.setReleaseMode(ReleaseMode.loop);
      await _ringPlayer.play(AssetSource('audio/ring.wav'));
    } catch (_) {}

    if (!mounted) return;
    try {
      final loc = context.read<LocaleProvider>();
      final voice = context.read<VoiceAgentProvider>();
      voice.setLocale(loc.isUrdu ? VoiceLocale.urdu : VoiceLocale.english);
      final msg = loc.isUrdu
          ? 'نیا کام آیا ہے! ${widget.booking.customerName}، پتہ ${widget.booking.address}۔ کام: ${widget.booking.description}'
          : 'New urgent job request from ${widget.booking.customerName} at ${widget.booking.address}. ${widget.booking.description}';
      unawaited(voice.speakConfirmation(msg));
    } catch (_) {}
  }

  void _stopRing() {
    try {
      unawaited(_ringPlayer.stop());
    } catch (_) {}
  }

  void _choose(IncomingAlertChoice choice) {
    HapticFeedback.mediumImpact();
    _stopRing();
    Navigator.of(context).pop(choice);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final loc = context.watch<LocaleProvider>();
    final b = widget.booking;
    final progress = (_secondsLeft / 45.0).clamp(0.0, 1.0);
    final priceLabel = (b.priceMin != null && b.priceMax != null)
        ? 'PKR ${_numFmt.format(b.priceMin)} – ${_numFmt.format(b.priceMax)}'
        : 'PKR ${_numFmt.format(b.effectivePrice)}';

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [AppColors.primary, AppColors.primaryDark, AppColors.primaryDeeper],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.accent,
                        borderRadius: AppSpacing.borderRadiusPill,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.notifications_active_rounded,
                            size: 16,
                            color: AppColors.slate900,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            loc.t('NEW JOB REQUEST', 'نئی فوری درخواست'),
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: AppColors.slate900,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      tooltip: 'Mute ringtone',
                      color: Colors.white70,
                      onPressed: _stopRing,
                      icon: const Icon(Icons.volume_off_rounded),
                    ),
                  ],
                ),
                const Spacer(),
                Center(
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      SizedBox(
                        width: 112,
                        height: 112,
                        child: CircularProgressIndicator(
                          value: progress,
                          strokeWidth: 7,
                          backgroundColor: Colors.white24,
                          valueColor: const AlwaysStoppedAnimation<Color>(
                            AppColors.accent,
                          ),
                        ),
                      ),
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '${_secondsLeft}s',
                            style: theme.textTheme.displayMedium?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            loc.t('left', 'باقی'),
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: Colors.white70,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                Container(
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.2),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        height: 96,
                        width: double.infinity,
                        child: Image.asset(
                          'assets/images/home_illustration.jpg',
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => const SizedBox.shrink(),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    b.customerName,
                                    style: theme.textTheme.headlineSmall?.copyWith(
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.accent,
                                    borderRadius: AppSpacing.borderRadiusPill,
                                  ),
                                  child: Text(
                                    priceLabel,
                                    style: theme.textTheme.labelMedium?.copyWith(
                                      color: AppColors.slate900,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              b.description,
                              style: theme.textTheme.bodyLarge?.copyWith(
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                const Icon(
                                  Icons.location_on_rounded,
                                  size: 18,
                                  color: AppColors.accent,
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    b.address,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: Colors.white70,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const Spacer(),
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () => _choose(IncomingAlertChoice.decline),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.errorDark,
                          foregroundColor: Colors.white,
                          minimumSize: const Size.fromHeight(56),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        icon: const Icon(Icons.close_rounded),
                        label: Text(
                          loc.t('Decline', 'انکار'),
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      flex: 2,
                      child: ElevatedButton.icon(
                        onPressed: () => _choose(IncomingAlertChoice.accept),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.success,
                          foregroundColor: Colors.white,
                          minimumSize: const Size.fromHeight(56),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        icon: const Icon(Icons.check_circle_rounded),
                        label: Text(
                          loc.t('Accept Job', 'کام قبول کریں'),
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 16,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
