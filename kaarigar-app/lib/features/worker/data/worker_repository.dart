import 'dart:typed_data';
import '../../../core/constants/app_constants.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../models/verification_model.dart';
import '../models/worker_profile_model.dart';

class WorkerRepository {
  WorkerRepository(this._apiClient);

  final ApiClient _apiClient;

  String resolveDocumentUrl(String relativePath) =>
      _apiClient.resolveUrl(relativePath);

  Future<WorkerProfileModel?> fetchMyProfile() async {
    final response = await _apiClient.get('/workers/me/profile');
    final data = response.data;
    if (data is Map<String, dynamic>) {
      final profileJson = data['profile'];
      if (profileJson == null) return null;
      if (profileJson is Map<String, dynamic>) {
        return WorkerProfileModel.fromJson(profileJson);
      }
    }
    throw ApiException.unexpected('Unexpected worker profile response.');
  }

  Future<WorkerProfileModel> upsertMyProfile({
    required ServiceCategory category,
    required List<String> skills,
    required int rate,
    required String area,
    required String bio,
  }) async {
    final response = await _apiClient.put(
      '/workers/me/profile',
      body: {
        'category': category.apiValue,
        'skills': skills,
        'rate': rate,
        'area': area.trim(),
        'bio': bio.trim(),
      },
    );
    final data = response.data;
    if (data is Map<String, dynamic> &&
        data['profile'] is Map<String, dynamic>) {
      return WorkerProfileModel.fromJson(
        data['profile'] as Map<String, dynamic>,
      );
    }
    throw ApiException.unexpected('Unexpected profile save response.');
  }

  Future<VerificationStatusResponse> fetchMyVerification() async {
    final response = await _apiClient.get('/verification/me');
    final data = response.data;
    if (data is Map<String, dynamic>) {
      return VerificationStatusResponse.fromJson(data);
    }
    throw ApiException.unexpected('Unexpected verification status response.');
  }

  Future<VerificationRequestModel> submitVerification({
    required String identityDetails,
    String? extractedText,
    required String skillDetails,
    Uint8List? documentBytes,
    String? documentFileName,
  }) async {
    final fields = <String, String>{
      'identityDetails': identityDetails.trim(),
      'skillDetails': skillDetails.trim(),
    };
    if (extractedText != null && extractedText.trim().isNotEmpty) {
      fields['extractedText'] = extractedText.trim();
    }

    final response = await _apiClient.postMultipart(
      '/verification',
      fields: fields,
      fileBytes: documentBytes,
      fileName: documentFileName,
      fileField: 'document',
    );
    final data = response.data;
    if (data is Map<String, dynamic> &&
        data['verification'] is Map<String, dynamic>) {
      return VerificationRequestModel.fromJson(
        data['verification'] as Map<String, dynamic>,
      );
    }
    throw ApiException.unexpected('Unexpected verification submission response.');
  }
}
