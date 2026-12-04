import 'dart:convert';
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
    int? experienceYears,
  }) async {
    final response = await _apiClient.put(
      '/workers/me/profile',
      body: {
        'category': category.apiValue,
        'skills': skills,
        'rate': rate,
        'area': area.trim(),
        'bio': bio.trim(),
        'experienceYears': ?experienceYears,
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

  Future<bool> updateAvailability(bool isAvailable) async {
    final response = await _apiClient.patch(
      '/workers/me/availability',
      body: {'isAvailable': isAvailable},
    );
    final data = response.data;
    if (data is Map<String, dynamic>) {
      return data['isAvailable'] == true;
    }
    return isAvailable;
  }

  Future<WorkerProfileModel> uploadMyPhotos({
    ({Uint8List bytes, String fileName})? profilePhoto,
    List<({Uint8List bytes, String fileName})> workPhotos = const [],
  }) async {
    final files = <MultipartUploadFile>[
      if (profilePhoto != null)
        MultipartUploadFile(
          field: 'profilePhoto',
          bytes: profilePhoto.bytes,
          fileName: profilePhoto.fileName,
        ),
      for (final photo in workPhotos.take(4))
        MultipartUploadFile(
          field: 'workPhotos',
          bytes: photo.bytes,
          fileName: photo.fileName,
        ),
    ];

    final response = await _apiClient.sendMultipart(
      'POST',
      '/workers/me/photos',
      files: files,
    );
    final data = response.data;
    if (data is Map<String, dynamic> &&
        data['profile'] is Map<String, dynamic>) {
      return WorkerProfileModel.fromJson(
        data['profile'] as Map<String, dynamic>,
      );
    }
    throw ApiException.unexpected('Unexpected worker photo upload response.');
  }

  Future<ExtractedVoiceProfile> extractProfileFromVoice({
    String transcript = '',
    List<String> answers = const [],
    Uint8List? audioBytes,
    String? audioFileName,
  }) async {
    if (audioBytes != null && audioBytes.isNotEmpty) {
      final response = await _apiClient.sendMultipart(
        'POST',
        '/ai/worker-profile-from-voice',
        fields: {
          if (transcript.trim().isNotEmpty) 'transcript': transcript.trim(),
          if (answers.isNotEmpty) 'answers': jsonEncode(answers),
        },
        files: [
          MultipartUploadFile(
            field: 'audio',
            bytes: audioBytes,
            fileName: audioFileName ?? 'intro.m4a',
          ),
        ],
      );
      if (response.data is Map<String, dynamic>) {
        return ExtractedVoiceProfile.fromJson(
          response.data as Map<String, dynamic>,
        );
      }
      throw ApiException.unexpected('Unexpected voice profile response.');
    }

    final response = await _apiClient.post(
      '/ai/worker-profile-from-voice',
      body: {
        'transcript': transcript.trim(),
        'answers': answers,
      },
    );
    if (response.data is Map<String, dynamic>) {
      return ExtractedVoiceProfile.fromJson(
        response.data as Map<String, dynamic>,
      );
    }
    throw ApiException.unexpected('Unexpected voice profile response.');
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
