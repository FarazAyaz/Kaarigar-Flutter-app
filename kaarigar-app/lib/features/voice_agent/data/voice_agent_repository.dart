import '../../../core/constants/app_constants.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../../customer/models/public_worker_model.dart';
import '../models/voice_intent_model.dart';

class GuestBuddyReply {
  const GuestBuddyReply({
    required this.replyText,
    this.requiresAuth = false,
    this.authReason,
    this.suggestedCategory,
    this.workers = const [],
    this.quickReplies = const [],
    this.source = 'rule_based',
  });

  final String replyText;
  final bool requiresAuth;
  final String? authReason;
  final ServiceCategory? suggestedCategory;
  final List<PublicWorkerModel> workers;
  final List<String> quickReplies;
  final String source;

  factory GuestBuddyReply.fromJson(Map<String, dynamic> json) {
    final rawWorkers = json['workers'];
    final rawQuick = json['quickReplies'];
    return GuestBuddyReply(
      replyText: json['replyText']?.toString() ?? '',
      requiresAuth: json['requiresAuth'] == true,
      authReason: json['authReason']?.toString(),
      suggestedCategory:
          ServiceCategory.fromApi(json['suggestedCategory']?.toString()),
      workers: rawWorkers is List
          ? rawWorkers
              .whereType<Map<String, dynamic>>()
              .map(PublicWorkerModel.fromJson)
              .toList()
          : const [],
      quickReplies: rawQuick is List
          ? rawQuick.map((e) => e.toString()).toList()
          : const [],
      source: json['source']?.toString() ?? 'rule_based',
    );
  }
}

class VoiceAgentRepository {
  VoiceAgentRepository(this._apiClient);

  final ApiClient _apiClient;

  /// Public text-based guest assistant endpoint (`POST /agent/guest`, no JWT required).
  Future<GuestBuddyReply> sendGuestBuddyMessage({
    required String message,
    required String locale,
  }) async {
    final response = await _apiClient.post(
      '/agent/guest',
      body: {
        'message': message.trim(),
        'locale': locale,
      },
      authenticated: false,
    );

    final data = response.data;
    if (data is Map<String, dynamic>) {
      return GuestBuddyReply.fromJson(data);
    }
    throw ApiException.unexpected('Unexpected assistant response.');
  }

  /// Sends a speech or typed turn to server-side `POST /agent/parse` with
  /// session memory. LLM API keys stay strictly on the backend server.
  Future<VoiceBookingIntent> parseTranscript({
    required String transcript,
    required VoiceLocale locale,
    String? sessionId,
    bool resetSession = false,
  }) async {
    final response = await _apiClient.post(
      '/agent/parse',
      body: {
        'transcript': transcript.trim(),
        'locale': locale.bcp47,
        'timezoneOffsetMinutes': DateTime.now().timeZoneOffset.inMinutes,
        if (sessionId != null && sessionId.isNotEmpty) 'sessionId': sessionId,
        if (resetSession) 'resetSession': true,
      },
    );

    final data = response.data;
    if (data is Map<String, dynamic>) {
      return VoiceBookingIntent.fromJson(data);
    }
    throw ApiException.unexpected('Unexpected voice assistant response.');
  }

  /// Executes or cancels a pending action ONLY after explicit user confirmation.
  Future<VoiceConfirmOutcome> confirmAction({
    required String sessionId,
    required String actionType,
    required bool confirm,
    required VoiceLocale locale,
    Map<String, dynamic>? payload,
  }) async {
    final response = await _apiClient.post(
      '/agent/confirm',
      body: {
        'sessionId': sessionId,
        'actionType': actionType,
        'confirm': confirm,
        'locale': locale.bcp47,
        'payload': ?payload,
      },
    );

    final data = response.data;
    if (data is Map<String, dynamic>) {
      return VoiceConfirmOutcome.fromJson(data);
    }
    throw ApiException.unexpected('Unexpected confirmation response.');
  }

  /// Clears server-side session memory when starting a fresh conversation.
  Future<void> resetServerSession({String? sessionId}) async {
    try {
      await _apiClient.post(
        '/agent/reset',
        body: {
          if (sessionId != null && sessionId.isNotEmpty) 'sessionId': sessionId,
        },
      );
    } catch (_) {
      // Best-effort cleanup; never crash on offline reset.
    }
  }
}
