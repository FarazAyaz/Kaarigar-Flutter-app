import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kaarigar_app/core/constants/app_constants.dart';
import 'package:kaarigar_app/core/localization/locale_provider.dart';
import 'package:kaarigar_app/core/network/api_client.dart';
import 'package:kaarigar_app/core/network/api_exception.dart';
import 'package:kaarigar_app/core/theme/app_theme.dart';
import 'package:kaarigar_app/core/theme/theme_provider.dart';
import 'package:kaarigar_app/core/utils/validators.dart';
import 'package:kaarigar_app/core/widgets/status_pill.dart';
import 'package:kaarigar_app/features/admin/data/admin_repository.dart';
import 'package:kaarigar_app/features/admin/providers/admin_provider.dart';
import 'package:kaarigar_app/features/admin/screens/admin_shell_screen.dart';
import 'package:kaarigar_app/features/auth/data/auth_repository.dart';
import 'package:kaarigar_app/features/auth/providers/auth_provider.dart';
import 'package:kaarigar_app/features/auth/screens/login_screen.dart';
import 'package:kaarigar_app/features/auth/screens/onboarding_screen.dart';
import 'package:kaarigar_app/features/bookings/data/booking_repository.dart';
import 'package:kaarigar_app/features/bookings/models/booking_model.dart';
import 'package:kaarigar_app/features/bookings/providers/booking_provider.dart';
import 'package:kaarigar_app/features/customer/data/customer_repository.dart';
import 'package:kaarigar_app/features/customer/providers/customer_provider.dart';
import 'package:kaarigar_app/features/customer/screens/booking_tracker_screen.dart';
import 'package:kaarigar_app/features/customer/screens/worker_detail_screen.dart';
import 'package:kaarigar_app/features/feedback/data/feedback_repository.dart';
import 'package:kaarigar_app/features/feedback/providers/feedback_provider.dart';
import 'package:kaarigar_app/features/worker/models/verification_model.dart';
import 'package:kaarigar_app/features/worker/widgets/unverified_notice_banner.dart';
import 'package:provider/provider.dart';

import 'widget_test.dart';

void main() {
  GoogleFonts.config.allowRuntimeFetching = false;

  const utf8JsonHeaders = {'content-type': 'application/json; charset=utf-8'};

  group('LocaleProvider & Persistence', () {
    test('switches EN <-> UR, sets RTL direction, and persists choice', () async {
      final storage = InMemorySecureStorage();
      final loc = LocaleProvider(storage);

      expect(loc.isUrdu, isFalse);
      expect(loc.locale, const Locale('en', 'US'));
      expect(loc.textDirection, TextDirection.ltr);
      expect(loc.t('Hello', 'السلام علیکم'), 'Hello');

      loc.setUrdu(true);
      expect(loc.isUrdu, isTrue);
      expect(loc.locale, const Locale('ur', 'PK'));
      expect(loc.textDirection, TextDirection.rtl);
      expect(loc.t('Hello', 'السلام علیکم'), 'السلام علیکم');

      // Allow unawaited storage write to complete
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(await storage.readLanguage(), 'ur');

      // New instance restores persisted Urdu choice cleanly
      final restored = LocaleProvider(storage);
      await restored.loadSavedLanguage();
      expect(restored.isUrdu, isTrue);
      expect(restored.textDirection, TextDirection.rtl);
    });

    test('toggling language does not reset AuthProvider or BookingProvider state', () async {
      final storage = InMemorySecureStorage();
      await storage.saveToken('valid-token');
      final mockHttp = MockClient((req) async {
        if (req.url.path == '/auth/me') {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'user': {
                  'id': 'cust-1',
                  'name': 'Sara Ahmed',
                  'email': 'sara@demo.kaarigar.pk',
                  'phone': '03001234567',
                  'role': 'customer',
                  'createdAt': '2026-12-01T10:00:00.000Z',
                },
              },
            }),
            200,
            headers: utf8JsonHeaders,
          );
        }
        return http.Response(
          jsonEncode({'success': true, 'data': []}),
          200,
          headers: utf8JsonHeaders,
        );
      });

      final client = ApiClient(
        baseUrl: 'http://localhost:5000',
        storage: storage,
        httpClient: mockHttp,
      );
      final loc = LocaleProvider(storage);
      client.setLanguageGetter(() => loc.isUrdu ? 'ur' : 'en');

      final auth = AuthProvider(
        repository: AuthRepository(client),
        storage: storage,
      );
      final bookings = BookingProvider(repository: BookingRepository(client));

      await auth.restoreSession();
      expect(auth.isAuthenticated, isTrue);
      expect(auth.user?.name, 'Sara Ahmed');

      loc.setUrdu(true);
      expect(auth.isAuthenticated, isTrue);
      expect(auth.user?.id, 'cust-1');
      expect(bookings.customerBookings, isEmpty);
    });
  });

  group('ApiClient Accept-Language & ApiException Localization', () {
    test('sends Accept-Language header matching active locale and localizes errors', () async {
      final storage = InMemorySecureStorage();
      final seenHeaders = <String?>[];

      final mockHttp = MockClient((req) async {
        seenHeaders.add(req.headers['Accept-Language']);
        return http.Response(
          jsonEncode({'success': true, 'data': {}}),
          200,
          headers: utf8JsonHeaders,
        );
      });

      final client = ApiClient(
        baseUrl: 'http://localhost:5000',
        storage: storage,
        httpClient: mockHttp,
      );
      final loc = LocaleProvider(storage);
      client.setLanguageGetter(() => loc.isUrdu ? 'ur' : 'en');

      await client.get('/health');
      loc.setUrdu(true);
      await client.get('/health');

      expect(seenHeaders, ['en', 'ur']);

      expect(
        ApiException.offline().localizedMessage(true),
        contains('نیٹ ورک'),
      );
      expect(
        ApiException.serverNotRunning().localizedMessage(true),
        contains('سرور'),
      );
      expect(
        ApiException(statusCode: 403, message: 'Forbidden', code: 'FORBIDDEN')
            .localizedMessage(true),
        contains('اجازت'),
      );
      expect(
        ApiException(
          statusCode: 409,
          message: 'Worker is currently busy with another job',
          code: 'WORKER_BUSY',
        ).localizedMessage(true),
        contains('مصروف'),
      );
    });
  });

  group('Validators, Enums & Status Labels (EN + UR)', () {
    test('AppValidators return clear English and Urdu validation errors', () {
      expect(AppValidators.email('', isUrdu: false), 'Email address is required');
      expect(AppValidators.email('', isUrdu: true), 'ای میل ایڈریس ضروری ہے');
      expect(
        AppValidators.pakistanPhone('123', isUrdu: true),
        'درست فارمیٹ 03XX-XXXXXXX استعمال کریں (مثلاً 0300-1234567)',
      );
      expect(
        AppValidators.password('abc', isUrdu: true),
        'پاس ورڈ کم از کم 8 حروف کا ہونا چاہیے',
      );
      expect(
        AppValidators.confirmPassword('Pass1234', 'Mismatch1', isUrdu: true),
        'دونوں پاس ورڈ آپس میں نہیں ملتے',
      );

      final weak = AppValidators.evaluatePasswordStrength('1234', isUrdu: true);
      final strong = AppValidators.evaluatePasswordStrength('Kaarigar#2026!', isUrdu: true);
      expect(weak.label, 'کمزور');
      expect(strong.label, 'مضبوط');
    });

    test('Enums provide bilingual labels for all roles, categories, and booking statuses', () {
      for (final cat in ServiceCategory.values) {
        expect(cat.localizedLabel(false), cat.label);
        expect(cat.localizedLabel(true), cat.urduLabel);
        expect(cat.urduLabel.trim(), isNotEmpty);
      }
      for (final status in BookingStatus.values) {
        expect(status.localizedLabel(false), status.label);
        expect(status.localizedLabel(true), status.urduLabel);
        expect(status.urduLabel.trim(), isNotEmpty);
      }
      expect(UserRole.customer.localizedLabel(true), 'صارف');
      expect(UserRole.worker.localizedLabel(true), 'کاریگر');
      expect(UserRole.admin.localizedLabel(true), 'ایڈمن');
    });

    testWidgets('StatusPill switches between English and Urdu', (tester) async {
      final loc = LocaleProvider();
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: loc,
          child: MaterialApp(
            theme: AppTheme.light,
            home: const Scaffold(
              body: StatusPill(status: BookingStatus.onTheWay),
            ),
          ),
        ),
      );
      expect(find.text('On the way'), findsOneWidget);

      loc.setUrdu(true);
      await tester.pump();
      expect(find.text('راستے میں'), findsOneWidget);
    });
  });

  group('RTL & Screen Localization (Auth, Customer, Worker, Admin)', () {
    testWidgets('LoginScreen & OnboardingScreen switch EN <-> UR and apply RTL', (tester) async {
      final storage = InMemorySecureStorage();
      final loc = LocaleProvider(storage);
      final client = ApiClient(
        baseUrl: 'http://localhost:5000',
        storage: storage,
        httpClient: MockClient((_) async => http.Response('{}', 200)),
      );
      final auth = AuthProvider(
        repository: AuthRepository(client),
        storage: storage,
      );

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: loc),
            ChangeNotifierProvider.value(value: auth),
          ],
          child: Consumer<LocaleProvider>(
            builder: (_, localeProv, _) => MaterialApp(
              theme: AppTheme.light,
              locale: localeProv.locale,
              builder: (ctx, child) => Directionality(
                textDirection: localeProv.textDirection,
                child: child!,
              ),
              home: const LoginScreen(),
            ),
          ),
        ),
      );

      expect(find.text('Welcome back'), findsOneWidget);
      expect(find.text('Forgot password?'), findsOneWidget);

      // Tap اردو on the LanguageTogglePill
      await tester.tap(find.text('اردو'));
      await tester.pumpAndSettle();

      expect(loc.isUrdu, isTrue);
      expect(find.text('خوش آمدید'), findsOneWidget);
      expect(find.text('پاس ورڈ بھول گئے؟'), findsOneWidget);

      final dir = tester.widget<Directionality>(
        find.ancestor(
          of: find.byType(LoginScreen),
          matching: find.byType(Directionality),
        ).first,
      );
      expect(dir.textDirection, TextDirection.rtl);

      // Also verify OnboardingScreen renders Urdu copy cleanly
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: loc),
            ChangeNotifierProvider.value(value: auth),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            builder: (ctx, child) => Directionality(
              textDirection: loc.textDirection,
              child: child!,
            ),
            home: const OnboardingScreen(),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('چھوڑیں'), findsOneWidget);
      expect(find.text('آگے بڑھیں'), findsOneWidget);
    });

    testWidgets('BookingTrackerScreen renders Urdu timeline while keeping Start Code & PKR LTR', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(430, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final storage = InMemorySecureStorage();
      final loc = LocaleProvider(storage)..setUrdu(true);
      final client = ApiClient(
        baseUrl: 'http://localhost:5000',
        storage: storage,
        httpClient: MockClient(
          (_) async => http.Response(
            jsonEncode({'success': true, 'data': []}),
            200,
            headers: utf8JsonHeaders,
          ),
        ),
      );

      final booking = BookingModel(
        id: 'bk-ur-101',
        customerId: 'cust-1',
        workerId: 'wk-1',
        category: ServiceCategory.ac,
        description: 'AC cooling nahi kar raha',
        address: 'House 12, G-10/2, Islamabad',
        scheduledDate: DateTime(2026, 12, 20, 15, 30),
        status: BookingStatus.onTheWay,
        urgency: BookingUrgency.now,
        agreedPrice: 1800,
        startCode: '4827',
        etaMinutes: 15,
        createdAt: DateTime(2026, 12, 20, 14, 0),
        workerName: 'Bilal Ahmed',
        workerPhone: '03001112233',
        workerArea: 'G-10',
        workerRate: 1500,
        isWorkerVerified: true,
        customerName: 'Sara Ahmed',
        customerPhone: '03215556677',
      );

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: loc),
            ChangeNotifierProvider(
              create: (_) => BookingProvider(repository: BookingRepository(client)),
            ),
            ChangeNotifierProvider(
              create: (_) => FeedbackProvider(repository: FeedbackRepository(client)),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            builder: (ctx, child) => Directionality(
              textDirection: loc.textDirection,
              child: child!,
            ),
            home: BookingTrackerScreen(booking: booking),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('لائیو بکنگ ٹریکر'), findsOneWidget);
      expect(find.text('کام شروع کرنے کا کوڈ'), findsOneWidget);
      expect(find.text('4'), findsOneWidget);
      expect(find.text('8'), findsOneWidget);
      expect(find.text('Bilal Ahmed'), findsOneWidget);

      // Start code digits must stay LTR inside RTL parent
      final codeDir = tester.widget<Directionality>(
        find.ancestor(
          of: find.text('4'),
          matching: find.byType(Directionality),
        ).first,
      );
      expect(codeDir.textDirection, TextDirection.ltr);
    });

    testWidgets('WorkerDetailScreen & UnverifiedNoticeBanner display Urdu + LTR rate cleanly', (
      tester,
    ) async {
      final storage = InMemorySecureStorage();
      final loc = LocaleProvider(storage)..setUrdu(true);
      final mockHttp = MockClient((req) async {
        if (req.url.path == '/workers/wk-1') {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'worker': {
                  'id': 'wk-1',
                  'userId': 'u-wk-1',
                  'user': {
                    'id': 'u-wk-1',
                    'name': 'Imran Khan',
                    'phone': '03009876543',
                  },
                  'category': 'electrician',
                  'skills': ['Switchboard', 'Breaker'],
                  'rate': 800,
                  'area': 'G-10',
                  'bio': '10 years experience',
                  'isVerified': true,
                  'isAvailable': true,
                  'experienceYears': 10,
                  'jobsCompleted': 45,
                  'avgRating': 4.8,
                  'reviewCount': 12,
                  'reviews': [],
                },
              },
            }),
            200,
            headers: utf8JsonHeaders,
          );
        }
        return http.Response(
          jsonEncode({'success': true, 'data': {}}),
          200,
          headers: utf8JsonHeaders,
        );
      });

      final client = ApiClient(
        baseUrl: 'http://localhost:5000',
        storage: storage,
        httpClient: mockHttp,
      );

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            Provider<ApiClient>.value(value: client),
            ChangeNotifierProvider.value(value: loc),
            ChangeNotifierProvider(
              create: (_) => CustomerProvider(repository: CustomerRepository(client)),
            ),
            ChangeNotifierProvider(
              create: (_) => FeedbackProvider(repository: FeedbackRepository(client)),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            builder: (ctx, child) => Directionality(
              textDirection: loc.textDirection,
              child: child!,
            ),
            home: const Column(
              children: [
                UnverifiedNoticeBanner(
                  hasProfile: true,
                  status: VerificationStatusType.notSubmitted,
                ),
                Expanded(child: WorkerDetailScreen(workerId: 'wk-1')),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('ابھی آپ تصدیق شدہ ظاہر نہیں ہو رہے'), findsOneWidget);
      expect(find.text('بک کریں'), findsOneWidget);
      expect(find.text('تصدیق شدہ'), findsOneWidget);
      expect(find.text('PKR 800'), findsOneWidget);

      final pkrDir = tester.widget<Directionality>(
        find.ancestor(
          of: find.text('PKR 800'),
          matching: find.byType(Directionality),
        ).first,
      );
      expect(pkrDir.textDirection, TextDirection.ltr);
    });

    testWidgets('AdminShellScreen translates dashboard tabs and toggles language cleanly', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(430, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final storage = InMemorySecureStorage();
      final loc = LocaleProvider(storage);
      final mockHttp = MockClient((req) async {
        if (req.url.path == '/admin/overview') {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'stats': {
                  'users': 20,
                  'workers': 8,
                  'pendingVerifications': 2,
                  'openComplaints': 1,
                  'bookings': 15,
                  'openFlags': 0,
                  'verifiedWorkers': 6,
                },
                'workerStatus': {'available': 4, 'busy': 2, 'offline': 2},
                'weeklyTrades': [],
                'recentActivities': [],
              },
            }),
            200,
            headers: utf8JsonHeaders,
          );
        }
        if (req.url.path == '/admin/stats') {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'totalUsers': 20,
                'totalCustomers': 12,
                'totalWorkers': 8,
                'verifiedWorkers': 6,
                'pendingVerifications': 2,
                'totalBookings': 15,
                'openComplaints': 1,
                'recentActivity': [],
                'bookingsByCategory': {},
              },
            }),
            200,
            headers: utf8JsonHeaders,
          );
        }
        return http.Response(
          jsonEncode({'success': true, 'data': []}),
          200,
          headers: utf8JsonHeaders,
        );
      });

      final client = ApiClient(
        baseUrl: 'http://localhost:5000',
        storage: storage,
        httpClient: mockHttp,
      );

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: loc),
            ChangeNotifierProvider(create: (_) => ThemeProvider(storage)),
            ChangeNotifierProvider(
              create: (_) => AuthProvider(
                repository: AuthRepository(client),
                storage: storage,
              ),
            ),
            ChangeNotifierProvider(
              create: (_) => AdminProvider(repository: AdminRepository(client)),
            ),
            ChangeNotifierProvider(
              create: (_) => FeedbackProvider(repository: FeedbackRepository(client)),
            ),
          ],
          child: Consumer<LocaleProvider>(
            builder: (_, localeProv, _) => MaterialApp(
              theme: AppTheme.light,
              builder: (ctx, child) => Directionality(
                textDirection: localeProv.textDirection,
                child: child!,
              ),
              home: const AdminShellScreen(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Platform Overview'), findsOneWidget);
      expect(find.text('Total Users'), findsOneWidget);

      await tester.tap(find.text('اردو'));
      await tester.pumpAndSettle();

      expect(loc.isUrdu, isTrue);
      expect(find.text('پلیٹ فارم کا جائزہ'), findsOneWidget);
      expect(find.text('کل صارفین'), findsOneWidget);
    });
  });
}
