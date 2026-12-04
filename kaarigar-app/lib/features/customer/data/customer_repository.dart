import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../models/public_worker_model.dart';

class CustomerRepository {
  CustomerRepository(this._apiClient);

  final ApiClient _apiClient;

  Future<WorkerListResult> fetchWorkers({
    WorkerFilters filters = const WorkerFilters(),
    int page = 1,
    int limit = 10,
  }) async {
    final response = await _apiClient.get(
      '/workers',
      queryParameters: {
        if (filters.category != null) 'category': filters.category!.apiValue,
        if (filters.area != null && filters.area!.isNotEmpty)
          'area': filters.area,
        if (filters.query.trim().isNotEmpty) 'q': filters.query.trim(),
        if (filters.verifiedOnly) 'verified': 'true',
        if (filters.minRating != null && filters.minRating! > 0)
          'minRating': filters.minRating.toString(),
        if (filters.maxRate != null) 'maxRate': filters.maxRate.toString(),
        'sort': filters.sort,
        'page': page.toString(),
        'limit': limit.toString(),
      },
      authenticated: false,
    );

    final data = response.data;
    if (data is Map<String, dynamic> && data['workers'] is List) {
      final workers = (data['workers'] as List)
          .whereType<Map<String, dynamic>>()
          .map(PublicWorkerModel.fromJson)
          .toList();
      final pagination = data['pagination'] is Map<String, dynamic>
          ? data['pagination'] as Map<String, dynamic>
          : const <String, dynamic>{};

      return WorkerListResult(
        workers: workers,
        page: (pagination['page'] as num?)?.toInt() ?? page,
        total: (pagination['total'] as num?)?.toInt() ?? workers.length,
        hasMore: pagination['hasMore'] == true,
      );
    }

    throw ApiException.unexpected('Unexpected workers directory response.');
  }

  Future<WorkerDetailModel> fetchWorkerDetail(String workerId) async {
    final response = await _apiClient.get(
      '/workers/$workerId',
      authenticated: false,
    );
    final data = response.data;
    if (data is Map<String, dynamic> &&
        data['worker'] is Map<String, dynamic>) {
      return WorkerDetailModel.fromJson(
        data['worker'] as Map<String, dynamic>,
      );
    }
    throw ApiException.unexpected('Unexpected worker detail response.');
  }
}
