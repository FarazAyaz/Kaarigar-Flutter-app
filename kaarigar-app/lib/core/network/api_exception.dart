class ApiException implements Exception {
  const ApiException({
    required this.message,
    this.statusCode,
    this.code,
    this.data,
    this.fieldErrors = const {},
    this.isNetworkError = false,
    this.isTimeout = false,
  });

  final String message;
  final int? statusCode;
  final String? code;
  final dynamic data;
  final Map<String, String> fieldErrors;
  final bool isNetworkError;
  final bool isTimeout;

  bool get isUnauthorized => statusCode == 401;
  bool get isForbidden => statusCode == 403;
  bool get isWorkerBusy => statusCode == 409 && code == 'WORKER_BUSY';

  factory ApiException.offline() => const ApiException(
        message:
            'Unable to reach the Kaarigar server. Please check your internet connection and try again.',
        isNetworkError: true,
      );

  factory ApiException.timeout() => const ApiException(
        message: 'The request took too long. Please check your connection and retry.',
        isNetworkError: true,
        isTimeout: true,
      );

  factory ApiException.unexpected([String? detail]) => ApiException(
        message: detail ?? 'Something went wrong. Please try again.',
      );

  @override
  String toString() => 'ApiException($statusCode): $message';
}
