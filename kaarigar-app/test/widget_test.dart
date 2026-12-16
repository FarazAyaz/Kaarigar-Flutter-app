import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kaarigar_app/app.dart';
import 'package:kaarigar_app/core/network/api_client.dart';
import 'package:kaarigar_app/core/network/api_exception.dart';
import 'package:kaarigar_app/core/router/app_routes.dart';
import 'package:kaarigar_app/core/storage/secure_storage_service.dart';
import 'package:kaarigar_app/core/theme/theme_provider.dart';
import 'package:kaarigar_app/features/auth/data/auth_repository.dart';
import 'package:kaarigar_app/features/auth/providers/auth_provider.dart';

class InMemorySecureStorage extends SecureStorageService {
  final Map<String, String> _store = {};

  @override
  Future<void> saveToken(String token) async => _store['token'] = token;

  @override
  Future<String?> readToken() async => _store['token'];

  @override
  Future<void> deleteToken() async => _store.remove('token');

  @override
  Future<void> saveUserRole(String role) async => _store['role'] = role;

  @override
  Future<String?> readUserRole() async => _store['role'];

  @override
  Future<void> clearAuth() async {
    _store.remove('token');
    _store.remove('role');
  }

  @override
  Future<void> saveOnboardingSeen(bool seen) async =>
      _store['onboarding'] = seen ? 'true' : 'false';

  @override
  Future<bool> readOnboardingSeen() async => _store['onboarding'] == 'true';

  @override
  Future<void> saveThemeMode(String mode) async => _store['theme'] = mode;

  @override
  Future<String?> readThemeMode() async => _store['theme'];

  @override
  Future<void> saveLanguage(String lang) async => _store['language'] = lang;

  @override
  Future<String?> readLanguage() async => _store['language'];
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  test('ApiClient attaches Bearer JWT and triggers logout on 401', () async {
    final storage = InMemorySecureStorage();
    await storage.saveToken('expired.jwt.token');

    bool loggedOut = false;
    String? seenAuthHeader;

    final mockHttp = MockClient((request) async {
      seenAuthHeader = request.headers['Authorization'];
      return http.Response(
        jsonEncode({'success': false, 'message': 'Token expired'}),
        401,
      );
    });

    final client = ApiClient(
      storage: storage,
      baseUrl: 'http://localhost:5000',
      httpClient: mockHttp,
      onUnauthorized: () => loggedOut = true,
    );

    await expectLater(
      client.get('/auth/me'),
      throwsA(isA<ApiException>().having((e) => e.statusCode, 'status', 401)),
    );

    expect(seenAuthHeader, 'Bearer expired.jwt.token');
    expect(loggedOut, isTrue);
    expect(await storage.readToken(), isNull);
  });

  test('ApiClient converts network failure into friendly ApiException', () async {
    final storage = InMemorySecureStorage();
    final mockHttp = MockClient((_) async {
      throw http.ClientException('Connection refused');
    });

    final client = ApiClient(
      storage: storage,
      baseUrl: 'http://localhost:5000',
      httpClient: mockHttp,
    );

    await expectLater(
      client.get('/health', authenticated: false),
      throwsA(
        isA<ApiException>().having((e) => e.isNetworkError, 'offline', isTrue),
      ),
    );
  });

  testWidgets('Hidden Design Gallery renders and toggles Light/Dark theme', (
    tester,
  ) async {
    final storage = InMemorySecureStorage();
    final themeProvider = ThemeProvider(storage);
    final apiClient = ApiClient(storage: storage);
    final authProvider = AuthProvider(
      repository: AuthRepository(apiClient),
      storage: storage,
    );
    await authProvider.restoreSession();

    await tester.pumpWidget(
      KaarigarApp(
        storage: storage,
        themeProvider: themeProvider,
        authProvider: authProvider,
        apiClient: apiClient,
        initialRoute: AppRoutes.designGallery,
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('Kaarigar Design Gallery'), findsOneWidget);
    expect(find.text('Dark'), findsOneWidget);

    await tester.tap(find.text('Dark'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(themeProvider.isDark, isTrue);
    expect(find.text('Light'), findsOneWidget);
  });
}
