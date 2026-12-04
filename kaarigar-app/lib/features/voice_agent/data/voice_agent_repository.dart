import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../models/voice_intent_model.dart';

class VoiceAgentRepository {
  VoiceAgentRepository(this._apiClient);

  final ApiClient _apiClient;

  /// Sends the speech transcript to server-side `POST /agent/parse`.
  /// LLM API keys stay strictly on the backend server.
  Future<VoiceBookingIntent> parseTranscript({
    required String transcript,
    required VoiceLocale locale,
  }) async {
    final response = await _apiClient.post(
      '/agent/parse',
      body: {
        'transcript': transcript.trim(),
        'locale': locale.bcp47,
        'timezoneOffsetMinutes': DateTime.now().timeZoneOffset.inMinutes,
      },
    );

    final data = response.data;
    if (data is Map<String, dynamic>) {
      return VoiceBookingIntent.fromJson(data);
    }
    throw ApiException.unexpected('Unexpected voice assistant response.');
  }
}
