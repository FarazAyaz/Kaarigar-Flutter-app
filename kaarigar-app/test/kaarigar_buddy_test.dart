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
import 'package:kaarigar_app/features/auth/data/auth_repository.dart';
import 'package:kaarigar_app/features/auth/providers/auth_provider.dart';
import 'package:kaarigar_app/features/auth/screens/login_screen.dart';
import 'package:kaarigar_app/features/customer/screens/customer_shell_screen.dart';
import 'package:kaarigar_app/features/customer/screens/kaarigar_buddy_screen.dart';
import 'package:kaarigar_app/features/customer/widgets/kaarigar_buddy_icon.dart';

import 'widget_test.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  const utf8Json = {'content-type': 'application/json; charset=utf-8'};

  MockClient buildBuddyMock({
    required List<http.Request> capturedRequests,
    bool failNextGuestCall = false,
  }) {
    var shouldFail = failNextGuestCall;
    return MockClient((request) async {
      capturedRequests.add(request);

      if (request.url.path == '/workers') {
        return http.Response(
          jsonEncode({
            'success': true,
            'data': {
              'workers': [
                {
                  'id': 'w-elec-1',
                  'userId': 'u-w-1',
                  'category': 'electrician',
                  'skills': ['UPS Wiring'],
                  'rate': 850,
                  'area': 'G-10',
                  'bio': 'Verified electrician.',
                  'isVerified': true,
                  'isAvailable': true,
                  'avgRating': 4.9,
                  'reviewCount': 5,
                  'user': {
                    'id': 'u-w-1',
                    'name': 'Imran Electrician',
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

      if (request.url.path == '/agent/guest' && request.method == 'POST') {
        if (shouldFail) {
          shouldFail = false;
          throw http.ClientException('Failed to fetch', request.url);
        }

        final body = jsonDecode(request.body) as Map<String, dynamic>;
        final msg = (body['message'] as String? ?? '').toLowerCase();
        final locale = (body['locale'] as String? ?? 'en').toLowerCase();
        final urdu = locale.startsWith('ur');

        if (msg.contains('electrician') || msg.contains('الیکٹریشن')) {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'replyText': urdu
                    ? 'کاریگر پر الیکٹریشن کی سروس دستیاب ہے۔'
                    : 'We have verified electrician listings on Kaarigar.',
                'requiresAuth': false,
                'suggestedCategory': 'electrician',
                'workers': [
                  {
                    'id': 'w-elec-1',
                    'name': 'Imran Electrician',
                    'category': 'electrician',
                    'area': 'G-10',
                    'rate': 850,
                    'avgRating': 4.9,
                    'reviewCount': 5,
                    'isVerified': true,
                    'isAvailable': true,
                  },
                ],
                'quickReplies': ['How can I book a worker?'],
                'source': 'rule_based',
              },
            }),
            200,
            headers: utf8Json,
          );
        }

        if (msg.contains('my booking') || msg.contains('booking status')) {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'replyText':
                    'Your booking history and status are private. Please sign in or create an account to view them.',
                'requiresAuth': true,
                'authReason': 'bookings',
                'suggestedCategory': null,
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
              'replyText': urdu
                  ? 'معذرت، میں صرف کاریگر کی سروسز کے بارے میں مدد کر سکتا ہوں۔'
                  : 'Sorry, I can only help with Kaarigar home services and how the app works.',
              'requiresAuth': false,
              'suggestedCategory': null,
              'workers': [],
              'quickReplies': ['What services does Kaarigar offer?'],
              'source': 'rule_based',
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

  group('Phase 3: Kaarigar Buddy Public Guest Chatbot', () {
    testWidgets(
      'Guest Home shows custom KaarigarBuddyIcon FAB -> opens welcome screen with 7 chips -> quick-reply & text messages work -> back returns to Guest Home',
      (tester) async {
        final requests = <http.Request>[];
        final storage = InMemorySecureStorage();
        final apiClient = ApiClient(
          storage: storage,
          httpClient: buildBuddyMock(capturedRequests: requests),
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

        // 1. Custom Kaarigar Buddy FAB is visible on Guest Home (not generic chat icon)
        expect(find.byKey(const ValueKey('guest_buddy_fab')), findsOneWidget);
        expect(find.byType(KaarigarBuddyIcon), findsOneWidget);
        expect(find.byIcon(Icons.chat), findsNothing);
        expect(find.byIcon(Icons.support_agent), findsNothing);

        // 2. Tap FAB -> opens KaarigarBuddyScreen with brand identity, welcome message & 7 starter chips
        await tester.tap(find.byKey(const ValueKey('guest_buddy_fab')));
        await tester.pumpAndSettle();

        expect(find.byType(KaarigarBuddyScreen), findsOneWidget);
        expect(find.text('Kaarigar Buddy'), findsOneWidget);
        expect(find.text('Your Friendly Service Assistant'), findsOneWidget);
        expect(
          find.text(
            'Assalam-o-Alaikum! Welcome to Kaarigar. Main aapki kya madad kar sakta hoon?',
          ),
          findsOneWidget,
        );
        expect(find.text('I need an electrician.'), findsOneWidget);
        expect(find.text('How can I book a worker?'), findsOneWidget);
        expect(find.text('What services does Kaarigar offer?'), findsOneWidget);
        expect(find.text('How can I find a verified worker?'), findsOneWidget);
        expect(find.text('How does worker verification work?'), findsOneWidget);
        expect(find.text('How can I contact a worker?'), findsOneWidget);
        expect(find.text('How does Kaarigar work?'), findsOneWidget);
        // Strictly text-based for guests (no mic button inside Kaarigar Buddy)
        expect(find.byIcon(Icons.mic_rounded), findsNothing);

        // 3. Empty message submit is ignored cleanly
        await tester.enterText(
          find.byKey(const ValueKey('buddy_input_field')),
          '   ',
        );
        await tester.tap(find.byKey(const ValueKey('buddy_send_btn')));
        await tester.pumpAndSettle();
        expect(
          requests.where((r) => r.url.path == '/agent/guest'),
          isEmpty,
        );

        // 4. Tap quick-reply chip -> sends unauthenticated POST /agent/guest & renders real public worker + Instant Guide badge
        await tester.tap(find.text('I need an electrician.'));
        await tester.pumpAndSettle();

        final guestCalls =
            requests.where((r) => r.url.path == '/agent/guest').toList();
        expect(guestCalls.length, 1);
        expect(guestCalls.first.headers.containsKey('Authorization'), isFalse);
        expect(find.text('Instant Guide'), findsOneWidget);
        expect(find.text('Imran Electrician'), findsOneWidget);

        // 5. Unsupported typed message handled gracefully
        await tester.enterText(
          find.byKey(const ValueKey('buddy_input_field')),
          'What is the weather on Mars?',
        );
        await tester.tap(find.byKey(const ValueKey('buddy_send_btn')));
        await tester.pumpAndSettle();
        expect(
          find.textContaining('only help with Kaarigar home services'),
          findsOneWidget,
        );

        // 6. Back arrow returns cleanly to Guest Home
        await tester.tap(find.byType(AppBackButton));
        await tester.pumpAndSettle();
        expect(find.byType(CustomerShellScreen), findsOneWidget);
      },
    );

    testWidgets(
      'Protected action inside Kaarigar Buddy shows Sign In / Create Account gate and never exposes private data',
      (tester) async {
        final requests = <http.Request>[];
        final storage = InMemorySecureStorage();
        final apiClient = ApiClient(
          storage: storage,
          httpClient: buildBuddyMock(capturedRequests: requests),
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

        await tester.tap(find.byKey(const ValueKey('guest_buddy_fab')));
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const ValueKey('buddy_input_field')),
          'Show my booking status',
        );
        await tester.tap(find.byKey(const ValueKey('buddy_send_btn')));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('buddy_auth_sign_in_btn')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('buddy_auth_register_btn')),
          findsOneWidget,
        );
        expect(
          requests.where((r) => r.url.path == '/bookings/me'),
          isEmpty,
        );

        // Tapping inline Sign In opens LoginScreen cleanly
        await tester.ensureVisible(
          find.byKey(const ValueKey('buddy_auth_sign_in_btn')),
        );
        await tester.tap(find.byKey(const ValueKey('buddy_auth_sign_in_btn')));
        await tester.pumpAndSettle();
        expect(find.byType(LoginScreen), findsOneWidget);
      },
    );

    testWidgets(
      'Kaarigar Buddy supports Urdu RTL, Dark Mode, and graceful Retry on network error',
      (tester) async {
        final requests = <http.Request>[];
        final storage = InMemorySecureStorage();
        await storage.saveLanguage('ur');
        await storage.saveThemeMode('dark');
        final themeProvider = ThemeProvider(storage);
        await themeProvider.loadSavedTheme();

        final apiClient = ApiClient(
          baseUrl: 'http://localhost:5000',
          storage: storage,
          httpClient: buildBuddyMock(
            capturedRequests: requests,
            failNextGuestCall: true,
          ),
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

        expect(themeProvider.isDark, isTrue);
        await tester.tap(find.byKey(const ValueKey('guest_buddy_fab')));
        await tester.pumpAndSettle();

        expect(find.text('کاریگر بڈی'), findsOneWidget);
        expect(
          find.text(
            'السلام علیکم! کاریگر میں خوش آمدید۔ میں آپ کی کیا مدد کر سکتا ہوں؟',
          ),
          findsOneWidget,
        );

        // First tap triggers simulated error -> shows Urdu retry button -> Retry succeeds
        await tester.tap(find.text('مجھے الیکٹریشن چاہیے۔'));
        await tester.pumpAndSettle();
        expect(find.text('دوبارہ کوشش کریں'), findsOneWidget);

        await tester.tap(find.text('دوبارہ کوشش کریں'));
        await tester.pumpAndSettle();
        expect(find.text('Imran Electrician'), findsOneWidget);
      },
    );
  });
}
