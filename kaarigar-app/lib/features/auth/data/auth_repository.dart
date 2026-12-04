import '../../../core/constants/app_constants.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../models/user_model.dart';

class AuthRepository {
  AuthRepository(this._apiClient);

  final ApiClient _apiClient;

  Future<AuthResult> login({
    required String email,
    required String password,
  }) async {
    try {
      final response = await _apiClient.post(
        '/auth/login',
        body: {
          'email': email.trim().toLowerCase(),
          'password': password,
        },
        authenticated: false,
      );
      return _parseAuthResult(response.data);
    } on ApiException catch (e) {
      throw _mapAuthError(e, isLogin: true);
    }
  }

  Future<AuthResult> register({
    required String name,
    required String email,
    required String phone,
    required String password,
    required UserRole role,
  }) async {
    if (role == UserRole.admin) {
      throw const ApiException(
        message: 'Admin accounts cannot be self-registered.',
        statusCode: 403,
      );
    }

    try {
      final response = await _apiClient.post(
        '/auth/register',
        body: {
          'name': name.trim(),
          'email': email.trim().toLowerCase(),
          'phone': phone.trim(),
          'password': password,
          'role': role.apiValue,
        },
        authenticated: false,
      );
      return _parseAuthResult(response.data);
    } on ApiException catch (e) {
      throw _mapAuthError(e, isLogin: false);
    }
  }

  Future<UserModel> fetchCurrentUser() async {
    final response = await _apiClient.get('/auth/me');
    final data = response.data;
    if (data is Map<String, dynamic> && data['user'] is Map<String, dynamic>) {
      return UserModel.fromJson(data['user'] as Map<String, dynamic>);
    }
    throw ApiException.unexpected('Unexpected user response from server.');
  }

  Future<void> logout() async {
    try {
      await _apiClient.post('/auth/logout');
    } catch (_) {
      // Logout must always succeed locally even if the server is offline.
    }
  }

  AuthResult _parseAuthResult(dynamic data) {
    if (data is Map<String, dynamic> &&
        data['user'] is Map<String, dynamic> &&
        data['token'] is String) {
      return AuthResult(
        user: UserModel.fromJson(data['user'] as Map<String, dynamic>),
        token: data['token'] as String,
      );
    }
    throw ApiException.unexpected('Unexpected authentication response.');
  }

  ApiException _mapAuthError(ApiException error, {required bool isLogin}) {
    if (error.isNetworkError) return error;

    if (isLogin && error.statusCode == 401) {
      return const ApiException(
        message: 'Invalid email or password',
        statusCode: 401,
      );
    }

    if (!isLogin && error.statusCode == 409) {
      return const ApiException(
        message: 'Email already registered',
        statusCode: 409,
        fieldErrors: {'email': 'Email already registered'},
      );
    }

    return error;
  }
}
