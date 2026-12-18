import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kaarigar_app/core/constants/app_constants.dart';
import 'package:kaarigar_app/core/localization/locale_provider.dart';
import 'package:kaarigar_app/core/network/api_client.dart';
import 'package:kaarigar_app/core/network/api_exception.dart';
import 'package:kaarigar_app/core/storage/secure_storage_service.dart';
import 'package:kaarigar_app/core/theme/app_theme.dart';
import 'package:kaarigar_app/features/auth/data/auth_repository.dart';
import 'package:kaarigar_app/features/auth/providers/auth_provider.dart';
import 'package:kaarigar_app/features/customer/data/customer_repository.dart';
import 'package:kaarigar_app/features/customer/providers/customer_provider.dart';
import 'package:kaarigar_app/features/customer/screens/ai_diagnosis_screen.dart';
import 'package:kaarigar_app/features/voice_agent/models/voice_intent_model.dart';
import 'package:kaarigar_app/features/voice_agent/services/voice_service.dart';
import 'package:provider/provider.dart';
import 'widget_test.dart';

class _FakeVoiceService implements VoiceService {
  _FakeVoiceService({this.spokenWords = 'Mera AC kharab hai'});

  final String spokenWords;
  bool _listening = false;
  String? lastSpokenText;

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
    onResult(spokenWords, true);
    _listening = false;
    onDone?.call();
  }

  @override
  Future<void> stopListening() async {
    _listening = false;
  }

  @override
  Future<void> speak(String text, {required VoiceLocale locale}) async {
    lastSpokenText = text;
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

  Widget buildHarness({
    required MockClient client,
    required VoiceService voiceService,
    required CustomerProvider customerProvider,
    required CustomerRepository customerRepository,
    required LocaleProvider localeProvider,
  }) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<LocaleProvider>.value(value: localeProvider),
        Provider<VoiceService>.value(value: voiceService),
        Provider<CustomerRepository>.value(value: customerRepository),
        ChangeNotifierProvider<CustomerProvider>.value(value: customerProvider),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        home: const AiDiagnosisScreen(),
      ),
    );
  }

  testWidgets(
    'AI Diagnosis: voice input -> follow-up refinement -> structured guidance (no price box) -> search handoff',
    (tester) async {
      tester.view.physicalSize = const Size(430, 1800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      int callCount = 0;
      List<dynamic>? capturedAnswers;

      final mockClient = MockClient((req) async {
        if (req.url.path == '/ai/diagnose' && req.method == 'POST') {
          callCount++;
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          capturedAnswers = body['answers'] as List<dynamic>?;
          final hasAnswers =
              capturedAnswers != null && capturedAnswers!.isNotEmpty;

          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'issueTitle': 'Possible AC Cooling or Airflow Issue',
                'issueTitleEn': 'Possible AC Cooling or Airflow Issue',
                'issueTitleUr': 'اے سی کی کولنگ یا ہوا کا ممکنہ مسئلہ',
                'explanation':
                    'Reduced AC cooling is often caused by clogged filters or low refrigerant.',
                'summaryEn':
                    'Reduced AC cooling is often caused by clogged filters or low refrigerant.',
                'summaryUr': 'اے سی ٹھنڈا نہ کرنے کی عام وجہ گندے فلٹر یا گیس کی کمی ہے۔',
                'urduBrief': 'اے سی ٹھنڈا نہ کرنے کی عام وجہ گندے فلٹر یا گیس کی کمی ہے۔',
                'confidence': 0.82,
                'category': 'ac',
                'urgencySuggestion': 'today',
                'priceMin': 1500,
                'priceMax': 3000,
                'currency': 'PKR',
                'source': 'fallback',
                'usedFallback': true,
                'fallbackNoticeEn':
                    'Generated using Kaarigar rule-based troubleshooting fallback (no live AI API key configured on the server).',
                'fallbackNoticeUr':
                    'یہ رہنمائی رول بیسڈ سسٹم سے تیار کی گئی ہے۔',
                'possibleCausesEn': [
                  'Dust-clogged indoor mesh filters restricting airflow',
                  'Low refrigerant gas or a slow pipe leak',
                ],
                'possibleCausesUr': ['گندے فلٹر', 'گیس کی کمی'],
                'safeBasicChecksEn': [
                  'Confirm the remote is set to Cool mode at 24°C.',
                  'Check if indoor mesh filters are dusty and rinse only after unplugging.',
                ],
                'safeBasicChecksUr': ['ریموٹ کول موڈ پر سیٹ کریں۔'],
                'professionalTasksEn': [
                  'Testing refrigerant pressure and repairing gas leaks',
                  'Inspecting compressor capacitors and PCB',
                ],
                'professionalTasksUr': ['گیس پریشر اور کمپریسر کی جانچ'],
                'requiresProfessionalInspection': true,
                'needsFollowUp': !hasAnswers,
                'followUpQuestions': hasAnswers
                    ? []
                    : [
                        {
                          'questionEn':
                              'Is the AC blowing warm air, leaking water, or not turning on?',
                          'questionUr': 'کیا اے سی گرم ہوا دے رہا ہے یا پانی ٹپک رہا ہے؟',
                          'quickAnswersEn': ['Warm air / not cooling', 'Water dripping'],
                          'quickAnswersUr': ['گرم ہوا آ رہی ہے', 'پانی ٹپک رہا ہے'],
                        },
                      ],
                'safetyAlert': {
                  'isDangerous': false,
                  'level': 'none',
                  'immediateStepsEn': [],
                  'immediateStepsUr': [],
                  'emergencyNumbers': [],
                },
                'disclaimerEn':
                    'Preliminary AI guidance only — this is not a guaranteed diagnosis.',
                'disclaimerUr': 'یہ صرف ابتدائی رہنمائی ہے۔',
              },
            }),
            200,
            headers: utf8Json,
          );
        }

        if (req.url.path == '/workers') {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'workers': [],
                'pagination': {'page': 1, 'total': 0, 'hasMore': false},
              },
            }),
            200,
            headers: utf8Json,
          );
        }

        return http.Response(
          jsonEncode({'success': false, 'message': 'Not mocked'}),
          404,
          headers: utf8Json,
        );
      });

      final storage = InMemorySecureStorage();
      await storage.saveToken('customer-jwt');
      final apiClient = ApiClient(storage: storage, httpClient: mockClient);
      final repo = CustomerRepository(apiClient);
      final provider = CustomerProvider(repository: repo);
      final localeProvider = LocaleProvider();
      final voice = _FakeVoiceService(spokenWords: 'Mera AC kharab hai');

      await tester.pumpWidget(
        buildHarness(
          client: mockClient,
          voiceService: voice,
          customerProvider: provider,
          customerRepository: repo,
          localeProvider: localeProvider,
        ),
      );
      await tester.pumpAndSettle();

      // 1. Tap live mic button -> populates problem text field via VoiceService
      await tester.tap(find.byKey(const ValueKey('diagnosis_live_mic_btn')));
      await tester.pumpAndSettle();
      expect(find.text('Mera AC kharab hai'), findsOneWidget);

      // 2. Analyze -> renders honest fallback banner + follow-up card + structured cards
      await tester.tap(find.byKey(const ValueKey('diagnosis_analyze_btn')));
      await tester.pumpAndSettle();

      expect(callCount, 1);
      expect(find.byKey(const ValueKey('diagnosis_fallback_banner')), findsOneWidget);
      expect(find.byKey(const ValueKey('diagnosis_followup_card')), findsOneWidget);
      expect(find.byKey(const ValueKey('diagnosis_emergency_card')), findsNothing);
      // Verify Fair Price / Estimated Cost box is NOT shown in this phase
      expect(find.text('Estimated Cost'), findsNothing);
      expect(find.textContaining('PKR 1,500'), findsNothing);

      final scrollable = find.byType(Scrollable).first;
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('diagnosis_causes_card')),
        300,
        scrollable: scrollable,
      );
      expect(find.byKey(const ValueKey('diagnosis_causes_card')), findsOneWidget);

      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('diagnosis_safe_checks_card')),
        300,
        scrollable: scrollable,
      );
      expect(find.byKey(const ValueKey('diagnosis_safe_checks_card')), findsOneWidget);

      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('diagnosis_pro_tasks_card')),
        300,
        scrollable: scrollable,
      );
      expect(find.byKey(const ValueKey('diagnosis_pro_tasks_card')), findsOneWidget);

      // 3. Scroll back up to follow-up card and submit follow-up answer -> calls /ai/diagnose with answers[]
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('diagnosis_followup_card')),
        -300,
        scrollable: scrollable,
      );
      await tester.ensureVisible(
        find.byKey(const ValueKey('diagnosis_followup_submit')),
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('diagnosis_followup_input')),
        'Blowing warm air only',
      );
      await tester.tap(find.byKey(const ValueKey('diagnosis_followup_submit')));
      await tester.pumpAndSettle();

      expect(callCount, 2);
      expect(capturedAnswers, contains('Blowing warm air only'));
      expect(find.byKey(const ValueKey('diagnosis_followup_card')), findsNothing);

      // 4. Scroll to "Find Recommended AC Technicians" -> updates CustomerProvider filters & activeDiagnosis
      final findBtn = find.byKey(const ValueKey('diagnosis_find_workers_btn'));
      await tester.scrollUntilVisible(findBtn, 300, scrollable: scrollable);
      await tester.ensureVisible(findBtn);
      await tester.pumpAndSettle();
      await tester.tap(findBtn);
      await tester.pumpAndSettle();

      expect(provider.activeDiagnosis?.category, ServiceCategory.ac);
      expect(provider.filters.category, ServiceCategory.ac);
      expect(provider.filters.verifiedOnly, isTrue);
    },
  );

  testWidgets(
    'AI Diagnosis: dangerous gas leak displays emergency safety card and hides DIY basic checks',
    (tester) async {
      tester.view.physicalSize = const Size(430, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final mockClient = MockClient((req) async {
        if (req.url.path == '/ai/diagnose' && req.method == 'POST') {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'issueTitle': 'EMERGENCY: Possible Gas Leak Detected',
                'issueTitleEn': 'EMERGENCY: Possible Gas Leak Detected',
                'issueTitleUr': 'ہنگامی انتباہ: گیس لیکج کا خطرہ',
                'explanation':
                    'A gas leak can cause fire or explosion. Evacuate immediately.',
                'summaryEn':
                    'A gas leak can cause fire or explosion. Evacuate immediately.',
                'summaryUr': 'گیس لیکج سے آگ کا خطرہ ہے۔ فوراً باہر نکلیں۔',
                'urduBrief': 'گیس لیکج سے آگ کا خطرہ ہے۔ فوراً باہر نکلیں۔',
                'confidence': 0.92,
                'category': 'plumber',
                'urgencySuggestion': 'now',
                'priceMin': 700,
                'priceMax': 1500,
                'currency': 'PKR',
                'source': 'fallback',
                'usedFallback': true,
                'possibleCausesEn': ['Loose gas pipe joint or faulty regulator'],
                'possibleCausesUr': ['گیس پائپ کا جوڑ ڈھیلا ہونا'],
                'safeBasicChecksEn': [],
                'safeBasicChecksUr': [],
                'professionalTasksEn': ['Certified gas line pressure inspection'],
                'professionalTasksUr': ['مستند کاریگر سے گیس لائن چیک کروانا'],
                'requiresProfessionalInspection': true,
                'needsFollowUp': false,
                'followUpQuestions': [],
                'safetyAlert': {
                  'isDangerous': true,
                  'level': 'emergency',
                  'hazardType': 'gas_leak',
                  'titleEn': 'EMERGENCY: Possible Gas Leak Detected',
                  'titleUr': 'ہنگامی انتباہ: گیس لیکج کا خطرہ',
                  'warningEn':
                      'Move everyone away from the area immediately and do NOT flip switches.',
                  'warningUr': 'فوراً باہر نکل جائیں اور بٹن نہ چلائیں۔',
                  'immediateStepsEn': [
                    'Move everyone out to fresh air immediately.',
                    'Call Rescue 1122 or SNGPL Gas Emergency 1199.',
                  ],
                  'immediateStepsUr': ['فوراً باہر نکلیں۔'],
                  'emergencyNumbers': ['1122 (Rescue)', '1199 (SNGPL Gas Emergency)'],
                },
                'disclaimerEn': 'Preliminary AI guidance only.',
                'disclaimerUr': 'یہ صرف ابتدائی رہنمائی ہے۔',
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
      final repo = CustomerRepository(apiClient);
      final provider = CustomerProvider(repository: repo);
      final localeProvider = LocaleProvider();
      final voice = _FakeVoiceService();

      await tester.pumpWidget(
        buildHarness(
          client: mockClient,
          voiceService: voice,
          customerProvider: provider,
          customerRepository: repo,
          localeProvider: localeProvider,
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const ValueKey('diagnosis_problem_input')),
        'Gas ki boo aa rahi hai kitchen mein',
      );
      await tester.tap(find.byKey(const ValueKey('diagnosis_analyze_btn')));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('diagnosis_emergency_card')), findsOneWidget);
      expect(find.text('1122 (Rescue)'), findsOneWidget);
      expect(find.text('1199 (SNGPL Gas Emergency)'), findsOneWidget);
      expect(find.byKey(const ValueKey('diagnosis_safe_checks_card')), findsNothing);
    },
  );

  testWidgets(
    'AI Diagnosis Vision: renders detected object, visible issue, and trade for a relevant image',
    (tester) async {
      tester.view.physicalSize = const Size(430, 1800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final mockClient = MockClient((req) async {
        if (req.url.path == '/ai/diagnose' && req.method == 'POST') {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'detectedObject': 'Under-sink PVC water pipe',
                'visibleIssue': 'Water droplets visible around the elbow joint',
                'confidence': 0.88,
                'confidenceLevel': 'high',
                'suggestedServiceCategory': 'plumber',
                'clarificationNeeded': null,
                'visionStatus': 'relevant',
                'imageAnalyzed': true,
                'issueTitle': 'Possible Under-Sink Pipe Leak',
                'issueTitleEn': 'Possible Under-Sink Pipe Leak',
                'issueTitleUr': 'پائپ جوائنٹ سے ممکنہ لیکج',
                'explanation': 'Visible moisture around the pipe elbow joint.',
                'summaryEn': 'Visible moisture around the pipe elbow joint.',
                'summaryUr': 'پائپ کے جوڑ پر پانی نظر آ رہا ہے۔',
                'urduBrief': 'پائپ کے جوڑ پر پانی نظر آ رہا ہے۔',
                'category': 'plumber',
                'urgencySuggestion': 'today',
                'priceMin': 900,
                'priceMax': 1800,
                'source': 'gemini_vision',
                'usedFallback': false,
                'possibleCausesEn': ['Loose threaded fitting'],
                'safeBasicChecksEn': ['Place a bucket underneath'],
                'professionalTasksEn': ['Replace worn gasket and re-seal joint'],
                'safetyAlert': {'isDangerous': false, 'level': 'none'},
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
      final repo = CustomerRepository(apiClient);
      final provider = CustomerProvider(repository: repo);

      await tester.pumpWidget(
        buildHarness(
          client: mockClient,
          voiceService: _FakeVoiceService(),
          customerProvider: provider,
          customerRepository: repo,
          localeProvider: LocaleProvider(),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const ValueKey('diagnosis_problem_input')),
        'Pipe leaking',
      );
      await tester.tap(find.byKey(const ValueKey('diagnosis_analyze_btn')));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('diagnosis_vision_card')), findsOneWidget);
      expect(find.textContaining('Under-sink PVC water pipe'), findsOneWidget);
      expect(
        find.textContaining('Water droplets visible around the elbow joint'),
        findsOneWidget,
      );
      expect(find.text('High confidence'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('diagnosis_find_workers_btn')),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.byKey(const ValueKey('diagnosis_find_workers_btn')), findsOneWidget);
    },
  );

  testWidgets(
    'AI Diagnosis Vision: unrelated image (laptop) asks for relevant photo and hides worker booking CTA',
    (tester) async {
      tester.view.physicalSize = const Size(430, 1800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final mockClient = MockClient((req) async {
        if (req.url.path == '/ai/diagnose' && req.method == 'POST') {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'detectedObject': 'Laptop',
                'visibleIssue': null,
                'confidence': 0.92,
                'confidenceLevel': 'high',
                'suggestedServiceCategory': null,
                'clarificationNeeded':
                    'This photo shows a laptop, which is outside Kaarigar home-service trades. Please upload a relevant photo.',
                'clarificationNeededEn':
                    'This photo shows a laptop, which is outside Kaarigar home-service trades. Please upload a relevant photo.',
                'visionStatus': 'unrelated',
                'imageAnalyzed': true,
                'issueTitle': 'Not a Home-Service Issue (Laptop)',
                'issueTitleEn': 'Not a Home-Service Issue (Laptop)',
                'explanation': 'A laptop was detected in this photo.',
                'summaryEn': 'A laptop was detected in this photo.',
                'urduBrief': 'تصویر میں لیپ ٹاپ نظر آ رہا ہے۔',
                'category': null,
                'urgencySuggestion': 'scheduled',
                'priceMin': 0,
                'priceMax': 0,
                'source': 'gemini_vision',
                'usedFallback': false,
                'possibleCausesEn': [],
                'safeBasicChecksEn': [],
                'professionalTasksEn': [],
                'safetyAlert': {'isDangerous': false, 'level': 'none'},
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
      final repo = CustomerRepository(apiClient);
      final provider = CustomerProvider(repository: repo);

      await tester.pumpWidget(
        buildHarness(
          client: mockClient,
          voiceService: _FakeVoiceService(),
          customerProvider: provider,
          customerRepository: repo,
          localeProvider: LocaleProvider(),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const ValueKey('diagnosis_problem_input')),
        'Check this photo',
      );
      await tester.tap(find.byKey(const ValueKey('diagnosis_analyze_btn')));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('diagnosis_vision_card')), findsOneWidget);
      expect(find.textContaining('Detected Object: Laptop'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('diagnosis_vision_clarification')),
        findsOneWidget,
      );
      expect(find.text('Upload Clearer Photo'), findsOneWidget);
      // Must NOT push customer to book a worker or estimate price for an unrelated laptop photo
      expect(find.byKey(const ValueKey('diagnosis_find_workers_btn')), findsNothing);
      expect(find.byKey(const ValueKey('price_estimate_request_card')), findsNothing);
    },
  );

  test(
    'CustomerRepository.diagnoseProblem multipart image upload attaches Bearer token (storage & Web AuthProvider fallback) and omits it for guests',
    () async {
      final capturedAuthHeaders = <String?>[];
      final capturedLangHeaders = <String?>[];
      final mockClient = MockClient((req) async {
        capturedAuthHeaders.add(req.headers['Authorization']);
        capturedLangHeaders.add(req.headers['Accept-Language']);
        if (req.headers['Authorization'] != 'Bearer customer-web-jwt') {
          return http.Response(
            jsonEncode({
              'success': false,
              'message': 'Authentication required. Please provide a Bearer token.',
            }),
            401,
            headers: utf8Json,
          );
        }
        return http.Response(
          jsonEncode({
            'success': true,
            'data': {
              'detectedObject': 'Split AC unit',
              'visibleIssue': 'Ice build-up on indoor coils',
              'confidence': 0.86,
              'confidenceLevel': 'high',
              'suggestedServiceCategory': 'ac',
              'visionStatus': 'relevant',
              'imageAnalyzed': true,
              'issueTitle': 'AC Coil Icing',
              'explanation': 'Visible frost on AC indoor coil.',
              'urduBrief': 'اے سی پر برف جم رہی ہے۔',
              'category': 'ac',
              'urgencySuggestion': 'today',
              'priceMin': 1500,
              'priceMax': 3000,
              'source': 'gemini_vision',
            },
          }),
          200,
          headers: utf8Json,
        );
      });

      final sampleBytes = Uint8List.fromList([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]);

      // 1. Token present in SecureStorage -> attached to multipart POST /ai/diagnose
      final storage = InMemorySecureStorage();
      await storage.saveToken('customer-web-jwt');
      final apiClient = ApiClient(storage: storage, httpClient: mockClient);
      apiClient.setLanguageGetter(() => 'en');
      final repo = CustomerRepository(apiClient);

      final result1 = await repo.diagnoseProblem(
        photos: [(bytes: sampleBytes, fileName: 'ac.png')],
      );
      expect(result1.detectedObject, 'Split AC unit');
      expect(capturedAuthHeaders.last, 'Bearer customer-web-jwt');
      expect(capturedLangHeaders.last, 'en');

      // 2. Simulates Flutter Web where storage.readToken() returns null,
      //    while live AuthProvider.token still holds the valid session JWT
      final emptyWebStorage = _AlwaysNullTokenStorage();
      final webApiClient = ApiClient(storage: emptyWebStorage, httpClient: mockClient);
      webApiClient.setTokenGetter(() => 'customer-web-jwt');
      final webRepo = CustomerRepository(webApiClient);

      final result2 = await webRepo.diagnoseProblem(
        photos: [(bytes: sampleBytes, fileName: 'ac.png')],
      );
      expect(result2.suggestedServiceCategory, ServiceCategory.ac);
      expect(capturedAuthHeaders.last, 'Bearer customer-web-jwt');

      // 3. Guest user (no token in storage or AuthProvider) -> no Bearer header, blocked with 401
      final guestApiClient = ApiClient(
        storage: _AlwaysNullTokenStorage(),
        httpClient: mockClient,
      );
      guestApiClient.setTokenGetter(() => null);
      final guestRepo = CustomerRepository(guestApiClient);

      await expectLater(
        () => guestRepo.diagnoseProblem(
          photos: [(bytes: sampleBytes, fileName: 'ac.png')],
        ),
        throwsA(
          isA<ApiException>()
              .having((e) => e.isUnauthorized, 'isUnauthorized', isTrue)
              .having(
                (e) => e.message,
                'message',
                contains('Authentication required'),
              ),
        ),
      );
      expect(capturedAuthHeaders.last, isNull);
    },
  );

  testWidgets(
    'AI Diagnosis: guest user is blocked with Sign In prompt and expired 401 triggers Sign In prompt',
    (tester) async {
      tester.view.physicalSize = const Size(430, 1800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      int serverCalls = 0;
      final mockClient = MockClient((req) async {
        serverCalls++;
        return http.Response(
          jsonEncode({
            'success': false,
            'message': 'Token expired. Please log in again.',
          }),
          401,
          headers: utf8Json,
        );
      });

      // Case A: Guest user (unauthenticated AuthProvider) -> blocked before hitting API
      final guestStorage = InMemorySecureStorage();
      final guestApi = ApiClient(storage: guestStorage, httpClient: mockClient);
      final guestAuth = AuthProvider(
        repository: AuthRepository(guestApi),
        storage: guestStorage,
      );
      final guestRepo = CustomerRepository(guestApi);
      final guestProvider = CustomerProvider(repository: guestRepo);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<LocaleProvider>.value(value: LocaleProvider()),
            ChangeNotifierProvider<AuthProvider>.value(value: guestAuth),
            Provider<VoiceService>.value(value: _FakeVoiceService()),
            Provider<CustomerRepository>.value(value: guestRepo),
            ChangeNotifierProvider<CustomerProvider>.value(value: guestProvider),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: const AiDiagnosisScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const ValueKey('diagnosis_problem_input')),
        'AC issue',
      );
      await tester.tap(find.byKey(const ValueKey('diagnosis_analyze_btn')));
      await tester.pumpAndSettle();

      expect(serverCalls, 0, reason: 'Guest should be prompted to sign in before calling API');
      expect(find.byKey(const ValueKey('diagnosis_gate_sign_in_btn')), findsOneWidget);

      // Dismiss bottom sheet -> inline Sign In button is shown in error card
      await tester.tap(find.byKey(const ValueKey('diagnosis_gate_cancel_btn')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('diagnosis_sign_in_btn')), findsOneWidget);

      // Case B: Expired token (401 from server) -> triggers onUnauthorized + session expired prompt
      bool unauthorizedCalled = false;
      final expiredStorage = InMemorySecureStorage();
      await expiredStorage.saveToken('expired-jwt');
      final expiredApi = ApiClient(
        storage: expiredStorage,
        httpClient: mockClient,
        onUnauthorized: () => unauthorizedCalled = true,
      );
      final expiredRepo = CustomerRepository(expiredApi);
      final expiredProvider = CustomerProvider(repository: expiredRepo);

      await tester.pumpWidget(
        buildHarness(
          client: mockClient,
          voiceService: _FakeVoiceService(),
          customerProvider: expiredProvider,
          customerRepository: expiredRepo,
          localeProvider: LocaleProvider(),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const ValueKey('diagnosis_problem_input')),
        'AC issue',
      );
      await tester.tap(find.byKey(const ValueKey('diagnosis_analyze_btn')));
      await tester.pumpAndSettle();

      expect(serverCalls, 1);
      expect(unauthorizedCalled, isTrue);
      expect(find.byKey(const ValueKey('diagnosis_gate_sign_in_btn')), findsOneWidget);
    },
  );
}

class _AlwaysNullTokenStorage extends SecureStorageService {
  @override
  Future<String?> readToken() async => null;

  @override
  Future<void> saveToken(String token) async {}

  @override
  Future<void> deleteToken() async {}

  @override
  Future<void> clearAuth() async {}
}
