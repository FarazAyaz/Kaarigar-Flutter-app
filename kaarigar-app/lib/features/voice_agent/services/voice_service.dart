import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:speech_to_text/speech_to_text.dart';
import '../models/voice_intent_model.dart';

class VoiceInitResult {
  const VoiceInitResult({
    required this.available,
    this.permissionDenied = false,
    this.permanentlyDenied = false,
    this.message,
  });

  final bool available;
  final bool permissionDenied;
  final bool permanentlyDenied;
  final String? message;
}

/// Modular Speech-to-Text + Text-to-Speech interface for the Voice Agent.
abstract class VoiceService {
  bool get isListening;

  Future<VoiceInitResult> initializeSpeech();

  Future<void> startListening({
    required VoiceLocale locale,
    required void Function(String words, bool isFinal) onResult,
    void Function(String errorMessage, bool isPermissionError)? onError,
    VoidCallback? onDone,
  });

  Future<void> stopListening();

  Future<void> speak(String text, {required VoiceLocale locale});

  Future<void> stopSpeaking();

  Future<void> dispose();
}

/// Real device implementation backed by `speech_to_text`, `flutter_tts`,
/// and `permission_handler`.
class DeviceVoiceService implements VoiceService {
  DeviceVoiceService({
    SpeechToText? speechToText,
    FlutterTts? flutterTts,
  })  : _speech = speechToText ?? SpeechToText(),
        _tts = flutterTts ?? FlutterTts();

  final SpeechToText _speech;
  final FlutterTts _tts;

  bool _speechInitialized = false;
  bool _ttsConfigured = false;
  String? _lastTtsWarning;
  List<LocaleName> _locales = const [];
  void Function(String errorMessage, bool isPermissionError)? _errorCallback;
  VoidCallback? _doneCallback;

  String? get lastTtsWarning => _lastTtsWarning;

  @override
  bool get isListening => _speech.isListening;

  /// Opens OS App Settings so the user can re-enable microphone access after
  /// permanent permission denial.
  static Future<bool> openMicrophoneSettings() async {
    if (kIsWeb) return false;
    try {
      return await openAppSettings();
    } catch (_) {
      return false;
    }
  }

  @override
  Future<VoiceInitResult> initializeSpeech() async {
    // 1. Explicitly check/request microphone permission on mobile platforms.
    if (!kIsWeb) {
      try {
        var status = await Permission.microphone.status;
        if (!status.isGranted) {
          status = await Permission.microphone.request();
        }
        if (status.isPermanentlyDenied || status.isRestricted) {
          return const VoiceInitResult(
            available: false,
            permissionDenied: true,
            permanentlyDenied: true,
            message:
                'Microphone permission is blocked in phone settings. Tap "Open Settings" to allow microphone access, or type below.',
          );
        }
        if (!status.isGranted) {
          return const VoiceInitResult(
            available: false,
            permissionDenied: true,
            permanentlyDenied: false,
            message:
                'Microphone permission is required for voice commands. Please allow microphone access or type your request below.',
          );
        }
      } catch (_) {
        // Fall through to speech_to_text permission handling on unsupported platforms
      }
    }

    if (_speechInitialized && _speech.isAvailable) {
      return const VoiceInitResult(available: true);
    }

    try {
      final hasPermission = await _speech.hasPermission;
      final available = await _speech.initialize(
        onStatus: (status) {
          if (status == 'done' || status == 'notListening') {
            _doneCallback?.call();
          }
        },
        onError: (error) {
          final msg = error.errorMsg.toLowerCase();
          final denied = msg.contains('permission') ||
              msg.contains('not_allowed') ||
              msg.contains('audio');
          final noSpeech = msg.contains('no_match') ||
              msg.contains('speech_timeout') ||
              msg.contains('no_speech');
          final networkErr = msg.contains('network');

          final friendly = denied
              ? 'Microphone permission was denied. Allow microphone access or type below.'
              : noSpeech
                  ? 'No clear voice detected. Speak a little louder near the mic, or type below.'
                  : networkErr
                      ? 'Speech recognition needs an internet connection on this phone. You can type your message below.'
                      : 'Could not catch that clearly. Please tap the mic and try again, or type below.';

          _errorCallback?.call(friendly, denied);
        },
      );

      if (!available) {
        final permAfter = await _speech.hasPermission;
        final denied = !hasPermission && !permAfter;
        return VoiceInitResult(
          available: false,
          permissionDenied: denied,
          permanentlyDenied: false,
          message: denied
              ? 'Microphone permission is required for voice booking. Enable microphone access in app settings, or type your request below.'
              : 'Speech recognition is not available on this device/browser. You can still type your request below.',
        );
      }

      _speechInitialized = true;
      try {
        _locales = await _speech.locales();
      } catch (_) {
        _locales = const [];
      }
      return const VoiceInitResult(available: true);
    } catch (_) {
      return const VoiceInitResult(
        available: false,
        permissionDenied: false,
        message:
            'Speech recognition could not be started on this device. You can type your request below instead.',
      );
    }
  }

  String _resolveLocaleId(VoiceLocale requested) {
    if (_locales.isEmpty) return requested.sttId;
    final prefix = requested == VoiceLocale.urdu ? 'ur' : 'en';

    // Prefer Pakistan locale if installed on device.
    for (final loc in _locales) {
      final id = loc.localeId.toLowerCase();
      if (requested == VoiceLocale.urdu &&
          (id == 'ur_pk' || id == 'ur-pk')) {
        return loc.localeId;
      }
      if (requested == VoiceLocale.english &&
          (id == 'en_pk' || id == 'en-pk' || id == 'en_us' || id == 'en-us')) {
        return loc.localeId;
      }
    }

    for (final loc in _locales) {
      if (loc.localeId.toLowerCase().startsWith(prefix)) {
        return loc.localeId;
      }
    }

    return requested.sttId;
  }

  @override
  Future<void> startListening({
    required VoiceLocale locale,
    required void Function(String words, bool isFinal) onResult,
    void Function(String errorMessage, bool isPermissionError)? onError,
    VoidCallback? onDone,
  }) async {
    _errorCallback = onError;
    _doneCallback = onDone;

    await stopSpeaking();

    final localeId = _resolveLocaleId(locale);
    await _speech.listen(
      listenOptions: SpeechListenOptions(
        localeId: localeId,
        // Longer listening & pause windows prevent cutting off natural multi-sentence speech.
        listenFor: const Duration(seconds: 60),
        pauseFor: const Duration(seconds: 6),
        partialResults: true,
        cancelOnError: true,
        listenMode: ListenMode.dictation,
      ),
      onResult: (result) {
        onResult(result.recognizedWords, result.finalResult);
      },
    );
  }

  @override
  Future<void> stopListening() async {
    try {
      if (_speech.isListening) {
        await _speech.stop();
      }
    } catch (_) {}
  }

  Future<String> _resolveTtsLanguage(VoiceLocale requested) async {
    _lastTtsWarning = null;
    if (requested == VoiceLocale.english) return 'en-US';

    for (final candidate in const ['ur-PK', 'ur-IN', 'ur']) {
      try {
        final avail = await _tts.isLanguageAvailable(candidate);
        if (avail == true || avail == 1) {
          return candidate;
        }
      } catch (_) {}
    }

    _lastTtsWarning =
        'Urdu voice pack is not installed on this device; audio playback may use default speech voice.';
    return 'ur-PK';
  }

  @override
  Future<void> speak(String text, {required VoiceLocale locale}) async {
    if (text.trim().isEmpty) return;
    try {
      if (!_ttsConfigured) {
        await _tts.awaitSpeakCompletion(true);
        _ttsConfigured = true;
      }
      await _tts.stop();
      final resolvedLang = await _resolveTtsLanguage(locale);
      await _tts.setLanguage(resolvedLang);
      await _tts.setSpeechRate(locale == VoiceLocale.urdu ? 0.45 : 0.48);
      await _tts.setPitch(1.0);
      await _tts.speak(text);
    } catch (_) {
      // Ignore TTS failures on unsupported/headless devices.
    }
  }

  @override
  Future<void> stopSpeaking() async {
    try {
      await _tts.stop();
    } catch (_) {}
  }

  @override
  Future<void> dispose() async {
    await stopListening();
    await stopSpeaking();
  }
}
