import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kaarigar_app/app.dart';
import 'package:kaarigar_app/core/network/api_client.dart';
import 'package:kaarigar_app/core/theme/theme_provider.dart';
import 'package:kaarigar_app/core/widgets/app_back_button.dart';
import 'package:kaarigar_app/features/admin/screens/admin_shell_screen.dart';
import 'package:kaarigar_app/features/auth/data/auth_repository.dart';
import 'package:kaarigar_app/features/auth/providers/auth_provider.dart';
import 'package:kaarigar_app/features/auth/screens/login_screen.dart';
import 'package:kaarigar_app/features/auth/screens/register_screen.dart';
import 'package:kaarigar_app/features/customer/screens/booking_form_screen.dart';
import 'package:kaarigar_app/features/customer/screens/customer_shell_screen.dart';
import 'package:kaarigar_app/features/customer/screens/worker_detail_screen.dart';
import 'package:kaarigar_app/features/worker/screens/worker_shell_screen.dart';

import 'widget_test.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  const utf8Json = {'content-type': 'application/json; charset=utf-8'};

  Map<String, dynamic> electricianWorker() => {
        'id': 'w-elec-42',
        'userId': 'u-elec-42',
        'category': 'electrician',
        'skills': ['UPS Wiring', 'DB Board Repair'],
        'rate': 950,
        'city': 'Islamabad',
        'area': 'G-10',
        'bio': 'Certified residential electrician with 9 years experience.',
        'isVerified': true,
        'isAvailable': true,
        'experienceYears': 9,
        'avgRating': 4.9,
        'reviewCount': 3,
        'completedJobs': 41,
        'user': {
          'id': 'u-elec-42',
          'name': 'Tariq Electrician',
          'phone': '0300-5550142',
        },
        'reviews': [],
      };

  MockClient buildMockApi({
    required List<String> postBookingCalls,
    String loginRole = 'customer',
  }) {
    return MockClient((request) async {
      final path = request.url.path;

      if (path == '/workers') {
        return http.Response(
          jsonEncode({
            'success': true,
            'data': {
              'workers': [electricianWorker()],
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

      if (path == '/workers/w-elec-42') {
        return http.Response(
          jsonEncode({
            'success': true,
            'data': {'worker': electricianWorker()},
          }),
          200,
          headers: utf8Json,
        );
      }

      if (path == '/workers/w-elec-42/review-summary') {
        return http.Response(
          jsonEncode({
            'success': true,
            'data': {'summary': 'Reliable and punctual.', 'source': 'fallback'},
          }),
          200,
          headers: utf8Json,
        );
      }

      if (path == '/auth/login' && request.method == 'POST') {
        return http.Response(
          jsonEncode({
            'success': true,
            'data': {
              'token': 'jwt-$loginRole-token',
              'user': {
                'id': 'user-$loginRole-1',
                'name': loginRole == 'worker'
                    ? 'Bilal Worker'
                    : loginRole == 'admin'
                        ? 'Kaarigar Admin'
                        : 'Areeba Khan',
                'email': '$loginRole@kaarigar.pk',
                'phone': '0300-1234567',
                'role': loginRole,
                'createdAt': '2026-12-01T10:00:00.000Z',
              },
            },
          }),
          200,
          headers: utf8Json,
        );
      }

      if (path == '/auth/register' && request.method == 'POST') {
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        final role = (body['role'] as String?) ?? 'customer';
        return http.Response(
          jsonEncode({
            'success': true,
            'data': {
              'token': 'jwt-new-$role',
              'user': {
                'id': 'user-new-1',
                'name': body['name'] ?? 'New Customer',
                'email': body['email'] ?? 'new@kaarigar.pk',
                'phone': body['phone'] ?? '0300-9876543',
                'role': role,
                'createdAt': '2026-12-17T10:00:00.000Z',
              },
            },
          }),
          201,
          headers: utf8Json,
        );
      }

      if (path == '/auth/me') {
        final authHeader = request.headers['Authorization'] ?? '';
        final isNewUser = authHeader.contains('jwt-new-');
        final meRole = authHeader.contains('worker')
            ? 'worker'
            : authHeader.contains('admin')
                ? 'admin'
                : 'customer';
        return http.Response(
          jsonEncode({
            'success': true,
            'data': {
              'user': {
                'id': isNewUser ? 'user-new-1' : 'user-$meRole-1',
                'name': isNewUser
                    ? 'New Customer'
                    : meRole == 'worker'
                        ? 'Bilal Worker'
                        : meRole == 'admin'
                            ? 'Kaarigar Admin'
                            : 'Areeba Khan',
                'email': '$meRole@kaarigar.pk',
                'phone': '0300-1234567',
                'role': meRole,
                'createdAt': '2026-12-01T10:00:00.000Z',
              },
            },
          }),
          200,
          headers: utf8Json,
        );
      }

      if (path == '/bookings' && request.method == 'POST') {
        postBookingCalls.add(request.body);
        return http.Response(
          jsonEncode({
            'success': true,
            'data': {
              'booking': {
                'id': 'bk-created-1',
                'customerId': 'user-cust-1',
                'workerId': 'w-elec-42',
                'description': 'Fix main breaker trip',
                'address': 'House 12, Street 4, G-10 Islamabad',
                'scheduledDate': '2026-12-20T11:00:00.000Z',
                'status': 'pending',
                'urgency': 'today',
                'createdAt': '2026-12-17T12:00:00.000Z',
                'worker': electricianWorker(),
              },
            },
          }),
          201,
          headers: utf8Json,
        );
      }

      if (path == '/bookings/me' || path == '/bookings/incoming') {
        return http.Response(
          jsonEncode({'success': true, 'data': {'bookings': []}}),
          200,
          headers: utf8Json,
        );
      }

      if (path == '/messages/threads') {
        return http.Response(
          jsonEncode({'success': true, 'data': {'threads': []}}),
          200,
          headers: utf8Json,
        );
      }

      if (path == '/workers/me/profile') {
        return http.Response(
          jsonEncode({'success': true, 'data': {'profile': null}}),
          200,
          headers: utf8Json,
        );
      }

      if (path == '/verification/me') {
        return http.Response(
          jsonEncode({
            'success': true,
            'data': {
              'hasProfile': false,
              'status': 'not_submitted',
              'isVerified': false,
              'latestRequest': null,
              'history': [],
            },
          }),
          200,
          headers: utf8Json,
        );
      }

      if (path == '/reviews/worker/me') {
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
          headers: utf8Json,
        );
      }

      if (path == '/admin/stats') {
        return http.Response(
          jsonEncode({
            'success': true,
            'data': {
              'totalUsers': 10,
              'totalCustomers': 5,
              'totalWorkers': 4,
              'verifiedWorkers': 3,
              'pendingVerifications': 1,
              'totalBookings': 2,
              'openComplaints': 0,
              'recentActivity': [],
            },
          }),
          200,
          headers: utf8Json,
        );
      }

      if (path == '/admin/verifications') {
        return http.Response(
          jsonEncode({'success': true, 'data': {'verifications': []}}),
          200,
          headers: utf8Json,
        );
      }

      if (path == '/admin/complaints') {
        return http.Response(
          jsonEncode({'success': true, 'data': {'complaints': []}}),
          200,
          headers: utf8Json,
        );
      }

      return http.Response('{}', 404, headers: utf8Json);
    });
  }

  group('Phase 2: Booking Authentication Gate', () {
    testWidgets(
      'Guest taps Book Now on WorkerDetail -> Sign In -> logs in as customer -> resumes exact worker BookingFormScreen & back goes to Home',
      (tester) async {
        final bookingCalls = <String>[];
        final storage = InMemorySecureStorage();
        final apiClient = ApiClient(
          storage: storage,
          httpClient: buildMockApi(postBookingCalls: bookingCalls),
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

        // 1. Open electrician's public profile
        await tester.ensureVisible(find.text('Tariq Electrician'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Tariq Electrician'));
        await tester.pumpAndSettle();
        expect(find.byType(WorkerDetailScreen), findsOneWidget);

        // 2. Tap Book Now -> friendly prompt appears (not an abrupt redirect)
        await tester.tap(find.text('Book Now · Request'));
        await tester.pumpAndSettle();
        expect(find.text('Sign in to continue booking.'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('booking_gate_sign_in_btn')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('booking_gate_register_btn')),
          findsOneWidget,
        );

        // 3. Choose Sign In -> LoginScreen shows preserved worker context banner
        await tester.tap(find.byKey(const ValueKey('booking_gate_sign_in_btn')));
        await tester.pumpAndSettle();
        expect(find.byType(LoginScreen), findsOneWidget);
        expect(
          find.byKey(const ValueKey('login_pending_booking_banner')),
          findsOneWidget,
        );
        expect(
          find.textContaining('Tariq Electrician'),
          findsOneWidget,
        );

        // 4. Authenticate as customer -> automatically resumes BookingFormScreen for Tariq Electrician
        await tester.enterText(
          find.byType(TextFormField).at(0),
          'areeba@kaarigar.pk',
        );
        await tester.enterText(find.byType(TextFormField).at(1), 'Password123');
        await tester.ensureVisible(find.text('Sign In'));
        await tester.tap(find.text('Sign In'));
        await tester.pumpAndSettle();

        expect(find.byType(BookingFormScreen), findsOneWidget);
        expect(find.text('Tariq Electrician'), findsOneWidget);
        expect(find.textContaining('950'), findsAtLeastNWidgets(1));
        expect(authProvider.pendingBooking, isNull);

        // 5. Back arrow from BookingFormScreen goes cleanly to CustomerShellScreen (not LoginScreen)
        await tester.tap(find.byType(AppBackButton));
        await tester.pumpAndSettle();
        expect(find.byType(CustomerShellScreen), findsOneWidget);
        expect(find.byType(LoginScreen), findsNothing);
      },
    );

    testWidgets(
      'Guest taps Book Now on Worker Card -> Create Account -> registers as customer -> resumes same worker BookingFormScreen',
      (tester) async {
        final bookingCalls = <String>[];
        final storage = InMemorySecureStorage();
        final apiClient = ApiClient(
          storage: storage,
          httpClient: buildMockApi(postBookingCalls: bookingCalls),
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

        // Tap Book Now directly on Home WorkerCard
        await tester.ensureVisible(find.text('Book Now'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Book Now'));
        await tester.pumpAndSettle();

        expect(find.text('Sign in to continue booking.'), findsOneWidget);

        // Tap Create Account -> opens RegisterScreen pre-selected as Customer with banner
        await tester.tap(
          find.byKey(const ValueKey('booking_gate_register_btn')),
        );
        await tester.pumpAndSettle();
        expect(find.byType(RegisterScreen), findsOneWidget);
        expect(
          find.byKey(const ValueKey('register_pending_booking_banner')),
          findsOneWidget,
        );

        // Fill registration fields and submit
        await tester.enterText(find.byType(TextFormField).at(0), 'Sana Tariq');
        await tester.enterText(
          find.byType(TextFormField).at(1),
          'sana@kaarigar.pk',
        );
        await tester.enterText(
          find.byType(TextFormField).at(2),
          '0300-9876543',
        );
        await tester.enterText(
          find.byType(TextFormField).at(3),
          'Password123',
        );
        await tester.enterText(
          find.byType(TextFormField).at(4),
          'Password123',
        );

        await tester.ensureVisible(find.byType(Checkbox));
        await tester.tap(find.byType(Checkbox));
        await tester.pumpAndSettle();

        await tester.ensureVisible(find.text('Create Customer Account'));
        await tester.tap(find.text('Create Customer Account'));
        await tester.pumpAndSettle();

        // Automatically lands on the same worker's BookingFormScreen
        expect(find.byType(BookingFormScreen), findsOneWidget);
        expect(find.text('Tariq Electrician'), findsOneWidget);
        expect(authProvider.pendingBooking, isNull);
      },
    );

    testWidgets(
      'Guest cancelling prompt or pressing back from Login returns to WorkerDetailScreen without creating a booking',
      (tester) async {
        final bookingCalls = <String>[];
        final storage = InMemorySecureStorage();
        final apiClient = ApiClient(
          storage: storage,
          httpClient: buildMockApi(postBookingCalls: bookingCalls),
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

        await tester.ensureVisible(find.text('Tariq Electrician'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Tariq Electrician'));
        await tester.pumpAndSettle();

        // 1. Cancel directly from bottom sheet
        await tester.tap(find.text('Book Now · Request'));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('booking_gate_cancel_btn')));
        await tester.pumpAndSettle();

        expect(find.byType(WorkerDetailScreen), findsOneWidget);
        expect(authProvider.pendingBooking, isNull);

        // 2. Enter Login then press Android system back (maybePop) -> returns to WorkerDetail & clears intent
        await tester.tap(find.text('Book Now · Request'));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('booking_gate_sign_in_btn')));
        await tester.pumpAndSettle();
        expect(find.byType(LoginScreen), findsOneWidget);
        expect(authProvider.pendingBooking, isNotNull);

        final navState = tester.state<NavigatorState>(find.byType(Navigator));
        await navState.maybePop();
        await tester.pumpAndSettle();

        expect(find.byType(WorkerDetailScreen), findsOneWidget);
        expect(authProvider.pendingBooking, isNull);
        expect(bookingCalls, isEmpty);
      },
    );

    testWidgets(
      'Authenticated customer goes directly to BookingFormScreen without any login prompt',
      (tester) async {
        final bookingCalls = <String>[];
        final storage = InMemorySecureStorage();
        await storage.saveToken('jwt-customer-saved');
        final apiClient = ApiClient(
          storage: storage,
          httpClient: buildMockApi(postBookingCalls: bookingCalls),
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

        await tester.ensureVisible(find.text('Book Now'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Book Now'));
        await tester.pumpAndSettle();

        expect(find.text('Sign in to continue booking.'), findsNothing);
        expect(find.byType(BookingFormScreen), findsOneWidget);
        expect(find.text('Tariq Electrician'), findsOneWidget);
      },
    );

    testWidgets(
      'Worker and Admin accounts logging in after booking prompt go to their own dashboards, never BookingFormScreen',
      (tester) async {
        for (final role in ['worker', 'admin']) {
          final bookingCalls = <String>[];
          final storage = InMemorySecureStorage();
          final apiClient = ApiClient(
            storage: storage,
            httpClient: buildMockApi(
              postBookingCalls: bookingCalls,
              loginRole: role,
            ),
          );
          final authProvider = AuthProvider(
            repository: AuthRepository(apiClient),
            storage: storage,
          );
          await authProvider.restoreSession();

          await tester.pumpWidget(
            KaarigarApp(
              key: ValueKey('role-block-$role'),
              storage: storage,
              themeProvider: ThemeProvider(storage),
              authProvider: authProvider,
              apiClient: apiClient,
            ),
          );
          await tester.pumpAndSettle();

          await tester.ensureVisible(find.text('Book Now'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Book Now'));
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(const ValueKey('booking_gate_sign_in_btn')),
          );
          await tester.pumpAndSettle();

          await tester.enterText(
            find.byType(TextFormField).at(0),
            '$role@kaarigar.pk',
          );
          await tester.enterText(
            find.byType(TextFormField).at(1),
            'Password123',
          );
          await tester.ensureVisible(find.text('Sign In'));
          await tester.tap(find.text('Sign In'));
          await tester.pumpAndSettle();

          expect(find.byType(BookingFormScreen), findsNothing);
          expect(authProvider.pendingBooking, isNull);
          if (role == 'worker') {
            expect(find.byType(WorkerShellScreen), findsOneWidget);
          } else {
            expect(find.byType(AdminShellScreen), findsOneWidget);
          }
        }
      },
    );

    testWidgets(
      'Urdu RTL mode shows localized booking auth prompt cleanly',
      (tester) async {
        final storage = InMemorySecureStorage();
        await storage.saveLanguage('ur');
        final apiClient = ApiClient(
          storage: storage,
          httpClient: buildMockApi(postBookingCalls: []),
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

        await tester.ensureVisible(find.text('بک کریں'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('بک کریں'));
        await tester.pumpAndSettle();

        expect(
          find.text('بکنگ جاری رکھنے کے لیے سائن ان کریں۔'),
          findsOneWidget,
        );
        expect(find.text('سائن ان کریں'), findsAtLeastNWidgets(1));
        expect(find.text('اکاؤنٹ بنائیں'), findsAtLeastNWidgets(1));
      },
    );
  });
}
