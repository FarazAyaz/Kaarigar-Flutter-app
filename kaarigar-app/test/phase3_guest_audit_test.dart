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
import 'package:kaarigar_app/features/feedback/screens/my_complaints_screen.dart';

import 'widget_test.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  const utf8Json = {'content-type': 'application/json; charset=utf-8'};

  MockClient buildMockClient({
    required List<String> requestedPaths,
    String role = 'customer',
  }) {
    return MockClient((request) async {
      requestedPaths.add(request.url.path);

      if (request.url.path == '/workers') {
        return http.Response(
          jsonEncode({
            'success': true,
            'data': {
              'workers': [
                {
                  'id': 'w-1',
                  'userId': 'u-w-1',
                  'category': 'electrician',
                  'skills': ['Wiring'],
                  'rate': 800,
                  'area': 'G-10',
                  'bio': 'Verified electrician.',
                  'isVerified': true,
                  'isAvailable': true,
                  'avgRating': 4.8,
                  'reviewCount': 2,
                  'user': {
                    'id': 'u-w-1',
                    'name': 'Imran Malik',
                    'phone': '0300-1112233',
                  },
                },
              ],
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

      if (request.url.path == '/auth/me') {
        return http.Response(
          jsonEncode({
            'success': true,
            'data': {
              'user': {
                'id': 'u-1',
                'name': role == 'worker' ? 'Bilal Worker' : 'Areeba Khan',
                'email': '$role@kaarigar.pk',
                'phone': '0300-1234567',
                'role': role,
                'createdAt': '2026-12-01T10:00:00.000Z',
              },
            },
          }),
          200,
          headers: utf8Json,
        );
      }

      if (request.url.path == '/auth/logout') {
        return http.Response(
          jsonEncode({'success': true, 'message': 'Logged out'}),
          200,
          headers: utf8Json,
        );
      }

      if (request.url.path == '/bookings/me' ||
          request.url.path == '/bookings/incoming') {
        return http.Response(
          jsonEncode({'success': true, 'data': {'bookings': []}}),
          200,
          headers: utf8Json,
        );
      }

      if (request.url.path == '/messages/threads') {
        return http.Response(
          jsonEncode({
            'success': true,
            'data': {
              'threads': [
                {
                  'bookingId': 'bk-private-1',
                  'status': 'accepted',
                  'description': 'Private AC repair chat',
                  'agreedPrice': 1500,
                  'unreadCount': 2,
                  'counterpart': {
                    'id': 'u-w-1',
                    'name': 'Imran Malik',
                    'phone': '0300-1112233',
                  },
                },
              ],
            },
          }),
          200,
          headers: utf8Json,
        );
      }

      if (request.url.path == '/complaints/me') {
        return http.Response(
          jsonEncode({'success': true, 'data': {'complaints': []}}),
          200,
          headers: utf8Json,
        );
      }

      if (request.url.path == '/workers/me/profile') {
        return http.Response(
          jsonEncode({'success': true, 'data': {'profile': null}}),
          200,
          headers: utf8Json,
        );
      }

      if (request.url.path == '/verification/me') {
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
          headers: utf8Json,
        );
      }

      return http.Response('{}', 404, headers: utf8Json);
    });
  }

  group('Phase 3: Guest Mode Navigation & Auth Experience Audit', () {
    testWidgets(
      'Guest tapping Messages & Chat on Profile sees friendly auth prompt (EN + Urdu), never calls /messages/threads, and toggles Dark Mode cleanly',
      (tester) async {
        final paths = <String>[];
        final storage = InMemorySecureStorage();
        final themeProvider = ThemeProvider(storage);
        final apiClient = ApiClient(
          storage: storage,
          httpClient: buildMockClient(requestedPaths: paths),
        );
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
          ),
        );
        await tester.pumpAndSettle();

        // Open Profile tab as Guest
        await tester.tap(find.text('Profile'));
        await tester.pumpAndSettle();
        expect(find.text('Guest Mode'), findsOneWidget);

        // Tap Messages & Chat -> friendly prompt appears without calling /messages/threads
        await tester.ensureVisible(
          find.byKey(const ValueKey('guest_profile_chat_btn')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('guest_profile_chat_btn')));
        await tester.pumpAndSettle();

        expect(find.text('Sign in to access chat.'), findsOneWidget);
        expect(find.byKey(const ValueKey('chat_gate_sign_in_btn')), findsOneWidget);
        expect(
          find.byKey(const ValueKey('chat_gate_register_btn')),
          findsOneWidget,
        );
        expect(paths, isNot(contains('/messages/threads')));

        // Tap Sign In -> opens LoginScreen; Back arrow returns cleanly to Profile
        await tester.tap(find.byKey(const ValueKey('chat_gate_sign_in_btn')));
        await tester.pumpAndSettle();
        expect(find.byType(LoginScreen), findsOneWidget);

        await tester.tap(find.byType(AppBackButton));
        await tester.pumpAndSettle();
        expect(find.byType(CustomerShellScreen), findsOneWidget);

        // Toggle Dark Mode from Guest Profile -> switches cleanly
        await tester.ensureVisible(find.byType(Switch));
        await tester.tap(find.byType(Switch));
        await tester.pumpAndSettle();
        expect(themeProvider.isDark, isTrue);

        // Switch to Urdu and verify localized Chat prompt
        await tester.ensureVisible(find.text('اردو'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('اردو'));
        await tester.pumpAndSettle();

        await tester.drag(find.byType(ListView).first, const Offset(0, 300));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('guest_profile_chat_btn')));
        await tester.pumpAndSettle();
        expect(
          find.text('پیغامات دیکھنے کے لیے سائن ان کریں۔'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'Logout from protected screen clears back stack, clears pending booking & token, and prevents Back from returning to protected screen',
      (tester) async {
        final paths = <String>[];
        final storage = InMemorySecureStorage();
        await storage.saveToken('jwt-customer-active');
        final apiClient = ApiClient(
          storage: storage,
          httpClient: buildMockClient(requestedPaths: paths),
        );
        final authProvider = AuthProvider(
          repository: AuthRepository(apiClient),
          storage: storage,
        );
        await authProvider.restoreSession();
        authProvider.setPendingBooking(
          const PendingBookingIntent(workerId: 'w-1', workerName: 'Imran Malik'),
        );

        await tester.pumpWidget(
          KaarigarApp(
            storage: storage,
            themeProvider: ThemeProvider(storage),
            authProvider: authProvider,
            apiClient: apiClient,
          ),
        );
        await tester.pumpAndSettle();

        // Push a protected customer screen (MyComplaintsScreen)
        final navState = tester.state<NavigatorState>(find.byType(Navigator));
        navState.pushNamed(AppRoutes.customerComplaints);
        await tester.pumpAndSettle();
        expect(find.byType(MyComplaintsScreen), findsOneWidget);
        expect(navState.canPop(), isTrue);

        // Logout -> must wipe stack back to Public Guest Home and clear token + pending booking
        await authProvider.logout();
        await tester.pumpAndSettle();

        expect(find.byType(CustomerShellScreen), findsOneWidget);
        expect(find.byType(MyComplaintsScreen), findsNothing);
        expect(find.text('Welcome to Kaarigar'), findsOneWidget);
        expect(authProvider.pendingBooking, isNull);
        expect(await storage.readToken(), isNull);

        // Back button CANNOT return to the protected screen after logout
        final navAfterLogout =
            tester.state<NavigatorState>(find.byType(Navigator));
        expect(navAfterLogout.canPop(), isFalse);
      },
    );
  });
}
