import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../models/complaint_model.dart';
import '../models/review_model.dart';

class FeedbackRepository {
  FeedbackRepository(this._apiClient);

  final ApiClient _apiClient;

  Future<void> submitReview({
    required String bookingId,
    required int rating,
    required String comment,
  }) async {
    await _apiClient.post(
      '/reviews',
      body: {
        'bookingId': bookingId,
        'rating': rating,
        'comment': comment.trim(),
      },
    );
  }

  Future<WorkerReviewsSummaryModel> fetchWorkerReviews() async {
    final response = await _apiClient.get('/reviews/worker/me');
    final data = response.data;
    if (data is Map<String, dynamic>) {
      return WorkerReviewsSummaryModel.fromJson(data);
    }
    throw ApiException.unexpected('Unexpected reviews summary response.');
  }

  Future<ComplaintModel> submitComplaint({
    required String workerId,
    required String description,
  }) async {
    final response = await _apiClient.post(
      '/complaints',
      body: {
        'workerId': workerId,
        'description': description.trim(),
      },
    );
    final data = response.data;
    if (data is Map<String, dynamic> &&
        data['complaint'] is Map<String, dynamic>) {
      return ComplaintModel.fromJson(data['complaint'] as Map<String, dynamic>);
    }
    throw ApiException.unexpected('Unexpected complaint submission response.');
  }

  Future<List<ComplaintModel>> fetchMyComplaints() async {
    final response = await _apiClient.get('/complaints/me');
    return _parseComplaints(response.data);
  }

  Future<List<ComplaintModel>> fetchAdminComplaints({String? status}) async {
    final response = await _apiClient.get(
      '/admin/complaints',
      queryParameters: {
        if (status != null && status.isNotEmpty && status != 'all')
          'status': status,
      },
    );
    return _parseComplaints(response.data);
  }

  Future<ComplaintModel> resolveAdminComplaint({
    required String complaintId,
    required ComplaintStatusType status,
    required String adminRemark,
  }) async {
    final response = await _apiClient.patch(
      '/admin/complaints/$complaintId',
      body: {
        'status': status.apiValue,
        'adminRemark': adminRemark.trim(),
      },
    );
    final data = response.data;
    if (data is Map<String, dynamic> &&
        data['complaint'] is Map<String, dynamic>) {
      return ComplaintModel.fromJson(data['complaint'] as Map<String, dynamic>);
    }
    throw ApiException.unexpected('Unexpected complaint resolution response.');
  }

  List<ComplaintModel> _parseComplaints(dynamic data) {
    if (data is Map<String, dynamic> && data['complaints'] is List) {
      return (data['complaints'] as List)
          .whereType<Map<String, dynamic>>()
          .map(ComplaintModel.fromJson)
          .toList();
    }
    throw ApiException.unexpected('Unexpected complaints list response.');
  }
}
