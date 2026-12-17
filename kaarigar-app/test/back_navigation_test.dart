import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kaarigar_app/app.dart';
import 'package:kaarigar_app/core/localization/locale_provider.dart';
import 'package:kaarigar_app/core/network/api_client.dart';
import 'package:kaarigar_app/core/router/app_routes.dart';
import 'package:kaarigar_app/core/theme/app_theme.dart';
import 'package:kaarigar_app/core/theme/app_typography.dart';
import 'package:kaarigar_app/core/theme/theme_provider.dart';
import 'package:kaarigar_app/core/widgets/app_back_button.dart';
import 'package:kaarigar_app/core/widgets/server_diagnostics_screen.dart';
import 'package:kaarigar_app/features/admin/data/admin_repository.dart';
import 'package:kaarigar_app/features/admin/providers/admin_provider.dart';
import 'package:kaarigar_app/features/admin/screens/admin_shell_screen.dart';
import 'package:kaarigar_app/features/auth/data/auth_repository.dart';
import 'package:kaarigar_app/features/auth/providers/auth_provider.dart';
import 'package:kaarigar_app/features/auth/screens/login_screen.dart';
import 'package:kaarigar_app/features/auth/screens/role_choice_screen.dart';
import 'package:kaarigar_app/features/feedback/data/feedback_repository.dart';
import 'package:kaarigar_app/features/feedback/providers/feedback_provider.dart';
import 'package:provider/provider.dart';

import 'widget_test.dart';

void main() {
  GoogleFonts.config.allowRuntimeFetching = false;

  const utf8Json = {'content-type': 'application/json; charset=utf-8'};

  group('Typography & Back Arrow Navigation', () {
    test('English typography remains Plus Jakarta Sans / Inter', () {
      final enTheme = AppTypography.textTheme(
        primaryColor: Colors.black,
        secondaryColor: Colors.grey,
        isUrdu: false,
      );
      expect(enTheme.headlineLarge?.fontFamily, contains('PlusJakartaSans'));
      expect(enTheme.bodyLarge?.fontFamily, contains('Inter'));
    });

    testWidgets('AppBackButton pops to previous screen and handles Android system back', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final storage = InMemorySecureStorage();
      await storage.saveOnboardingSeen(true);
      final client = ApiClient(
        baseUrl: 'http://localhost:5000',
        storage: storage,
        httpClient: MockClient(
          (_) async => http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'status': 'ok',
                'service': 'kaarigar-api',
                'api': 'available',
                'database': 'connected',
                'databaseQuery': 'SELECT 1 OK',
                'environment': 'development',
              },
            }),
            200,
            headers: utf8Json,
          ),
        ),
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

      // 1. Login -> Create Account -> RoleChoiceScreen shows AppBackButton
      await tester.tap(find.text('Create Account'));
      await tester.pumpAndSettle();
      expect(find.byType(RoleChoiceScreen), findsOneWidget);
      expect(find.byType(AppBackButton), findsOneWidget);

      // Tap AppBackButton -> returns to LoginScreen
      await tester.tap(find.byType(AppBackButton));
      await tester.pumpAndSettle();
      expect(find.byType(LoginScreen), findsOneWidget);

      // 2. Login -> Server Diagnostics -> system back (maybePop) returns cleanly
      await tester.tap(find.byKey(const ValueKey('login_server_diagnostics_btn')));
      await tester.pumpAndSettle();
      expect(find.byType(ServerDiagnosticsScreen), findsOneWidget);
      expect(find.byType(AppBackButton), findsOneWidget);

      final navState = tester.state<NavigatorState>(find.byType(Navigator));
      await navState.maybePop();
      await tester.pumpAndSettle();
      expect(find.byType(LoginScreen), findsOneWidget);
    });

    testWidgets('AppBackButton falls back safely when navigation stack cannot pop', (
      tester,
    ) async {
      await tester.pumpWidget(
        ChangeNotifierProvider(
          create: (_) => LocaleProvider(),
          child: MaterialApp(
            theme: AppTheme.light,
            routes: {
              AppRoutes.login: (_) => const Scaffold(body: Text('Fallback Login')),
            },
            home: const Scaffold(
              appBar: _SafeTestAppBar(),
              body: Text('Direct Deep Link'),
            ),
          ),
        ),
      );

      expect(find.text('Direct Deep Link'), findsOneWidget);
      await tester.tap(find.byType(AppBackButton));
      await tester.pumpAndSettle();

      expect(find.text('Fallback Login'), findsOneWidget);
    });

    testWidgets('Root AdminShellScreen does NOT show an unnecessary back arrow', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final storage = InMemorySecureStorage();
      final client = ApiClient(
        baseUrl: 'http://localhost:5000',
        storage: storage,
        httpClient: MockClient(
          (_) async => http.Response(
            jsonEncode({'success': true, 'data': []}),
            200,
            headers: utf8Json,
          ),
        ),
      );

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => LocaleProvider(storage)),
            ChangeNotifierProvider(create: (_) => ThemeProvider(storage)),
            ChangeNotifierProvider(
              create: (_) => AuthProvider(
                repository: AuthRepository(client),
                storage: storage,
              ),
            ),
            ChangeNotifierProvider(
              create: (_) => AdminProvider(repository: AdminRepository(client)),
            ),
            ChangeNotifierProvider(
              create: (_) => FeedbackProvider(repository: FeedbackRepository(client)),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: const AdminShellScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(AppBackButton), findsNothing);
      expect(find.byIcon(Icons.arrow_back_rounded), findsNothing);
    });
  });
}

class _SafeTestAppBar extends StatelessWidget implements PreferredSizeWidget {
  const _SafeTestAppBar();

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    return AppBar(
      leading: const AppBackButton(fallbackRoute: AppRoutes.login),
      title: const Text('Deep Linked'),
    );
  }
}
