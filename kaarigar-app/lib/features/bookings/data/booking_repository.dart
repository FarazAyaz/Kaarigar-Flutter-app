import 'dart:typed_data';
import '../../../core/constants/app_constants.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../models/booking_model.dart';

class BookingRepository {
  BookingRepository(this._apiClient);

  final ApiClient _apiClient;

  Future<BookingModel> createBooking({
    required String workerId,
    required String description,
    required String address,
    required DateTime scheduledDate,
    BookingUrgency urgency = BookingUrgency.today,
    int? priceMin,
    int? priceMax,
    String? aiDiagnosis,
    List<String> photoUrls = const [],
  }) async {
    final response = await _apiClient.post(
      '/bookings',
      body: {
        'workerId': workerId,
        'description': description.trim(),
        'address': address.trim(),
        'scheduledDate': scheduledDate.toUtc().toIso8601String(),
        'urgency': urgency.apiValue,
        if (priceMin != null && priceMin >= 0) 'priceMin': priceMin,
        if (priceMax != null &&
            priceMax >= 0 &&
            (priceMin == null || priceMax >= priceMin))
          'priceMax': priceMax,
        if (aiDiagnosis != null && aiDiagnosis.trim().isNotEmpty)
          'aiDiagnosis': aiDiagnosis.trim(),
        if (photoUrls.isNotEmpty) 'photoUrls': photoUrls,
      },
    );
    return _parseSingleBooking(response.data, 'Unexpected booking creation response.');
  }

  Future<List<BookingModel>> fetchCustomerBookings({String? status}) async {
    final response = await _apiClient.get(
      '/bookings/me',
      queryParameters: {
        if (status != null && status != 'all') 'status': status,
      },
    );
    return _parseBookingsList(response.data);
  }

  Future<List<BookingModel>> fetchIncomingBookings({
    String? status,
    bool onlyPending = false,
  }) async {
    final response = await _apiClient.get(
      '/bookings/incoming',
      queryParameters: {
        if (status != null && status != 'all') 'status': status,
        if (onlyPending) 'onlyPending': 'true',
      },
    );
    return _parseBookingsList(response.data);
  }

  Future<BookingModel> fetchBookingById(String bookingId) async {
    final response = await _apiClient.get('/bookings/$bookingId');
    return _parseSingleBooking(response.data, 'Unexpected booking detail response.');
  }

  Future<BookingModel> acceptBooking(String bookingId) async {
    final response = await _apiClient.patch('/bookings/$bookingId/accept');
    return _parseSingleBooking(response.data, 'Unexpected accept response.');
  }

  Future<BookingModel> declineBooking(
    String bookingId, {
    String declineReasonCode = 'other',
    String? declineReason,
  }) async {
    final response = await _apiClient.patch(
      '/bookings/$bookingId/decline',
      body: {
        'declineReasonCode': declineReasonCode,
        if (declineReason != null && declineReason.trim().isNotEmpty)
          'declineReason': declineReason.trim(),
      },
    );
    return _parseSingleBooking(response.data, 'Unexpected decline response.');
  }

  Future<BookingModel> markOnTheWay(
    String bookingId, {
    int etaMinutes = 15,
  }) async {
    final response = await _apiClient.patch(
      '/bookings/$bookingId/on-the-way',
      body: {'etaMinutes': etaMinutes},
    );
    return _parseSingleBooking(response.data, 'Unexpected on-the-way response.');
  }

  Future<BookingModel> startJobWithCode(
    String bookingId,
    String code,
  ) async {
    final response = await _apiClient.post(
      '/bookings/$bookingId/start',
      body: {'code': code.trim()},
    );
    return _parseSingleBooking(response.data, 'Unexpected job start response.');
  }

  Future<BookingModel> completeBooking(
    String bookingId, {
    int? cashReceived,
    Uint8List? completionPhotoBytes,
    String? completionPhotoName,
  }) async {
    if (completionPhotoBytes != null && completionPhotoBytes.isNotEmpty) {
      final response = await _apiClient.sendMultipart(
        'PATCH',
        '/bookings/$bookingId/complete',
        fields: {
          if (cashReceived != null) 'cashReceived': cashReceived.toString(),
        },
        files: [
          MultipartUploadFile(
            field: 'completionPhoto',
            bytes: completionPhotoBytes,
            fileName: completionPhotoName ?? 'completion.jpg',
          ),
        ],
      );
      return _parseSingleBooking(response.data, 'Unexpected complete response.');
    }

    final response = await _apiClient.patch(
      '/bookings/$bookingId/complete',
      body: {
        'cashReceived': ?cashReceived,
      },
    );
    return _parseSingleBooking(response.data, 'Unexpected complete response.');
  }

  Future<BookingModel> updateBookingStatus({
    required String bookingId,
    required BookingStatus status,
    String? declineReason,
  }) async {
    final response = await _apiClient.patch(
      '/bookings/$bookingId/status',
      body: {
        'status': status.apiValue,
        if (declineReason != null && declineReason.trim().isNotEmpty)
          'declineReason': declineReason.trim(),
      },
    );
    return _parseSingleBooking(response.data, 'Unexpected status update response.');
  }

  Future<BookingModel> cancelCustomerBooking(
    String bookingId, {
    String? reason,
  }) async {
    final response = await _apiClient.patch(
      '/bookings/$bookingId/cancel',
      body: {
        if (reason != null && reason.trim().isNotEmpty) 'reason': reason.trim(),
      },
    );
    return _parseSingleBooking(response.data, 'Unexpected booking cancel response.');
  }

  BookingModel _parseSingleBooking(dynamic data, String fallbackError) {
    if (data is Map<String, dynamic> &&
        data['booking'] is Map<String, dynamic>) {
      return BookingModel.fromJson(data['booking'] as Map<String, dynamic>);
    }
    throw ApiException.unexpected(fallbackError);
  }

  List<BookingModel> _parseBookingsList(dynamic data) {
    if (data is Map<String, dynamic> && data['bookings'] is List) {
      return (data['bookings'] as List)
          .whereType<Map<String, dynamic>>()
          .map(BookingModel.fromJson)
          .toList();
    }
    throw ApiException.unexpected('Unexpected bookings list response.');
  }
}
