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

  void setUnauthorizedHandler(VoidCallback handler) {
    _onUnauthorized = handler;
  }

  /// Resolves relative server asset paths (e.g. /uploads/...) against [baseUrl].
  String resolveUrl(String path) {
    if (path.startsWith('http://') || path.startsWith('https://')) {
      return path;
    }
    final normalized = path.startsWith('/') ? path : '/$path';
    return '$baseUrl$normalized';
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
    request.fields.addAll(fields);

    String? token;
    if (authenticated) {
      token = await _storage.readToken();
      if (token != null && token.isNotEmpty) {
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
      return _handleResponse(response, hadAuthToken: token != null);
    } on TimeoutException {
      throw ApiException.timeout();
    } on http.ClientException {
      throw ApiException.offline();
    } on ApiException {
      rethrow;
    } catch (error) {
      final raw = error.toString().toLowerCase();
      if (raw.contains('socketexception') ||
          raw.contains('failed host lookup') ||
          raw.contains('connection refused') ||
          raw.contains('network is unreachable')) {
        throw ApiException.offline();
      }
      throw ApiException.unexpected();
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
    request.fields.addAll(fields);

    String? token;
    if (authenticated) {
      token = await _storage.readToken();
      if (token != null && token.isNotEmpty) {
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

    final effectiveTimeout = timeout ?? const Duration(seconds: 25);

    try {
      final streamed = await _httpClient.send(request).timeout(effectiveTimeout);
      final response =
          await http.Response.fromStream(streamed).timeout(effectiveTimeout);
      return _handleResponse(response, hadAuthToken: token != null);
    } on TimeoutException {
      throw ApiException.timeout();
    } on http.ClientException {
      throw ApiException.offline();
    } on ApiException {
      rethrow;
    } catch (error) {
      final raw = error.toString().toLowerCase();
      if (raw.contains('socketexception') ||
          raw.contains('failed host lookup') ||
          raw.contains('connection refused') ||
          raw.contains('network is unreachable')) {
        throw ApiException.offline();
      }
      throw ApiException.unexpected();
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
      if (body != null) 'Content-Type': 'application/json',
    };

    String? token;
    if (authenticated) {
      token = await _storage.readToken();
      if (token != null && token.isNotEmpty) {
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

      return _handleResponse(response, hadAuthToken: token != null);
    } on TimeoutException {
      throw ApiException.timeout();
    } on http.ClientException {
      throw ApiException.offline();
    } on ApiException {
      rethrow;
    } catch (error) {
      final raw = error.toString().toLowerCase();
      if (raw.contains('socketexception') ||
          raw.contains('failed host lookup') ||
          raw.contains('connection refused') ||
          raw.contains('network is unreachable')) {
        throw ApiException.offline();
      }
      throw ApiException.unexpected();
    }
  }

  Uri _buildUri(String path, Map<String, dynamic>? queryParameters) {
    final normalizedPath = path.startsWith('/') ? path : '/$path';
    final uri = Uri.parse('$baseUrl$normalizedPath');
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

    if (statusCode == 401 && hadAuthToken) {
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

    final message = (decoded?['message'] as String?) ??
        _defaultErrorMessage(statusCode);

    throw ApiException(
      message: message,
      statusCode: statusCode,
      code: decoded?['code'] as String?,
      data: decoded?['data'],
      fieldErrors: fieldErrors,
    );
  }

  String _defaultErrorMessage(int statusCode) {
    switch (statusCode) {
      case 400:
        return 'Please check the entered details and try again.';
      case 401:
        return 'Your session has expired. Please sign in again.';
      case 403:
        return 'You do not have permission to perform this action.';
      case 404:
        return 'The requested resource was not found.';
      case 409:
        return 'This record already exists.';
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
