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

/// WM1 — Incoming Urgent Job Call Alert with 45s countdown, bundled ringtone,
/// Urdu/English TTS read-out, fair price range, and big Accept / Decline buttons.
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
        ? 'Rs ${_numFmt.format(b.priceMin)} – ${_numFmt.format(b.priceMax)}'
        : 'Rs ${_numFmt.format(b.effectivePrice)}';

    return Scaffold(
      backgroundColor: AppColors.primaryDark,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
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
                          color: AppColors.primaryDark,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          loc.t('NEW URGENT JOB', 'نئی فوری درخواست'),
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: AppColors.primaryDark,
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
              // Countdown ring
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
                          style: theme.textTheme.displaySmall?.copyWith(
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
              // Request details card
              Container(
                padding: const EdgeInsets.all(AppSpacing.lg),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.08),
                  borderRadius: AppSpacing.borderRadiusLg,
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.16),
                  ),
                ),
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
                            color: AppColors.aiPink,
                            borderRadius: AppSpacing.borderRadiusPill,
                          ),
                          child: Text(
                            priceLabel,
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: AppColors.aiPinkInk,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      b.description,
                      style: theme.textTheme.bodyLarge?.copyWith(
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        const Icon(
                          Icons.location_on_outlined,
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
              const Spacer(),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _choose(IncomingAlertChoice.decline),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: const BorderSide(color: Colors.white38),
                        minimumSize: const Size.fromHeight(56),
                        shape: RoundedRectangleBorder(
                          borderRadius: AppSpacing.borderRadiusMd,
                        ),
                      ),
                      icon: const Icon(Icons.close_rounded),
                      label: Text(loc.t('Decline', 'انکار')),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    flex: 2,
                    child: ElevatedButton.icon(
                      onPressed: () => _choose(IncomingAlertChoice.accept),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.accent,
                        foregroundColor: AppColors.primaryDark,
                        minimumSize: const Size.fromHeight(56),
                        shape: RoundedRectangleBorder(
                          borderRadius: AppSpacing.borderRadiusMd,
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
    );
  }
}
