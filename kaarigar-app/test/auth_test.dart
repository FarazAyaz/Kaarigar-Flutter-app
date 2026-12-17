import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kaarigar_app/app.dart';
import 'package:kaarigar_app/core/constants/app_constants.dart';
import 'package:kaarigar_app/core/network/api_client.dart';
import 'package:kaarigar_app/core/router/app_routes.dart';
import 'package:kaarigar_app/core/theme/theme_provider.dart';
import 'package:kaarigar_app/core/utils/validators.dart';
import 'package:kaarigar_app/features/auth/data/auth_repository.dart';
import 'package:kaarigar_app/features/auth/models/user_model.dart';
import 'package:kaarigar_app/features/auth/providers/auth_provider.dart';
import 'widget_test.dart';

Map<String, dynamic> _sampleUserJson({
  String role = 'customer',
  bool verifiedWorker = false,
}) {
  return {
    'id': 'user-123',
    'name': role == 'admin'
        ? 'Kaarigar Admin'
        : role == 'worker'
            ? 'Imran Malik'
            : 'Areeba Khan',
    'email': '$role@kaarigar.pk',
    'phone': '+923001234567',
    'role': role,
    'createdAt': '2026-12-03T16:38:00.000Z',
    'workerProfile': role == 'worker'
        ? {
            'id': 'wp-1',
            'category': 'electrician',
            'skills': ['UPS Installation', 'House Wiring'],
            'rate': 1500,
            'area': 'G-10',
            'bio': 'Certified electrician',
            'isVerified': verifiedWorker,
          }
        : null,
  };
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('Validators & UserModel', () {
    test('UserModel fromJson/toJson roundtrip preserves workerProfile', () {
      final json = _sampleUserJson(role: 'worker', verifiedWorker: true);
      final user = UserModel.fromJson(json);

      expect(user.role, UserRole.worker);
      expect(user.isVerifiedWorker, isTrue);
      expect(user.workerProfile?.area, 'G-10');
      expect(user.toJson()['role'], 'worker');
      expect((user.toJson()['workerProfile'] as Map)['isVerified'], isTrue);
    });

    test('Pakistani phone validator accepts 03XX-XXXXXXX and rejects invalid', () {
      expect(AppValidators.pakistanPhone('0300-1234567'), isNull);
      expect(AppValidators.pakistanPhone('03215551001'), isNull);
      expect(AppValidators.pakistanPhone('+923001234567'), isNull);
      expect(AppValidators.pakistanPhone('12345'), isNotNull);
      expect(AppValidators.pakistanPhone('042-1234567'), isNotNull);
    });

    test('Password validator & strength meter evaluate rules accurately', () {
      expect(AppValidators.password('short1'), isNotNull);
      expect(AppValidators.password('onlyletters'), isNotNull);
      expect(AppValidators.password('12345678'), isNotNull);
      expect(AppValidators.password('Pass1234'), isNull);

      expect(
        AppValidators.evaluatePasswordStrength('abc').level,
        PasswordStrengthLevel.weak,
      );
      expect(
        AppValidators.evaluatePasswordStrength('password1').level,
        PasswordStrengthLevel.good,
      );
      expect(
        AppValidators.evaluatePasswordStrength('Strong!Pass123').level,
        PasswordStrengthLevel.strong,
      );
    });
  });

  group('AuthProvider & Flows', () {
    testWidgets('Onboarding -> Role Choice -> Register flow works cleanly', (
      tester,
    ) async {
      final storage = InMemorySecureStorage();
      final apiClient = ApiClient(
        storage: storage,
        httpClient: MockClient((_) async => http.Response('{}', 200)),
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
          initialRoute: AppRoutes.onboarding,
        ),
      );
      await tester.pumpAndSettle();

      // Onboarding slides -> Get Started -> Role Choice.
      expect(find.text('Verified Home Experts'), findsOneWidget);

      // Step through slides -> Get Started -> Role Choice.
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
      expect(find.text('Book in Minutes'), findsOneWidget);

      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
      expect(find.text('Real Reviews & Support'), findsOneWidget);

      await tester.tap(find.text('Get Started'));
      await tester.pumpAndSettle();

      expect(await storage.readOnboardingSeen(), isTrue);
      expect(find.text('How will you use Kaarigar?'), findsOneWidget);

      // Choose Worker role and proceed to Register (W1 copy).
      await tester.ensureVisible(find.text('I am a worker — I want jobs'));
      await tester.tap(find.text('I am a worker — I want jobs'));
      await tester.pumpAndSettle();
      final continueBtn = find.text('Continue as Worker');
      await tester.ensureVisible(continueBtn);
      await tester.tap(continueBtn);
      await tester.pumpAndSettle();

      expect(find.text('Create Worker Account'), findsOneWidget);
    });

    testWidgets('Login maps 401 to "Invalid email or password" and disables button while loading', (
      tester,
    ) async {
      final storage = InMemorySecureStorage();
      await storage.saveOnboardingSeen(true);

      final completer = Completer<http.Response>();
      final apiClient = ApiClient(
        storage: storage,
        httpClient: MockClient((request) => completer.future),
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
          initialRoute: AppRoutes.login,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Welcome back'), findsOneWidget);

      await tester.enterText(
        find.byType(TextFormField).at(0),
        'areeba.khan@demo.kaarigar.pk',
      );
      await tester.enterText(find.byType(TextFormField).at(1), 'WrongPass123');
      await tester.tap(find.text('Sign In'));
      await tester.pump();

      // While request is in flight: loading state disables button & shows spinner.
      expect(authProvider.status, AuthStatus.loading);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      completer.complete(
        http.Response(
          jsonEncode({'success': false, 'message': 'Invalid email or password.'}),
          401,
        ),
      );
      await tester.pumpAndSettle();

      expect(authProvider.status, AuthStatus.error);
      expect(find.text('Invalid email or password'), findsOneWidget);
    });

    testWidgets('Role-based redirect routes customer, worker, admin and supports logout', (
      tester,
    ) async {
      for (final role in [UserRole.customer, UserRole.worker, UserRole.admin]) {
        final storage = InMemorySecureStorage();
        await storage.saveOnboardingSeen(true);
        await storage.saveToken('jwt-${role.apiValue}');

        final apiClient = ApiClient(
          storage: storage,
          httpClient: MockClient((request) async {
            if (request.url.path == '/auth/me') {
              return http.Response(
                jsonEncode({
                  'success': true,
                  'data': {
                    'user': _sampleUserJson(
                      role: role.apiValue,
                      verifiedWorker: role == UserRole.worker,
                    ),
                  },
                }),
                200,
              );
            }
            if (request.url.path == '/workers/me/profile') {
              return http.Response(
                jsonEncode({
                  'success': true,
                  'data': {
                    'profile': _sampleUserJson(
                      role: 'worker',
                      verifiedWorker: true,
                    )['workerProfile'],
                  },
                }),
                200,
              );
            }
            if (request.url.path == '/verification/me') {
              return http.Response(
                jsonEncode({
                  'success': true,
                  'data': {
                    'hasProfile': true,
                    'status': 'approved',
                    'isVerified': true,
                    'adminRemark': 'Verified.',
                    'latestRequest': null,
                    'history': [],
                  },
                }),
                200,
              );
            }
            if (request.url.path == '/admin/stats') {
              return http.Response(
                jsonEncode({
                  'success': true,
                  'data': {
                    'totalUsers': 10,
                    'totalCustomers': 3,
                    'totalWorkers': 6,
                    'verifiedWorkers': 4,
                    'pendingVerifications': 2,
                    'totalBookings': 0,
                    'openComplaints': 0,
                    'recentActivity': [],
                  },
                }),
                200,
              );
            }
            if (request.url.path == '/admin/verifications') {
              return http.Response(
                jsonEncode({
                  'success': true,
                  'data': {'verifications': []},
                }),
                200,
              );
            }
            if (request.url.path == '/workers') {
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
            if (request.url.path == '/bookings/me' ||
                request.url.path == '/bookings/incoming') {
              return http.Response(
                jsonEncode({'success': true, 'data': {'bookings': []}}),
                200,
              );
            }
            if (request.url.path == '/reviews/worker/me') {
              return http.Response(
                jsonEncode({
                  'success': true,
                  'data': {
                    'avgRating': 0,
                    'reviewCount': 0,
                    'distribution': {'5': 0, '4': 0, '3': 0, '2': 0, '1': 0},
                    'reviews': [],
                  },
                }),
                200,
              );
            }
            if (request.url.path == '/admin/complaints') {
              return http.Response(
                jsonEncode({'success': true, 'data': {'complaints': []}}),
                200,
              );
            }
            if (request.url.path == '/auth/logout') {
              return http.Response(
                jsonEncode({'success': true, 'message': 'Logged out'}),
                200,
              );
            }
            return http.Response('{}', 404);
          }),
        );

        final authProvider = AuthProvider(
          repository: AuthRepository(apiClient),
          storage: storage,
        );
        await authProvider.restoreSession();

        await tester.pumpWidget(
          KaarigarApp(
            key: ValueKey(role),
            storage: storage,
            themeProvider: ThemeProvider(storage),
            authProvider: authProvider,
            apiClient: apiClient,
          ),
        );
        await tester.pumpAndSettle();

        if (role == UserRole.worker) {
          expect(find.text('Home'), findsOneWidget);
          expect(find.text('Jobs'), findsAtLeastNWidgets(1));
          expect(find.text('Profile'), findsOneWidget);
          expect(find.text('Reviews'), findsOneWidget);
        } else if (role == UserRole.admin) {
          expect(find.text('Admin Dashboard'), findsOneWidget);
        } else {
          expect(find.text('Home'), findsOneWidget);
          expect(find.text('Search'), findsOneWidget);
          expect(find.text('Bookings'), findsOneWidget);
        }

        // Logout returns cleanly to Public Guest Home and clears token.
        await authProvider.logout();
        await tester.pumpAndSettle();
        expect(find.text('Welcome to Kaarigar'), findsOneWidget);
        expect(find.byKey(const ValueKey('guest_header_sign_in_btn')), findsOneWidget);
        expect(await storage.readToken(), isNull);
      }
    });

    testWidgets('Register maps 409 to "Email already registered" and enforces terms checkbox', (
      tester,
    ) async {
      final storage = InMemorySecureStorage();
      await storage.saveOnboardingSeen(true);

      final apiClient = ApiClient(
        storage: storage,
        httpClient: MockClient((request) async {
          return http.Response(
            jsonEncode({
              'success': false,
              'message': 'An account with this email already exists.',
            }),
            409,
          );
        }),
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
          initialRoute: AppRoutes.register,
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextFormField).at(0), 'Hamza Tariq');
      await tester.enterText(
        find.byType(TextFormField).at(1),
        'areeba.khan@demo.kaarigar.pk',
      );
      await tester.enterText(find.byType(TextFormField).at(2), '0300-1234567');
      await tester.enterText(find.byType(TextFormField).at(3), 'Strong!Pass123');
      await tester.enterText(find.byType(TextFormField).at(4), 'Strong!Pass123');
      await tester.pumpAndSettle();

      // Password strength meter shows Strong.
      expect(find.text('Strong'), findsOneWidget);

      // Submit without accepting terms -> blocked with inline message.
      final submitButton = find.text('Create Customer Account');
      await tester.ensureVisible(submitButton);
      await tester.tap(submitButton);
      await tester.pumpAndSettle();
      expect(
        find.text('Please accept the Terms & Privacy Policy to continue'),
        findsOneWidget,
      );

      // Accept terms and submit -> 409 maps to "Email already registered".
      await tester.ensureVisible(find.byType(Checkbox));
      await tester.tap(find.byType(Checkbox));
      await tester.pumpAndSettle();

      await tester.ensureVisible(submitButton);
      await tester.tap(submitButton);
      await tester.pumpAndSettle();

      expect(find.text('Email already registered'), findsAtLeastNWidgets(1));
    });

    testWidgets('Forgot Password screen validates email and shows UI confirmation', (
      tester,
    ) async {
      final storage = InMemorySecureStorage();
      await storage.saveOnboardingSeen(true);

      final apiClient = ApiClient(
        storage: storage,
        httpClient: MockClient((_) async => http.Response('{}', 200)),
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
          initialRoute: AppRoutes.forgotPassword,
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byType(TextFormField).first,
        'areeba.khan@demo.kaarigar.pk',
      );
      await tester.tap(find.text('Send Reset Link'));
      await tester.pumpAndSettle();

      expect(find.text('Reset Request Noted'), findsOneWidget);
    });
  });
}
