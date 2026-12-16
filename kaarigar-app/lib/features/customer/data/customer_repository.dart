import 'dart:convert';
import 'dart:typed_data';
import '../../../core/constants/app_constants.dart';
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
        if (filters.fromArea != null && filters.fromArea!.isNotEmpty)
          'fromArea': filters.fromArea,
        if (filters.query.trim().isNotEmpty) 'q': filters.query.trim(),
        if (filters.verifiedOnly) 'verified': 'true',
        if (filters.availableNow) 'availableNow': 'true',
        if (filters.maxDistanceKm != null)
          'maxDistanceKm': filters.maxDistanceKm.toString(),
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

  Future<WorkerDetailModel> fetchWorkerDetail(
    String workerId, {
    String? fromArea,
  }) async {
    final response = await _apiClient.get(
      '/workers/$workerId',
      queryParameters: {
        if (fromArea != null && fromArea.isNotEmpty) 'fromArea': fromArea,
      },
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

  Future<String?> fetchWorkerReviewSummary(String workerId) async {
    try {
      final res = await _apiClient.get(
        '/workers/$workerId/review-summary',
        authenticated: false,
      );
      final data = res.data;
      if (data is Map<String, dynamic>) {
        return data['summary'] as String?;
      }
    } catch (_) {}
    return null;
  }

  Future<AiDiagnosisModel> diagnoseProblem({
    String text = '',
    ServiceCategory? categoryHint,
    List<String> answers = const [],
    List<({Uint8List bytes, String fileName})> photos = const [],
    Uint8List? audioBytes,
    String? audioFileName,
    String locale = 'en',
  }) async {
    final cleanAnswers = answers
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .take(8)
        .toList();

    if (photos.isEmpty && (audioBytes == null || audioBytes.isEmpty)) {
      final response = await _apiClient.post(
        '/ai/diagnose',
        body: {
          'text': text.trim(),
          if (categoryHint != null) 'categoryHint': categoryHint.apiValue,
          if (cleanAnswers.isNotEmpty) 'answers': cleanAnswers,
          'locale': locale,
        },
      );
      if (response.data is Map<String, dynamic>) {
        return AiDiagnosisModel.fromJson(
          response.data as Map<String, dynamic>,
        );
      }
      throw ApiException.unexpected('Unexpected AI diagnosis response.');
    }

    final files = <MultipartUploadFile>[
      for (final photo in photos.take(3))
        MultipartUploadFile(
          field: 'photos',
          bytes: photo.bytes,
          fileName: photo.fileName,
        ),
      if (audioBytes != null && audioBytes.isNotEmpty)
        MultipartUploadFile(
          field: 'audio',
          bytes: audioBytes,
          fileName: audioFileName ?? 'voice.m4a',
        ),
    ];

    final response = await _apiClient.sendMultipart(
      'POST',
      '/ai/diagnose',
      fields: {
        if (text.trim().isNotEmpty) 'text': text.trim(),
        if (categoryHint != null) 'categoryHint': categoryHint.apiValue,
        if (cleanAnswers.isNotEmpty) 'answers': jsonEncode(cleanAnswers),
        'locale': locale,
      },
      files: files,
    );

    if (response.data is Map<String, dynamic>) {
      return AiDiagnosisModel.fromJson(response.data as Map<String, dynamic>);
    }
    throw ApiException.unexpected('Unexpected AI diagnosis response.');
  }

  Future<FairPriceEstimateModel> estimateFairPrice({
    required ServiceCategory category,
    String problemDescription = '',
    String diagnosisTitle = '',
    String diagnosisSummary = '',
    String city = '',
    String area = '',
    String? complexity,
    bool? materialsProvidedByCustomer,
    List<String> answers = const [],
    String locale = 'en',
  }) async {
    final cleanAnswers = answers
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .take(8)
        .toList();

    final response = await _apiClient.post(
      '/ai/estimate-price',
      body: {
        'category': category.apiValue,
        if (problemDescription.trim().isNotEmpty)
          'problemDescription': problemDescription.trim(),
        if (diagnosisTitle.trim().isNotEmpty)
          'diagnosisTitle': diagnosisTitle.trim(),
        if (diagnosisSummary.trim().isNotEmpty)
          'diagnosisSummary': diagnosisSummary.trim(),
        if (city.trim().isNotEmpty) 'city': city.trim(),
        if (area.trim().isNotEmpty) 'area': area.trim(),
        if (complexity != null && complexity.trim().isNotEmpty)
          'complexity': complexity.trim(),
        'materialsProvidedByCustomer': ?materialsProvidedByCustomer,
        if (cleanAnswers.isNotEmpty) 'answers': cleanAnswers,
        'locale': locale,
      },
    );

    if (response.data is Map<String, dynamic>) {
      return FairPriceEstimateModel.fromJson(
        response.data as Map<String, dynamic>,
      );
    }
    throw ApiException.unexpected('Unexpected fair price estimate response.');
  }
}
