import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import '../constants/app_constants.dart';
import '../storage/secure_storage_service.dart';
import 'api_exception.dart';

class ApiResponse {
  const ApiResponse({
    required this.success,
    this.data,
    this.message,
    required this.statusCode,
  });

  final bool success;
  final dynamic data;
  final String? message;
  final int statusCode;
}

class ServerHealthResult {
  const ServerHealthResult({
    required this.isHealthy,
    required this.serverReachable,
    required this.apiAvailable,
    required this.databaseConnected,
    required this.baseUrl,
    required this.checkedAt,
    this.databaseQuery,
    this.uptimeSeconds,
    this.environment,
    this.statusCode,
    this.errorKind = ApiErrorKind.other,
    this.message = '',
  });

  final bool isHealthy;
  final bool serverReachable;
  final bool apiAvailable;
  final bool databaseConnected;
  final String baseUrl;
  final DateTime checkedAt;
  final String? databaseQuery;
  final int? uptimeSeconds;
  final String? environment;
  final int? statusCode;
  final ApiErrorKind errorKind;
  final String message;
}

/// Centralized HTTP client for kaarigar-api.
/// Attaches Bearer JWT, supports multipart uploads, handles 401 auto-logout,
/// and translates network failures into friendly [ApiException] instances.
class ApiClient {
  ApiClient({
    required this._storage,
    String? baseUrl,
    http.Client? httpClient,
    this._onUnauthorized,
  })  : baseUrl = baseUrl ?? AppConfig.apiBaseUrl,
        _httpClient = httpClient ?? http.Client();

  final SecureStorageService _storage;
  final String baseUrl;
  final http.Client _httpClient;
  VoidCallback? _onUnauthorized;
  String? Function()? _tokenGetter;
  String Function()? _languageGetter;
  DateTime? _lastSuccessfulConnectionAt;

  DateTime? get lastSuccessfulConnectionAt => _lastSuccessfulConnectionAt;

  void setUnauthorizedHandler(VoidCallback handler) {
    _onUnauthorized = handler;
  }

  /// Optional live session token getter (wired to AuthProvider.token) as a safe
  /// fallback when secure storage reads return null (e.g. Flutter Web / Chrome).
  void setTokenGetter(String? Function() getter) {
    _tokenGetter = getter;
  }

  void setLanguageGetter(String Function() getter) {
    _languageGetter = getter;
  }

  Future<String?> _resolveAuthToken() async {
    // Always prefer the active in-memory AuthProvider token first so a stale
    // token left in disk storage can never be sent for a newly logged-in user.
    final inMemory = _tokenGetter?.call()?.trim();
    if (inMemory != null && inMemory.isNotEmpty) {
      return inMemory;
    }
    // If an AuthProvider token getter is wired and explicitly returns null,
    // no user is logged in (do not resurrect an old disk token).
    if (_tokenGetter != null) {
      return null;
    }
    final stored = (await _storage.readToken())?.trim();
    if (stored != null && stored.isNotEmpty) {
      return stored;
    }
    return null;
  }

  /// Resolves relative server asset paths (e.g. /uploads/...) against [baseUrl].
  String resolveUrl(String path) {
    if (path.startsWith('http://') || path.startsWith('https://')) {
      return path;
    }
    final normalized = path.startsWith('/') ? path : '/$path';
    return '$baseUrl$normalized';
  }

  /// Checks `GET /health` and classifies server, database, URL, or network status.
  Future<ServerHealthResult> checkHealth() async {
    final checkedAt = DateTime.now();
    try {
      final response = await get('/health', authenticated: false);
      final data = response.data is Map<String, dynamic>
          ? response.data as Map<String, dynamic>
          : const <String, dynamic>{};
      final dbConnected = data['database']?.toString() == 'connected';
      final dbQuery = data['databaseQuery']?.toString();
      final dbQueryOk = dbQuery == null || dbQuery == 'SELECT 1 OK';
      final apiAvail = data['api']?.toString() == 'available' ||
          (data['api'] == null && response.success);
      final healthy = response.statusCode == 200 &&
          response.success &&
          apiAvail &&
          dbConnected &&
          dbQueryOk;
      return ServerHealthResult(
        isHealthy: healthy,
        serverReachable: true,
        apiAvailable: apiAvail,
        databaseConnected: dbConnected && dbQueryOk,
        databaseQuery: dbQuery,
        uptimeSeconds: (data['uptimeSeconds'] as num?)?.toInt(),
        baseUrl: baseUrl,
        checkedAt: checkedAt,
        environment: data['environment']?.toString(),
        statusCode: response.statusCode,
        errorKind: healthy
            ? ApiErrorKind.other
            : ApiErrorKind.databaseUnavailable,
        message: healthy
            ? 'Backend API and PostgreSQL database are healthy.'
            : 'Backend responded, but PostgreSQL database health check failed.',
      );
    } on ApiException catch (e) {
      final serverUp = e.errorKind == ApiErrorKind.databaseUnavailable ||
          e.errorKind == ApiErrorKind.notFound ||
          e.errorKind == ApiErrorKind.unauthorized ||
          (e.statusCode != null && e.statusCode! > 0);
      return ServerHealthResult(
        isHealthy: false,
        serverReachable: serverUp,
        apiAvailable: serverUp && e.errorKind != ApiErrorKind.notFound,
        databaseConnected: false,
        baseUrl: baseUrl,
        checkedAt: checkedAt,
        statusCode: e.statusCode,
        errorKind: e.errorKind,
        message: e.message,
      );
    }
  }

  Future<ApiResponse> get(
    String path, {
    Map<String, dynamic>? queryParameters,
    bool authenticated = true,
  }) {
    return _send(
      method: 'GET',
      path: path,
      queryParameters: queryParameters,
      authenticated: authenticated,
    );
  }

  Future<ApiResponse> post(
    String path, {
    Object? body,
    bool authenticated = true,
  }) {
    return _send(
      method: 'POST',
      path: path,
      body: body,
      authenticated: authenticated,
    );
  }

  Future<ApiResponse> put(
    String path, {
    Object? body,
    bool authenticated = true,
  }) {
    return _send(
      method: 'PUT',
      path: path,
      body: body,
      authenticated: authenticated,
    );
  }

  Future<ApiResponse> patch(
    String path, {
    Object? body,
    bool authenticated = true,
  }) {
    return _send(
      method: 'PATCH',
      path: path,
      body: body,
      authenticated: authenticated,
    );
  }

  Future<ApiResponse> delete(
    String path, {
    Object? body,
    bool authenticated = true,
  }) {
    return _send(
      method: 'DELETE',
      path: path,
      body: body,
      authenticated: authenticated,
    );
  }

  /// Sends a multipart/form-data POST request (e.g., CNIC/ID upload during verification).
  Future<ApiResponse> postMultipart(
    String path, {
    required Map<String, String> fields,
    Uint8List? fileBytes,
    String? fileName,
    String fileField = 'document',
    bool authenticated = true,
  }) async {
    final uri = _buildUri(path, null);
    final request = http.MultipartRequest('POST', uri);
    request.headers['Accept'] = 'application/json';
    if (_languageGetter != null) {
      request.headers['Accept-Language'] = _languageGetter!();
    }
    request.fields.addAll(fields);

    String? token;
    if (authenticated) {
      token = await _resolveAuthToken();
      if (token != null) {
        request.headers['Authorization'] = 'Bearer $token';
      }
    }

    if (fileBytes != null && fileBytes.isNotEmpty) {
      final safeName = (fileName != null && fileName.trim().isNotEmpty)
          ? fileName.trim()
          : 'document.jpg';
      request.files.add(
        http.MultipartFile.fromBytes(
          fileField,
          fileBytes,
          filename: safeName,
          contentType: _inferMediaType(safeName),
        ),
      );
    }

    try {
      final streamed = await _httpClient
          .send(request)
          .timeout(AppConfig.connectTimeout);
      final response = await http.Response.fromStream(streamed)
          .timeout(AppConfig.connectTimeout);
      return _handleResponse(
        response,
        authenticated: authenticated,
        hadAuthToken: token != null,
      );
    } on TimeoutException {
      throw ApiException.timeout();
    } on ApiException {
      rethrow;
    } catch (error) {
      throw _mapTransportError(error);
    }
  }

  /// Generic multipart request supporting POST/PATCH and multiple named files.
  Future<ApiResponse> sendMultipart(
    String method,
    String path, {
    Map<String, String> fields = const {},
    List<MultipartUploadFile> files = const [],
    bool authenticated = true,
    Duration? timeout,
  }) async {
    final uri = _buildUri(path, null);
    final request = http.MultipartRequest(method, uri);
    request.headers['Accept'] = 'application/json';
    if (_languageGetter != null) {
      request.headers['Accept-Language'] = _languageGetter!();
    }
    request.fields.addAll(fields);

    String? token;
    if (authenticated) {
      token = await _resolveAuthToken();
      if (token != null) {
        request.headers['Authorization'] = 'Bearer $token';
      }
    }

    for (final file in files) {
      if (file.bytes.isEmpty) continue;
      request.files.add(
        http.MultipartFile.fromBytes(
          file.field,
          file.bytes,
          filename: file.fileName,
          contentType: file.contentType ?? _inferMediaType(file.fileName),
        ),
      );
    }

    final effectiveTimeout = timeout ?? const Duration(seconds: 45);

    try {
      final streamed = await _httpClient.send(request).timeout(effectiveTimeout);
      final response =
          await http.Response.fromStream(streamed).timeout(effectiveTimeout);
      return _handleResponse(
        response,
        authenticated: authenticated,
        hadAuthToken: token != null,
      );
    } on TimeoutException {
      throw ApiException.timeout();
    } on ApiException {
      rethrow;
    } catch (error) {
      throw _mapTransportError(error);
    }
  }

  MediaType _inferMediaType(String fileName) {
    final lower = fileName.toLowerCase();
    if (lower.endsWith('.png')) return MediaType('image', 'png');
    if (lower.endsWith('.webp')) return MediaType('image', 'webp');
    if (lower.endsWith('.pdf')) return MediaType('application', 'pdf');
    if (lower.endsWith('.m4a')) return MediaType('audio', 'mp4');
    if (lower.endsWith('.mp4')) return MediaType('audio', 'mp4');
    if (lower.endsWith('.mp3')) return MediaType('audio', 'mpeg');
    if (lower.endsWith('.aac')) return MediaType('audio', 'aac');
    if (lower.endsWith('.wav')) return MediaType('audio', 'wav');
    if (lower.endsWith('.ogg')) return MediaType('audio', 'ogg');
    if (lower.endsWith('.webm')) return MediaType('audio', 'webm');
    return MediaType('image', 'jpeg');
  }

  Future<ApiResponse> _send({
    required String method,
    required String path,
    Map<String, dynamic>? queryParameters,
    Object? body,
    required bool authenticated,
  }) async {
    final uri = _buildUri(path, queryParameters);
    final headers = <String, String>{
      'Accept': 'application/json',
      if (_languageGetter != null) 'Accept-Language': _languageGetter!(),
      if (body != null) 'Content-Type': 'application/json',
    };

    String? token;
    if (authenticated) {
      token = await _resolveAuthToken();
      if (token != null) {
        headers['Authorization'] = 'Bearer $token';
      }
    }

    try {
      final request = http.Request(method, uri)..headers.addAll(headers);
      if (body != null) {
        request.body = jsonEncode(body);
      }

      final streamed = await _httpClient
          .send(request)
          .timeout(AppConfig.connectTimeout);
      final response = await http.Response.fromStream(streamed)
          .timeout(AppConfig.connectTimeout);

      return _handleResponse(
        response,
        authenticated: authenticated,
        hadAuthToken: token != null,
      );
    } on TimeoutException {
      throw ApiException.timeout();
    } on ApiException {
      rethrow;
    } catch (error) {
      throw _mapTransportError(error);
    }
  }

  ApiException _mapTransportError(Object error) {
    final raw = error.toString().toLowerCase();
    if (error is FormatException ||
        raw.contains('invalid argument') ||
        raw.contains('no host specified') ||
        raw.contains('failed host lookup') ||
        raw.contains('no such host')) {
      return ApiException.invalidBaseUrl(baseUrl);
    }
    if (raw.contains('connection refused') ||
        raw.contains('actively refused') ||
        raw.contains('econnrefused') ||
        raw.contains('failed to fetch') ||
        raw.contains('xmlhttprequest')) {
      return ApiException.serverNotRunning(baseUrl);
    }
    if (error is http.ClientException ||
        raw.contains('socketexception') ||
        raw.contains('network is unreachable') ||
        raw.contains('connection reset')) {
      return ApiException.offline();
    }
    return ApiException.unexpected();
  }

  Uri _buildUri(String path, Map<String, dynamic>? queryParameters) {
    final normalizedPath = path.startsWith('/') ? path : '/$path';
    final uri = Uri.tryParse('$baseUrl$normalizedPath');
    if (uri == null || !uri.hasScheme || uri.host.isEmpty) {
      throw ApiException.invalidBaseUrl(baseUrl);
    }
    if (queryParameters == null || queryParameters.isEmpty) return uri;

    final filtered = <String, String>{};
    queryParameters.forEach((key, value) {
      if (value != null && value.toString().isNotEmpty) {
        filtered[key] = value.toString();
      }
    });
    return uri.replace(queryParameters: filtered);
  }

  ApiResponse _handleResponse(
    http.Response response, {
    required bool authenticated,
    required bool hadAuthToken,
  }) {
    Map<String, dynamic>? decoded;
    if (response.body.isNotEmpty) {
      try {
        final json = jsonDecode(response.body);
        if (json is Map<String, dynamic>) {
          decoded = json;
        }
      } catch (_) {
        decoded = null;
      }
    }

    final statusCode = response.statusCode;

    if (statusCode < 500) {
      _lastSuccessfulConnectionAt = DateTime.now();
    }

    if (statusCode == 401 && (hadAuthToken || authenticated)) {
      _storage.clearAuth();
      _onUnauthorized?.call();
    }

    if (statusCode >= 200 && statusCode < 300) {
      return ApiResponse(
        success: decoded?['success'] == true,
        data: decoded?['data'],
        message: decoded?['message'] as String?,
        statusCode: statusCode,
      );
    }

    final fieldErrors = <String, String>{};
    final rawErrors = decoded?['errors'];
    if (rawErrors is List) {
      for (final item in rawErrors) {
        if (item is Map<String, dynamic>) {
          final field = item['field']?.toString();
          final msg = item['message']?.toString();
          if (field != null && msg != null) {
            fieldErrors[field] = msg;
          }
        }
      }
    }

    final code = decoded?['code'] as String?;
    final errorKind = switch (statusCode) {
      401 => ApiErrorKind.unauthorized,
      404 => ApiErrorKind.notFound,
      503 => ApiErrorKind.databaseUnavailable,
      _ when code == 'DB_UNAVAILABLE' => ApiErrorKind.databaseUnavailable,
      _ => ApiErrorKind.other,
    };

    final message = (decoded?['message'] as String?) ??
        _defaultErrorMessage(statusCode);

    throw ApiException(
      message: message,
      statusCode: statusCode,
      code: code,
      data: decoded?['data'],
      fieldErrors: fieldErrors,
      errorKind: errorKind,
    );
  }

  String _defaultErrorMessage(int statusCode) {
    switch (statusCode) {
      case 400:
        return 'Please check the entered details and try again.';
      case 401:
        return 'Unauthorized. Please check your credentials or sign in again.';
      case 403:
        return 'You do not have permission to perform this action.';
      case 404:
        return 'API endpoint or resource not found (HTTP 404).';
      case 409:
        return 'This record already exists.';
      case 503:
        return 'Backend is running, but the PostgreSQL database is unavailable.';
      default:
        return statusCode >= 500
            ? 'Server error. Please try again in a moment.'
            : 'Request failed (HTTP $statusCode).';
    }
  }

  void dispose() {
    _httpClient.close();
  }
}

class MultipartUploadFile {
  const MultipartUploadFile({
    required this.field,
    required this.bytes,
    required this.fileName,
    this.contentType,
  });

  final String field;
  final Uint8List bytes;
  final String fileName;
  final MediaType? contentType;
}
