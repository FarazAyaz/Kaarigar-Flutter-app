import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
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
