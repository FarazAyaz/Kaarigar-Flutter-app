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
import 'package:kaarigar_app/features/auth/data/auth_repository.dart';
import 'package:kaarigar_app/features/auth/providers/auth_provider.dart';
import 'package:kaarigar_app/features/voice_agent/models/voice_intent_model.dart';
import 'package:kaarigar_app/features/voice_agent/services/voice_service.dart';
import 'widget_test.dart';

class _TestVoiceService implements VoiceService {
  _TestVoiceService({
    this.permissionDenied = false,
    this.permanentlyDenied = false,
  });

  final bool permissionDenied;
  final bool permanentlyDenied;
  final List<String> spoken = [];
  int stopListeningCount = 0;
  int stopSpeakingCount = 0;
  bool _listening = false;

  @override
  bool get isListening => _listening;

  @override
  Future<VoiceInitResult> initializeSpeech() async {
    if (permissionDenied) {
      return VoiceInitResult(
        available: false,
        permissionDenied: true,
        permanentlyDenied: permanentlyDenied,
        message: 'Microphone blocked in settings.',
      );
    }
    return const VoiceInitResult(available: true);
  }

  @override
  Future<void> startListening({
    required VoiceLocale locale,
    required void Function(String words, bool isFinal) onResult,
    void Function(String errorMessage, bool isPermissionError)? onError,
    VoidCallback? onDone,
  }) async {
    _listening = true;
  }

  @override
  Future<void> stopListening() async {
    _listening = false;
    stopListeningCount++;
  }

  @override
  Future<void> speak(String text, {required VoiceLocale locale}) async {
    spoken.add(text);
  }

  @override
  Future<void> stopSpeaking() async {
    stopSpeakingCount++;
  }

  @override
  Future<void> dispose() async {}
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  const utf8JsonHeaders = {'content-type': 'application/json; charset=utf-8'};

  testWidgets(
    'Customer multi-turn Urdu conversation -> diagnosis routing, booking confirmation & repeat TTS',
    (tester) async {
      tester.view.physicalSize = const Size(430, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final storage = InMemorySecureStorage();
      await storage.saveToken('cust-jwt');
      await storage.saveOnboardingSeen(true);

      final fakeVoice = _TestVoiceService(
        permissionDenied: true,
        permanentlyDenied: true,
      );

      bool confirmCalled = false;
      int parseCalls = 0;

      final mockClient = MockClient((req) async {
        if (req.url.path == '/auth/me') {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'user': {
                  'id': 'cust-1',
                  'name': 'Areeba Khan',
                  'email': 'areeba@demo.kaarigar.pk',
                  'phone': '0300-9998877',
                  'role': 'customer',
                  'createdAt': DateTime.now().toIso8601String(),
                },
              },
            }),
            200,
          );
        }
        if (req.url.path == '/workers') {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'workers': [],
                'pagination': {'page': 1, 'limit': 10, 'total': 0, 'totalPages': 1},
              },
            }),
            200,
          );
        }
        if (req.url.path == '/bookings/me') {
          return http.Response(
            jsonEncode({'success': true, 'data': {'bookings': []}}),
            200,
          );
        }
        if (req.url.path == '/agent/parse' && req.method == 'POST') {
          parseCalls++;
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          final text = (body['transcript'] as String).toLowerCase();

          if (text.contains('ghar ke liye mechanic')) {
            return http.Response(
              jsonEncode({
                'success': true,
                'data': {
                  'sessionId': 'sess_demo_1',
                  'role': 'customer',
                  'category': null,
                  'area': null,
                  'intent': 'book',
                  'confidence': 0.8,
                  'lowConfidence': false,
                  'needsFollowUp': true,
                  'toolUsed': 'clarify_home_mechanic',
                  'replyText': 'آپ کو کس چیز کا مکینک چاہیے؟ اے سی، بجلی/فریج، یا گاڑی کا؟',
                  'quickReplies': ['اے سی کا', 'بجلی / فریج کا'],
                  'workers': [],
                  'bookings': [],
                  'messages': [
                    {'role': 'user', 'text': body['transcript']},
                    {
                      'role': 'assistant',
                      'text': 'آپ کو کس چیز کا مکینک چاہیے؟ اے سی، بجلی/فریج، یا گاڑی کا؟',
                    },
                  ],
                  'transcript': body['transcript'],
                  'locale': 'ur-PK',
                  'source': 'fallback',
                },
              }),
              200,
              headers: utf8JsonHeaders,
            );
          }

          if (text.contains('g-10')) {
            return http.Response(
              jsonEncode({
                'success': true,
                'data': {
                  'sessionId': 'sess_demo_1',
                  'role': 'customer',
                  'category': 'ac',
                  'area': 'G-10',
                  'intent': 'book',
                  'confidence': 0.93,
                  'lowConfidence': false,
                  'needsFollowUp': true,
                  'toolUsed': 'search_workers',
                  'replyText': 'جی-10 میں بلال احمد دستیاب ہیں۔ کیا بکنگ پکی کر دوں؟',
                  'quickReplies': [],
                  'workers': [
                    {
                      'id': 'wp-ac-1',
                      'name': 'Bilal Ahmed',
                      'category': 'ac',
                      'area': 'G-10',
                      'rate': 1500,
                      'avgRating': 4.9,
                      'reviewCount': 22,
                      'isAvailable': true,
                      'isVerified': true,
                    },
                  ],
                  'pendingAction': {
                    'type': 'create_booking',
                    'titleEn': 'Book Bilal Ahmed?',
                    'titleUr': 'Bilal Ahmed کو بک کریں؟',
                    'summaryEn': 'AC Technician · G-10 · PKR 1500',
                    'summaryUr': 'اے سی ٹیکنیشن · G-10 · 1500 روپے',
                    'confirmLabelEn': 'Confirm Booking',
                    'confirmLabelUr': 'جی ہاں، بکنگ پکی کریں',
                    'cancelLabelEn': 'Browse Others',
                    'cancelLabelUr': 'دوسرے کاریگر دیکھیں',
                    'payload': {'workerId': 'wp-ac-1', 'area': 'G-10'},
                  },
                  'messages': [
                    {'role': 'user', 'text': 'Mujhe ghar ke liye mechanic chahiye.'},
                    {'role': 'assistant', 'text': 'آپ کو کس چیز کا مکینک چاہیے؟'},
                    {'role': 'user', 'text': 'AC G-10'},
                    {'role': 'assistant', 'text': 'جی-10 میں بلال احمد دستیاب ہیں۔ کیا بکنگ پکی کر دوں؟'},
                  ],
                  'transcript': body['transcript'],
                  'locale': 'ur-PK',
                  'source': 'fallback',
                },
              }),
              200,
              headers: utf8JsonHeaders,
            );
          }
        }
        if (req.url.path == '/agent/confirm' && req.method == 'POST') {
          confirmCalled = true;
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'sessionId': 'sess_demo_1',
                'executed': true,
                'cancelled': false,
                'actionType': 'create_booking',
                'replyText': 'آپ کی بکنگ درخواست بلال احمد کو بھیج دی گئی ہے۔',
                'booking': {
                  'id': 'bk-voice-1',
                  'category': 'ac',
                  'status': 'pending',
                  'description': 'AC cooling issue',
                  'address': 'G-10, Islamabad / Rawalpindi',
                  'agreedPrice': 1500,
                  'workerName': 'Bilal Ahmed',
                  'customerName': 'Areeba Khan',
                },
                'uiAction': {'type': 'open_bookings', 'bookingId': 'bk-voice-1'},
              },
            }),
            200,
            headers: utf8JsonHeaders,
          );
        }
        return http.Response(jsonEncode({'success': true, 'data': {}}), 200);
      });

      final apiClient = ApiClient(
        storage: storage,
        httpClient: mockClient,
        baseUrl: 'http://localhost:5000',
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
          voiceService: fakeVoice,
          initialRoute: AppRoutes.customerHome,
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Voice Booking'));
      await tester.pumpAndSettle();

      // Tap mic -> permanently denied shows Open App Settings CTA!
      await tester.tap(find.byIcon(Icons.mic_rounded).last);
      await tester.pumpAndSettle();
      expect(find.text('Microphone Permission Needed'), findsOneWidget);
      expect(find.text('Open App Settings'), findsOneWidget);

      // Turn 1: Ambiguous Roman Urdu request
      await tester.enterText(
        find.byKey(const ValueKey('voice_manual_input')),
        'Mujhe ghar ke liye mechanic chahiye.',
      );
      await tester.tap(find.byIcon(Icons.auto_awesome_rounded));
      await tester.pumpAndSettle();
      expect(find.textContaining('کس چیز کا مکینک'), findsOneWidget);
      expect(fakeVoice.spoken.length, 1);

      // Tap Repeat Reply -> speaks last reply again!
      await tester.tap(find.text('Repeat Reply'));
      await tester.pumpAndSettle();
      expect(fakeVoice.spoken.length, 2);

      // Turn 2: Give AC + G-10 -> shows real verified worker + Confirmation Card!
      await tester.enterText(
        find.byKey(const ValueKey('voice_manual_input')),
        'AC G-10',
      );
      await tester.tap(find.byIcon(Icons.auto_awesome_rounded));
      await tester.pumpAndSettle();
      expect(parseCalls, 2);
      expect(find.text('Book Bilal Ahmed?'), findsOneWidget);
      expect(find.text('Confirm Booking'), findsOneWidget);

      // Confirm booking explicitly -> calls POST /agent/confirm and routes to Bookings!
      await tester.ensureVisible(find.text('Confirm Booking'));
      await tester.tap(find.text('Confirm Booking'));
      await tester.pumpAndSettle();

      expect(confirmCalled, isTrue);
      expect(find.text('My Bookings'), findsOneWidget);
    },
  );

  testWidgets(
    'Worker Voice Assistant FAB opens worker mode & updates availability after confirmation',
    (tester) async {
      tester.view.physicalSize = const Size(430, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final storage = InMemorySecureStorage();
      await storage.saveToken('worker-jwt');
      await storage.saveOnboardingSeen(true);

      final fakeVoice = _TestVoiceService();
      bool availConfirmed = false;

      final mockClient = MockClient((req) async {
        if (req.url.path == '/auth/me') {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'user': {
                  'id': 'u-imran',
                  'name': 'Imran Malik',
                  'email': 'imran@demo.kaarigar.pk',
                  'phone': '+923005552001',
                  'role': 'worker',
                  'createdAt': DateTime.now().toIso8601String(),
                  'workerProfile': {
                    'id': 'wp-imran',
                    'category': 'electrician',
                    'skills': ['UPS'],
                    'rate': 1000,
                    'area': 'G-10',
                    'bio': 'Verified electrician',
                    'isVerified': true,
                    'isAvailable': availConfirmed,
                  },
                },
              },
            }),
            200,
          );
        }
        if (req.url.path == '/workers/me/profile') {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'profile': {
                  'id': 'wp-imran',
                  'userId': 'u-imran',
                  'category': 'electrician',
                  'skills': ['UPS'],
                  'rate': 1000,
                  'area': 'G-10',
                  'bio': 'Verified electrician',
                  'isVerified': true,
                  'isAvailable': availConfirmed,
                },
              },
            }),
            200,
          );
        }
        if (req.url.path == '/verification/me') {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'hasProfile': true,
                'status': 'approved',
                'isVerified': true,
                'history': [],
              },
            }),
            200,
          );
        }
        if (req.url.path == '/bookings/incoming') {
          return http.Response(
            jsonEncode({'success': true, 'data': {'bookings': []}}),
            200,
          );
        }
        if (req.url.path == '/reviews/worker/me') {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {'avgRating': 4.9, 'reviewCount': 5, 'reviews': []},
            }),
            200,
          );
        }
        if (req.url.path == '/agent/parse' && req.method == 'POST') {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'sessionId': 'sess_wk_1',
                'role': 'worker',
                'intent': 'worker_availability',
                'confidence': 0.94,
                'lowConfidence': false,
                'needsFollowUp': true,
                'toolUsed': 'get_worker_availability',
                'replyText': 'آپ ابھی آف لائن ہیں۔ کیا میں آپ کو دستیاب کر دوں؟',
                'pendingAction': {
                  'type': 'update_availability',
                  'titleEn': 'Go Available (Online)?',
                  'titleUr': 'کام کے لیے دستیاب ہوں؟',
                  'summaryEn': 'Customers will be able to book you immediately.',
                  'summaryUr': 'گاہک آپ کو دیکھ سکیں گے۔',
                  'confirmLabelEn': 'Yes, Go Available',
                  'confirmLabelUr': 'جی ہاں، دستیاب کر دیں',
                  'cancelLabelEn': 'Cancel',
                  'cancelLabelUr': 'نہیں، رہنے دیں',
                  'payload': {'isAvailable': true},
                },
                'messages': [
                  {
                    'role': 'user',
                    'text': 'Main apni availability change karna chahta hoon.',
                  },
                  {
                    'role': 'assistant',
                    'text': 'آپ ابھی آف لائن ہیں۔ کیا میں آپ کو دستیاب کر دوں؟',
                  },
                ],
                'transcript': 'Main apni availability change karna chahta hoon.',
                'locale': 'ur-PK',
                'source': 'fallback',
              },
            }),
            200,
            headers: utf8JsonHeaders,
          );
        }
        if (req.url.path == '/agent/confirm' && req.method == 'POST') {
          availConfirmed = true;
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'sessionId': 'sess_wk_1',
                'executed': true,
                'cancelled': false,
                'actionType': 'update_availability',
                'availability': {'isAvailable': true},
                'replyText': 'بہت خوب! اب آپ کام کے لیے دستیاب ہیں۔',
                'uiAction': {'type': 'refresh_worker'},
              },
            }),
            200,
            headers: utf8JsonHeaders,
          );
        }
        return http.Response(jsonEncode({'success': true, 'data': {}}), 200);
      });

      final apiClient = ApiClient(
        storage: storage,
        httpClient: mockClient,
        baseUrl: 'http://localhost:5000',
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
          voiceService: fakeVoice,
          initialRoute: AppRoutes.workerHome,
        ),
      );
      await tester.pumpAndSettle();

      // Worker FAB is present on Home tab
      expect(find.text('Voice Help'), findsOneWidget);
      await tester.tap(find.text('Voice Help'));
      await tester.pumpAndSettle();

      expect(find.text('Kaarigar Worker Assistant'), findsOneWidget);

      await tester.enterText(
        find.byKey(const ValueKey('voice_manual_input')),
        'Main apni availability change karna chahta hoon.',
      );
      await tester.tap(find.byIcon(Icons.auto_awesome_rounded));
      await tester.pumpAndSettle();

      expect(find.text('Go Available (Online)?'), findsOneWidget);
      await tester.ensureVisible(find.text('Yes, Go Available'));
      await tester.tap(find.text('Yes, Go Available'));
      await tester.pumpAndSettle();

      expect(availConfirmed, isTrue);
      // Audio cleanup triggered when modal closes
      expect(fakeVoice.stopListeningCount, greaterThan(0));
    },
  );
}
