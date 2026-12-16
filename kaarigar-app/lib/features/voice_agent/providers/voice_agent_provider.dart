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
  VoiceLocale _locale = VoiceLocale.urdu;
  String _liveTranscript = '';
  String? _sessionId;
  VoiceBookingIntent? _intent;
  BookingPrefill? _activePrefill;
  String? _errorMessage;
  bool _permissionPermanentlyDenied = false;
  bool _isSpeaking = false;
  bool _isConfirmingAction = false;
  String _lastAssistantReply = '';
  String? _lastFailedTranscript;
  List<VoiceChatMessage> _messages = const [];
  List<String> _quickReplies = const [];
  List<VoiceWorkerMatch> _workers = const [];
  List<VoiceBookingSummary> _bookings = const [];
  VoicePendingAction? _pendingAction;
  VoiceUiAction? _uiAction;
  bool _isDisposed = false;

  VoiceAgentStage get stage => _stage;
  VoiceLocale get locale => _locale;
  String get liveTranscript => _liveTranscript;
  String? get sessionId => _sessionId;
  VoiceBookingIntent? get intent => _intent;
  BookingPrefill? get activePrefill => _activePrefill;
  String? get errorMessage => _errorMessage;
  bool get permissionPermanentlyDenied => _permissionPermanentlyDenied;
  bool get isSpeaking => _isSpeaking;
  bool get isConfirmingAction => _isConfirmingAction;
  bool get isListening => _stage == VoiceAgentStage.listening;
  bool get isProcessing => _stage == VoiceAgentStage.processing;
  String get lastAssistantReply => _lastAssistantReply;
  String? get lastFailedTranscript => _lastFailedTranscript;
  List<VoiceChatMessage> get messages => _messages;
  List<String> get quickReplies => _quickReplies;
  List<VoiceWorkerMatch> get workers => _workers;
  List<VoiceBookingSummary> get bookings => _bookings;
  VoicePendingAction? get pendingAction => _pendingAction;
  VoiceUiAction? get uiAction => _uiAction;
  String? get ttsWarning => voiceService is DeviceVoiceService
      ? (voiceService as DeviceVoiceService).lastTtsWarning
      : null;

  void _safeNotify() {
    if (!_isDisposed) notifyListeners();
  }

  void setLocale(VoiceLocale next) {
    if (_locale == next) return;
    _locale = next;
    _safeNotify();
  }

  Future<bool> openMicrophoneSettings() =>
      DeviceVoiceService.openMicrophoneSettings();

  Future<void> startListening() async {
    _errorMessage = null;
    _permissionPermanentlyDenied = false;
    _liveTranscript = '';

    await stopSpeaking();

    final init = await voiceService.initializeSpeech();
    if (_isDisposed) return;

    if (!init.available) {
      _stage = init.permissionDenied
          ? VoiceAgentStage.permissionDenied
          : VoiceAgentStage.error;
      _permissionPermanentlyDenied = init.permanentlyDenied;
      _errorMessage = init.message ??
          (_locale == VoiceLocale.urdu
              ? 'مائیکروفون دستیاب نہیں۔ آپ نیچے لکھ کر بھی بات کر سکتے ہیں۔'
              : 'Microphone is unavailable. You can type your request below.');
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
          if (isFinal &&
              words.trim().isNotEmpty &&
              _stage == VoiceAgentStage.listening) {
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
              _stage = _messages.isNotEmpty
                  ? VoiceAgentStage.review
                  : VoiceAgentStage.idle;
              _errorMessage = _locale == VoiceLocale.urdu
                  ? 'آواز سنائی نہیں دی۔ مائیک دبا کر دوبارہ بولیں یا نیچے لکھ دیں۔'
                  : 'No speech detected. Tap the microphone and try again, or type below.';
              _safeNotify();
            }
          }
        },
      );
    } catch (_) {
      _stage = VoiceAgentStage.error;
      _errorMessage = _locale == VoiceLocale.urdu
          ? 'آواز شروع نہ ہو سکی۔ دوبارہ کوشش کریں یا نیچے لکھ دیں۔'
          : 'Could not start voice capture. Try again or type your request below.';
      _safeNotify();
    }
  }

  Future<void> stopListeningAndParse() async {
    await voiceService.stopListening();
    if (_liveTranscript.trim().isNotEmpty) {
      await parseTranscript(_liveTranscript);
    } else {
      _stage =
          _messages.isNotEmpty ? VoiceAgentStage.review : VoiceAgentStage.idle;
      _errorMessage = _locale == VoiceLocale.urdu
          ? 'ابھی کچھ ریکارڈ نہیں ہوا۔ مائیک دبا کر بولیں۔'
          : 'Nothing captured yet. Tap the microphone and speak.';
      _safeNotify();
    }
  }

  Future<void> stopListeningOnly() async {
    await voiceService.stopListening();
    if (_stage == VoiceAgentStage.listening) {
      _stage =
          _messages.isNotEmpty ? VoiceAgentStage.review : VoiceAgentStage.idle;
      _safeNotify();
    }
  }

  Future<void> parseTranscript(
    String transcript, {
    bool speakReply = true,
  }) async {
    final cleaned = transcript.trim();
    if (cleaned.length < 2) {
      _stage = VoiceAgentStage.error;
      _errorMessage = _locale == VoiceLocale.urdu
          ? 'براہ کرم تھوڑی اور واضح بات بولیں یا لکھیں۔'
          : 'Please speak or type a bit more detail about what you need.';
      _safeNotify();
      return;
    }

    await voiceService.stopListening();
    _liveTranscript = cleaned;
    _lastFailedTranscript = null;
    _stage = VoiceAgentStage.processing;
    _errorMessage = null;

    // Show user turn immediately in conversation thread
    _messages = [
      ..._messages,
      VoiceChatMessage(
        role: 'user',
        text: cleaned,
        timestamp: DateTime.now(),
      ),
    ];
    _safeNotify();

    try {
      final parsed = await repository.parseTranscript(
        transcript: cleaned,
        locale: _locale,
        sessionId: _sessionId,
      );
      if (_isDisposed) return;

      _sessionId = parsed.sessionId ?? _sessionId;
      _intent = parsed;
      _lastAssistantReply = parsed.replyText;
      _quickReplies = parsed.quickReplies;
      _workers = parsed.workers;
      _bookings = parsed.bookings;
      _pendingAction = parsed.pendingAction;
      _uiAction = parsed.uiAction;

      if (parsed.messages.isNotEmpty) {
        _messages = parsed.messages;
      } else {
        _messages = [
          ..._messages,
          VoiceChatMessage(
            role: 'assistant',
            text: parsed.replyText,
            timestamp: DateTime.now(),
          ),
        ];
      }

      _stage = VoiceAgentStage.review;
      _safeNotify();

      if (speakReply) {
        final replyIsUrdu =
            RegExp(r'[\u0600-\u06FF]').hasMatch(parsed.replyText);
        await speakConfirmation(
          parsed.replyText,
          overrideLocale: replyIsUrdu ? VoiceLocale.urdu : _locale,
        );
      }
    } on ApiException catch (e) {
      _lastFailedTranscript = cleaned;
      _stage =
          _messages.length > 1 ? VoiceAgentStage.review : VoiceAgentStage.error;
      _errorMessage = e.message;
      _safeNotify();
    } catch (_) {
      _lastFailedTranscript = cleaned;
      _stage =
          _messages.length > 1 ? VoiceAgentStage.review : VoiceAgentStage.error;
      _errorMessage = _locale == VoiceLocale.urdu
          ? 'اس وقت رابطہ نہیں ہو سکا۔ انٹرنیٹ چیک کر کے دوبارہ کوشش کریں۔'
          : 'Could not reach the assistant right now. Please try again.';
      _safeNotify();
    }
  }

  Future<void> retryLastFailedTurn({bool speakReply = false}) async {
    final failed = _lastFailedTranscript;
    if (failed == null || failed.trim().isEmpty || isProcessing) return;
    // Drop the dangling failed user bubble before retrying so it isn't duplicated
    if (_messages.isNotEmpty &&
        _messages.last.isUser &&
        _messages.last.text == failed) {
      _messages = _messages.sublist(0, _messages.length - 1);
    }
    await parseTranscript(failed, speakReply: speakReply);
  }

  /// Executes or declines a server-prepared pending action (create booking,
  /// cancel booking, or worker availability update) ONLY after explicit confirmation.
  Future<VoiceConfirmOutcome?> confirmPendingAction({
    required bool confirm,
    Map<String, dynamic>? payloadOverride,
  }) async {
    final pending = _pendingAction;
    final sid = _sessionId;
    if (pending == null || sid == null || _isConfirmingAction) return null;

    _isConfirmingAction = true;
    _errorMessage = null;
    _safeNotify();

    try {
      final outcome = await repository.confirmAction(
        sessionId: sid,
        actionType: pending.type,
        confirm: confirm,
        locale: _locale,
        payload: payloadOverride ?? pending.payload,
      );
      if (_isDisposed) return null;

      _pendingAction = null;
      _intent = _intent?.copyWith(clearPendingAction: true);
      if (outcome.uiAction != null) {
        _uiAction = outcome.uiAction;
      }
      if (outcome.booking != null) {
        _bookings = [outcome.booking!];
      }
      if (outcome.replyText.isNotEmpty) {
        _lastAssistantReply = outcome.replyText;
        _messages = [
          ..._messages,
          VoiceChatMessage(
            role: 'assistant',
            text: outcome.replyText,
            timestamp: DateTime.now(),
          ),
        ];
      }
      _isConfirmingAction = false;
      _safeNotify();

      if (outcome.replyText.isNotEmpty) {
        final replyIsUrdu =
            RegExp(r'[\u0600-\u06FF]').hasMatch(outcome.replyText);
        await speakConfirmation(
          outcome.replyText,
          overrideLocale: replyIsUrdu ? VoiceLocale.urdu : _locale,
        );
      }
      return outcome;
    } on ApiException catch (e) {
      _isConfirmingAction = false;
      _errorMessage = e.message;
      _safeNotify();
      return null;
    } catch (_) {
      _isConfirmingAction = false;
      _errorMessage = _locale == VoiceLocale.urdu
          ? 'عمل مکمل نہیں ہو سکا۔ دوبارہ کوشش کریں۔'
          : 'Could not complete this action right now. Please try again.';
      _safeNotify();
      return null;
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

  Future<void> speakConfirmation(
    String text, {
    VoiceLocale? overrideLocale,
  }) async {
    if (text.trim().isEmpty) return;
    _isSpeaking = true;
    _safeNotify();
    try {
      await voiceService.speak(text, locale: overrideLocale ?? _locale);
    } finally {
      _isSpeaking = false;
      _safeNotify();
    }
  }

  Future<void> repeatLastResponse() async {
    if (_lastAssistantReply.trim().isEmpty) return;
    final replyIsUrdu =
        RegExp(r'[\u0600-\u06FF]').hasMatch(_lastAssistantReply);
    await speakConfirmation(
      _lastAssistantReply,
      overrideLocale: replyIsUrdu ? VoiceLocale.urdu : _locale,
    );
  }

  Future<void> stopSpeaking() async {
    await voiceService.stopSpeaking();
    _isSpeaking = false;
    _safeNotify();
  }

  /// Called when the voice modal is dismissed so mic/TTS never keep running.
  Future<void> stopActiveAudio() async {
    await voiceService.stopListening();
    await voiceService.stopSpeaking();
    _isSpeaking = false;
    if (_stage == VoiceAgentStage.listening) {
      _stage =
          _messages.isNotEmpty ? VoiceAgentStage.review : VoiceAgentStage.idle;
    }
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

  Future<void> resetSession({bool notifyServer = false}) async {
    final prevSession = _sessionId;
    await voiceService.stopListening();
    await voiceService.stopSpeaking();
    _stage = VoiceAgentStage.idle;
    _liveTranscript = '';
    _sessionId = null;
    _intent = null;
    _errorMessage = null;
    _permissionPermanentlyDenied = false;
    _isSpeaking = false;
    _isConfirmingAction = false;
    _lastAssistantReply = '';
    _lastFailedTranscript = null;
    _messages = const [];
    _quickReplies = const [];
    _workers = const [];
    _bookings = const [];
    _pendingAction = null;
    _uiAction = null;
    _safeNotify();
    if (notifyServer && prevSession != null) {
      await repository.resetServerSession(sessionId: prevSession);
    }
  }

  void resetAll() {
    _stage = VoiceAgentStage.idle;
    _liveTranscript = '';
    _sessionId = null;
    _intent = null;
    _activePrefill = null;
    _errorMessage = null;
    _permissionPermanentlyDenied = false;
    _isSpeaking = false;
    _isConfirmingAction = false;
    _lastAssistantReply = '';
    _lastFailedTranscript = null;
    _messages = const [];
    _quickReplies = const [];
    _workers = const [];
    _bookings = const [];
    _pendingAction = null;
    _uiAction = null;
    _safeNotify();
  }

  @override
  void dispose() {
    _isDisposed = true;
    voiceService.dispose();
    super.dispose();
  }
}
