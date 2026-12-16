enum ApiErrorKind {
  serverNotRunning,
  databaseUnavailable,
  invalidBaseUrl,
  networkError,
  timeout,
  unauthorized,
  notFound,
  other,
}

class ApiException implements Exception {
  const ApiException({
    required this.message,
    this.statusCode,
    this.code,
    this.data,
    this.fieldErrors = const {},
    this.isNetworkError = false,
    this.isTimeout = false,
    this.errorKind = ApiErrorKind.other,
  });

  final String message;
  final int? statusCode;
  final String? code;
  final dynamic data;
  final Map<String, String> fieldErrors;
  final bool isNetworkError;
  final bool isTimeout;
  final ApiErrorKind errorKind;

  bool get isUnauthorized =>
      statusCode == 401 || errorKind == ApiErrorKind.unauthorized;
  bool get isForbidden => statusCode == 403;
  bool get isNotFound =>
      statusCode == 404 || errorKind == ApiErrorKind.notFound;
  bool get isDatabaseUnavailable =>
      statusCode == 503 ||
      code == 'DB_UNAVAILABLE' ||
      errorKind == ApiErrorKind.databaseUnavailable;
  bool get isWorkerBusy => statusCode == 409 && code == 'WORKER_BUSY';

  factory ApiException.serverNotRunning([String? baseUrl]) => ApiException(
        message: baseUrl != null && baseUrl.isNotEmpty
            ? 'Backend server is not running or refused connection at $baseUrl.'
            : 'Backend server is not running or refused the connection.',
        isNetworkError: true,
        errorKind: ApiErrorKind.serverNotRunning,
      );

  factory ApiException.databaseUnavailable([String? detail]) => ApiException(
        message: detail ??
            'Backend is running, but the PostgreSQL database is unavailable.',
        statusCode: 503,
        code: 'DB_UNAVAILABLE',
        errorKind: ApiErrorKind.databaseUnavailable,
      );

  factory ApiException.invalidBaseUrl([String? baseUrl]) => ApiException(
        message: baseUrl != null && baseUrl.isNotEmpty
            ? 'Cannot resolve API base URL ($baseUrl). Check API_BASE_URL or Wi-Fi IP.'
            : 'API base URL is invalid or unreachable.',
        isNetworkError: true,
        errorKind: ApiErrorKind.invalidBaseUrl,
      );

  factory ApiException.offline() => const ApiException(
        message:
            'Network connection failed. Please check Wi-Fi, USB reverse, or internet access.',
        isNetworkError: true,
        errorKind: ApiErrorKind.networkError,
      );

  factory ApiException.timeout() => const ApiException(
        message: 'The request timed out. The server took too long to respond.',
        isNetworkError: true,
        isTimeout: true,
        errorKind: ApiErrorKind.timeout,
      );

  factory ApiException.unexpected([String? detail]) => ApiException(
        message: detail ?? 'Something went wrong. Please try again.',
      );

  /// Returns a clear bilingual message while keeping [message] intact for callers/tests.
  String localizedMessage(bool isUrdu) {
    if (!isUrdu) return message;
    if (errorKind == ApiErrorKind.timeout || isTimeout) {
      return 'درخواست کا وقت ختم ہو گیا۔ سرور کی جانب سے جواب میں تاخیر ہوئی۔';
    }
    if (errorKind == ApiErrorKind.serverNotRunning) {
      return 'بیک اینڈ سرور بند ہے یا کنکشن قبول نہیں کر رہا۔ براہ کرم Express سرور چلائیں۔';
    }
    if (errorKind == ApiErrorKind.invalidBaseUrl) {
      return 'API بیس یو آر ایل درست نہیں یا ہوسٹ نہیں ملا۔ براہ کرم IP یا URL چیک کریں۔';
    }
    if (errorKind == ApiErrorKind.databaseUnavailable || isDatabaseUnavailable) {
      return 'سرور چل رہا ہے لیکن PostgreSQL ڈیٹا بیس سے رابطہ نہیں ہو سکا۔';
    }
    if (isNetworkError || errorKind == ApiErrorKind.networkError) {
      return 'نیٹ ورک کنکشن ناکام رہا۔ وائی فائی، USB یا انٹرنیٹ چیک کریں۔';
    }
    final lower = message.toLowerCase();
    if (lower.contains('invalid email or password')) {
      return 'ای میل یا پاس ورڈ غلط ہے۔';
    }
    if (lower.contains('email already registered')) {
      return 'یہ ای میل پہلے سے رجسٹرڈ ہے۔';
    }
    if (statusCode == 401 || errorKind == ApiErrorKind.unauthorized) {
      return 'لاگ ان غیر مجاز ہے یا سیشن ختم ہو گیا ہے۔ براہ کرم دوبارہ سائن ان کریں۔';
    }
    if (statusCode == 403) {
      return 'آپ کو اس عمل کی اجازت نہیں ہے۔';
    }
    if (statusCode == 404 || errorKind == ApiErrorKind.notFound) {
      return 'مطلوبہ API اینڈ پوائنٹ یا ریکارڈ موجود نہیں ہے۔';
    }
    if (isWorkerBusy) {
      return 'یہ کاریگر اس وقت مصروف ہے۔ براہ کرم کسی اور کاریگر کو منتخب کریں۔';
    }
    if (lower == 'something went wrong. please try again.') {
      return 'کچھ غلط ہو گیا۔ براہ کرم دوبارہ کوشش کریں۔';
    }
    return message;
  }
}
