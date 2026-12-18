import 'package:flutter/foundation.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/storage/secure_storage_service.dart';
import '../data/auth_repository.dart';
import '../models/user_model.dart';

enum AuthStatus {
  unknown,
  authenticated,
  unauthenticated,
  loading,
  error,
}

/// Remembers a worker booking action initiated by a guest before authenticating,
/// so the customer is returned straight to the same worker's booking form.
class PendingBookingIntent {
  const PendingBookingIntent({
    required this.workerId,
    this.workerName,
    this.worker,
  });

  final String workerId;
  final String? workerName;

  /// Optional PublicWorkerModel carried across auth so BookingFormScreen renders immediately.
  final Object? worker;
}

/// Central authentication state machine connected to kaarigar-api.
/// Also acts as GoRouter's refreshListenable for role-aware redirect guards.
class AuthProvider extends ChangeNotifier {
  AuthProvider({
    required this._repository,
    required this._storage,
  });

  final AuthRepository _repository;
  final SecureStorageService _storage;

  AuthStatus _status = AuthStatus.unknown;
  UserModel? _user;
  String? _token;
  String? _errorMessage;
  Map<String, String> _fieldErrors = const {};
  bool _hasSeenOnboarding = false;
  bool _isBootstrapped = false;
  bool _isOfflineRestoreFailure = false;
  PendingBookingIntent? _pendingBooking;

  AuthStatus get status => _status;
  UserModel? get user => _user;
  String? get token => _token;
  UserRole? get role => _user?.role;
  String? get errorMessage => _errorMessage;
  Map<String, String> get fieldErrors => _fieldErrors;
  bool get hasSeenOnboarding => _hasSeenOnboarding;
  bool get isBootstrapped => _isBootstrapped;
  bool get isOfflineRestoreFailure => _isOfflineRestoreFailure;
  PendingBookingIntent? get pendingBooking => _pendingBooking;

  /// Stores the guest's intended booking action until customer authentication succeeds.
  void setPendingBooking(PendingBookingIntent intent) {
    _pendingBooking = intent;
    notifyListeners();
  }

  /// Returns and clears the stored booking intent once so it can never fire twice.
  PendingBookingIntent? consumePendingBooking() {
    final intent = _pendingBooking;
    _pendingBooking = null;
    return intent;
  }

  /// Clears any pending booking intent when the guest cancels or signs in normally.
  void clearPendingBooking() {
    if (_pendingBooking == null) return;
    _pendingBooking = null;
    notifyListeners();
  }

  bool get isLoading => _status == AuthStatus.loading;
  bool get isAuthenticated =>
      _status == AuthStatus.authenticated && _user != null && _token != null;

  /// Restores saved session on app start by validating stored JWT against GET /auth/me.
  Future<void> restoreSession() async {
    _status = AuthStatus.unknown;
    _errorMessage = null;
    _fieldErrors = const {};
    _isOfflineRestoreFailure = false;
    notifyListeners();

    _hasSeenOnboarding = await _storage.readOnboardingSeen();
    final savedToken = await _storage.readToken();

    if (savedToken == null || savedToken.isEmpty) {
      _user = null;
      _token = null;
      _status = AuthStatus.unauthenticated;
      _isBootstrapped = true;
      notifyListeners();
      return;
    }

    try {
      // Make token available to ApiClient before calling /auth/me
      _token = savedToken;
      final fetchedUser = await _repository.fetchCurrentUser();
      _user = fetchedUser;
      await _storage.saveUserRole(fetchedUser.role.apiValue);
      _status = AuthStatus.authenticated;
      _isBootstrapped = true;
      notifyListeners();
    } on ApiException catch (e) {
      if (e.isUnauthorized) {
        await _storage.clearAuth();
        _user = null;
        _token = null;
        _status = AuthStatus.unauthenticated;
        _isBootstrapped = true;
        notifyListeners();
      } else {
        // Keep stored token intact if server is temporarily offline; let user retry on Splash.
        _errorMessage = e.message;
        _isOfflineRestoreFailure = true;
        _status = AuthStatus.error;
        notifyListeners();
      }
    } catch (_) {
      _errorMessage = 'Unable to restore session. Please try again.';
      _isOfflineRestoreFailure = true;
      _status = AuthStatus.error;
      notifyListeners();
    }
  }

  /// Allows user on Splash offline error state to sign out and proceed to Login.
  Future<void> resetToLogin() async {
    await _storage.clearAuth();
    _user = null;
    _token = null;
    _errorMessage = null;
    _fieldErrors = const {};
    _isOfflineRestoreFailure = false;
    _status = AuthStatus.unauthenticated;
    _isBootstrapped = true;
    notifyListeners();
  }

  Future<void> completeOnboarding() async {
    _hasSeenOnboarding = true;
    await _storage.saveOnboardingSeen(true);
    notifyListeners();
  }

  Future<bool> login({
    required String email,
    required String password,
  }) async {
    _status = AuthStatus.loading;
    _errorMessage = null;
    _fieldErrors = const {};
    notifyListeners();

    try {
      final result = await _repository.login(email: email, password: password);
      await _persistAuthenticatedSession(result);
      return true;
    } on ApiException catch (e) {
      _status = AuthStatus.error;
      _errorMessage = e.message;
      _fieldErrors = e.fieldErrors;
      notifyListeners();
      return false;
    } catch (_) {
      _status = AuthStatus.error;
      _errorMessage = 'Something went wrong. Please try again.';
      notifyListeners();
      return false;
    }
  }

  Future<bool> register({
    required String name,
    required String email,
    required String phone,
    required String password,
    required UserRole role,
  }) async {
    _status = AuthStatus.loading;
    _errorMessage = null;
    _fieldErrors = const {};
    notifyListeners();

    try {
      final result = await _repository.register(
        name: name,
        email: email,
        phone: phone,
        password: password,
        role: role,
      );
      await _persistAuthenticatedSession(result);
      return true;
    } on ApiException catch (e) {
      _status = AuthStatus.error;
      _errorMessage = e.message;
      _fieldErrors = e.fieldErrors;
      notifyListeners();
      return false;
    } catch (_) {
      _status = AuthStatus.error;
      _errorMessage = 'Something went wrong. Please try again.';
      notifyListeners();
      return false;
    }
  }

  Future<void> logout() async {
    await _repository.logout();
    await _storage.clearAuth();
    _user = null;
    _token = null;
    _pendingBooking = null;
    _errorMessage = null;
    _fieldErrors = const {};
    _status = AuthStatus.unauthenticated;
    _isBootstrapped = true;
    notifyListeners();
  }

  void handleUnauthorized() {
    if (_user == null && _token == null) return;
    _user = null;
    _token = null;
    _pendingBooking = null;
    _errorMessage = 'Your session expired. Please sign in again.';
    _fieldErrors = const {};
    _status = AuthStatus.unauthenticated;
    _isBootstrapped = true;
    notifyListeners();
  }

  void clearError() {
    if (_errorMessage == null && _fieldErrors.isEmpty) return;
    _errorMessage = null;
    _fieldErrors = const {};
    if (_status == AuthStatus.error) {
      _status = AuthStatus.unauthenticated;
    }
    notifyListeners();
  }

  /// Keeps cached user.workerProfile (and optional updated name/phone) in sync
  /// without triggering GoRouter auth-status redirects.
  void syncWorkerProfile(
    WorkerProfileSummary profile, {
    String? updatedName,
    String? updatedPhone,
  }) {
    final current = _user;
    if (current == null) return;
    final cleanName = updatedName?.trim();
    final cleanPhone = updatedPhone?.trim();
    _user = UserModel(
      id: current.id,
      name: (cleanName != null && cleanName.length >= 2)
          ? cleanName
          : current.name,
      email: current.email,
      phone: (cleanPhone != null && cleanPhone.isNotEmpty)
          ? cleanPhone
          : current.phone,
      role: current.role,
      createdAt: current.createdAt,
      workerProfile: profile,
    );
    notifyListeners();
  }

  Future<void> _persistAuthenticatedSession(AuthResult result) async {
    _user = result.user;
    _token = result.token;
    _hasSeenOnboarding = true;
    _isBootstrapped = true;
    _isOfflineRestoreFailure = false;
    _errorMessage = null;
    _fieldErrors = const {};
    await Future.wait([
      _storage.saveToken(result.token),
      _storage.saveUserRole(result.user.role.apiValue),
      _storage.saveOnboardingSeen(true),
    ]);
    _status = AuthStatus.authenticated;
    notifyListeners();
  }
}
