import 'package:flutter/foundation.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/network/api_exception.dart';
import '../data/voice_agent_repository.dart';
import '../models/voice_intent_model.dart';
import '../services/voice_service.dart';

enum VoiceAgentStage {
  idle,
  listening,
  processing,
  review,
  permissionDenied,
  error,
}

class VoiceAgentProvider extends ChangeNotifier {
  VoiceAgentProvider({
    required this.repository,
    required this.voiceService,
  });

  final VoiceAgentRepository repository;
  final VoiceService voiceService;

  VoiceAgentStage _stage = VoiceAgentStage.idle;
  VoiceLocale _locale = VoiceLocale.english;
  String _liveTranscript = '';
  VoiceBookingIntent? _intent;
  BookingPrefill? _activePrefill;
  String? _errorMessage;
  bool _isSpeaking = false;
  bool _isDisposed = false;

  VoiceAgentStage get stage => _stage;
  VoiceLocale get locale => _locale;
  String get liveTranscript => _liveTranscript;
  VoiceBookingIntent? get intent => _intent;
  BookingPrefill? get activePrefill => _activePrefill;
  String? get errorMessage => _errorMessage;
  bool get isSpeaking => _isSpeaking;
  bool get isListening => _stage == VoiceAgentStage.listening;
  bool get isProcessing => _stage == VoiceAgentStage.processing;

  void _safeNotify() {
    if (!_isDisposed) notifyListeners();
  }

  void setLocale(VoiceLocale next) {
    if (_locale == next) return;
    _locale = next;
    _safeNotify();
  }

  Future<void> startListening() async {
    _errorMessage = null;
    _intent = null;
    _liveTranscript = '';

    final init = await voiceService.initializeSpeech();
    if (_isDisposed) return;

    if (!init.available) {
      _stage = init.permissionDenied
          ? VoiceAgentStage.permissionDenied
          : VoiceAgentStage.error;
      _errorMessage = init.message ??
          'Microphone is unavailable. You can type your request below.';
      _safeNotify();
      return;
    }

    _stage = VoiceAgentStage.listening;
    _safeNotify();

    try {
      await voiceService.startListening(
        locale: _locale,
        onResult: (words, isFinal) {
          _liveTranscript = words;
          _safeNotify();
          if (isFinal && words.trim().isNotEmpty && _stage == VoiceAgentStage.listening) {
            parseTranscript(words);
          }
        },
        onError: (message, isPermissionError) {
          _stage = isPermissionError
              ? VoiceAgentStage.permissionDenied
              : VoiceAgentStage.error;
          _errorMessage = message;
          _safeNotify();
        },
        onDone: () {
          if (_stage == VoiceAgentStage.listening) {
            if (_liveTranscript.trim().isNotEmpty) {
              parseTranscript(_liveTranscript);
            } else {
              _stage = VoiceAgentStage.idle;
              _errorMessage = 'No speech detected. Tap the microphone and try again.';
              _safeNotify();
            }
          }
        },
      );
    } catch (_) {
      _stage = VoiceAgentStage.error;
      _errorMessage =
          'Could not start voice capture. Try again or type your request below.';
      _safeNotify();
    }
  }

  Future<void> stopListeningAndParse() async {
    await voiceService.stopListening();
    if (_liveTranscript.trim().isNotEmpty) {
      await parseTranscript(_liveTranscript);
    } else {
      _stage = VoiceAgentStage.idle;
      _errorMessage = 'Nothing captured yet. Tap the microphone and speak.';
      _safeNotify();
    }
  }

  Future<void> parseTranscript(String transcript) async {
    final cleaned = transcript.trim();
    if (cleaned.length < 2) {
      _stage = VoiceAgentStage.error;
      _errorMessage = 'Please speak or type a bit more detail about the service you need.';
      _safeNotify();
      return;
    }

    await voiceService.stopListening();
    _liveTranscript = cleaned;
    _stage = VoiceAgentStage.processing;
    _errorMessage = null;
    _safeNotify();

    try {
      final parsed = await repository.parseTranscript(
        transcript: cleaned,
        locale: _locale,
      );
      if (_isDisposed) return;

      _intent = parsed;
      _stage = VoiceAgentStage.review;
      _safeNotify();

      // Speak a brief voice confirmation right away via TTS.
      await speakConfirmation(parsed.replyText);
    } on ApiException catch (e) {
      _stage = VoiceAgentStage.error;
      _errorMessage = e.message;
      _safeNotify();
    } catch (_) {
      _stage = VoiceAgentStage.error;
      _errorMessage =
          'Could not understand your request right now. Please try again.';
      _safeNotify();
    }
  }

  void updateIntent({
    ServiceCategory? category,
    bool clearCategory = false,
    String? area,
    bool clearArea = false,
    DateTime? scheduledDate,
    bool clearDate = false,
    String? description,
  }) {
    final current = _intent;
    if (current == null) return;
    _intent = current.copyWith(
      category: category,
      clearCategory: clearCategory,
      area: area,
      clearArea: clearArea,
      scheduledDate: scheduledDate,
      clearDate: clearDate,
      description: description,
    );
    _safeNotify();
  }

  Future<void> speakConfirmation(String text) async {
    if (text.trim().isEmpty) return;
    _isSpeaking = true;
    _safeNotify();
    try {
      await voiceService.speak(text, locale: _locale);
    } finally {
      _isSpeaking = false;
      _safeNotify();
    }
  }

  Future<void> stopSpeaking() async {
    await voiceService.stopSpeaking();
    _isSpeaking = false;
    _safeNotify();
  }

  void setActivePrefill(BookingPrefill? prefill) {
    _activePrefill = prefill;
    _safeNotify();
  }

  void clearActivePrefill() {
    if (_activePrefill == null) return;
    _activePrefill = null;
    _safeNotify();
  }

  Future<void> resetSession() async {
    await voiceService.stopListening();
    await voiceService.stopSpeaking();
    _stage = VoiceAgentStage.idle;
    _liveTranscript = '';
    _intent = null;
    _errorMessage = null;
    _isSpeaking = false;
    _safeNotify();
  }

  void resetAll() {
    _stage = VoiceAgentStage.idle;
    _liveTranscript = '';
    _intent = null;
    _activePrefill = null;
    _errorMessage = null;
    _isSpeaking = false;
    _safeNotify();
  }

  @override
  void dispose() {
    _isDisposed = true;
    voiceService.dispose();
    super.dispose();
  }
}
