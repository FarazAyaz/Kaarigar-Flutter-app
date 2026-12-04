import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:record/record.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';

class RecordedVoiceNote {
  const RecordedVoiceNote({
    required this.bytes,
    required this.fileName,
    required this.durationSec,
  });

  final Uint8List bytes;
  final String fileName;
  final int durationSec;
}

/// WM4 — Voice Note Recording Bottom Sheet using `record`.
class VoiceRecordSheet extends StatefulWidget {
  const VoiceRecordSheet({
    super.key,
    this.isUrdu = false,
  });

  final bool isUrdu;

  static Future<RecordedVoiceNote?> show(
    BuildContext context, {
    bool isUrdu = false,
  }) {
    return showModalBottomSheet<RecordedVoiceNote>(
      context: context,
      isDismissible: false,
      enableDrag: false,
      backgroundColor: Colors.transparent,
      builder: (_) => VoiceRecordSheet(isUrdu: isUrdu),
    );
  }

  @override
  State<VoiceRecordSheet> createState() => _VoiceRecordSheetState();
}

class _VoiceRecordSheetState extends State<VoiceRecordSheet>
    with SingleTickerProviderStateMixin {
  final AudioRecorder _recorder = AudioRecorder();
  late final AnimationController _pulseCtrl;
  Timer? _timer;
  int _seconds = 0;
  bool _isRecording = false;
  bool _isFinishing = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 950),
    )..repeat(reverse: true);
    unawaited(_startRecording());
  }

  @override
  void dispose() {
    _timer?.cancel();
    _pulseCtrl.dispose();
    unawaited(_recorder.dispose());
    super.dispose();
  }

  Future<void> _startRecording() async {
    try {
      if (!kIsWeb) {
        final perm = await Permission.microphone.request();
        if (!perm.isGranted) {
          if (!mounted) return;
          setState(() {
            _error = widget.isUrdu
                ? 'مائیکروفون کی اجازت درکار ہے۔ براہ کرم سیٹنگز میں اجازت دیں۔'
                : 'Microphone permission is needed to record a voice note.';
          });
          return;
        }
      }

      final hasPerm = await _recorder.hasPermission();
      if (!hasPerm) {
        if (!mounted) return;
        setState(() {
          _error = widget.isUrdu
              ? 'مائیکروفون دستیاب نہیں ہے۔'
              : 'Microphone access was denied or unavailable.';
        });
        return;
      }

      String? filePath;
      if (!kIsWeb) {
        final dir = await getTemporaryDirectory();
        filePath =
            '${dir.path}/kaarigar_voice_${DateTime.now().millisecondsSinceEpoch}.m4a';
      }

      await _recorder.start(
        const RecordConfig(
          encoder: AudioEncoder.aacLc,
          bitRate: 64000,
          sampleRate: 22050,
        ),
        path: filePath ?? '',
      );

      if (!mounted) return;
      HapticFeedback.mediumImpact();
      setState(() => _isRecording = true);
      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted) return;
        setState(() => _seconds += 1);
        if (_seconds >= 60) {
          unawaited(_finishAndSend());
        }
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = widget.isUrdu
            ? 'آواز ریکارڈ کرنے میں مسئلہ آیا۔ آپ پیغام ٹائپ کر سکتے ہیں۔'
            : 'Could not start recording on this device. You can type a message instead.';
      });
    }
  }

  Future<void> _cancel() async {
    _timer?.cancel();
    try {
      if (_isRecording) {
        await _recorder.cancel();
      }
    } catch (_) {}
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _finishAndSend() async {
    if (_isFinishing || !_isRecording) return;
    setState(() => _isFinishing = true);
    _timer?.cancel();

    try {
      final path = await _recorder.stop();
      if (path == null || path.isEmpty) {
        if (mounted) Navigator.of(context).pop();
        return;
      }
      final bytes = await XFile(path).readAsBytes();
      if (bytes.isEmpty) {
        if (mounted) Navigator.of(context).pop();
        return;
      }
      final ext = kIsWeb ? 'webm' : 'm4a';
      final result = RecordedVoiceNote(
        bytes: bytes,
        fileName: 'voice_${DateTime.now().millisecondsSinceEpoch}.$ext',
        durationSec: _seconds < 1 ? 1 : _seconds,
      );
      if (mounted) {
        HapticFeedback.lightImpact();
        Navigator.of(context).pop(result);
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isFinishing = false;
        _error = widget.isUrdu
            ? 'آواز محفوظ نہ ہو سکی۔ دوبارہ کوشش کریں۔'
            : 'Could not save the recording. Please try again.';
      });
    }
  }

  String _formatDuration(int sec) {
    final m = sec ~/ 60;
    final s = sec % 60;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final sem = context.semanticColors;

    return SafeArea(
      top: false,
      child: Container(
        decoration: BoxDecoration(
          color: sem.surfaceElevated,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        ),
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 44,
              height: 4,
              decoration: BoxDecoration(
                color: sem.border,
                borderRadius: BorderRadius.circular(99),
              ),
            ),
            const SizedBox(height: 18),
            Text(
              _error != null
                  ? (widget.isUrdu ? 'مائیکروفون مسئلہ' : 'Microphone unavailable')
                  : (widget.isUrdu
                      ? 'آواز ریکارڈ ہو رہی ہے...'
                      : 'Recording voice note...'),
              style: theme.textTheme.headlineMedium,
            ),
            const SizedBox(height: 18),
            if (_error != null) ...[
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: sem.errorSurface,
                  borderRadius: AppSpacing.borderRadiusMd,
                ),
                child: Text(
                  _error!,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(color: sem.error),
                ),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: _cancel,
                  child: Text(widget.isUrdu ? 'بند کریں' : 'Close'),
                ),
              ),
            ] else ...[
              ScaleTransition(
                scale: Tween<double>(begin: 0.94, end: 1.08).animate(
                  CurvedAnimation(parent: _pulseCtrl, curve: Curves.easeInOut),
                ),
                child: Container(
                  width: 84,
                  height: 84,
                  decoration: BoxDecoration(
                    color: AppColors.error.withValues(alpha: 0.14),
                    shape: BoxShape.circle,
                  ),
                  child: Center(
                    child: Container(
                      width: 60,
                      height: 60,
                      decoration: const BoxDecoration(
                        color: AppColors.error,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.mic_rounded,
                        color: Colors.white,
                        size: 30,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                _formatDuration(_seconds),
                style: theme.textTheme.headlineLarge?.copyWith(
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(height: 6),
              Text(
                widget.isUrdu
                    ? 'زیادہ سے زیادہ 60 سیکنڈ'
                    : 'Up to 60 seconds • Translated automatically',
                style: theme.textTheme.bodySmall?.copyWith(color: sem.textMuted),
              ),
              const SizedBox(height: 22),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _isFinishing ? null : _cancel,
                      icon: const Icon(Icons.delete_outline_rounded),
                      label: Text(widget.isUrdu ? 'منسوخ کریں' : 'Cancel'),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(50),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed:
                          (_isRecording && !_isFinishing) ? _finishAndSend : null,
                      icon: _isFinishing
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.send_rounded),
                      label: Text(widget.isUrdu ? 'بھیجیں' : 'Send voice'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                        minimumSize: const Size.fromHeight(50),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
