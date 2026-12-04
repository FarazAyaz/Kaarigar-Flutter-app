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
import 'package:kaarigar_app/features/admin/data/admin_repository.dart';
import 'package:kaarigar_app/features/admin/providers/admin_provider.dart';
import 'package:kaarigar_app/features/auth/data/auth_repository.dart';
import 'package:kaarigar_app/features/auth/providers/auth_provider.dart';
import 'widget_test.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets(
    'Admin Dashboard -> Verifications list -> Detail approve via remark sheet & confirm dialog',
    (tester) async {
      tester.view.physicalSize = const Size(430, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final storage = InMemorySecureStorage();
      await storage.saveOnboardingSeen(true);
      await storage.saveToken('admin-jwt');

      String verStatus = 'pending';
      bool isVerified = false;
      String? adminRemark;

      Map<String, dynamic> buildVerificationJson() => {
            'id': 'vr-pending-1',
            'workerId': 'wp-salman',
            'identityDetails': 'CNIC: 37405-5678901-9',
            'skillDetails': '5 years domestic electrical maintenance in Satellite Town',
            'documentUrl': null,
            'status': verStatus,
            'adminRemark': adminRemark,
            'createdAt': '2026-12-03T16:38:00.000Z',
            'worker': {
              'id': 'wp-salman',
              'category': 'electrician',
              'skills': ['AC Wiring', 'LED Lighting'],
              'rate': 1300,
              'area': 'Satellite Town',
              'bio': 'Quick troubleshooting.',
              'isVerified': isVerified,
              'user': {
                'id': 'u-salman',
                'name': 'Salman Raza',
                'email': 'salman.electrician@demo.kaarigar.pk',
                'phone': '+923005552005',
                'createdAt': '2026-12-03T16:38:00.000Z',
              },
            },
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
                  'verifiedWorkers': isVerified ? 5 : 4,
                  'pendingVerifications': verStatus == 'pending' ? 1 : 0,
                  'totalBookings': 0,
                  'openComplaints': 0,
                  'recentActivity': [
                    {
                      'id': 'vr-pending-1',
                      'type': 'verification',
                      'title': 'Salman Raza · electrician',
                      'subtitle': 'Verification $verStatus (Satellite Town)',
                      'status': verStatus,
                      'referenceId': 'vr-pending-1',
                      'createdAt': '2026-12-03T16:38:00.000Z',
                    },
                  ],
                },
              }),
              200,
            );
          }
          if (request.url.path == '/admin/verifications') {
            final statusFilter = request.url.queryParameters['status'];
            final items = (statusFilter == null || statusFilter == verStatus)
                ? [buildVerificationJson()]
                : [];
            return http.Response(
              jsonEncode({'success': true, 'data': {'verifications': items}}),
              200,
            );
          }
          if (request.url.path == '/admin/complaints') {
            return http.Response(
              jsonEncode({'success': true, 'data': {'complaints': []}}),
              200,
            );
          }
          if (request.url.path == '/admin/verifications/vr-pending-1' &&
              request.method == 'GET') {
            return http.Response(
              jsonEncode({
                'success': true,
                'data': {'verification': buildVerificationJson()},
              }),
              200,
            );
          }
          if (request.url.path == '/admin/complaints') {
            return http.Response(
              jsonEncode({'success': true, 'data': {'complaints': []}}),
              200,
            );
          }
          if (request.url.path == '/admin/verifications/vr-pending-1' &&
              request.method == 'PATCH') {
            final body = jsonDecode(request.body) as Map<String, dynamic>;
            verStatus = body['status'] as String;
            adminRemark = (body['adminRemark'] as String).isNotEmpty
                ? body['adminRemark'] as String
                : 'Verified by admin';
            isVerified = verStatus == 'approved';
            return http.Response(
              jsonEncode({
                'success': true,
                'data': {'verification': buildVerificationJson()},
              }),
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

      // Dashboard loads stats & recent activity.
      expect(find.text('Admin Dashboard'), findsOneWidget);
      expect(find.text('Platform Overview'), findsOneWidget);
      expect(find.text('Pending Reviews'), findsOneWidget);
      expect(find.text('Salman Raza · electrician'), findsOneWidget);

      // Navigate to Verifications tab and open detail.
      await tester.tap(find.text('Verifications'));
      await tester.pumpAndSettle();
      expect(find.text('Salman Raza'), findsOneWidget);

      await tester.tap(find.text('Salman Raza'));
      await tester.pumpAndSettle();

      expect(find.text('Verification Details'), findsOneWidget);
      expect(find.text('Approve'), findsOneWidget);
      expect(find.text('Reject'), findsOneWidget);

      // Tap Approve -> Remark Bottom Sheet -> Confirm Dialog -> Approved!
      await tester.tap(find.text('Approve'));
      await tester.pumpAndSettle();

      expect(find.text('Approve Verification'), findsOneWidget);
      await tester.enterText(
        find.byType(TextFormField).first,
        'CNIC verified cleanly.',
      );
      await tester.tap(find.text('Continue to Approve'));
      await tester.pumpAndSettle();

      expect(find.text('Confirm Approval'), findsOneWidget);
      await tester.tap(find.text('Approve Worker'));
      await tester.pumpAndSettle();

      expect(isVerified, isTrue);
      expect(find.text('Verified'), findsOneWidget);
      expect(find.text('CNIC verified cleanly.'), findsOneWidget);
    },
  );

  test(
    'AdminProvider handles 403 Forbidden gracefully when non-admin calls admin API',
    () async {
      final storage = InMemorySecureStorage();
      await storage.saveToken('customer-jwt');

      final apiClient = ApiClient(
        storage: storage,
        httpClient: MockClient((_) async {
          return http.Response(
            jsonEncode({
              'success': false,
              'message': 'Access denied. Allowed role(s): admin.',
            }),
            403,
          );
        }),
      );

      final adminProvider = AdminProvider(
        repository: AdminRepository(apiClient),
      );

      await adminProvider.loadDashboard(force: true);
      expect(adminProvider.isForbidden, isTrue);
      expect(adminProvider.dashboardError, contains('Admin privileges'));
      expect(adminProvider.stats, isNull);

      await adminProvider.loadVerifications(status: 'pending');
      expect(adminProvider.isForbidden, isTrue);
      expect(adminProvider.verificationsError, contains('Only administrators'));
    },
  );

  testWidgets(
    'Customer navigating to /admin is redirected cleanly to Customer Portal',
    (tester) async {
      final storage = InMemorySecureStorage();
      await storage.saveOnboardingSeen(true);
      await storage.saveToken('customer-jwt');

      final apiClient = ApiClient(
        storage: storage,
        httpClient: MockClient((request) async {
          if (request.url.path == '/auth/me') {
            return http.Response(
              jsonEncode({
                'success': true,
                'data': {
                  'user': {
                    'id': 'u-cust',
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
              jsonEncode({'success': true, 'data': {'bookings': []}}),
              200,
            );
          }
          return http.Response(
            jsonEncode({'success': false, 'message': 'Access denied'}),
            403,
          );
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
          initialRoute: AppRoutes.adminHome,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Home'), findsOneWidget);
      expect(find.text('Bookings'), findsOneWidget);
      expect(find.text('Admin Dashboard'), findsNothing);
    },
  );
}
