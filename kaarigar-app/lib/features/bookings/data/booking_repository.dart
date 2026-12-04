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
  }) async {
    final response = await _apiClient.post(
      '/bookings',
      body: {
        'workerId': workerId,
        'description': description.trim(),
        'address': address.trim(),
        'scheduledDate': scheduledDate.toUtc().toIso8601String(),
      },
    );
    final data = response.data;
    if (data is Map<String, dynamic> &&
        data['booking'] is Map<String, dynamic>) {
      return BookingModel.fromJson(data['booking'] as Map<String, dynamic>);
    }
    throw ApiException.unexpected('Unexpected booking creation response.');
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

  Future<List<BookingModel>> fetchIncomingBookings({String? status}) async {
    final response = await _apiClient.get(
      '/bookings/incoming',
      queryParameters: {
        if (status != null && status != 'all') 'status': status,
      },
    );
    return _parseBookingsList(response.data);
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
    final data = response.data;
    if (data is Map<String, dynamic> &&
        data['booking'] is Map<String, dynamic>) {
      return BookingModel.fromJson(data['booking'] as Map<String, dynamic>);
    }
    throw ApiException.unexpected('Unexpected status update response.');
  }

  Future<BookingModel> cancelCustomerBooking(String bookingId) async {
    final response = await _apiClient.patch('/bookings/$bookingId/cancel');
    final data = response.data;
    if (data is Map<String, dynamic> &&
        data['booking'] is Map<String, dynamic>) {
      return BookingModel.fromJson(data['booking'] as Map<String, dynamic>);
    }
    throw ApiException.unexpected('Unexpected booking cancel response.');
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
