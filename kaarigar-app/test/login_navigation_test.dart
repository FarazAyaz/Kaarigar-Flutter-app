import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kaarigar_app/app.dart';
import 'package:kaarigar_app/core/network/api_client.dart';
import 'package:kaarigar_app/core/theme/theme_provider.dart';
import 'package:kaarigar_app/features/auth/data/auth_repository.dart';
import 'package:kaarigar_app/features/auth/providers/auth_provider.dart';
import 'widget_test.dart';

Map<String, dynamic> _userPayload({
  required String role,
  required String name,
  required String email,
  bool hasWorkerProfile = true,
}) {
  return {
    'id': 'user-$role',
    'name': name,
    'email': email,
    'phone': '+923001234567',
    'role': role,
    'createdAt': '2026-12-03T16:38:00.000Z',
    'workerProfile': role == 'worker' && hasWorkerProfile
        ? {
            'id': 'wp-1',
            'category': 'electrician',
            'skills': ['UPS Installation', 'House Wiring'],
            'rate': 1500,
            'city': 'Islamabad',
            'area': 'G-10',
            'workingHours': '9:00 AM - 6:00 PM',
            'bio': 'Certified electrician',
            'isVerified': true,
            'isAvailable': true,
            'experienceYears': 6,
          }
        : null,
  };
}

MockClient _buildAuthFlowMockClient({
  bool workerHasProfile = true,
  bool failFirstLogin = false,
}) {
  var loginAttempts = 0;
  return MockClient((request) async {
    final path = request.url.path;

    if (path == '/health') {
      return http.Response(
        jsonEncode({
          'success': true,
          'data': {'status': 'ok', 'database': 'connected'},
        }),
        200,
      );
    }

    if (path == '/auth/login' && request.method == 'POST') {
      loginAttempts += 1;
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      final email = (body['email'] ?? '').toString().toLowerCase();

      if (failFirstLogin && loginAttempts == 1) {
        return http.Response(
          jsonEncode({
            'success': false,
            'message': 'Invalid email or password.',
          }),
          401,
        );
      }

      final role = email.startsWith('admin')
          ? 'admin'
          : email.startsWith('worker')
              ? 'worker'
              : 'customer';
      final name = role == 'admin'
          ? 'Kaarigar Admin'
          : role == 'worker'
              ? 'Imran Electrician'
              : 'Sara Ahmed';

      return http.Response(
        jsonEncode({
          'success': true,
          'data': {
            'token': 'jwt-$role-$loginAttempts',
            'user': _userPayload(
              role: role,
              name: name,
              email: email,
              hasWorkerProfile: workerHasProfile,
            ),
          },
        }),
        200,
      );
    }

    if (path == '/auth/logout') {
      return http.Response(
        jsonEncode({'success': true, 'message': 'Logged out'}),
        200,
      );
    }

    if (path == '/workers') {
      return http.Response(
        jsonEncode({
          'success': true,
          'data': {
            'workers': [],
            'pagination': {
              'page': 1,
              'limit': 10,
              'total': 0,
              'totalPages': 1,
              'hasMore': false,
            },
          },
        }),
        200,
      );
    }

    if (path == '/workers/me/profile') {
      return http.Response(
        jsonEncode({
          'success': true,
          'data': {
            'profile': workerHasProfile
                ? _userPayload(
                    role: 'worker',
                    name: 'Imran Electrician',
                    email: 'worker@kaarigar.pk',
                    hasWorkerProfile: true,
                  )['workerProfile']
                : null,
          },
        }),
        200,
      );
    }

    if (path == '/verification/me') {
      return http.Response(
        jsonEncode({
          'success': true,
          'data': {
            'hasProfile': workerHasProfile,
            'status': workerHasProfile ? 'approved' : 'not_submitted',
            'isVerified': workerHasProfile,
            'history': [],
          },
        }),
        200,
      );
    }

    if (path == '/admin/stats') {
      return http.Response(
        jsonEncode({
          'success': true,
          'data': {
            'totalUsers': 12,
            'totalCustomers': 5,
            'totalWorkers': 6,
            'verifiedWorkers': 4,
            'pendingVerifications': 2,
            'totalBookings': 8,
            'openComplaints': 1,
            'recentActivity': [],
          },
        }),
        200,
      );
    }

    if (path == '/admin/overview') {
      return http.Response(
        jsonEncode({'success': true, 'data': null}),
        200,
      );
    }

    if (path == '/admin/verifications') {
      return http.Response(
        jsonEncode({
          'success': true,
          'data': {'verifications': []},
        }),
        200,
      );
    }

    if (path == '/admin/complaints') {
      return http.Response(
        jsonEncode({
          'success': true,
          'data': {'complaints': []},
        }),
        200,
      );
    }

    if (path == '/bookings/me' || path == '/bookings/incoming') {
      return http.Response(
        jsonEncode({
          'success': true,
          'data': {'bookings': []},
        }),
        200,
      );
    }

    if (path == '/chat/threads') {
      return http.Response(
        jsonEncode({
          'success': true,
          'data': {'threads': []},
        }),
        200,
      );
    }

    if (path == '/reviews/worker/me') {
      return http.Response(
        jsonEncode({
          'success': true,
          'data': {
            'avgRating': 4.8,
            'reviewCount': 3,
            'distribution': {'5': 3, '4': 0, '3': 0, '2': 0, '1': 0},
            'reviews': [],
          },
        }),
        200,
      );
    }

    if (path == '/ai/worker-feedback-summary') {
      return http.Response(
        jsonEncode({'success': true, 'data': null}),
        200,
      );
    }

    return http.Response(jsonEncode({'success': true, 'data': {}}), 200);
  });
}

Future<void> _submitLoginForm(
  WidgetTester tester, {
  required String email,
  required String password,
}) async {
  await tester.enterText(find.byType(TextFormField).at(0), email);
  await tester.enterText(find.byType(TextFormField).at(1), password);
  final signInBtn = find.widgetWithText(ElevatedButton, 'Sign In').evaluate().isNotEmpty
      ? find.widgetWithText(ElevatedButton, 'Sign In')
      : find.text('Sign In').last;
  await tester.ensureVisible(signInBtn);
  await tester.tap(signInBtn);
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('Login -> Dashboard immediate navigation (no Back button required)', () {
    testWidgets(
      'Bug repro: Guest Home -> Sign In -> Server Diagnostics -> Back -> Admin login navigates immediately to Admin Dashboard',
      (tester) async {
        final storage = InMemorySecureStorage();
        final apiClient = ApiClient(
          storage: storage,
          httpClient: _buildAuthFlowMockClient(),
        );
        final authProvider = AuthProvider(
          repository: AuthRepository(apiClient),
          storage: storage,
        );
        await authProvider.restoreSession();

        await tester.pumpWidget(
          KaarigarApp(
            storage: storage,
            themeProvider: ThemeProvider(storage),
            authProvider: authProvider,
            apiClient: apiClient,
          ),
        );
        await tester.pumpAndSettle();

        // 1. Tap Sign In from Guest Home
        await tester.tap(find.byKey(const ValueKey('guest_header_sign_in_btn')));
        await tester.pumpAndSettle();
        expect(find.text('Welcome back'), findsOneWidget);

        // 2. Open Server Diagnostics, then press Back to return to Login
        final diagBtn = find.byKey(const ValueKey('login_server_diagnostics_btn'));
        await tester.ensureVisible(diagBtn);
        await tester.tap(diagBtn);
        await tester.pumpAndSettle();

        // Pop back to LoginScreen (simulating Android Back button)
        final nav = tester.state<NavigatorState>(find.byType(Navigator));
        nav.pop();
        await tester.pumpAndSettle();
        expect(find.text('Welcome back'), findsOneWidget);

        // 3. Log in as Admin -> MUST land immediately on Admin Dashboard without pressing Back!
        await _submitLoginForm(
          tester,
          email: 'admin@kaarigar.pk',
          password: 'AdminPass123',
        );

        expect(find.text('Admin Dashboard'), findsOneWidget);
        expect(find.text('Welcome back, Kaarigar Admin!'), findsOneWidget);
        expect(find.text('Welcome back'), findsNothing);
        expect(nav.canPop(), isFalse);
      },
    );

    testWidgets(
      'Bug repro: Guest Home -> Sign In -> Server Diagnostics -> Back -> Customer & Worker logins navigate immediately',
      (tester) async {
        final storage = InMemorySecureStorage();
        final apiClient = ApiClient(
          storage: storage,
          httpClient: _buildAuthFlowMockClient(workerHasProfile: true),
        );
        final authProvider = AuthProvider(
          repository: AuthRepository(apiClient),
          storage: storage,
        );
        await authProvider.restoreSession();

        await tester.pumpWidget(
          KaarigarApp(
            storage: storage,
            themeProvider: ThemeProvider(storage),
            authProvider: authProvider,
            apiClient: apiClient,
          ),
        );
        await tester.pumpAndSettle();

        // Customer flow after visiting Server Diagnostics and pressing Back
        await tester.tap(find.byKey(const ValueKey('guest_header_sign_in_btn')));
        await tester.pumpAndSettle();
        final diagBtn = find.byKey(const ValueKey('login_server_diagnostics_btn'));
        await tester.ensureVisible(diagBtn);
        await tester.tap(diagBtn);
        await tester.pumpAndSettle();

        final nav = tester.state<NavigatorState>(find.byType(Navigator));
        nav.pop();
        await tester.pumpAndSettle();

        await _submitLoginForm(
          tester,
          email: 'customer@kaarigar.pk',
          password: 'CustomerPass123',
        );
        expect(find.byKey(const ValueKey('guest_header_sign_in_btn')), findsNothing);
        expect(find.text('Welcome back, Sara Ahmed!'), findsOneWidget);
        expect(find.text('Welcome back'), findsNothing);
        expect(nav.canPop(), isFalse);

        // Logout -> Server Diagnostics -> Back -> Worker login
        await authProvider.logout();
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('guest_header_sign_in_btn')));
        await tester.pumpAndSettle();
        await tester.ensureVisible(diagBtn);
        await tester.tap(diagBtn);
        await tester.pumpAndSettle();
        nav.pop();
        await tester.pumpAndSettle();

        await _submitLoginForm(
          tester,
          email: 'worker@kaarigar.pk',
          password: 'WorkerPass123',
        );
        expect(find.text('Worker Dashboard'), findsOneWidget);
        expect(find.text('Welcome back, Imran Electrician!'), findsOneWidget);
        expect(find.text('Welcome back'), findsNothing);
        expect(nav.canPop(), isFalse);
      },
    );

    testWidgets(
      'Admin, Worker (with profile & incomplete onboarding), and Customer logins navigate immediately and clear login from back stack',
      (tester) async {
        final storage = InMemorySecureStorage();
        final apiClient = ApiClient(
          storage: storage,
          httpClient: _buildAuthFlowMockClient(workerHasProfile: true),
        );
        final authProvider = AuthProvider(
          repository: AuthRepository(apiClient),
          storage: storage,
        );
        await authProvider.restoreSession();

        await tester.pumpWidget(
          KaarigarApp(
            storage: storage,
            themeProvider: ThemeProvider(storage),
            authProvider: authProvider,
            apiClient: apiClient,
          ),
        );
        await tester.pumpAndSettle();

        // 1. Admin login from Guest Home
        await tester.tap(find.byKey(const ValueKey('guest_header_sign_in_btn')));
        await tester.pumpAndSettle();
        await _submitLoginForm(
          tester,
          email: 'admin@kaarigar.pk',
          password: 'AdminPass123',
        );
        expect(find.text('Admin Dashboard'), findsOneWidget);
        expect(find.text('Welcome back'), findsNothing);
        expect(
          tester.state<NavigatorState>(find.byType(Navigator)).canPop(),
          isFalse,
        );

        // 2. Logout -> returns to Guest Home -> Login as Worker (with profile)
        await authProvider.logout();
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('guest_header_sign_in_btn')), findsOneWidget);

        await tester.tap(find.byKey(const ValueKey('guest_header_sign_in_btn')));
        await tester.pumpAndSettle();
        await _submitLoginForm(
          tester,
          email: 'worker@kaarigar.pk',
          password: 'WorkerPass123',
        );
        expect(find.text('Worker Dashboard'), findsOneWidget);
        expect(find.text('Welcome back'), findsNothing);
        expect(
          tester.state<NavigatorState>(find.byType(Navigator)).canPop(),
          isFalse,
        );

        // 3. Logout -> Login as Customer -> Customer Home (authenticated, no guest Sign In button)
        await authProvider.logout();
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('guest_header_sign_in_btn')));
        await tester.pumpAndSettle();
        await _submitLoginForm(
          tester,
          email: 'customer@kaarigar.pk',
          password: 'CustomerPass123',
        );
        expect(find.byKey(const ValueKey('guest_header_sign_in_btn')), findsNothing);
        expect(find.text('Welcome back'), findsNothing);
        expect(
          tester.state<NavigatorState>(find.byType(Navigator)).canPop(),
          isFalse,
        );
      },
    );

    testWidgets(
      'Worker with incomplete onboarding lands on Worker Profile setup tab immediately after login',
      (tester) async {
        final storage = InMemorySecureStorage();
        final apiClient = ApiClient(
          storage: storage,
          httpClient: _buildAuthFlowMockClient(workerHasProfile: false),
        );
        final authProvider = AuthProvider(
          repository: AuthRepository(apiClient),
          storage: storage,
        );
        await authProvider.restoreSession();

        await tester.pumpWidget(
          KaarigarApp(
            storage: storage,
            themeProvider: ThemeProvider(storage),
            authProvider: authProvider,
            apiClient: apiClient,
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const ValueKey('guest_header_sign_in_btn')));
        await tester.pumpAndSettle();
        await _submitLoginForm(
          tester,
          email: 'worker@kaarigar.pk',
          password: 'WorkerPass123',
        );

        // WorkerShellScreen auto-selects tab 3 (Worker Profile / onboarding setup) when hasProfile == false
        expect(find.text('Worker Profile'), findsOneWidget);
        expect(find.text('Welcome back'), findsNothing);
        expect(
          tester.state<NavigatorState>(find.byType(Navigator)).canPop(),
          isFalse,
        );
      },
    );

    testWidgets(
      'Invalid credentials show error & clear loading, then retry navigates immediately to Dashboard',
      (tester) async {
        final storage = InMemorySecureStorage();
        final apiClient = ApiClient(
          storage: storage,
          httpClient: _buildAuthFlowMockClient(failFirstLogin: true),
        );
        final authProvider = AuthProvider(
          repository: AuthRepository(apiClient),
          storage: storage,
        );
        await authProvider.restoreSession();

        await tester.pumpWidget(
          KaarigarApp(
            storage: storage,
            themeProvider: ThemeProvider(storage),
            authProvider: authProvider,
            apiClient: apiClient,
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const ValueKey('guest_header_sign_in_btn')));
        await tester.pumpAndSettle();

        // First attempt fails with 401
        await _submitLoginForm(
          tester,
          email: 'admin@kaarigar.pk',
          password: 'WrongPassword1',
        );
        expect(find.text('Invalid email or password'), findsOneWidget);
        expect(find.byType(CircularProgressIndicator), findsNothing);
        expect(find.text('Welcome back'), findsOneWidget);

        // Second attempt succeeds -> Admin Dashboard immediately
        await _submitLoginForm(
          tester,
          email: 'admin@kaarigar.pk',
          password: 'AdminPass123',
        );
        expect(find.text('Admin Dashboard'), findsOneWidget);
        expect(find.text('Welcome back'), findsNothing);
      },
    );
  });
}
