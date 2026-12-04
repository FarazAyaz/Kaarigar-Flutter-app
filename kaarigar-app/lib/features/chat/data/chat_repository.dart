import 'dart:typed_data';
import '../../../core/network/api_client.dart';
import '../models/chat_message_model.dart';

class ChatRepository {
  ChatRepository(this._api);

  final ApiClient _api;

  Future<ChatPollResponse> getMessages(
    String bookingId, {
    String? after,
  }) async {
    final res = await _api.get(
      '/bookings/$bookingId/messages',
      queryParameters: {
        if (after != null && after.isNotEmpty) 'after': after,
      },
    );
    final data = (res.data as Map<String, dynamic>?) ?? const {};
    final rawMsgs = (data['messages'] as List<dynamic>?) ?? const [];
    final rawOffers = (data['offers'] as List<dynamic>?) ?? const [];

    return ChatPollResponse(
      messages: rawMsgs
          .whereType<Map<String, dynamic>>()
          .map(ChatMessageModel.fromJson)
          .toList(),
      offers: rawOffers
          .whereType<Map<String, dynamic>>()
          .map(PriceOfferModel.fromJson)
          .toList(),
      bookingStatus: data['bookingStatus']?.toString() ?? 'pending',
      agreedPrice: (data['agreedPrice'] as num?)?.toInt(),
      priceMin: (data['priceMin'] as num?)?.toInt(),
      priceMax: (data['priceMax'] as num?)?.toInt(),
      serverTime:
          data['serverTime']?.toString() ?? DateTime.now().toUtc().toIso8601String(),
    );
  }

  Future<ChatMessageModel> sendTextMessage(
    String bookingId,
    String body,
  ) async {
    final res = await _api.post(
      '/bookings/$bookingId/messages',
      body: {'body': body},
    );
    final data = res.data as Map<String, dynamic>;
    return ChatMessageModel.fromJson(data['message'] as Map<String, dynamic>);
  }

  Future<ChatMessageModel> sendVoiceMessage(
    String bookingId, {
    required Uint8List audioBytes,
    required String fileName,
    int? durationSec,
    String? caption,
  }) async {
    final res = await _api.sendMultipart(
      'POST',
      '/bookings/$bookingId/messages',
      fields: {
        if (durationSec != null) 'mediaDurationSec': durationSec.toString(),
        if (caption != null && caption.trim().isNotEmpty) 'body': caption.trim(),
      },
      files: [
        MultipartUploadFile(
          field: 'audio',
          bytes: audioBytes,
          fileName: fileName,
        ),
      ],
    );
    final data = res.data as Map<String, dynamic>;
    return ChatMessageModel.fromJson(data['message'] as Map<String, dynamic>);
  }

  Future<void> markRead(String bookingId) async {
    await _api.patch('/bookings/$bookingId/messages/read');
  }

  Future<PriceOfferModel> createPriceOffer(
    String bookingId,
    int amount,
  ) async {
    final res = await _api.post(
      '/bookings/$bookingId/offers',
      body: {'amount': amount},
    );
    final data = res.data as Map<String, dynamic>;
    return PriceOfferModel.fromJson(data['offer'] as Map<String, dynamic>);
  }

  Future<PriceOfferModel> respondToOffer(
    String offerId,
    String action,
  ) async {
    final res = await _api.patch(
      '/offers/$offerId',
      body: {'action': action},
    );
    final data = res.data as Map<String, dynamic>;
    return PriceOfferModel.fromJson(data['offer'] as Map<String, dynamic>);
  }

  Future<List<ChatThreadSummary>> listThreads() async {
    final res = await _api.get('/messages/threads');
    final data = (res.data as Map<String, dynamic>?) ?? const {};
    final raw = (data['threads'] as List<dynamic>?) ?? const [];
    return raw
        .whereType<Map<String, dynamic>>()
        .map(ChatThreadSummary.fromJson)
        .toList();
  }
}
