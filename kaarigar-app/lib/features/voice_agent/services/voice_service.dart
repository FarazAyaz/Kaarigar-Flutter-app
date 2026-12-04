import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_to_text.dart';
import '../models/voice_intent_model.dart';

class VoiceInitResult {
  const VoiceInitResult({
    required this.available,
    this.permissionDenied = false,
    this.message,
  });

  final bool available;
  final bool permissionDenied;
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

/// Real device implementation backed by `speech_to_text` and `flutter_tts`.
class DeviceVoiceService implements VoiceService {
  DeviceVoiceService({
    SpeechToText? speechToText,
    FlutterTts? flutterTts,
  })  : _speech = speechToText ?? SpeechToText(),
        _tts = flutterTts ?? FlutterTts();

  final SpeechToText _speech;
  final FlutterTts _tts;

  bool _speechInitialized = false;
  List<LocaleName> _locales = const [];
  void Function(String errorMessage, bool isPermissionError)? _errorCallback;
  VoidCallback? _doneCallback;

  @override
  bool get isListening => _speech.isListening;

  @override
  Future<VoiceInitResult> initializeSpeech() async {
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
          _errorCallback?.call(
            denied
                ? 'Microphone permission was denied. Please allow microphone access or type your request below.'
                : 'Could not capture clear speech (${error.errorMsg}). Try again or type below.',
            denied,
          );
        },
      );

      if (!available) {
        final permAfter = await _speech.hasPermission;
        final denied = !hasPermission && !permAfter;
        return VoiceInitResult(
          available: false,
          permissionDenied: denied,
          message: denied
              ? 'Microphone permission is required for voice booking. Enable microphone access in app settings, or type your request below.'
              : 'Speech recognition is not available on this device/browser. You can still type your booking request below.',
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
        listenFor: const Duration(seconds: 25),
        pauseFor: const Duration(seconds: 3),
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

  @override
  Future<void> speak(String text, {required VoiceLocale locale}) async {
    if (text.trim().isEmpty) return;
    try {
      await _tts.stop();
      await _tts.setLanguage(locale.bcp47);
      await _tts.setSpeechRate(0.48);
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
