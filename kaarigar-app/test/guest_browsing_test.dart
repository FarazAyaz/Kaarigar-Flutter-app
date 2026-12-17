import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kaarigar_app/app.dart';
import 'package:kaarigar_app/core/network/api_client.dart';
import 'package:kaarigar_app/core/router/app_routes.dart';
import 'package:kaarigar_app/core/theme/theme_provider.dart';
import 'package:kaarigar_app/core/widgets/app_back_button.dart';
import 'package:kaarigar_app/features/auth/data/auth_repository.dart';
import 'package:kaarigar_app/features/auth/providers/auth_provider.dart';
import 'package:kaarigar_app/features/auth/screens/login_screen.dart';
import 'package:kaarigar_app/features/customer/screens/customer_shell_screen.dart';
import 'package:kaarigar_app/features/customer/screens/worker_detail_screen.dart';

import 'widget_test.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  const utf8Json = {'content-type': 'application/json; charset=utf-8'};

  Map<String, dynamic> samplePublicWorker() => {
        'id': 'w-1',
        'userId': 'u-w-1',
        'name': 'Imran Malik',
        'phone': '0300-1112233',
        'category': 'electrician',
        'skills': ['UPS Wiring', 'Breaker Repair'],
        'rate': 850,
        'area': 'F-8',
        'bio': '10 years of residential wiring experience in Islamabad.',
        'isVerified': true,
        'isAvailable': true,
        'experienceYears': 10,
        'avgRating': 4.8,
        'reviewCount': 1,
        'completedJobs': 24,
        'reviews': [
          {
            'id': 'rev-1',
            'bookingId': 'bk-1',
            'rating': 5,
            'comment': 'Very punctual and fixed the breaker neatly.',
            'customerName': 'Areeba Khan',
            'createdAt': '2026-12-01T10:00:00.000Z',
          },
        ],
      };

  MockClient buildPublicApiMock(List<String> requestedPaths) {
    return MockClient((request) async {
      requestedPaths.add(request.url.path);

      if (request.url.path == '/workers') {
        return http.Response(
          jsonEncode({
            'success': true,
            'data': {
              'workers': [samplePublicWorker()],
              'pagination': {
                'page': 1,
                'limit': 10,
                'total': 1,
                'totalPages': 1,
                'hasMore': false,
              },
            },
          }),
          200,
          headers: utf8Json,
        );
      }

      if (request.url.path == '/workers/w-1') {
        return http.Response(
          jsonEncode({
            'success': true,
            'data': {'worker': samplePublicWorker()},
          }),
          200,
          headers: utf8Json,
        );
      }

      if (request.url.path == '/workers/w-1/review-summary') {
        return http.Response(
          jsonEncode({
            'success': true,
            'data': {
              'summary': 'Praised for punctuality and clean wiring work.',
              'source': 'fallback',
            },
          }),
          200,
          headers: utf8Json,
        );
      }

      return http.Response(
        jsonEncode({'success': false, 'message': 'Authentication required.'}),
        401,
        headers: utf8Json,
      );
    });
  }

  group('Phase 1: Guest Browsing Home Screen', () {
    testWidgets(
      'Unauthenticated launch opens Public Guest Home with 6 categories, public workers, About Kaarigar, and zero protected API calls',
      (tester) async {
        final requestedPaths = <String>[];
        final storage = InMemorySecureStorage();
        final apiClient = ApiClient(
          storage: storage,
          httpClient: buildPublicApiMock(requestedPaths),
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

        // Opens Public Home directly without forcing Sign In.
        expect(find.byType(CustomerShellScreen), findsOneWidget);
        expect(find.byType(LoginScreen), findsNothing);
        expect(find.text('Welcome to Kaarigar'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('guest_header_sign_in_btn')),
          findsOneWidget,
        );
        expect(find.byKey(const ValueKey('guest_welcome_card')), findsOneWidget);

        // No unnecessary back arrow on root Guest Home.
        expect(find.byType(AppBackButton), findsNothing);

        // All 6 service categories visible.
        expect(find.text('Electrician'), findsAtLeastNWidgets(1));
        expect(find.text('Plumber'), findsOneWidget);
        expect(find.text('AC Tech'), findsOneWidget);
        expect(find.text('Carpenter'), findsOneWidget);
        expect(find.text('Mechanic'), findsOneWidget);
        expect(find.text('Painter'), findsOneWidget);

        // Public worker profile loaded from GET /workers.
        await tester.scrollUntilVisible(
          find.text('Imran Malik'),
          250,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('Imran Malik'), findsOneWidget);

        // About Kaarigar section visible.
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('about_kaarigar_card')),
          250,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('About Kaarigar'), findsOneWidget);

        // Zero calls to protected bookings or chat endpoints.
        expect(requestedPaths, contains('/workers'));
        expect(requestedPaths, isNot(contains('/bookings/me')));
        expect(requestedPaths, isNot(contains('/messages/threads')));
      },
    );

    testWidgets(
      'Guest can inspect public worker details and return via AppBackButton without seeing authenticated-only report flag',
      (tester) async {
        final requestedPaths = <String>[];
        final storage = InMemorySecureStorage();
        final apiClient = ApiClient(
          storage: storage,
          httpClient: buildPublicApiMock(requestedPaths),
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

        await tester.ensureVisible(find.text('Imran Malik'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Imran Malik'));
        await tester.pumpAndSettle();

        expect(find.byType(WorkerDetailScreen), findsOneWidget);
        expect(find.text('Imran Malik'), findsAtLeastNWidgets(1));
        expect(find.text('UPS Wiring'), findsOneWidget);
        await tester.scrollUntilVisible(
          find.text('Very punctual and fixed the breaker neatly.'),
          200,
          scrollable: find.byType(Scrollable).last,
        );
        expect(
          find.text('Very punctual and fixed the breaker neatly.'),
          findsOneWidget,
        );
        expect(find.byIcon(Icons.flag_outlined), findsNothing);
        expect(requestedPaths, contains('/workers/w-1'));

        // Back arrow returns to Public Home.
        await tester.tap(find.byType(AppBackButton));
        await tester.pumpAndSettle();
        expect(find.byType(CustomerShellScreen), findsOneWidget);
      },
    );

    testWidgets(
      'Guest can open Sign In from header and return back, and sees Guest Mode prompts in Bookings and Profile tabs',
      (tester) async {
        final requestedPaths = <String>[];
        final storage = InMemorySecureStorage();
        final apiClient = ApiClient(
          storage: storage,
          httpClient: buildPublicApiMock(requestedPaths),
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

        // Tap Sign In in header -> LoginScreen with Back arrow -> pop back to Public Home.
        await tester.tap(find.byKey(const ValueKey('guest_header_sign_in_btn')));
        await tester.pumpAndSettle();
        expect(find.byType(LoginScreen), findsOneWidget);
        expect(find.byType(AppBackButton), findsOneWidget);

        await tester.tap(find.byType(AppBackButton));
        await tester.pumpAndSettle();
        expect(find.byType(CustomerShellScreen), findsOneWidget);

        // Bookings tab shows Sign In prompt and does not call /bookings/me.
        await tester.tap(find.text('Bookings'));
        await tester.pumpAndSettle();
        expect(find.text('Sign in to view your bookings'), findsOneWidget);
        expect(requestedPaths, isNot(contains('/bookings/me')));

        // Profile tab shows Guest Mode + Sign In / Create Account + About Kaarigar.
        await tester.tap(find.text('Profile'));
        await tester.pumpAndSettle();
        expect(find.text('Guest Mode'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('guest_profile_sign_in_btn')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('guest_profile_register_btn')),
          findsOneWidget,
        );
        expect(find.text('About Kaarigar'), findsOneWidget);
        expect(find.text('Sign Out'), findsNothing);
      },
    );

    testWidgets(
      'Protected routes (/worker, /admin, /customer/complaints, /chat) redirect guests to LoginScreen',
      (tester) async {
        for (final protectedRoute in [
          AppRoutes.workerHome,
          AppRoutes.adminHome,
          AppRoutes.customerComplaints,
          AppRoutes.bookingChat,
        ]) {
          final storage = InMemorySecureStorage();
          final apiClient = ApiClient(
            storage: storage,
            httpClient: buildPublicApiMock([]),
          );
          final authProvider = AuthProvider(
            repository: AuthRepository(apiClient),
            storage: storage,
          );
          await authProvider.restoreSession();

          await tester.pumpWidget(
            KaarigarApp(
              key: ValueKey(protectedRoute),
              storage: storage,
              themeProvider: ThemeProvider(storage),
              authProvider: authProvider,
              apiClient: apiClient,
              initialRoute: protectedRoute,
            ),
          );
          await tester.pumpAndSettle();

          expect(
            find.byType(LoginScreen),
            findsOneWidget,
            reason: 'Guest should be redirected to Login for $protectedRoute',
          );
        }
      },
    );

    testWidgets(
      'Guest GET /workers sends no Authorization header, parses real nested user shape, supports category/search filters, and recovers cleanly on Retry',
      (tester) async {
        final capturedRequests = <http.Request>[];
        var serverUp = false;

        final storage = InMemorySecureStorage();
        final apiClient = ApiClient(
          baseUrl: 'http://localhost:5000',
          storage: storage,
          httpClient: MockClient((request) async {
            capturedRequests.add(request);
            if (!serverUp) {
              throw http.ClientException(
                'Failed to fetch',
                request.url,
              );
            }

            if (request.url.path == '/workers') {
              final category = request.url.queryParameters['category'];
              final query = request.url.queryParameters['q']?.toLowerCase() ?? '';
              final allWorkers = [
                {
                  'id': 'w-ac-1',
                  'userId': 'u-ac-1',
                  'category': 'ac',
                  'skills': ['Inverter AC Gas Refill', 'Split AC Service'],
                  'rate': 1500,
                  'city': 'Islamabad',
                  'area': 'G-10',
                  'bio': 'Specialist in inverter split AC servicing.',
                  'isVerified': true,
                  'isAvailable': true,
                  'experienceYears': 8,
                  'profilePhotoUrl': null,
                  'workPhotoUrls': ['/uploads/seed/work-ac.png'],
                  'aiReviewSummary': 'Praised for punctual AC service.',
                  'jobsCompleted': 55,
                  'onTimePercent': 100,
                  'trustScore': 100,
                  'user': {
                    'id': 'u-ac-1',
                    'name': 'Bilal AC Expert',
                    'phone': '+923005552009',
                  },
                  'startingPrice': 1500,
                  'avgRating': 5,
                  'reviewCount': 2,
                  'completedJobs': 55,
                  'distanceKm': 0.8,
                  'etaMinutes': 11,
                },
                {
                  'id': 'w-el-1',
                  'userId': 'u-el-1',
                  'category': 'electrician',
                  'skills': ['UPS Wiring'],
                  'rate': 850,
                  'city': 'Islamabad',
                  'area': 'F-8',
                  'bio': 'Residential electrical specialist.',
                  'isVerified': true,
                  'isAvailable': true,
                  'experienceYears': 10,
                  'user': {
                    'id': 'u-el-1',
                    'name': 'Imran Malik',
                    'phone': '+923001112233',
                  },
                  'avgRating': 4.8,
                  'reviewCount': 4,
                  'completedJobs': 24,
                },
              ];

              final filtered = allWorkers.where((w) {
                if (category != null && w['category'] != category) return false;
                if (query.isNotEmpty) {
                  final user = w['user'] as Map<String, dynamic>;
                  final name = (user['name'] as String).toLowerCase();
                  final cat = (w['category'] as String).toLowerCase();
                  return name.contains(query) || cat.contains(query);
                }
                return true;
              }).toList();

              return http.Response(
                jsonEncode({
                  'success': true,
                  'data': {
                    'workers': filtered,
                    'pagination': {
                      'page': int.tryParse(
                            request.url.queryParameters['page'] ?? '1',
                          ) ??
                          1,
                      'limit': 10,
                      'total': filtered.length,
                      'totalPages': 1,
                      'hasMore': false,
                    },
                  },
                }),
                200,
                headers: utf8Json,
              );
            }

            return http.Response('{}', 404, headers: utf8Json);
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
          ),
        );
        await tester.pumpAndSettle();

        // When backend is stopped on Web ("Failed to fetch"), shows clear server URL error.
        await tester.ensureVisible(find.text('Try Again'));
        await tester.pumpAndSettle();
        expect(
          find.textContaining('http://localhost:5000'),
          findsOneWidget,
        );

        // Start backend and tap Try Again -> real workers load without any Authorization header.
        serverUp = true;
        await tester.tap(find.text('Try Again'));
        await tester.pumpAndSettle();

        expect(find.text('Bilal AC Expert'), findsOneWidget);
        expect(
          capturedRequests.every(
            (req) => !req.headers.containsKey('Authorization'),
          ),
          isTrue,
        );

        // Tap AC Tech category -> switches to Search tab with category=ac filter.
        await tester.ensureVisible(find.text('AC Tech'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('AC Tech'));
        await tester.pumpAndSettle();

        expect(find.text('Bilal AC Expert'), findsOneWidget);
        expect(find.text('Imran Malik'), findsNothing);
        expect(
          capturedRequests.any(
            (req) =>
                req.url.path == '/workers' &&
                req.url.queryParameters['category'] == 'ac',
          ),
          isTrue,
        );
      },
    );
  });
}
