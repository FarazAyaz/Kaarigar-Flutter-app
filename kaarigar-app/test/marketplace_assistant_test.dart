import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kaarigar_app/core/localization/locale_provider.dart';
import 'package:kaarigar_app/core/network/api_client.dart';
import 'package:kaarigar_app/core/theme/app_theme.dart';
import 'package:kaarigar_app/features/voice_agent/data/voice_agent_repository.dart';
import 'package:kaarigar_app/features/voice_agent/models/voice_intent_model.dart';
import 'package:kaarigar_app/features/voice_agent/providers/voice_agent_provider.dart';
import 'package:kaarigar_app/features/voice_agent/screens/marketplace_assistant_screen.dart';
import 'package:kaarigar_app/features/voice_agent/services/voice_service.dart';
import 'package:provider/provider.dart';
import 'widget_test.dart';

class _TestVoiceService implements VoiceService {
  String nextVoiceWords = 'AC repair par kitna kharcha aayega?';
  bool _listening = false;
  final List<String> spokenTexts = [];

  @override
  bool get isListening => _listening;

  @override
  Future<VoiceInitResult> initializeSpeech() async =>
      const VoiceInitResult(available: true);

  @override
  Future<void> startListening({
    required VoiceLocale locale,
    required void Function(String words, bool isFinal) onResult,
    void Function(String errorMessage, bool isPermissionError)? onError,
    VoidCallback? onDone,
  }) async {
    _listening = true;
    onResult(nextVoiceWords, true);
    _listening = false;
    onDone?.call();
  }

  @override
  Future<void> stopListening() async {
    _listening = false;
  }

  @override
  Future<void> speak(String text, {required VoiceLocale locale}) async {
    spokenTexts.add(text);
  }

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

  testWidgets(
    'Customer Marketplace Assistant: typed chat + voice mic switch + Urdu RTL + worker/diagnosis/price cards + explicit confirmation',
    (tester) async {
      tester.view.physicalSize = const Size(430, 1100);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      bool confirmCalled = false;

      final mockClient = MockClient((req) async {
        if (req.url.path == '/agent/parse' && req.method == 'POST') {
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          final text = (body['transcript'] ?? '').toString();

          if (text.contains('electrician')) {
            return http.Response(
              jsonEncode({
                'success': true,
                'data': {
                  'sessionId': 'sess_mkt_1',
                  'role': 'customer',
                  'category': 'electrician',
                  'city': 'Islamabad',
                  'area': 'G-10',
                  'intent': 'book',
                  'toolUsed': 'search_workers',
                  'confidence': 0.93,
                  'lowConfidence': false,
                  'needsFollowUp': true,
                  'source': 'fallback',
                  'transcript': text,
                  'locale': 'ur-PK',
                  'replyText':
                      'G-10 کے لیے تصدیق شدہ الیکٹریشن عمران خان دستیاب ہیں (ریٹ 1,100 روپے)۔ کیا بکنگ پکی کروں؟',
                  'quickReplies': ['ہاں، بکنگ پکی کریں', 'دوسرے کاریگر دیکھیں'],
                  'workers': [
                    {
                      'id': 'w-elec-1',
                      'name': 'Imran Khan',
                      'category': 'electrician',
                      'city': 'Islamabad',
                      'area': 'G-10',
                      'rate': 1100,
                      'avgRating': 4.8,
                      'reviewCount': 14,
                      'isAvailable': true,
                      'isVerified': true,
                      'experienceYears': 7,
                      'skills': ['House Wiring', 'UPS Repair'],
                    },
                  ],
                  'pendingAction': {
                    'type': 'create_booking',
                    'titleEn': 'Book Imran Khan?',
                    'titleUr': 'عمران خان کو بک کریں؟',
                    'summaryEn': 'Electrician · G-10 · PKR 1,100',
                    'summaryUr': 'الیکٹریشن · G-10 · 1,100 روپے',
                    'confirmLabelEn': 'Confirm Booking',
                    'confirmLabelUr': 'جی ہاں، بکنگ پکی کریں',
                    'cancelLabelEn': 'Cancel',
                    'cancelLabelUr': 'نہیں',
                    'payload': {
                      'workerId': 'w-elec-1',
                      'area': 'G-10',
                    },
                  },
                  'messages': [
                    {'role': 'user', 'text': text},
                    {
                      'role': 'assistant',
                      'text':
                          'G-10 کے لیے تصدیق شدہ الیکٹریشن عمران خان دستیاب ہیں (ریٹ 1,100 روپے)۔ کیا بکنگ پکی کروں؟',
                    },
                  ],
                },
              }),
              200,
              headers: utf8Json,
            );
          }

          // Voice turn: price estimate + diagnosis summary
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'sessionId': 'sess_mkt_1',
                'role': 'customer',
                'category': 'ac',
                'intent': 'price_estimate',
                'toolUsed': 'estimate_fair_price',
                'confidence': 0.94,
                'lowConfidence': false,
                'needsFollowUp': false,
                'source': 'fallback',
                'transcript': text,
                'locale': 'ur-PK',
                'replyText':
                    'اے سی مرمت کا ابتدائی اندازہ PKR 2,800 – 5,200 ہے۔ یہ حتمی قیمت نہیں۔',
                'quickReplies': ['تصدیق شدہ کاریگر دکھاؤ'],
                'diagnosis': {
                  'issueTitle': 'Possible AC Cooling Issue',
                  'issueTitleEn': 'Possible AC Cooling Issue',
                  'issueTitleUr': 'اے سی کولنگ کا ممکنہ مسئلہ',
                  'explanation': 'Dirty filter or low gas.',
                  'urduBrief': 'گندے فلٹر یا گیس کی کمی۔',
                  'confidence': 0.85,
                  'category': 'ac',
                  'urgencySuggestion': 'today',
                  'priceMin': 2800,
                  'priceMax': 5200,
                  'source': 'fallback',
                  'possibleCausesEn': ['Low refrigerant gas'],
                  'possibleCausesUr': ['گیس کی کمی'],
                  'safeBasicChecksEn': ['Check remote Cool mode'],
                  'safeBasicChecksUr': ['ریموٹ کول موڈ چیک کریں'],
                },
                'priceEstimate': {
                  'canEstimate': true,
                  'currency': 'PKR',
                  'category': 'ac',
                  'minPrice': 2800,
                  'maxPrice': 5200,
                  'expectedRangeLabel': 'PKR 2,800 – 5,200',
                  'confidenceLevel': 'medium',
                  'laborCost': {'min': 1600, 'max': 2400},
                  'materialCost': {'min': 1200, 'max': 2800},
                  'disclaimerEn': 'Preliminary estimate only.',
                  'disclaimerUr': 'یہ صرف ابتدائی اندازہ ہے۔',
                },
                'messages': [
                  {'role': 'user', 'text': 'G-10 mein electrician chahiye'},
                  {'role': 'assistant', 'text': 'مبارک ہو! بکنگ بھیج دی گئی۔'},
                  {'role': 'user', 'text': text},
                  {
                    'role': 'assistant',
                    'text':
                        'اے سی مرمت کا ابتدائی اندازہ PKR 2,800 – 5,200 ہے۔ یہ حتمی قیمت نہیں۔',
                  },
                ],
              },
            }),
            200,
            headers: utf8Json,
          );
        }

        if (req.url.path == '/agent/confirm' && req.method == 'POST') {
          confirmCalled = true;
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'sessionId': 'sess_mkt_1',
                'executed': true,
                'actionType': 'create_booking',
                'replyText': 'مبارک ہو! آپ کی بکنگ درخواست عمران خان کو بھیج دی گئی ہے۔',
                'booking': {
                  'id': 'b-101',
                  'category': 'electrician',
                  'status': 'pending',
                  'description': 'Electrical check',
                  'address': 'G-10, Islamabad',
                  'agreedPrice': 1100,
                  'workerName': 'Imran Khan',
                  'customerName': 'Sara Ahmed',
                  'startCode': '4821',
                },
              },
            }),
            200,
            headers: utf8Json,
          );
        }

        return http.Response('{}', 404, headers: utf8Json);
      });

      final storage = InMemorySecureStorage();
      await storage.saveToken('customer-jwt');
      final apiClient = ApiClient(storage: storage, httpClient: mockClient);
      final voiceService = _TestVoiceService();
      final voiceProvider = VoiceAgentProvider(
        repository: VoiceAgentRepository(apiClient),
        voiceService: voiceService,
      );
      final localeProvider = LocaleProvider();

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<LocaleProvider>.value(value: localeProvider),
            ChangeNotifierProvider<VoiceAgentProvider>.value(
              value: voiceProvider,
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: const MarketplaceAssistantScreen(isWorkerMode: false),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 1. Starter card shown initially
      expect(find.byKey(const ValueKey('assistant_welcome_card')), findsOneWidget);

      // 2. Type Roman Urdu query and tap Send
      await tester.enterText(
        find.byKey(const ValueKey('assistant_chat_input')),
        'G-10 mein electrician chahiye',
      );
      await tester.tap(find.byKey(const ValueKey('assistant_send_btn')));
      await tester.pumpAndSettle();

      // Verify Urdu RTL assistant bubble, Verified Worker card, Quick Replies & Explicit Confirmation card
      expect(find.byKey(const ValueKey('assistant_workers_section')), findsOneWidget);
      expect(find.text('Imran Khan'), findsOneWidget);
      expect(find.byKey(const ValueKey('assistant_confirm_card')), findsOneWidget);
      expect(find.byKey(const ValueKey('assistant_quick_replies')), findsOneWidget);

      final urduBubbleText = tester.widget<Text>(
        find.textContaining('تصدیق شدہ الیکٹریشن عمران خان'),
      );
      expect(urduBubbleText.textDirection, TextDirection.rtl);

      // 3. Confirm booking via confirmation card
      final confirmYes = find.byKey(const ValueKey('assistant_confirm_yes'));
      await tester.ensureVisible(confirmYes);
      await tester.pumpAndSettle();
      await tester.tap(confirmYes);
      await tester.pumpAndSettle();

      expect(confirmCalled, isTrue);
      expect(find.byKey(const ValueKey('assistant_confirm_card')), findsNothing);
      expect(find.byKey(const ValueKey('assistant_bookings_section')), findsOneWidget);

      // 4. Switch from typing to Voice mic button seamlessly
      await tester.tap(find.byKey(const ValueKey('assistant_mic_btn')));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('assistant_price_card')), findsOneWidget);
      expect(find.text('PKR 2,800 – 5,200'), findsOneWidget);
      expect(find.byKey(const ValueKey('assistant_diagnosis_card')), findsOneWidget);
    },
  );

  testWidgets(
    'Marketplace Assistant handles Error+Retry cleanly and supports Worker Profile/Verification mode',
    (tester) async {
      tester.view.physicalSize = const Size(430, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      int callAttempts = 0;

      final mockClient = MockClient((req) async {
        if (req.url.path == '/agent/parse' && req.method == 'POST') {
          callAttempts++;
          if (callAttempts == 1) {
            return http.Response(
              jsonEncode({'success': false, 'message': 'Temporary network failure'}),
              503,
              headers: utf8Json,
            );
          }
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'sessionId': 'sess_worker_1',
                'role': 'worker',
                'intent': 'worker_profile_verification',
                'toolUsed': 'get_worker_profile_verification',
                'confidence': 0.95,
                'lowConfidence': false,
                'source': 'fallback',
                'transcript': 'Check my verification status',
                'locale': 'en-US',
                'replyText':
                    'Your profile: Electrician in G-10. Your CNIC verification request is currently Pending admin review.',
                'workerProfileSummary': {
                  'category': 'electrician',
                  'area': 'G-10',
                  'rate': 1200,
                  'isVerified': false,
                  'verificationStatus': 'pending',
                },
                'messages': [
                  {'role': 'user', 'text': 'Check my verification status'},
                  {
                    'role': 'assistant',
                    'text':
                        'Your profile: Electrician in G-10. Your CNIC verification request is currently Pending admin review.',
                  },
                ],
              },
            }),
            200,
            headers: utf8Json,
          );
        }
        return http.Response('{}', 404, headers: utf8Json);
      });

      final storage = InMemorySecureStorage();
      await storage.saveToken('worker-jwt');
      final apiClient = ApiClient(storage: storage, httpClient: mockClient);
      final voiceProvider = VoiceAgentProvider(
        repository: VoiceAgentRepository(apiClient),
        voiceService: _TestVoiceService(),
      );
      final localeProvider = LocaleProvider();

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<LocaleProvider>.value(value: localeProvider),
            ChangeNotifierProvider<VoiceAgentProvider>.value(
              value: voiceProvider,
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: const MarketplaceAssistantScreen(isWorkerMode: true),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 1. First send fails -> shows Error Banner + Retry button
      await tester.enterText(
        find.byKey(const ValueKey('assistant_chat_input')),
        'Check my verification status',
      );
      await tester.tap(find.byKey(const ValueKey('assistant_send_btn')));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('assistant_error_banner')), findsOneWidget);
      expect(find.byKey(const ValueKey('assistant_retry_btn')), findsOneWidget);

      // 2. Tap Retry -> succeeds and renders Worker Profile & Verification card
      await tester.tap(find.byKey(const ValueKey('assistant_retry_btn')));
      await tester.pumpAndSettle();

      expect(callAttempts, 2);
      expect(find.byKey(const ValueKey('assistant_error_banner')), findsNothing);
      expect(
        find.byKey(const ValueKey('assistant_worker_profile_card')),
        findsOneWidget,
      );
      expect(find.textContaining('pending'), findsWidgets);
    },
  );
}
