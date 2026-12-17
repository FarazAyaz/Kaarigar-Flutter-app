import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kaarigar_app/app.dart';
import 'package:kaarigar_app/core/constants/app_constants.dart';
import 'package:kaarigar_app/core/network/api_client.dart';
import 'package:kaarigar_app/core/router/app_routes.dart';
import 'package:kaarigar_app/core/theme/theme_provider.dart';
import 'package:kaarigar_app/core/utils/validators.dart';
import 'package:kaarigar_app/features/admin/models/admin_stats_model.dart';
import 'package:kaarigar_app/features/auth/data/auth_repository.dart';
import 'package:kaarigar_app/features/auth/providers/auth_provider.dart';
import 'package:kaarigar_app/features/bookings/models/booking_model.dart';
import 'package:kaarigar_app/features/customer/models/public_worker_model.dart';
import 'package:kaarigar_app/features/feedback/models/complaint_model.dart';
import 'package:kaarigar_app/features/feedback/models/review_model.dart';
import 'widget_test.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('Unit Tests — Validators & Models', () {
    test('Email, fullName, requiredField, confirmPassword validators', () {
      expect(AppValidators.email(''), isNotNull);
      expect(AppValidators.email('invalid-email'), isNotNull);
      expect(AppValidators.email('user@kaarigar.pk'), isNull);

      expect(AppValidators.fullName('A'), isNotNull);
      expect(AppValidators.fullName('Areeba Khan'), isNull);

      expect(AppValidators.requiredField('  ', label: 'Address'), isNotNull);
      expect(AppValidators.requiredField('G-10', label: 'Address'), isNull);

      expect(AppValidators.confirmPassword('Pass1234', 'Other123'), isNotNull);
      expect(AppValidators.confirmPassword('Pass1234', 'Pass1234'), isNull);
    });

    test('PublicWorkerModel, BookingModel, ComplaintModel, Review & AdminStats parse cleanly', () {
      final worker = PublicWorkerModel.fromJson({
        'id': 'wp-1',
        'userId': 'u-1',
        'category': 'plumber',
        'skills': ['Geyser Installation'],
        'rate': 1400,
        'area': 'F-8',
        'bio': '10 years experience',
        'isVerified': true,
        'avgRating': 4.7,
        'reviewCount': 12,
        'user': {'id': 'u-1', 'name': 'Tariq Mahmood', 'phone': '+923005552002'},
      });
      expect(worker.category, ServiceCategory.plumber);
      expect(worker.isVerified, isTrue);
      expect(worker.avgRating, 4.7);

      final booking = BookingModel.fromJson({
        'id': 'bk-1',
        'customerId': 'c-1',
        'workerId': 'wp-1',
        'category': 'plumber',
        'description': 'Fix kitchen pipe leak.',
        'address': 'F-8/2 Islamabad',
        'scheduledDate': '2026-12-12T10:00:00.000Z',
        'status': 'accepted',
        'createdAt': '2026-12-03T10:00:00.000Z',
        'worker': {
          'area': 'F-8',
          'rate': 1400,
          'isVerified': true,
          'user': {'name': 'Tariq Mahmood', 'phone': '+923005552002'},
        },
        'customer': {'name': 'Bilal Ahmed', 'phone': '+923335551002'},
        'review': null,
      });
      expect(booking.status, BookingStatus.accepted);
      expect(booking.isActive, isTrue);
      expect(booking.hasReview, isFalse);

      final complaint = ComplaintModel.fromJson({
        'id': 'cmp-1',
        'customerId': 'c-1',
        'workerId': 'wp-1',
        'description': '[Overcharging] Extra fee requested',
        'status': 'resolved',
        'adminRemark': 'Issued warning to worker.',
        'createdAt': '2026-12-03T10:00:00.000Z',
        'customer': {'name': 'Bilal Ahmed', 'phone': '+923335551002'},
        'worker': {
          'category': 'plumber',
          'area': 'F-8',
          'user': {'name': 'Tariq Mahmood'},
        },
      });
      expect(complaint.status, ComplaintStatusType.resolved);
      expect(complaint.status.isActionable, isFalse);

      final reviewSummary = WorkerReviewsSummaryModel.fromJson({
        'avgRating': 4.5,
        'reviewCount': 2,
        'distribution': {'5': 1, '4': 1, '3': 0, '2': 0, '1': 0},
        'reviews': [],
      });
      expect(reviewSummary.avgRating, 4.5);
      expect(reviewSummary.distribution[5], 1);

      final stats = AdminStatsModel.fromJson({
        'totalUsers': 10,
        'totalCustomers': 3,
        'totalWorkers': 6,
        'verifiedWorkers': 4,
        'pendingVerifications': 2,
        'totalBookings': 5,
        'openComplaints': 1,
        'recentActivity': [],
      });
      expect(stats.totalUsers, 10);
      expect(stats.openComplaints, 1);
    });
  });

  group('Widget Tests — Login, Offline, Dark Mode & Small-Screen/Large-Font', () {
    testWidgets('Login validates empty fields and handles server offline gracefully', (
      tester,
    ) async {
      final storage = InMemorySecureStorage();
      await storage.saveOnboardingSeen(true);

      final apiClient = ApiClient(
        storage: storage,
        httpClient: MockClient((_) async {
          throw http.ClientException('Connection refused');
        }),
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
          initialRoute: AppRoutes.login,
        ),
      );
      await tester.pumpAndSettle();

      // Empty fields submit shows inline validation messages
      await tester.tap(find.text('Sign In'));
      await tester.pumpAndSettle();
      expect(find.text('Email address is required'), findsOneWidget);
      expect(find.text('Password is required'), findsOneWidget);

      // Valid credentials while server is offline shows friendly error banner (no crash)
      await tester.enterText(
        find.byType(TextFormField).at(0),
        'areeba.khan@demo.kaarigar.pk',
      );
      await tester.enterText(find.byType(TextFormField).at(1), 'Password123');
      await tester.tap(find.text('Sign In'));
      await tester.pumpAndSettle();

      expect(
        find.textContaining('Backend server is not running'),
        findsOneWidget,
      );
    });

    testWidgets(
      'Splash shows friendly offline retry screen when server is unreachable during token restore',
      (tester) async {
        final storage = InMemorySecureStorage();
        await storage.saveOnboardingSeen(true);
        await storage.saveToken('saved-valid-jwt');

        final apiClient = ApiClient(
          storage: storage,
          httpClient: MockClient((_) async {
            throw http.ClientException('Connection refused');
          }),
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

        expect(find.text('Server Unreachable'), findsOneWidget);
        expect(find.text('Try Again'), findsOneWidget);
        expect(find.text('Sign in with another account'), findsOneWidget);
      },
    );

    testWidgets(
      'Login renders with zero overflow on small screen (320x568), 1.35x large font, and Dark theme',
      (tester) async {
        tester.view.physicalSize = const Size(320, 568);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final storage = InMemorySecureStorage();
        await storage.saveOnboardingSeen(true);
        await storage.saveThemeMode('dark');

        final themeProvider = ThemeProvider(storage);
        await themeProvider.loadSavedTheme();

        final apiClient = ApiClient(
          storage: storage,
          httpClient: MockClient((_) async => http.Response(jsonEncode({}), 200)),
        );
        final authProvider = AuthProvider(
          repository: AuthRepository(apiClient),
          storage: storage,
        );
        await authProvider.restoreSession();

        await tester.pumpWidget(
          MediaQuery(
            data: const MediaQueryData(
              size: Size(320, 568),
              textScaler: TextScaler.linear(1.35),
            ),
            child: KaarigarApp(
              storage: storage,
              themeProvider: themeProvider,
              authProvider: authProvider,
              apiClient: apiClient,
              initialRoute: AppRoutes.login,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(themeProvider.isDark, isTrue);
        expect(find.text('Welcome back'), findsOneWidget);
        expect(find.text('Sign In'), findsOneWidget);
      },
    );
  });
}
