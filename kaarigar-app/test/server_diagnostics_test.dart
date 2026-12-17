import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kaarigar_app/app.dart';
import 'package:kaarigar_app/core/localization/locale_provider.dart';
import 'package:kaarigar_app/core/network/api_client.dart';
import 'package:kaarigar_app/core/network/api_exception.dart';
import 'package:kaarigar_app/core/router/app_routes.dart';
import 'package:kaarigar_app/core/theme/app_theme.dart';
import 'package:kaarigar_app/core/theme/theme_provider.dart';
import 'package:kaarigar_app/core/widgets/server_diagnostics_screen.dart';
import 'package:kaarigar_app/features/auth/data/auth_repository.dart';
import 'package:kaarigar_app/features/auth/providers/auth_provider.dart';
import 'package:provider/provider.dart';

import 'widget_test.dart';

void main() {
  GoogleFonts.config.allowRuntimeFetching = false;

  const utf8Json = {'content-type': 'application/json; charset=utf-8'};

  group('ApiClient Distinct Connection Error Mapping', () {
    test('distinguishes serverNotRunning, invalidBaseUrl, timeout, 401, 404, and 503 DB outage', () async {
      final storage = InMemorySecureStorage();

      // 1. Backend server not running (connection refused)
      final refusedClient = ApiClient(
        baseUrl: 'http://localhost:5000',
        storage: storage,
        httpClient: MockClient((_) async {
          throw const SocketException('Connection refused');
        }),
      );
      await expectLater(
        refusedClient.get('/health', authenticated: false),
        throwsA(
          isA<ApiException>().having(
            (e) => e.errorKind,
            'errorKind',
            ApiErrorKind.serverNotRunning,
          ),
        ),
      );

      // 2. Invalid API base URL
      final badUrlClient = ApiClient(
        baseUrl: 'not-a-valid-url',
        storage: storage,
        httpClient: MockClient((_) async => http.Response('{}', 200)),
      );
      await expectLater(
        badUrlClient.get('/health', authenticated: false),
        throwsA(
          isA<ApiException>().having(
            (e) => e.errorKind,
            'errorKind',
            ApiErrorKind.invalidBaseUrl,
          ),
        ),
      );

      // 3. Request timeout
      final timeoutClient = ApiClient(
        baseUrl: 'http://localhost:5000',
        storage: storage,
        httpClient: MockClient((_) async {
          throw TimeoutException('Timed out');
        }),
      );
      await expectLater(
        timeoutClient.get('/health', authenticated: false),
        throwsA(
          isA<ApiException>().having(
            (e) => e.errorKind,
            'errorKind',
            ApiErrorKind.timeout,
          ),
        ),
      );

      // 4. Database unavailable (503)
      final dbDownClient = ApiClient(
        baseUrl: 'http://localhost:5000',
        storage: storage,
        httpClient: MockClient((_) async {
          return http.Response(
            jsonEncode({
              'success': false,
              'code': 'DB_UNAVAILABLE',
              'message': 'Database connection failed.',
            }),
            503,
            headers: utf8Json,
          );
        }),
      );
      await expectLater(
        dbDownClient.get('/health', authenticated: false),
        throwsA(
          isA<ApiException>().having(
            (e) => e.errorKind,
            'errorKind',
            ApiErrorKind.databaseUnavailable,
          ),
        ),
      );

      // 5. Endpoint not found (404) & Unauthorized (401)
      final httpErrClient = ApiClient(
        baseUrl: 'http://localhost:5000',
        storage: storage,
        httpClient: MockClient((req) async {
          if (req.url.path == '/missing') {
            return http.Response('{}', 404, headers: utf8Json);
          }
          return http.Response('{}', 401, headers: utf8Json);
        }),
      );
      await expectLater(
        httpErrClient.get('/missing', authenticated: false),
        throwsA(
          isA<ApiException>().having(
            (e) => e.errorKind,
            'errorKind',
            ApiErrorKind.notFound,
          ),
        ),
      );
      await expectLater(
        httpErrClient.get('/auth/login', authenticated: false),
        throwsA(
          isA<ApiException>().having(
            (e) => e.errorKind,
            'errorKind',
            ApiErrorKind.unauthorized,
          ),
        ),
      );
    });
  });

  group('ServerDiagnosticsScreen', () {
    testWidgets('shows healthy server/DB status and retry updates from failure to healthy', (
      tester,
    ) async {
      final storage = InMemorySecureStorage();
      var healthy = false;

      final client = ApiClient(
        baseUrl: 'http://localhost:5000',
        storage: storage,
        httpClient: MockClient((_) async {
          if (!healthy) {
            return http.Response(
              jsonEncode({
                'success': false,
                'code': 'DB_UNAVAILABLE',
                'message': 'Backend is running, but PostgreSQL is unavailable.',
              }),
              503,
              headers: utf8Json,
            );
          }
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'status': 'ok',
                'service': 'kaarigar-api',
                'api': 'available',
                'database': 'connected',
                'environment': 'development',
              },
            }),
            200,
            headers: utf8Json,
          );
        }),
      );

      await tester.pumpWidget(
        ChangeNotifierProvider(
          create: (_) => LocaleProvider(storage),
          child: MaterialApp(
            theme: AppTheme.light,
            home: ServerDiagnosticsScreen(apiClient: client),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Connection Issue Detected'), findsOneWidget);
      expect(find.text('Running'), findsOneWidget);
      expect(find.text('Disconnected'), findsOneWidget);
      expect(find.text('http://localhost:5000'), findsOneWidget);

      // Flip backend to healthy and tap Retry Connection
      healthy = true;
      await tester.tap(find.text('Retry Connection'));
      await tester.pumpAndSettle();

      expect(find.text('Connected & Healthy'), findsOneWidget);
      expect(find.text('Connected'), findsOneWidget);
      expect(find.text('Available'), findsOneWidget);
    });

    testWidgets('Login screen shows Server Diagnostics below Sign In and navigates to diagnostics screen', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final storage = InMemorySecureStorage();
      await storage.saveOnboardingSeen(true);

      final client = ApiClient(
        baseUrl: 'http://192.168.1.61:5000',
        storage: storage,
        httpClient: MockClient((req) async {
          if (req.url.path == '/health') {
            return http.Response(
              jsonEncode({
                'success': true,
                'data': {
                  'status': 'ok',
                  'service': 'kaarigar-api',
                  'api': 'available',
                  'database': 'connected',
                  'databaseQuery': 'SELECT 1 OK',
                  'environment': 'development',
                  'uptimeSeconds': 42,
                },
              }),
              200,
              headers: utf8Json,
            );
          }
          return http.Response('{}', 200, headers: utf8Json);
        }),
      );

      final auth = AuthProvider(
        repository: AuthRepository(client),
        storage: storage,
      );
      await auth.restoreSession();

      await tester.pumpWidget(
        KaarigarApp(
          storage: storage,
          themeProvider: ThemeProvider(storage),
          authProvider: auth,
          apiClient: client,
          initialRoute: AppRoutes.login,
        ),
      );
      await tester.pumpAndSettle();

      final signInFinder = find.text('Sign In');
      final diagBtnFinder = find.byKey(const ValueKey('login_server_diagnostics_btn'));
      expect(signInFinder, findsOneWidget);
      expect(diagBtnFinder, findsOneWidget);
      expect(find.text('Server Diagnostics'), findsOneWidget);

      // Confirm button sits directly below Sign In inside the login card
      expect(
        tester.getTopLeft(diagBtnFinder).dy,
        greaterThan(tester.getBottomLeft(signInFinder).dy),
      );

      // Tap button -> opens existing ServerDiagnosticsScreen with live API/DB status & URL
      await tester.tap(diagBtnFinder);
      await tester.pumpAndSettle();

      expect(find.byType(ServerDiagnosticsScreen), findsOneWidget);
      expect(find.text('Server Connection Diagnostics'), findsOneWidget);
      expect(find.text('http://192.168.1.61:5000'), findsOneWidget);
      expect(find.text('Connected & Healthy'), findsOneWidget);
      expect(find.text('Connected (SELECT 1 OK)'), findsOneWidget);
    });
  });
}
