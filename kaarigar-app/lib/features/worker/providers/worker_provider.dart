import 'package:flutter/foundation.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/network/api_exception.dart';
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
  String? _loadError;
  bool _isOfflineError = false;
  String? _actionError;

  WorkerProfileModel? get profile => _profile;
  VerificationStatusResponse get verification => _verification;
  bool get isLoading => _isLoading;
  bool get hasLoadedOnce => _hasLoadedOnce;
  bool get isSavingProfile => _isSavingProfile;
  bool get isSubmittingVerification => _isSubmittingVerification;
  String? get loadError => _loadError;
  bool get isOfflineError => _isOfflineError;
  String? get actionError => _actionError;

  bool get hasProfile => _profile != null;
  bool get isVerified => _profile?.isVerified == true || _verification.isVerified;

  String resolveDocumentUrl(String path) => _repository.resolveDocumentUrl(path);

  Future<void> loadWorkspace({bool force = false}) async {
    if (_isLoading) return;
    if (_hasLoadedOnce && !force) return;

    _isLoading = true;
    _loadError = null;
    _isOfflineError = false;
    notifyListeners();

    try {
      final results = await Future.wait([
        _repository.fetchMyProfile(),
        _repository.fetchMyVerification(),
      ]);
      _profile = results[0] as WorkerProfileModel?;
      _verification = results[1] as VerificationStatusResponse;
      _hasLoadedOnce = true;

      if (_profile != null) {
        _authProvider?.syncWorkerProfile(_profile!.toSummary());
      }
    } on ApiException catch (e) {
      _loadError = e.message;
      _isOfflineError = e.isNetworkError;
    } catch (_) {
      _loadError = 'Unable to load your worker profile. Please try again.';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> saveProfile({
    required ServiceCategory category,
    required List<String> skills,
    required int rate,
    required String area,
    required String bio,
  }) async {
    _isSavingProfile = true;
    _actionError = null;
    notifyListeners();

    try {
      final updated = await _repository.upsertMyProfile(
        category: category,
        skills: skills,
        rate: rate,
        area: area,
        bio: bio,
      );
      _profile = updated;
      _hasLoadedOnce = true;
      _authProvider?.syncWorkerProfile(updated.toSummary());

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

  Future<bool> submitVerification({
    required String identityDetails,
    String? extractedText,
    required String skillDetails,
    Uint8List? documentBytes,
    String? documentFileName,
  }) async {
    _isSubmittingVerification = true;
    _actionError = null;
    notifyListeners();

    try {
      await _repository.submitVerification(
        identityDetails: identityDetails,
        extractedText: extractedText,
        skillDetails: skillDetails,
        documentBytes: documentBytes,
        documentFileName: documentFileName,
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
    _profile = null;
    _verification = VerificationStatusResponse.empty;
    _hasLoadedOnce = false;
    _loadError = null;
    _actionError = null;
    _isOfflineError = false;
    notifyListeners();
  }
}
