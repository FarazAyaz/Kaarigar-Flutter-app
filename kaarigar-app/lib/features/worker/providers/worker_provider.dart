import 'package:flutter/foundation.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/network/api_exception.dart';
import '../../../services/id_scanner_service.dart';
import '../../auth/providers/auth_provider.dart';
import '../data/worker_repository.dart';
import '../models/verification_model.dart';
import '../models/worker_profile_model.dart';

class WorkerProvider extends ChangeNotifier {
  WorkerProvider({
    required this._repository,
    this._authProvider,
  });

  final WorkerRepository _repository;
  final AuthProvider? _authProvider;

  WorkerProfileModel? _profile;
  VerificationStatusResponse _verification = VerificationStatusResponse.empty;
  bool _isLoading = false;
  bool _hasLoadedOnce = false;
  bool _isSavingProfile = false;
  bool _isSubmittingVerification = false;
  bool _isScanningCnic = false;
  bool _isTogglingAvailability = false;
  bool _isUploadingPhotos = false;
  String? _loadError;
  bool _isOfflineError = false;
  String? _actionError;
  int _loadEpoch = 0;

  WorkerProfileModel? get profile => _profile;
  VerificationStatusResponse get verification => _verification;
  bool get isLoading => _isLoading;
  bool get hasLoadedOnce => _hasLoadedOnce;
  bool get isSavingProfile => _isSavingProfile;
  bool get isSubmittingVerification => _isSubmittingVerification;
  bool get isScanningCnic => _isScanningCnic;
  bool get isTogglingAvailability => _isTogglingAvailability;
  bool get isUploadingPhotos => _isUploadingPhotos;
  String? get loadError => _loadError;
  bool get isOfflineError => _isOfflineError;
  String? get actionError => _actionError;

  bool get hasProfile => _profile != null;
  bool get isVerified => _profile?.isVerified == true || _verification.isVerified;
  bool get isAvailable => _profile?.isAvailable == true;
  bool get isSuspended => _profile?.isSuspended == true;

  String resolveDocumentUrl(String path) => _repository.resolveDocumentUrl(path);

  Future<void> loadWorkspace({bool force = false}) async {
    if (_isLoading && !force) return;
    if (_hasLoadedOnce && !force) return;

    final epoch = ++_loadEpoch;
    _isLoading = true;
    _loadError = null;
    _isOfflineError = false;
    notifyListeners();

    try {
      final results = await Future.wait([
        _repository.fetchMyProfile(),
        _repository.fetchMyVerification(),
      ]);
      if (epoch != _loadEpoch) return;
      _profile = results[0] as WorkerProfileModel?;
      _verification = results[1] as VerificationStatusResponse;
      _hasLoadedOnce = true;

      if (_profile != null) {
        _authProvider?.syncWorkerProfile(
          _profile!.toSummary(),
          updatedName: _profile!.userName,
          updatedPhone: _profile!.userPhone,
        );
      }
    } on ApiException catch (e) {
      if (epoch != _loadEpoch) return;
      _loadError = e.message;
      _isOfflineError = e.isNetworkError;
    } catch (_) {
      if (epoch != _loadEpoch) return;
      _loadError = 'Unable to load your worker profile. Please try again.';
    } finally {
      if (epoch == _loadEpoch) {
        _isLoading = false;
        notifyListeners();
      }
    }
  }

  Future<bool> saveProfile({
    String? fullName,
    String? phone,
    required ServiceCategory category,
    required List<String> skills,
    required int rate,
    String? city,
    required String area,
    String? workingHours,
    required String bio,
    int? experienceYears,
  }) async {
    _isSavingProfile = true;
    _actionError = null;
    notifyListeners();

    try {
      final updated = await _repository.upsertMyProfile(
        fullName: fullName,
        phone: phone,
        category: category,
        skills: skills,
        rate: rate,
        city: city,
        area: area,
        workingHours: workingHours,
        bio: bio,
        experienceYears: experienceYears,
      );
      _profile = updated;
      _hasLoadedOnce = true;
      _authProvider?.syncWorkerProfile(
        updated.toSummary(),
        updatedName: updated.userName ?? fullName,
        updatedPhone: updated.userPhone ?? phone,
      );

      // Refresh verification status so hasProfile becomes true right after first setup.
      _verification = await _repository.fetchMyVerification();
      return true;
    } on ApiException catch (e) {
      _actionError = e.message;
      return false;
    } catch (_) {
      _actionError = 'Could not save your profile. Please try again.';
      return false;
    } finally {
      _isSavingProfile = false;
      notifyListeners();
    }
  }

  Future<bool> toggleAvailability(bool nextValue) async {
    _isTogglingAvailability = true;
    _actionError = null;
    notifyListeners();
    try {
      final confirmed = await _repository.updateAvailability(nextValue);
      if (_profile != null) {
        _profile = _profile!.copyWith(isAvailable: confirmed);
      }
      return true;
    } on ApiException catch (e) {
      _actionError = e.message;
      return false;
    } catch (_) {
      _actionError = 'Could not update availability right now.';
      return false;
    } finally {
      _isTogglingAvailability = false;
      notifyListeners();
    }
  }

  Future<bool> uploadPhotos({
    ({Uint8List bytes, String fileName})? profilePhoto,
    List<({Uint8List bytes, String fileName})> workPhotos = const [],
  }) async {
    _isUploadingPhotos = true;
    _actionError = null;
    notifyListeners();
    try {
      _profile = await _repository.uploadMyPhotos(
        profilePhoto: profilePhoto,
        workPhotos: workPhotos,
      );
      return true;
    } on ApiException catch (e) {
      _actionError = e.message;
      return false;
    } catch (_) {
      _actionError = 'Could not upload photos.';
      return false;
    } finally {
      _isUploadingPhotos = false;
      notifyListeners();
    }
  }

  Future<ExtractedVoiceProfile?> extractProfileFromVoice({
    String transcript = '',
    List<String> answers = const [],
    String locale = 'ur-PK',
    Uint8List? audioBytes,
    String? audioFileName,
  }) async {
    _actionError = null;
    try {
      return await _repository.extractProfileFromVoice(
        transcript: transcript,
        answers: answers,
        locale: locale,
        audioBytes: audioBytes,
        audioFileName: audioFileName,
      );
    } on ApiException catch (e) {
      _actionError = e.message;
      notifyListeners();
      return null;
    } catch (_) {
      _actionError = 'Could not extract profile from voice.';
      notifyListeners();
      return null;
    }
  }

  Future<IdScanResult?> scanCnicDocuments({
    required Uint8List frontBytes,
    required String frontFileName,
    Uint8List? backBytes,
    String? backFileName,
  }) async {
    _isScanningCnic = true;
    _actionError = null;
    notifyListeners();
    try {
      return await _repository.scanCnicDocuments(
        frontBytes: frontBytes,
        frontFileName: frontFileName,
        backBytes: backBytes,
        backFileName: backFileName,
      );
    } on ApiException catch (e) {
      _actionError = e.message;
      return null;
    } catch (_) {
      _actionError =
          'Could not scan CNIC right now. Please try again or enter details manually.';
      return null;
    } finally {
      _isScanningCnic = false;
      notifyListeners();
    }
  }

  Future<bool> submitVerification({
    required String identityDetails,
    String? extractedText,
    CnicExtractedFields? extractedFields,
    required String skillDetails,
    Uint8List? documentBytes,
    String? documentFileName,
    Uint8List? backDocumentBytes,
    String? backDocumentFileName,
  }) async {
    _isSubmittingVerification = true;
    _actionError = null;
    notifyListeners();

    try {
      await _repository.submitVerification(
        identityDetails: identityDetails,
        extractedText: extractedText,
        extractedFields: extractedFields,
        skillDetails: skillDetails,
        documentBytes: documentBytes,
        documentFileName: documentFileName,
        backDocumentBytes: backDocumentBytes,
        backDocumentFileName: backDocumentFileName,
      );
      _verification = await _repository.fetchMyVerification();
      return true;
    } on ApiException catch (e) {
      _actionError = e.message;
      return false;
    } catch (_) {
      _actionError = 'Could not submit verification request. Please try again.';
      return false;
    } finally {
      _isSubmittingVerification = false;
      notifyListeners();
    }
  }

  void clearActionError() {
    if (_actionError == null) return;
    _actionError = null;
    notifyListeners();
  }

  void reset() {
    _loadEpoch += 1;
    _profile = null;
    _verification = VerificationStatusResponse.empty;
    _isLoading = false;
    _hasLoadedOnce = false;
    _loadError = null;
    _actionError = null;
    _isOfflineError = false;
    notifyListeners();
  }
}
