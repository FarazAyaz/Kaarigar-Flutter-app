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
import 'package:kaarigar_app/features/admin/screens/admin_shell_screen.dart';
import 'package:kaarigar_app/features/auth/data/auth_repository.dart';
import 'package:kaarigar_app/features/auth/providers/auth_provider.dart';
import 'package:kaarigar_app/features/auth/screens/login_screen.dart';
import 'package:kaarigar_app/features/customer/screens/customer_shell_screen.dart';
import 'package:kaarigar_app/features/customer/screens/kaarigar_buddy_screen.dart';
import 'package:kaarigar_app/features/customer/widgets/kaarigar_buddy_icon.dart';
import 'package:kaarigar_app/features/voice_agent/models/voice_intent_model.dart';
import 'package:kaarigar_app/features/voice_agent/services/voice_service.dart';
import 'package:kaarigar_app/features/worker/screens/worker_shell_screen.dart';

import 'widget_test.dart';

class _StubVoiceService implements VoiceService {
  @override
  bool get isListening => false;

  @override
  Future<VoiceInitResult> initializeSpeech() async =>
      const VoiceInitResult(available: true);

  @override
  Future<void> startListening({
    required VoiceLocale locale,
    required void Function(String words, bool isFinal) onResult,
    void Function(String errorMessage, bool isPermissionError)? onError,
    VoidCallback? onDone,
  }) async {}

  @override
  Future<void> stopListening() async {}

  @override
  Future<void> speak(String text, {required VoiceLocale locale}) async {}

  @override
  Future<void> stopSpeaking() async {}

  @override
  Future<void> dispose() async {}
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  const utf8Json = {'content-type': 'application/json; charset=utf-8'};

  MockClient buildMockClient({String role = 'customer'}) {
    return MockClient((request) async {
      final path = request.url.path;

      if (path == '/workers') {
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

      if (path == '/auth/me') {
        return http.Response(
          jsonEncode({
            'success': true,
            'data': {
              'user': {
                'id': 'u-$role-1',
                'name': role == 'worker'
                    ? 'Bilal Worker'
                    : role == 'admin'
                        ? 'Kaarigar Admin'
                        : 'Areeba Khan',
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

      if (path == '/auth/logout') {
        return http.Response(
          jsonEncode({'success': true, 'message': 'Logged out'}),
          200,
          headers: utf8Json,
        );
      }

      if (path == '/agent/guest' && request.method == 'POST') {
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        final msg = (body['message'] as String? ?? '').toLowerCase();
        if (msg.contains('booking status')) {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'replyText':
                    'Your bookings are private. Check My Bookings or AI Assistant.',
                'requiresAuth': true,
                'authReason': 'bookings',
                'workers': [],
                'quickReplies': [],
                'source': 'rule_based',
              },
            }),
            200,
            headers: utf8Json,
          );
        }
        return http.Response(
          jsonEncode({
            'success': true,
            'data': {
              'replyText': 'Kaarigar offers 6 verified home services.',
              'requiresAuth': false,
              'workers': [],
              'quickReplies': [],
              'source': 'rule_based',
            },
          }),
          200,
          headers: utf8Json,
        );
      }

      if (path == '/agent/reset') {
        return http.Response(
          jsonEncode({'success': true, 'data': {'cleared': true}}),
          200,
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

  group('Phase 4: Unified Home Screen Assistant (Kaarigar Buddy + Voice Booking)', () {
    testWidgets(
      'Guest Home shows both stacked buttons without overlap -> Voice Booking prompts Sign In -> Kaarigar Buddy opens publicly',
      (tester) async {
        final storage = InMemorySecureStorage();
        final apiClient = ApiClient(
          storage: storage,
          httpClient: buildMockClient(),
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
            voiceService: _StubVoiceService(),
          ),
        );
        await tester.pumpAndSettle();

        final voiceBtn = find.byKey(const ValueKey('home_voice_booking_fab'));
        final buddyBtn = find.byKey(const ValueKey('guest_buddy_fab'));
        expect(voiceBtn, findsOneWidget);
        expect(buddyBtn, findsOneWidget);
        expect(find.text('Voice Booking'), findsOneWidget);
        expect(find.text('Kaarigar Buddy'), findsOneWidget);
        expect(find.byType(KaarigarBuddyIcon), findsOneWidget);

        // Verify stacked vertically without overlap
        final voiceRect = tester.getRect(voiceBtn);
        final buddyRect = tester.getRect(buddyBtn);
        expect(voiceRect.bottom, lessThanOrEqualTo(buddyRect.top));

        // Guest tapping Voice Booking -> friendly Sign In prompt (not Voice Assistant sheet)
        await tester.tap(voiceBtn);
        await tester.pumpAndSettle();
        expect(find.text('Sign in to use Voice Booking.'), findsOneWidget);
        expect(find.byKey(const ValueKey('voice_gate_sign_in_btn')), findsOneWidget);

        // Dismiss prompt via Cancel
        await tester.tap(find.byKey(const ValueKey('voice_gate_cancel_btn')));
        await tester.pumpAndSettle();

        // Guest tapping Kaarigar Buddy -> opens KaarigarBuddyScreen directly & back returns cleanly
        await tester.tap(buddyBtn);
        await tester.pumpAndSettle();
        expect(find.byType(KaarigarBuddyScreen), findsOneWidget);

        await tester.tap(find.byType(AppBackButton));
        await tester.pumpAndSettle();
        expect(find.byType(CustomerShellScreen), findsOneWidget);
      },
    );

    testWidgets(
      'Authenticated Customer Home shows both buttons independently -> Voice Booking opens voice flow, Kaarigar Buddy opens chatbot with customer shortcuts, and logout preserves guest buddy',
      (tester) async {
        final storage = InMemorySecureStorage();
        await storage.saveToken('jwt-customer-phase4');
        final apiClient = ApiClient(
          storage: storage,
          httpClient: buildMockClient(role: 'customer'),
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
            voiceService: _StubVoiceService(),
          ),
        );
        await tester.pumpAndSettle();

        final voiceBtn = find.byKey(const ValueKey('home_voice_booking_fab'));
        final buddyBtn = find.byKey(const ValueKey('guest_buddy_fab'));
        expect(voiceBtn, findsOneWidget);
        expect(buddyBtn, findsOneWidget);

        // 1. Tap Voice Booking -> opens existing Voice Assistant sheet (no login prompt)
        await tester.tap(voiceBtn);
        await tester.pumpAndSettle();
        expect(find.text('Kaarigar Voice Assistant'), findsOneWidget);
        expect(find.text('Sign in to use Voice Booking.'), findsNothing);

        // Close Voice Assistant bottom sheet
        Navigator.of(tester.element(find.text('Kaarigar Voice Assistant'))).pop();
        await tester.pumpAndSettle();

        // 2. Tap Kaarigar Buddy -> opens KaarigarBuddyScreen for authenticated customer
        await tester.tap(buddyBtn);
        await tester.pumpAndSettle();
        expect(find.byType(KaarigarBuddyScreen), findsOneWidget);

        // Asking about booking status shows Customer shortcuts (NOT Sign In buttons!)
        await tester.enterText(
          find.byKey(const ValueKey('buddy_input_field')),
          'Show my booking status',
        );
        await tester.tap(find.byKey(const ValueKey('buddy_send_btn')));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('buddy_auth_sign_in_btn')), findsNothing);
        expect(
          find.byKey(const ValueKey('buddy_customer_bookings_btn')),
          findsOneWidget,
        );

        // Back arrow returns cleanly to Customer Home
        await tester.tap(find.byType(AppBackButton));
        await tester.pumpAndSettle();
        expect(find.byType(CustomerShellScreen), findsOneWidget);

        // 3. Logout -> returns to Guest Home where Kaarigar Buddy stays accessible and Voice Booking requires Sign In
        await authProvider.logout();
        await tester.pumpAndSettle();
        expect(find.text('Welcome to Kaarigar'), findsOneWidget);
        expect(buddyBtn, findsOneWidget);
        expect(voiceBtn, findsOneWidget);

        await tester.tap(voiceBtn);
        await tester.pumpAndSettle();
        expect(find.text('Sign in to use Voice Booking.'), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('voice_gate_sign_in_btn')));
        await tester.pumpAndSettle();
        expect(find.byType(LoginScreen), findsOneWidget);
      },
    );

    testWidgets(
      'Compact Android screen (360x640), 1.2x font scale, Dark Mode, and Urdu RTL render stacked buttons cleanly with zero overflow or overlap',
      (tester) async {
        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final storage = InMemorySecureStorage();
        await storage.saveLanguage('ur');
        await storage.saveThemeMode('dark');
        final themeProvider = ThemeProvider(storage);
        await themeProvider.loadSavedTheme();

        final apiClient = ApiClient(
          storage: storage,
          httpClient: buildMockClient(),
        );
        final authProvider = AuthProvider(
          repository: AuthRepository(apiClient),
          storage: storage,
        );
        await authProvider.restoreSession();

        await tester.pumpWidget(
          MediaQuery(
            data: const MediaQueryData(
              size: Size(360, 640),
              textScaler: TextScaler.linear(1.2),
            ),
            child: KaarigarApp(
              storage: storage,
              themeProvider: themeProvider,
              authProvider: authProvider,
              apiClient: apiClient,
              voiceService: _StubVoiceService(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(themeProvider.isDark, isTrue);
        final voiceBtn = find.byKey(const ValueKey('home_voice_booking_fab'));
        final buddyBtn = find.byKey(const ValueKey('guest_buddy_fab'));
        expect(voiceBtn, findsOneWidget);
        expect(buddyBtn, findsOneWidget);
        expect(find.text('وائس بکنگ'), findsOneWidget);
        expect(find.text('کاریگر بڈی'), findsOneWidget);

        final voiceRect = tester.getRect(voiceBtn);
        final buddyRect = tester.getRect(buddyBtn);
        expect(voiceRect.bottom, lessThanOrEqualTo(buddyRect.top));
      },
    );

    testWidgets(
      'Worker and Admin dashboards remain unaffected and cannot open customer-only /kaarigar-buddy route',
      (tester) async {
        for (final role in ['worker', 'admin']) {
          final storage = InMemorySecureStorage();
          await storage.saveToken('jwt-$role-phase4');
          final apiClient = ApiClient(
            storage: storage,
            httpClient: buildMockClient(role: role),
          );
          final authProvider = AuthProvider(
            repository: AuthRepository(apiClient),
            storage: storage,
          );
          await authProvider.restoreSession();

          await tester.pumpWidget(
            KaarigarApp(
              key: ValueKey('role-isolated-$role'),
              storage: storage,
              themeProvider: ThemeProvider(storage),
              authProvider: authProvider,
              apiClient: apiClient,
              initialRoute: AppRoutes.guestBuddy,
            ),
          );
          await tester.pumpAndSettle();

          expect(find.byType(KaarigarBuddyScreen), findsNothing);
          expect(find.byKey(const ValueKey('guest_buddy_fab')), findsNothing);
          expect(
            find.byKey(const ValueKey('home_voice_booking_fab')),
            findsNothing,
          );
          if (role == 'worker') {
            expect(find.byType(WorkerShellScreen), findsOneWidget);
          } else {
            expect(find.byType(AdminShellScreen), findsOneWidget);
          }
        }
      },
    );
  });
}
