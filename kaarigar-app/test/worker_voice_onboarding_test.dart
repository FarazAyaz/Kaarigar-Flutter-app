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

class _FakeOnboardingVoiceService implements VoiceService {
  _FakeOnboardingVoiceService({
    this.spokenResult = '',
    this.utterances = const [],
  });

  final String spokenResult;
  final List<List<(String words, bool isFinal)>> utterances;
  int _utteranceIndex = 0;
  bool _listening = false;
  int stopListeningCalls = 0;

  @override
  bool get isListening => _listening;

  @override
  Future<VoiceInitResult> initializeSpeech() async {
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
    if (utterances.isNotEmpty) {
      final events = utterances[_utteranceIndex % utterances.length];
      _utteranceIndex += 1;
      for (final (words, isFinal) in events) {
        onResult(words, isFinal);
        if (isFinal) _listening = false;
      }
      return;
    }
    if (spokenResult.isNotEmpty) {
      onResult(spokenResult, true);
      _listening = false;
    }
  }

  @override
  Future<void> stopListening() async {
    _listening = false;
    stopListeningCalls += 1;
  }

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

  testWidgets(
    'Worker voice onboarding: voice capture -> follow-up question -> edit all 7 fields -> save to API',
    (tester) async {
      tester.view.physicalSize = const Size(430, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final storage = InMemorySecureStorage();
      await storage.saveToken('worker-jwt');
      await storage.saveOnboardingSeen(true);

      int extractCalls = 0;
      Map<String, dynamic>? savedPayload;

      final mockClient = MockClient((req) async {
        if (req.url.path == '/auth/me') {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'user': {
                  'id': 'u-w1',
                  'name': 'New Worker',
                  'email': 'new.worker@demo.kaarigar.pk',
                  'phone': '+923005559999',
                  'role': 'worker',
                  'createdAt': DateTime.now().toIso8601String(),
                },
              },
            }),
            200,
            headers: utf8Json,
          );
        }

        if (req.url.path == '/ai/worker-profile-from-voice' &&
            req.method == 'POST') {
          extractCalls += 1;
          if (extractCalls == 1) {
            return http.Response(
              jsonEncode({
                'success': true,
                'data': {
                  'fullName': 'Asif Mehmood',
                  'name': 'Asif Mehmood',
                  'category': 'electrician',
                  'experienceYears': null,
                  'city': null,
                  'area': null,
                  'workingHours': null,
                  'rate': 900,
                  'skills': [],
                  'suggestedSkills': ['House Wiring', 'UPS Installation'],
                  'bioEn': 'Asif Mehmood is a Electrician.',
                  'bioUr': 'آصف محمود الیکٹریشن ہیں۔',
                  'missingFields': [
                    'skills',
                    'experienceYears',
                    'area',
                    'workingHours',
                  ],
                  'followUpQuestions': [
                    {
                      'field': 'skills',
                      'questionEn': 'What specific skills do you specialize in?',
                      'questionUr': 'آپ کو کن خاص کاموں میں مہارت ہے؟',
                    },
                  ],
                  'followUpQuestionEn':
                      'What specific skills do you specialize in?',
                  'followUpQuestionUr': 'آپ کو کن خاص کاموں میں مہارت ہے؟',
                  'isComplete': false,
                  'source': 'fallback',
                  'usedFallback': true,
                  'fallbackNoticeEn':
                      'Extracted using Kaarigar rule-based fallback.',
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
                'fullName': 'Asif Mehmood',
                'name': 'Asif Mehmood',
                'category': 'electrician',
                'experienceYears': 7,
                'city': 'Rawalpindi',
                'area': 'Saddar',
                'workingHours': '9:00 AM - 6:00 PM',
                'rate': 1200,
                'skills': ['UPS Installation', 'House Wiring'],
                'suggestedSkills': ['UPS Installation', 'House Wiring'],
                'bioEn':
                    'Asif Mehmood is a Electrician with 7 years of experience serving Saddar, Rawalpindi.',
                'bioUr': 'آصف محمود — صدر، راولپنڈی میں 7 سال تجربہ۔',
                'missingFields': [],
                'followUpQuestions': [],
                'isComplete': true,
                'source': 'fallback',
                'usedFallback': true,
                'fallbackNoticeEn':
                    'Extracted using Kaarigar rule-based fallback.',
              },
            }),
            200,
            headers: utf8Json,
          );
        }

        if (req.url.path == '/workers/me/profile' && req.method == 'PUT') {
          savedPayload = jsonDecode(req.body) as Map<String, dynamic>;
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'profile': {
                  'id': 'wp-new',
                  'userId': 'u-w1',
                  'category': savedPayload!['category'],
                  'skills': savedPayload!['skills'],
                  'rate': savedPayload!['rate'],
                  'city': savedPayload!['city'],
                  'area': savedPayload!['area'],
                  'workingHours': savedPayload!['workingHours'],
                  'bio': savedPayload!['bio'],
                  'experienceYears': savedPayload!['experienceYears'],
                  'isVerified': false,
                  'isAvailable': false,
                },
              },
            }),
            200,
            headers: utf8Json,
          );
        }

        if (req.url.path == '/verification/me') {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'hasProfile': true,
                'status': 'not_submitted',
                'isVerified': false,
                'history': [],
              },
            }),
            200,
            headers: utf8Json,
          );
        }

        return http.Response(
          jsonEncode({'success': true, 'data': {}}),
          200,
          headers: utf8Json,
        );
      });

      final fakeVoice = _FakeOnboardingVoiceService(
        spokenResult: 'Mera naam Asif Mehmood hai, main bijli ka kaam karta hoon',
      );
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
          initialRoute: AppRoutes.workerVoiceOnboarding,
        ),
      );
      await tester.pumpAndSettle();

      // 1. Tap mic -> live speech fills intro input
      await tester.tap(find.byKey(const ValueKey('voice_onboarding_mic_btn')));
      await tester.pumpAndSettle();
      expect(
        find.text('Mera naam Asif Mehmood hai, main bijli ka kaam karta hoon'),
        findsOneWidget,
      );

      // 2. Tap Extract -> missing details trigger Follow-up Question Card!
      await tester.ensureVisible(
        find.byKey(const ValueKey('voice_onboarding_extract_btn')),
      );
      await tester.tap(
        find.byKey(const ValueKey('voice_onboarding_extract_btn')),
      );
      await tester.pumpAndSettle();

      expect(extractCalls, 1);
      expect(
        find.byKey(const ValueKey('voice_onboarding_followup_card')),
        findsOneWidget,
      );
      expect(
        find.text('What specific skills do you specialize in?'),
        findsOneWidget,
      );

      // 3. Answer follow-up -> complete profile moves to Step 1 Review & Edit!
      await tester.ensureVisible(
        find.byKey(const ValueKey('voice_onboarding_followup_input')),
      );
      await tester.enterText(
        find.byKey(const ValueKey('voice_onboarding_followup_input')),
        'UPS aur wiring, 7 saal, Saddar Rawalpindi, 9 AM to 6 PM',
      );
      await tester.ensureVisible(
        find.byKey(const ValueKey('voice_onboarding_followup_submit')),
      );
      await tester.tap(
        find.byKey(const ValueKey('voice_onboarding_followup_submit')),
      );
      await tester.pumpAndSettle();

      expect(extractCalls, 2);
      expect(find.text('Rule-Based Fallback Extraction'), findsOneWidget);
      expect(find.text('Asif Mehmood'), findsOneWidget);
      expect(find.text('Rawalpindi'), findsWidgets);
      expect(find.text('Saddar'), findsWidgets);
      expect(find.text('9:00 AM - 6:00 PM'), findsWidgets);

      // 4. Edit full name, scroll to Save button, then confirm and save!
      await tester.enterText(
        find.byKey(const ValueKey('voice_review_name')),
        'Asif Mehmood Khan',
      );
      final saveBtn = find.byKey(const ValueKey('voice_review_save_btn'));
      await tester.drag(find.byType(ListView), const Offset(0, -800));
      await tester.pumpAndSettle();
      await tester.ensureVisible(saveBtn);
      await tester.pumpAndSettle();
      await tester.tap(saveBtn);
      await tester.pumpAndSettle();

      expect(savedPayload, isNotNull);
      expect(savedPayload!['fullName'], 'Asif Mehmood Khan');
      expect(savedPayload!['category'], 'electrician');
      expect(savedPayload!['city'], 'Rawalpindi');
      expect(savedPayload!['area'], 'Saddar');
      expect(savedPayload!['workingHours'], '9:00 AM - 6:00 PM');
      expect(savedPayload!['experienceYears'], 7);
      expect(savedPayload!['rate'], 1200);
      expect(savedPayload!['skills'], contains('UPS Installation'));
      expect(find.text('Upload Work Photos'), findsOneWidget);
    },
  );

  testWidgets(
    'Voice dictation appends across multiple taps without deleting words & preserves manual edits on re-extract',
    (tester) async {
      tester.view.physicalSize = const Size(430, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final storage = InMemorySecureStorage();
      await storage.saveToken('worker-jwt');
      await storage.saveOnboardingSeen(true);

      Map<String, dynamic>? savedPayload;

      final mockClient = MockClient((req) async {
        if (req.url.path == '/auth/me') {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'user': {
                  'id': 'u-w2',
                  'name': 'Temp Worker',
                  'email': 'imran@demo.kaarigar.pk',
                  'phone': '+923001112222',
                  'role': 'worker',
                  'createdAt': DateTime.now().toIso8601String(),
                },
              },
            }),
            200,
            headers: utf8Json,
          );
        }

        if (req.url.path == '/ai/worker-profile-from-voice' &&
            req.method == 'POST') {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'fullName': 'Imran Malik',
                'name': 'Imran Malik',
                'phone': '+923001234567',
                'category': 'plumber',
                'experienceYears': 5,
                'city': 'Peshawar',
                'area': 'Hayatabad',
                'workingHours': '9:00 AM - 6:00 PM',
                'rate': 1000,
                'rateExtracted': true,
                'skills': [
                  'Pipe Leak Repair',
                  'Sanitary Fitting',
                  'Water Motor Repair',
                ],
                'suggestedSkills': ['Pipe Leak Repair', 'Sanitary Fitting'],
                'bioEn':
                    'Imran Malik is a Plumber with 5 years of experience serving Hayatabad, Peshawar.',
                'bioUr': 'عمران ملک — حیات آباد، پشاور میں 5 سال تجربہ۔',
                'missingFields': [],
                'followUpQuestions': [],
                'isComplete': true,
                'source': 'fallback',
                'usedFallback': true,
                'fallbackNoticeEn':
                    'Extracted using Kaarigar rule-based fallback.',
              },
            }),
            200,
            headers: utf8Json,
          );
        }

        if (req.url.path == '/workers/me/profile' && req.method == 'PUT') {
          savedPayload = jsonDecode(req.body) as Map<String, dynamic>;
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'profile': {
                  'id': 'wp-imran',
                  'userId': 'u-w2',
                  'category': savedPayload!['category'],
                  'skills': savedPayload!['skills'],
                  'rate': savedPayload!['rate'],
                  'city': savedPayload!['city'],
                  'area': savedPayload!['area'],
                  'workingHours': savedPayload!['workingHours'],
                  'bio': savedPayload!['bio'],
                  'experienceYears': savedPayload!['experienceYears'],
                  'isVerified': false,
                  'isAvailable': false,
                  'user': {
                    'id': 'u-w2',
                    'name': savedPayload!['fullName'],
                    'phone': savedPayload!['phone'],
                  },
                },
              },
            }),
            200,
            headers: utf8Json,
          );
        }

        if (req.url.path == '/verification/me') {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'hasProfile': true,
                'status': 'not_submitted',
                'isVerified': false,
                'history': [],
              },
            }),
            200,
            headers: utf8Json,
          );
        }

        return http.Response(
          jsonEncode({'success': true, 'data': {}}),
          200,
          headers: utf8Json,
        );
      });

      final fakeVoice = _FakeOnboardingVoiceService(
        utterances: [
          // First dictation: partial -> final -> trailing empty final (must NOT wipe words!)
          [
            ('I am Imran', false),
            ('I am Imran Malik. I am a plumber from Peshawar.', true),
            ('', true),
          ],
          // Second dictation tap: appends cleanly to first sentence
          [
            ('I have 5 years of experience and rate is 1000 rupees.', true),
          ],
        ],
      );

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
          initialRoute: AppRoutes.workerVoiceOnboarding,
        ),
      );
      await tester.pumpAndSettle();

      // Tap mic twice -> both sentences preserved and combined without losing words
      await tester.tap(find.byKey(const ValueKey('voice_onboarding_mic_btn')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('voice_onboarding_mic_btn')));
      await tester.pumpAndSettle();

      expect(
        find.text(
          'I am Imran Malik. I am a plumber from Peshawar. I have 5 years of experience and rate is 1000 rupees.',
        ),
        findsOneWidget,
      );

      // Extract -> moves to Step 1 Review with Peshawar, Hayatabad, phone, rate 1000
      await tester.ensureVisible(
        find.byKey(const ValueKey('voice_onboarding_extract_btn')),
      );
      await tester.tap(
        find.byKey(const ValueKey('voice_onboarding_extract_btn')),
      );
      await tester.pumpAndSettle();

      expect(find.text('Imran Malik'), findsOneWidget);
      expect(find.text('+923001234567'), findsOneWidget);
      expect(find.text('Peshawar'), findsWidgets);
      expect(find.text('Hayatabad'), findsOneWidget);

      // Manually edit name and phone
      await tester.enterText(
        find.byKey(const ValueKey('voice_review_name')),
        'Imran Malik Afridi',
      );
      await tester.enterText(
        find.byKey(const ValueKey('voice_review_phone')),
        '0315-9998887',
      );
      await tester.pumpAndSettle();

      // Go back to Step 0 and re-extract -> manual edits MUST NOT be overwritten!
      await tester.tap(find.text('Speak Again'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.byKey(const ValueKey('voice_onboarding_extract_btn')),
      );
      await tester.tap(
        find.byKey(const ValueKey('voice_onboarding_extract_btn')),
      );
      await tester.pumpAndSettle();

      expect(find.text('Imran Malik Afridi'), findsOneWidget);
      expect(find.text('0315-9998887'), findsOneWidget);

      // Save confirmed profile -> verify phone, city Peshawar, area Hayatabad, manual name sent
      final saveBtn = find.byKey(const ValueKey('voice_review_save_btn'));
      await tester.drag(find.byType(ListView), const Offset(0, -900));
      await tester.pumpAndSettle();
      await tester.ensureVisible(saveBtn);
      await tester.pumpAndSettle();
      await tester.tap(saveBtn);
      await tester.pumpAndSettle();

      expect(savedPayload, isNotNull);
      expect(savedPayload!['fullName'], 'Imran Malik Afridi');
      expect(savedPayload!['phone'], '0315-9998887');
      expect(savedPayload!['city'], 'Peshawar');
      expect(savedPayload!['area'], 'Hayatabad');
      expect(savedPayload!['rate'], 1000);
      expect(savedPayload!['experienceYears'], 5);
    },
  );
}
