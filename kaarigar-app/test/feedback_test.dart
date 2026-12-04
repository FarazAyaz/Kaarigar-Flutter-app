import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kaarigar_app/app.dart';
import 'package:kaarigar_app/core/network/api_client.dart';
import 'package:kaarigar_app/core/theme/theme_provider.dart';
import 'package:kaarigar_app/features/auth/data/auth_repository.dart';
import 'package:kaarigar_app/features/auth/providers/auth_provider.dart';
import 'widget_test.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets(
    'Customer leaves review on Completed booking, files complaint, and views My Complaints',
    (tester) async {
      tester.view.physicalSize = const Size(430, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final storage = InMemorySecureStorage();
      await storage.saveOnboardingSeen(true);
      await storage.saveToken('customer-jwt');

      bool reviewed = false;
      final complaints = <Map<String, dynamic>>[];

      Map<String, dynamic> completedBooking() => {
            'id': 'bk-completed-1',
            'customerId': 'u-areeba',
            'workerId': 'wp-imran',
            'category': 'electrician',
            'description': 'UPS wiring installed cleanly.',
            'address': 'House 14, Street 6, G-10/2 Islamabad',
            'scheduledDate': '2026-12-01T11:00:00.000Z',
            'status': 'completed',
            'createdAt': '2026-12-01T09:00:00.000Z',
            'worker': {
              'id': 'wp-imran',
              'category': 'electrician',
              'area': 'G-10',
              'rate': 1500,
              'isVerified': true,
              'user': {
                'id': 'u-imran',
                'name': 'Imran Malik',
                'phone': '+923005552001',
              },
            },
            'customer': {
              'id': 'u-areeba',
              'name': 'Areeba Khan',
              'phone': '+923215551001',
            },
            'review': reviewed
                ? {
                    'id': 'rev-1',
                    'rating': 5,
                    'comment': 'Excellent electrician!',
                    'createdAt': '2026-12-03T18:30:00.000Z',
                  }
                : null,
          };

      final apiClient = ApiClient(
        storage: storage,
        httpClient: MockClient((request) async {
          if (request.url.path == '/auth/me') {
            return http.Response(
              jsonEncode({
                'success': true,
                'data': {
                  'user': {
                    'id': 'u-areeba',
                    'name': 'Areeba Khan',
                    'email': 'areeba.khan@demo.kaarigar.pk',
                    'phone': '+923215551001',
                    'role': 'customer',
                    'createdAt': '2026-12-03T16:38:00.000Z',
                    'workerProfile': null,
                  },
                },
              }),
              200,
            );
          }
          if (request.url.path == '/workers') {
            return http.Response(
              jsonEncode({
                'success': true,
                'data': {
                  'workers': [],
                  'pagination': {
                    'page': 1,
                    'limit': 10,
                    'total': 0,
                    'totalPages': 1,
                    'hasMore': false,
                  },
                },
              }),
              200,
            );
          }
          if (request.url.path == '/bookings/me') {
            return http.Response(
              jsonEncode({
                'success': true,
                'data': {'bookings': [completedBooking()]},
              }),
              200,
            );
          }
          if (request.url.path == '/reviews' && request.method == 'POST') {
            reviewed = true;
            return http.Response(
              jsonEncode({'success': true, 'data': {'review': {'id': 'rev-1'}}}),
              201,
            );
          }
          if (request.url.path == '/complaints' && request.method == 'POST') {
            final body = jsonDecode(request.body) as Map<String, dynamic>;
            final created = {
              'id': 'cmp-1',
              'customerId': 'u-areeba',
              'workerId': 'wp-imran',
              'description': body['description'],
              'status': 'open',
              'adminRemark': null,
              'createdAt': '2026-12-03T18:35:00.000Z',
              'customer': {
                'id': 'u-areeba',
                'name': 'Areeba Khan',
                'phone': '+923215551001',
              },
              'worker': {
                'id': 'wp-imran',
                'category': 'electrician',
                'area': 'G-10',
                'user': {'id': 'u-imran', 'name': 'Imran Malik'},
              },
            };
            complaints.insert(0, created);
            return http.Response(
              jsonEncode({'success': true, 'data': {'complaint': created}}),
              201,
            );
          }
          if (request.url.path == '/complaints/me') {
            return http.Response(
              jsonEncode({'success': true, 'data': {'complaints': complaints}}),
              200,
            );
          }
          return http.Response('{}', 404);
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

      // Open Bookings -> Completed tab
      await tester.tap(find.text('Bookings'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Completed (1)'));
      await tester.pumpAndSettle();

      expect(find.text('Leave Review'), findsOneWidget);

      // Submit review
      await tester.tap(find.text('Leave Review'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(TextFormField).first,
        'Excellent electrician, super tidy wiring!',
      );
      await tester.tap(find.text('Submit Review'));
      await tester.pumpAndSettle();

      expect(reviewed, isTrue);
      expect(find.text('Reviewed'), findsOneWidget);

      // File a complaint via flag icon
      await tester.tap(find.byIcon(Icons.flag_outlined));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Late / No-Show'));
      await tester.enterText(
        find.byType(TextFormField).first,
        'Arrived 40 minutes late without notice.',
      );
      await tester.tap(find.text('Submit Complaint'));
      await tester.pumpAndSettle();

      // Open Profile -> My Complaints -> see Open complaint
      await tester.tap(find.text('Profile'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('My Complaints'));
      await tester.pumpAndSettle();

      expect(find.text('Open'), findsOneWidget);
      expect(
        find.textContaining('[Late / No-Show] Arrived 40 minutes late'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'Worker Reviews tab shows received reviews & average rating; Admin Complaints tab resolves complaint',
    (tester) async {
      tester.view.physicalSize = const Size(430, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      // Part 1: Worker Reviews Received tab
      final workerStorage = InMemorySecureStorage();
      await workerStorage.saveOnboardingSeen(true);
      await workerStorage.saveToken('worker-jwt');

      final workerApi = ApiClient(
        storage: workerStorage,
        httpClient: MockClient((request) async {
          if (request.url.path == '/auth/me') {
            return http.Response(
              jsonEncode({
                'success': true,
                'data': {
                  'user': {
                    'id': 'u-imran',
                    'name': 'Imran Malik',
                    'email': 'imran.electrician@demo.kaarigar.pk',
                    'phone': '+923005552001',
                    'role': 'worker',
                    'createdAt': '2026-12-03T16:38:00.000Z',
                    'workerProfile': {
                      'id': 'wp-imran',
                      'category': 'electrician',
                      'skills': ['UPS Installation'],
                      'rate': 1500,
                      'area': 'G-10',
                      'bio': 'Pro electrician',
                      'isVerified': true,
                    },
                  },
                },
              }),
              200,
            );
          }
          if (request.url.path == '/workers/me/profile') {
            return http.Response(
              jsonEncode({
                'success': true,
                'data': {
                  'profile': {
                    'id': 'wp-imran',
                    'userId': 'u-imran',
                    'category': 'electrician',
                    'skills': ['UPS Installation'],
                    'rate': 1500,
                    'area': 'G-10',
                    'bio': 'Pro electrician',
                    'isVerified': true,
                  },
                },
              }),
              200,
            );
          }
          if (request.url.path == '/verification/me') {
            return http.Response(
              jsonEncode({
                'success': true,
                'data': {
                  'hasProfile': true,
                  'status': 'approved',
                  'isVerified': true,
                  'adminRemark': null,
                  'latestRequest': null,
                  'history': [],
                },
              }),
              200,
            );
          }
          if (request.url.path == '/bookings/incoming') {
            return http.Response(
              jsonEncode({'success': true, 'data': {'bookings': []}}),
              200,
            );
          }
          if (request.url.path == '/reviews/worker/me') {
            return http.Response(
              jsonEncode({
                'success': true,
                'data': {
                  'avgRating': 4.8,
                  'reviewCount': 2,
                  'distribution': {'5': 1, '4': 1, '3': 0, '2': 0, '1': 0},
                  'reviews': [
                    {
                      'id': 'rev-1',
                      'rating': 5,
                      'comment': 'Very neat UPS wiring!',
                      'createdAt': '2026-12-03T18:30:00.000Z',
                      'customer': {'id': 'u-areeba', 'name': 'Areeba Khan'},
                      'booking': {'id': 'bk-1', 'category': 'electrician'},
                    },
                  ],
                },
              }),
              200,
            );
          }
          return http.Response('{}', 404);
        }),
      );

      final workerAuth = AuthProvider(
        repository: AuthRepository(workerApi),
        storage: workerStorage,
      );
      await workerAuth.restoreSession();

      await tester.pumpWidget(
        KaarigarApp(
          key: const ValueKey('worker-reviews'),
          storage: workerStorage,
          themeProvider: ThemeProvider(workerStorage),
          authProvider: workerAuth,
          apiClient: workerApi,
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Reviews'));
      await tester.pumpAndSettle();

      expect(find.text('4.8'), findsOneWidget);
      expect(find.text('Reviews Received'), findsOneWidget);
      expect(find.text('Very neat UPS wiring!'), findsOneWidget);

      // Part 2: Admin Complaints tab resolves complaint
      final adminStorage = InMemorySecureStorage();
      await adminStorage.saveOnboardingSeen(true);
      await adminStorage.saveToken('admin-jwt');

      String compStatus = 'open';
      String? compRemark;

      Map<String, dynamic> buildComplaint() => {
            'id': 'cmp-admin-1',
            'customerId': 'u-areeba',
            'workerId': 'wp-imran',
            'description': '[Overcharging] Asked extra fee outside app.',
            'status': compStatus,
            'adminRemark': compRemark,
            'createdAt': '2026-12-03T18:35:00.000Z',
            'customer': {
              'id': 'u-areeba',
              'name': 'Areeba Khan',
              'phone': '+923215551001',
            },
            'worker': {
              'id': 'wp-imran',
              'category': 'electrician',
              'area': 'G-10',
              'user': {'id': 'u-imran', 'name': 'Imran Malik'},
            },
          };

      final adminApi = ApiClient(
        storage: adminStorage,
        httpClient: MockClient((request) async {
          if (request.url.path == '/auth/me') {
            return http.Response(
              jsonEncode({
                'success': true,
                'data': {
                  'user': {
                    'id': 'u-admin',
                    'name': 'Kaarigar Admin',
                    'email': 'admin@kaarigar.pk',
                    'phone': '+923001112233',
                    'role': 'admin',
                    'createdAt': '2026-12-03T16:38:00.000Z',
                    'workerProfile': null,
                  },
                },
              }),
              200,
            );
          }
          if (request.url.path == '/admin/stats') {
            return http.Response(
              jsonEncode({
                'success': true,
                'data': {
                  'totalUsers': 10,
                  'totalCustomers': 3,
                  'totalWorkers': 6,
                  'verifiedWorkers': 4,
                  'pendingVerifications': 0,
                  'totalBookings': 1,
                  'openComplaints': compStatus == 'open' ? 1 : 0,
                  'recentActivity': [],
                },
              }),
              200,
            );
          }
          if (request.url.path == '/admin/verifications') {
            return http.Response(
              jsonEncode({'success': true, 'data': {'verifications': []}}),
              200,
            );
          }
          if (request.url.path == '/admin/complaints') {
            final status = request.url.queryParameters['status'];
            final items = (status == null || status == compStatus)
                ? [buildComplaint()]
                : [];
            return http.Response(
              jsonEncode({'success': true, 'data': {'complaints': items}}),
              200,
            );
          }
          if (request.url.path == '/admin/complaints/cmp-admin-1' &&
              request.method == 'PATCH') {
            final body = jsonDecode(request.body) as Map<String, dynamic>;
            compStatus = body['status'] as String;
            compRemark = body['adminRemark'] as String;
            return http.Response(
              jsonEncode({
                'success': true,
                'data': {'complaint': buildComplaint()},
              }),
              200,
            );
          }
          return http.Response('{}', 404);
        }),
      );

      final adminAuth = AuthProvider(
        repository: AuthRepository(adminApi),
        storage: adminStorage,
      );
      await adminAuth.restoreSession();

      await tester.pumpWidget(
        KaarigarApp(
          key: const ValueKey('admin-complaints'),
          storage: adminStorage,
          themeProvider: ThemeProvider(adminStorage),
          authProvider: adminAuth,
          apiClient: adminApi,
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Complaints'));
      await tester.pumpAndSettle();

      expect(find.text('Against Imran Malik'), findsOneWidget);
      await tester.tap(find.text('Resolve'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byType(TextFormField).first,
        'Contacted worker and refunded overcharge.',
      );
      await tester.tap(find.text('Continue to Resolve'));
      await tester.pumpAndSettle();

      expect(find.text('Confirm Resolution'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Resolve'));
      await tester.pumpAndSettle();

      expect(compStatus, 'resolved');
      expect(compRemark, 'Contacted worker and refunded overcharge.');
    },
  );
}
