import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../../feedback/models/review_analysis_model.dart';
import '../models/admin_console_models.dart';
import '../models/admin_stats_model.dart';
import '../models/admin_verification_model.dart';

class AdminRepository {
  AdminRepository(this._apiClient);

  final ApiClient _apiClient;

  String resolveDocumentUrl(String relativePath) =>
      _apiClient.resolveUrl(relativePath);

  Future<AdminStatsModel> fetchStats() async {
    final response = await _apiClient.get('/admin/stats');
    final data = response.data;
    if (data is Map<String, dynamic>) {
      return AdminStatsModel.fromJson(data);
    }
    throw ApiException.unexpected('Unexpected admin stats response.');
  }

  Future<AdminOverviewModel?> fetchOverview() async {
    try {
      final response = await _apiClient.get('/admin/overview');
      if (response.data is Map<String, dynamic>) {
        return AdminOverviewModel.fromJson(
          response.data as Map<String, dynamic>,
        );
      }
    } catch (_) {}
    return null;
  }

  Future<List<AdminWorkerRow>> fetchWorkers({
    String tab = 'all',
    String query = '',
  }) async {
    final response = await _apiClient.get(
      '/admin/workers',
      queryParameters: {
        if (tab != 'all') 'tab': tab,
        if (query.trim().isNotEmpty) 'q': query.trim(),
      },
    );
    final data = response.data;
    if (data is Map<String, dynamic> && data['workers'] is List) {
      return (data['workers'] as List)
          .whereType<Map<String, dynamic>>()
          .map(AdminWorkerRow.fromJson)
          .toList();
    }
    return const [];
  }

  Future<void> setWorkerSuspended(String workerId, bool suspend) async {
    final path = suspend
        ? '/admin/workers/$workerId/suspend'
        : '/admin/workers/$workerId/unsuspend';
    await _apiClient.patch(path);
  }

  Future<({List<AdminBookingRow> bookings, Map<String, int> counts})>
      fetchBookings({String? status}) async {
    final response = await _apiClient.get(
      '/admin/bookings',
      queryParameters: {
        if (status != null && status != 'all') 'status': status,
      },
    );
    final data = (response.data as Map<String, dynamic>?) ?? const {};
    final rawList = (data['bookings'] as List<dynamic>?) ?? const [];
    final rawCounts = (data['counts'] as Map<String, dynamic>?) ?? const {};
    return (
      bookings: rawList
          .whereType<Map<String, dynamic>>()
          .map(AdminBookingRow.fromJson)
          .toList(),
      counts: rawCounts.map((k, v) => MapEntry(k, (v as num?)?.toInt() ?? 0)),
    );
  }

  Future<List<AdminFlagItem>> fetchFlags({String status = 'open'}) async {
    final response = await _apiClient.get(
      '/admin/flags',
      queryParameters: {
        if (status != 'all') 'status': status,
      },
    );
    final data = response.data;
    if (data is Map<String, dynamic> && data['flags'] is List) {
      return (data['flags'] as List)
          .whereType<Map<String, dynamic>>()
          .map(AdminFlagItem.fromJson)
          .toList();
    }
    return const [];
  }

  Future<void> resolveFlag({
    required String flagId,
    required String action,
    String remark = '',
  }) async {
    await _apiClient.patch(
      '/admin/flags/$flagId',
      body: {
        'action': action,
        'remark': remark,
      },
    );
  }

  Future<AdminTrustSummary?> fetchTrust() async {
    try {
      final response = await _apiClient.get('/admin/trust');
      if (response.data is Map<String, dynamic>) {
        return AdminTrustSummary.fromJson(
          response.data as Map<String, dynamic>,
        );
      }
    } catch (_) {}
    return null;
  }

  Future<AdminReviewInsightsModel> fetchReviewInsights({String? category}) async {
    final response = await _apiClient.get(
      '/ai/reviews/admin-insights',
      queryParameters: {
        if (category != null && category.isNotEmpty && category != 'all')
          'category': category,
      },
    );
    if (response.data is Map<String, dynamic>) {
      return AdminReviewInsightsModel.fromJson(
        response.data as Map<String, dynamic>,
      );
    }
    throw ApiException.unexpected('Unexpected admin review insights response.');
  }

  Future<List<AdminVerificationItem>> fetchVerifications({
    String? status,
  }) async {
    final response = await _apiClient.get(
      '/admin/verifications',
      queryParameters: {
        if (status != null && status.isNotEmpty && status != 'all')
          'status': status,
      },
    );
    final data = response.data;
    if (data is Map<String, dynamic> && data['verifications'] is List) {
      return (data['verifications'] as List)
          .whereType<Map<String, dynamic>>()
          .map(AdminVerificationItem.fromJson)
          .toList();
    }
    throw ApiException.unexpected('Unexpected verifications list response.');
  }

  Future<AdminVerificationItem> fetchVerificationById(String id) async {
    final response = await _apiClient.get('/admin/verifications/$id');
    final data = response.data;
    if (data is Map<String, dynamic> &&
        data['verification'] is Map<String, dynamic>) {
      return AdminVerificationItem.fromJson(
        data['verification'] as Map<String, dynamic>,
      );
    }
    throw ApiException.unexpected('Unexpected verification detail response.');
  }

  Future<AdminVerificationItem> reviewVerification({
    required String id,
    required bool approve,
    String? adminRemark,
  }) async {
    final response = await _apiClient.patch(
      '/admin/verifications/$id',
      body: {
        'status': approve ? 'approved' : 'rejected',
        'adminRemark': adminRemark?.trim() ?? '',
      },
    );
    final data = response.data;
    if (data is Map<String, dynamic> &&
        data['verification'] is Map<String, dynamic>) {
      return AdminVerificationItem.fromJson(
        data['verification'] as Map<String, dynamic>,
      );
    }
    throw ApiException.unexpected('Unexpected verification review response.');
  }
}
