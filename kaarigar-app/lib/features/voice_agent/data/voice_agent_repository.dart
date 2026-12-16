import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../models/voice_intent_model.dart';

class VoiceAgentRepository {
  VoiceAgentRepository(this._apiClient);

  final ApiClient _apiClient;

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
