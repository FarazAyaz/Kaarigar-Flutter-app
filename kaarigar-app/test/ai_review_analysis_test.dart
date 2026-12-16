import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kaarigar_app/core/localization/locale_provider.dart';
import 'package:kaarigar_app/core/network/api_client.dart';
import 'package:kaarigar_app/core/theme/app_theme.dart';
import 'package:kaarigar_app/features/admin/data/admin_repository.dart';
import 'package:kaarigar_app/features/admin/providers/admin_provider.dart';
import 'package:kaarigar_app/features/admin/widgets/admin_flags_tab.dart';
import 'package:kaarigar_app/features/feedback/data/feedback_repository.dart';
import 'package:kaarigar_app/features/feedback/models/review_analysis_model.dart';
import 'package:kaarigar_app/features/feedback/providers/feedback_provider.dart';
import 'package:kaarigar_app/features/feedback/widgets/worker_feedback_insights_card.dart';
import 'package:provider/provider.dart';
import 'widget_test.dart';

void main() {
  GoogleFonts.config.allowRuntimeFetching = false;

  group('WorkerFeedbackInsightsCard', () {
    testWidgets('shows loading shimmer and retryable error state cleanly', (
      tester,
    ) async {
      var retried = false;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: const Scaffold(
            body: WorkerFeedbackInsightsCard(
              insights: null,
              isLoading: true,
              error: null,
              isOffline: false,
              onRetry: _noop,
            ),
          ),
        ),
      );
      expect(find.text('Feedback Insights'), findsOneWidget);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: WorkerFeedbackInsightsCard(
              insights: null,
              isLoading: false,
              error: 'Server error occurred.',
              isOffline: false,
              onRetry: () => retried = true,
            ),
          ),
        ),
      );

      expect(find.text('Server error occurred.'), findsOneWidget);
      await tester.tap(find.text('Retry'));
      await tester.pump();
      expect(retried, isTrue);
    });

    testWidgets(
      'renders insufficient data notice and full insights in English and Urdu RTL',
      (tester) async {
        final lowData = WorkerReviewInsightsModel.fromJson({
          'totalReviews': 1,
          'averageRating': 5.0,
          'hasSufficientData': false,
          'minimumReviewsRequired': 3,
          'insufficientDataMessageEn':
              'Only 1 review found. At least 3 real reviews are needed before reliable trends are shown.',
          'insufficientDataMessageUr':
              'ابھی صرف 1 آراء موجود ہیں۔ کم از کم 3 حقیقی آراء درکار ہیں۔',
          'sentimentDistribution': {'positive': 1, 'neutral': 0, 'negative': 0},
          'praisedQualities': [],
          'commonComplaints': [],
          'improvementSuggestions': [],
          'summaryEn':
              'Only 1 review found. At least 3 real reviews are needed before reliable trends are shown.',
          'summaryUr': 'ابھی صرف 1 آراء موجود ہیں۔',
          'source': 'fallback',
          'usedFallback': true,
          'analysisModeNoticeEn': 'Rule-based bilingual analysis.',
          'analysisModeNoticeUr': 'قواعد پر مبنی تجزیہ۔',
        });

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.dark,
            home: Scaffold(
              body: WorkerFeedbackInsightsCard(
                insights: lowData,
                isLoading: false,
                error: null,
                isOffline: false,
                onRetry: _noop,
              ),
            ),
          ),
        );

        expect(find.textContaining('At least 3 real reviews'), findsOneWidget);

        final richData = WorkerReviewInsightsModel.fromJson({
          'totalReviews': 5,
          'averageRating': 4.2,
          'hasSufficientData': true,
          'minimumReviewsRequired': 3,
          'sentimentDistribution': {'positive': 3, 'neutral': 1, 'negative': 1},
          'praisedQualities': [
            {
              'key': 'work_quality',
              'labelEn': 'Work quality',
              'labelUr': 'کام کا معیار',
              'count': 3,
            },
          ],
          'commonComplaints': [
            {
              'key': 'punctuality',
              'labelEn': 'Punctuality',
              'labelUr': 'وقت کی پابندی',
              'count': 1,
            },
          ],
          'improvementSuggestions': [
            {
              'themeKey': 'punctuality',
              'en': 'Confirm arrival times clearly before leaving.',
              'ur': 'نکلنے سے پہلے آنے کا وقت واضح کریں۔',
            },
          ],
          'summaryEn': 'Your reviews show 3 positive, 1 neutral, and 1 negative.',
          'summaryUr': 'آپ کی آراء میں 3 مثبت، 1 غیر جانبدار اور 1 منفی ہیں۔',
          'source': 'fallback',
          'usedFallback': true,
          'analysisModeNoticeEn': 'Rule-based bilingual analysis.',
          'analysisModeNoticeUr': 'قواعد پر مبنی دو لسانی تجزیہ۔',
        });

        final localeProvider = LocaleProvider();
        localeProvider.setUrdu(true);

        await tester.pumpWidget(
          ChangeNotifierProvider<LocaleProvider>.value(
            value: localeProvider,
            child: MaterialApp(
              theme: AppTheme.light,
              home: Scaffold(
                body: SingleChildScrollView(
                  child: WorkerFeedbackInsightsCard(
                    insights: richData,
                    isLoading: false,
                    error: null,
                    isOffline: false,
                    onRetry: _noop,
                  ),
                ),
              ),
            ),
          ),
        );

        expect(find.text('آراء کا ذہین تجزیہ'), findsOneWidget);
        expect(find.text('کام کا معیار (3)'), findsOneWidget);
        expect(find.text('وقت کی پابندی (1)'), findsOneWidget);
        final dir = tester.widget<Directionality>(
          find.descendant(
            of: find.byType(WorkerFeedbackInsightsCard),
            matching: find.byType(Directionality),
          ),
        );
        expect(dir.textDirection, TextDirection.rtl);
      },
    );
  });

  group('AdminFlagsTab & Review Insights Provider Flow', () {
    testWidgets('loads marketplace insights, category breakdown, and retries on failure', (
      tester,
    ) async {
      var failInsights = true;
      const utf8Json = {'content-type': 'application/json; charset=utf-8'};
      final client = MockClient((request) async {
        if (request.url.path.endsWith('/admin/flags')) {
          return http.Response(
            jsonEncode({'success': true, 'data': {'flags': []}}),
            200,
            headers: utf8Json,
          );
        }
        if (request.url.path.endsWith('/admin/trust')) {
          return http.Response(
            jsonEncode({'success': true, 'data': null}),
            200,
            headers: utf8Json,
          );
        }
        if (request.url.path.endsWith('/ai/reviews/admin-insights')) {
          if (failInsights) {
            return http.Response(
              jsonEncode({'success': false, 'message': 'Insights failed'}),
              500,
              headers: utf8Json,
            );
          }
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'totalReviews': 6,
                'averageRating': 4.5,
                'hasSufficientData': true,
                'minimumReviewsRequired': 3,
                'sentimentDistribution': {
                  'positive': 4,
                  'neutral': 1,
                  'negative': 1,
                },
                'commonPositiveThemes': [
                  {
                    'key': 'professional_behavior',
                    'labelEn': 'Professional behavior',
                    'labelUr': 'پیشہ ورانہ رویہ',
                    'count': 4,
                  },
                ],
                'commonNegativeThemes': [
                  {
                    'key': 'pricing',
                    'labelEn': 'Pricing',
                    'labelUr': 'مناسب نرخ',
                    'count': 1,
                  },
                ],
                'frequentlyReportedIssues': [],
                'categoryInsights': [
                  {
                    'category': 'electrician',
                    'labelEn': 'Electrician',
                    'labelUr': 'الیکٹریشن',
                    'totalReviews': 4,
                    'averageRating': 4.8,
                    'hasSufficientData': true,
                    'sentimentDistribution': {
                      'positive': 4,
                      'neutral': 0,
                      'negative': 0,
                    },
                  },
                ],
                'summaryEn': 'Marketplace reviews show 4 positive, 1 neutral, and 1 negative.',
                'summaryUr': 'مارکیٹ پلیس میں 4 مثبت آراء ہیں۔',
                'source': 'fallback',
                'usedFallback': true,
                'analysisModeNoticeEn': 'Rule-based bilingual analysis.',
                'analysisModeNoticeUr': 'قواعد پر مبنی تجزیہ۔',
              },
            }),
            200,
            headers: utf8Json,
          );
        }
        return http.Response(jsonEncode({'success': true, 'data': {}}), 200, headers: utf8Json);
      });

      final storage = InMemorySecureStorage();
      await storage.saveToken('admin-token');
      final apiClient = ApiClient(
        baseUrl: 'http://localhost:5000',
        storage: storage,
        httpClient: client,
      );
      final adminProvider = AdminProvider(repository: AdminRepository(apiClient));

      await tester.pumpWidget(
        ChangeNotifierProvider<AdminProvider>.value(
          value: adminProvider,
          child: MaterialApp(
            theme: AppTheme.light,
            home: const Scaffold(body: AdminFlagsTab()),
          ),
        ),
      );

      await adminProvider.loadFlags();
      await tester.pumpAndSettle();

      expect(find.text('Marketplace Review Insights'), findsOneWidget);
      expect(find.text('Insights failed'), findsOneWidget);

      failInsights = false;
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();

      expect(find.text('Professional behavior (4)'), findsOneWidget);
      expect(find.text('Pricing (1)'), findsOneWidget);
      expect(find.text('Electrician'), findsOneWidget);
    });

    test('FeedbackProvider fetches worker feedback analysis and handles errors', () async {
      const utf8Json = {'content-type': 'application/json; charset=utf-8'};
      final client = MockClient((request) async {
        if (request.url.path.endsWith('/ai/reviews/worker-summary')) {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'totalReviews': 3,
                'averageRating': 4.7,
                'hasSufficientData': true,
                'minimumReviewsRequired': 3,
                'sentimentDistribution': {'positive': 3, 'neutral': 0, 'negative': 0},
                'praisedQualities': [],
                'commonComplaints': [],
                'improvementSuggestions': [],
                'summaryEn': 'Your reviews show 3 positive reviews.',
                'summaryUr': 'آپ کی آراء مثبت ہیں۔',
                'source': 'fallback',
                'usedFallback': true,
                'analysisModeNoticeEn': 'Rule-based',
                'analysisModeNoticeUr': 'قواعد پر مبنی',
              },
            }),
            200,
            headers: utf8Json,
          );
        }
        return http.Response('{}', 404, headers: utf8Json);
      });

      final storage = InMemorySecureStorage();
      await storage.saveToken('worker-token');
      final apiClient = ApiClient(
        baseUrl: 'http://localhost:5000',
        storage: storage,
        httpClient: client,
      );
      final provider = FeedbackProvider(repository: FeedbackRepository(apiClient));
      await provider.loadWorkerFeedbackAnalysis();

      expect(provider.workerInsightsError, isNull);
      expect(provider.workerReviewInsights?.totalReviews, 3);
      expect(provider.workerReviewInsights?.sentimentDistribution.positive, 3);
    });
  });
}

void _noop() {}
