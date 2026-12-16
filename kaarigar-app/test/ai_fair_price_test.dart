import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kaarigar_app/core/constants/app_constants.dart';
import 'package:kaarigar_app/core/localization/locale_provider.dart';
import 'package:kaarigar_app/core/network/api_client.dart';
import 'package:kaarigar_app/core/theme/app_theme.dart';
import 'package:kaarigar_app/features/bookings/data/booking_repository.dart';
import 'package:kaarigar_app/features/bookings/providers/booking_provider.dart';
import 'package:kaarigar_app/features/customer/data/customer_repository.dart';
import 'package:kaarigar_app/features/customer/models/public_worker_model.dart';
import 'package:kaarigar_app/features/customer/providers/customer_provider.dart';
import 'package:kaarigar_app/features/customer/screens/ai_diagnosis_screen.dart';
import 'package:kaarigar_app/features/customer/screens/booking_form_screen.dart';
import 'package:kaarigar_app/features/customer/widgets/estimated_price_card.dart';
import 'package:kaarigar_app/features/voice_agent/models/voice_intent_model.dart';
import 'package:kaarigar_app/features/voice_agent/services/voice_service.dart';
import 'package:provider/provider.dart';
import 'widget_test.dart';

class _NoopVoiceService implements VoiceService {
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

  testWidgets(
    'Fair Price Estimation: Diagnosis -> Request Estimate -> Follow-up refinement -> PKR breakdown & handoff',
    (tester) async {
      tester.view.physicalSize = const Size(430, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      int estimateCalls = 0;
      String? capturedArea;

      final mockClient = MockClient((req) async {
        if (req.url.path == '/ai/diagnose' && req.method == 'POST') {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'issueTitle': 'Possible AC Cooling or Airflow Issue',
                'issueTitleEn': 'Possible AC Cooling or Airflow Issue',
                'issueTitleUr': 'اے سی کولنگ کا ممکنہ مسئلہ',
                'explanation': 'Dirty filter or low refrigerant gas.',
                'summaryEn': 'Dirty filter or low refrigerant gas.',
                'summaryUr': 'گندے فلٹر یا گیس کی کمی۔',
                'urduBrief': 'گندے فلٹر یا گیس کی کمی۔',
                'confidence': 0.84,
                'category': 'ac',
                'urgencySuggestion': 'today',
                'priceMin': 1500,
                'priceMax': 3000,
                'currency': 'PKR',
                'source': 'fallback',
                'usedFallback': true,
                'possibleCausesEn': ['Low refrigerant gas'],
                'possibleCausesUr': ['گیس کی کمی'],
                'safeBasicChecksEn': ['Check remote Cool mode'],
                'safeBasicChecksUr': ['ریموٹ چیک کریں'],
                'professionalTasksEn': ['Check refrigerant pressure'],
                'professionalTasksUr': ['گیس پریشر چیک کریں'],
                'requiresProfessionalInspection': true,
                'needsFollowUp': false,
                'followUpQuestions': [],
                'safetyAlert': {'isDangerous': false, 'level': 'none'},
                'disclaimerEn': 'Preliminary guidance only.',
                'disclaimerUr': 'ابتدائی رہنمائی۔',
              },
            }),
            200,
            headers: utf8Json,
          );
        }

        if (req.url.path == '/ai/estimate-price' && req.method == 'POST') {
          estimateCalls++;
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          capturedArea = body['area']?.toString();
          final hasArea = capturedArea != null && capturedArea!.isNotEmpty;

          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'canEstimate': true,
                'currency': 'PKR',
                'category': 'ac',
                'city': body['city'] ?? 'Islamabad',
                'area': hasArea ? capturedArea : null,
                'complexity': 'standard',
                'minPrice': hasArea ? 2900 : 2800,
                'maxPrice': hasArea ? 5400 : 5200,
                'expectedRangeLabel':
                    hasArea ? 'PKR 2,900 – 5,400' : 'PKR 2,800 – 5,200',
                'laborCost': {
                  'min': 1700,
                  'max': 2600,
                  'noteEn': 'Anchored to 2 Kaarigar AC technician rates.',
                  'noteUr': '2 اے سی ٹیکنیشن ریٹس کے مطابق۔',
                },
                'materialCost': {
                  'min': 1200,
                  'max': 2800,
                  'noteEn': 'Possible refrigerant gas refill or capacitor.',
                  'noteUr': 'ممکنہ اے سی گیس یا کیپیسٹر۔',
                },
                'confidenceLevel': hasArea ? 'high' : 'medium',
                'reliabilityNoticeEn':
                    'Calculated from 2 Kaarigar AC technician rates and 14 completed bookings.',
                'reliabilityNoticeUr': '2 ٹیکنیشن ریٹس اور 14 مکمل آرڈرز پر مبنی۔',
                'dataSummary': {
                  'dataSource': 'database_history_and_worker_rates',
                  'workerRateCount': 2,
                  'areaWorkerCount': hasArea ? 1 : 0,
                  'completedBookingCount': 14,
                  'usesConfigurableBaseline': false,
                },
                'assumptionsEn': ['Estimated for a standard AC technician job.'],
                'assumptionsUr': ['عام اے سی کام کا اندازہ۔'],
                'priceFactorsEn': ['Exact spare part brand or tonnage'],
                'priceFactorsUr': ['پرزوں کا برانڈ'],
                'needsFollowUp': !hasArea,
                'followUpQuestions': hasArea
                    ? []
                    : [
                        {
                          'field': 'area',
                          'questionEn': 'Which city and area are you in?',
                          'questionUr': 'آپ کس علاقے میں ہیں؟',
                          'quickAnswersEn': ['G-10, Islamabad', 'Bahria Town'],
                          'quickAnswersUr': ['G-10 اسلام آباد', 'بحریہ ٹاؤن'],
                        },
                      ],
                'disclaimerEn':
                    'Preliminary estimate only — not a confirmed worker quotation.',
                'disclaimerUr': 'یہ صرف ابتدائی اندازہ ہے۔',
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

        return http.Response('{}', 404, headers: utf8Json);
      });

      final storage = InMemorySecureStorage();
      await storage.saveToken('customer-jwt');
      final apiClient = ApiClient(storage: storage, httpClient: mockClient);
      final repo = CustomerRepository(apiClient);
      final provider = CustomerProvider(repository: repo);
      final localeProvider = LocaleProvider();

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<LocaleProvider>.value(value: localeProvider),
            Provider<VoiceService>.value(value: _NoopVoiceService()),
            Provider<CustomerRepository>.value(value: repo),
            ChangeNotifierProvider<CustomerProvider>.value(value: provider),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: const AiDiagnosisScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 1. Run AI Diagnosis first
      final scrollable = find.byType(Scrollable).first;
      await tester.enterText(
        find.byKey(const ValueKey('diagnosis_problem_input')),
        'AC cooling nahi kar raha gas check karwani hai',
      );
      final analyzeBtn = find.byKey(const ValueKey('diagnosis_analyze_btn'));
      await tester.scrollUntilVisible(analyzeBtn, 250, scrollable: scrollable);
      await tester.ensureVisible(analyzeBtn);
      await tester.pumpAndSettle();
      await tester.tap(analyzeBtn);
      await tester.pumpAndSettle();

      // 2. Scroll to Fair Price Estimation button and request estimate
      final estBtn = find.byKey(const ValueKey('price_estimate_btn'));
      await tester.scrollUntilVisible(estBtn, 300, scrollable: scrollable);
      await tester.ensureVisible(estBtn);
      await tester.pumpAndSettle();
      await tester.tap(estBtn);
      await tester.pumpAndSettle();

      expect(estimateCalls, 1);

      // 3. Verify result card, PKR range, labor & material breakdown, disclaimer, and follow-up box
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('price_estimate_result_card')),
        300,
        scrollable: scrollable,
      );
      expect(find.text('PKR 2,800 – 5,200'), findsOneWidget);
      expect(find.byKey(const ValueKey('price_labor_breakdown')), findsOneWidget);
      expect(find.byKey(const ValueKey('price_material_breakdown')), findsOneWidget);
      expect(find.byKey(const ValueKey('price_reliability_notice')), findsOneWidget);

      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('price_followup_box')),
        250,
        scrollable: scrollable,
      );
      await tester.ensureVisible(find.byKey(const ValueKey('price_followup_submit')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('price_followup_input')),
        'G-10, Islamabad',
      );
      await tester.tap(find.byKey(const ValueKey('price_followup_submit')));
      await tester.pumpAndSettle();

      expect(estimateCalls, 2);
      expect(capturedArea, 'G-10, Islamabad');
      expect(find.text('PKR 2,900 – 5,400'), findsOneWidget);
      expect(find.byKey(const ValueKey('price_followup_box')), findsNothing);

      // 4. Continue to worker search -> stores activePriceEstimate on CustomerProvider
      final findBtn = find.byKey(const ValueKey('diagnosis_find_workers_btn'));
      await tester.scrollUntilVisible(findBtn, 300, scrollable: scrollable);
      await tester.ensureVisible(findBtn);
      await tester.pumpAndSettle();
      await tester.tap(findBtn);
      await tester.pumpAndSettle();

      expect(provider.activePriceEstimate?.minPrice, 2900);
      expect(provider.activePriceEstimate?.maxPrice, 5400);
    },
  );

  testWidgets(
    'EstimatedPriceCard handles Error+Retry, Insufficient Data, and BookingForm shows read-only reference without auto-setting agreedPrice',
    (tester) async {
      bool retried = false;
      final loc = LocaleProvider();

      // 1. Error + Retry state
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: EstimatedPriceCard(
              localeProvider: loc,
              error: 'Server unavailable',
              onRetry: () => retried = true,
            ),
          ),
        ),
      );
      await tester.tap(find.byKey(const ValueKey('price_estimate_retry_btn')));
      expect(retried, isTrue);

      // 2. Insufficient info state (canEstimate == false)
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: SingleChildScrollView(
              child: EstimatedPriceCard(
                localeProvider: loc,
                estimate: const FairPriceEstimateModel(
                  canEstimate: false,
                  currency: 'PKR',
                  category: ServiceCategory.plumber,
                  reliabilityNoticeEn:
                      'Not enough job details yet to produce a reliable PKR estimate.',
                ),
              ),
            ),
          ),
        ),
      );
      expect(
        find.byKey(const ValueKey('price_estimate_insufficient_box')),
        findsOneWidget,
      );

      // 3. BookingFormScreen shows read-only preliminary reference banner & never sends agreedPrice
      Map<String, dynamic>? capturedBookingPayload;
      final mockClient = MockClient((req) async {
        if (req.url.path == '/bookings' && req.method == 'POST') {
          capturedBookingPayload = jsonDecode(req.body) as Map<String, dynamic>;
          return http.Response(
            jsonEncode({'success': false, 'message': 'Stop after payload check'}),
            400,
            headers: utf8Json,
          );
        }
        return http.Response('{}', 404, headers: utf8Json);
      });

      final storage = InMemorySecureStorage();
      await storage.saveToken('customer-jwt');
      final apiClient = ApiClient(storage: storage, httpClient: mockClient);
      final custRepo = CustomerRepository(apiClient);
      final custProvider = CustomerProvider(repository: custRepo);
      custProvider.setActivePriceEstimate(
        const FairPriceEstimateModel(
          canEstimate: true,
          currency: 'PKR',
          category: ServiceCategory.ac,
          minPrice: 2900,
          maxPrice: 5400,
          expectedRangeLabel: 'PKR 2,900 – 5,400',
        ),
      );
      final bookingProvider = BookingProvider(
        repository: BookingRepository(apiClient),
      );

      const worker = PublicWorkerModel(
        id: 'w-ac-1',
        userId: 'u-ac-1',
        name: 'Bilal AC Tech',
        phone: '03001234567',
        category: ServiceCategory.ac,
        skills: ['AC Repair'],
        rate: 1500,
        area: 'G-10',
        bio: 'Verified AC specialist',
        isVerified: true,
        avgRating: 4.8,
        reviewCount: 12,
      );

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<LocaleProvider>.value(value: loc),
            ChangeNotifierProvider<CustomerProvider>.value(value: custProvider),
            ChangeNotifierProvider<BookingProvider>.value(value: bookingProvider),
          ],
          child: const MaterialApp(
            home: BookingFormScreen(workerId: 'w-ac-1', initialWorker: worker),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('booking_price_estimate_ref')), findsOneWidget);
      expect(find.textContaining('PKR 2,900 – 5,400'), findsOneWidget);
      expect(find.textContaining('Reference only'), findsOneWidget);
      expect(capturedBookingPayload?.containsKey('agreedPrice') ?? false, isFalse);
    },
  );
}
