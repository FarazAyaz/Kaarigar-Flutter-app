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

Map<String, dynamic> _verifiedElectricianJson() => {
      'id': 'wp-imran',
      'userId': 'u-imran',
      'category': 'electrician',
      'skills': ['UPS Installation', 'House Wiring'],
      'rate': 1500,
      'area': 'G-10',
      'bio': 'Certified residential electrician across Islamabad.',
      'isVerified': true,
      'avgRating': 4.8,
      'reviewCount': 1,
      'user': {
        'id': 'u-imran',
        'name': 'Imran Malik',
        'phone': '+923005552001',
      },
      'reviews': [
        {
          'id': 'rev-1',
          'rating': 5,
          'comment': 'Punctual and very neat UPS wiring!',
          'createdAt': '2026-12-02T10:00:00.000Z',
          'customer': {'id': 'u-bilal', 'name': 'Bilal Ahmed'},
        },
      ],
    };

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets(
    'Customer browses verified worker -> opens detail -> books -> sees confirmation & Active booking',
    (tester) async {
      tester.view.physicalSize = const Size(430, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final storage = InMemorySecureStorage();
      await storage.saveOnboardingSeen(true);
      await storage.saveToken('customer-jwt');

      final bookings = <Map<String, dynamic>>[];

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
                  'workers': [_verifiedElectricianJson()],
                  'pagination': {
                    'page': 1,
                    'limit': 10,
                    'total': 1,
                    'totalPages': 1,
                    'hasMore': false,
                  },
                },
              }),
              200,
            );
          }
          if (request.url.path == '/workers/wp-imran') {
            return http.Response(
              jsonEncode({
                'success': true,
                'data': {'worker': _verifiedElectricianJson()},
              }),
              200,
            );
          }
          if (request.url.path == '/bookings' && request.method == 'POST') {
            final body = jsonDecode(request.body) as Map<String, dynamic>;
            final created = {
              'id': 'bk-1',
              'customerId': 'u-areeba',
              'workerId': 'wp-imran',
              'category': 'electrician',
              'description': body['description'],
              'address': body['address'],
              'scheduledDate': body['scheduledDate'],
              'status': 'pending',
              'createdAt': '2026-12-03T18:20:00.000Z',
              'worker': _verifiedElectricianJson(),
              'customer': {
                'id': 'u-areeba',
                'name': 'Areeba Khan',
                'phone': '+923215551001',
              },
              'review': null,
            };
            bookings.insert(0, created);
            return http.Response(
              jsonEncode({'success': true, 'data': {'booking': created}}),
              201,
            );
          }
          if (request.url.path == '/bookings/me') {
            return http.Response(
              jsonEncode({'success': true, 'data': {'bookings': bookings}}),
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

      // M1 Home displays Navy hero headline, 4 trade tiles, and verified worker.
      expect(
        find.text('Something broken? Help is minutes away.'),
        findsOneWidget,
      );
      expect(find.text('What do you need?'), findsOneWidget);
      expect(find.text('Imran Malik'), findsAtLeastNWidgets(1));

      // Tap worker card -> Worker Detail with reviews and Book Now CTA.
      await tester.tap(find.text('Imran Malik').first);
      await tester.pumpAndSettle();

      expect(find.text('Worker Profile'), findsOneWidget);
      expect(find.text('Verified'), findsOneWidget);
      expect(find.text('Punctual and very neat UPS wiring!'), findsOneWidget);

      // Tap sticky Book Now -> Booking Form.
      await tester.tap(find.textContaining('Book Now'));
      await tester.pumpAndSettle();

      expect(find.text('Request Booking'), findsOneWidget);
      await tester.enterText(
        find.byType(TextFormField).at(0),
        'Install 3kW UPS and check lounge breaker.',
      );
      await tester.enterText(
        find.byType(TextFormField).at(1),
        'House 14, Street 6, G-10/2 Islamabad',
      );
      await tester.tap(find.text('Confirm Booking Request'));
      await tester.pumpAndSettle();

      // Booking Confirmation -> View My Bookings -> Active tab shows Pending booking.
      expect(find.text('Booking Request Sent!'), findsOneWidget);
      await tester.tap(find.text('View My Bookings'));
      await tester.pumpAndSettle();

      expect(find.text('My Bookings'), findsOneWidget);
      expect(find.text('Pending'), findsOneWidget);
      expect(
        find.text('Install 3kW UPS and check lounge breaker.'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'Worker Jobs tab accepts Pending booking and marks Accepted booking Complete',
    (tester) async {
      tester.view.physicalSize = const Size(430, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final storage = InMemorySecureStorage();
      await storage.saveOnboardingSeen(true);
      await storage.saveToken('worker-jwt');

      String bookingStatus = 'pending';
      Map<String, dynamic> buildBooking() => {
            'id': 'bk-job-1',
            'customerId': 'u-areeba',
            'workerId': 'wp-imran',
            'category': 'electrician',
            'description': 'Install 3kW UPS and check lounge breaker.',
            'address': 'House 14, Street 6, G-10/2 Islamabad',
            'scheduledDate': '2026-12-10T11:00:00.000Z',
            'status': bookingStatus,
            'createdAt': '2026-12-03T18:20:00.000Z',
            'worker': _verifiedElectricianJson(),
            'customer': {
              'id': 'u-areeba',
              'name': 'Areeba Khan',
              'phone': '+923215551001',
            },
            'review': null,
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
                    'id': 'u-imran',
                    'name': 'Imran Malik',
                    'email': 'imran.electrician@demo.kaarigar.pk',
                    'phone': '+923005552001',
                    'role': 'worker',
                    'createdAt': '2026-12-03T16:38:00.000Z',
                    'workerProfile': _verifiedElectricianJson(),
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
                'data': {'profile': _verifiedElectricianJson()},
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
                  'adminRemark': 'Verified.',
                  'latestRequest': null,
                  'history': [],
                },
              }),
              200,
            );
          }
          if (request.url.path == '/reviews/worker/me') {
            return http.Response(
              jsonEncode({
                'success': true,
                'data': {
                  'avgRating': 4.8,
                  'reviewCount': 1,
                  'distribution': {'5': 1, '4': 0, '3': 0, '2': 0, '1': 0},
                  'reviews': [],
                },
              }),
              200,
            );
          }
          if (request.url.path == '/bookings/incoming') {
            return http.Response(
              jsonEncode({
                'success': true,
                'data': {'bookings': [buildBooking()]},
              }),
              200,
            );
          }
          if (request.url.path == '/bookings/bk-job-1/accept' &&
              request.method == 'PATCH') {
            bookingStatus = 'accepted';
            return http.Response(
              jsonEncode({
                'success': true,
                'data': {'booking': buildBooking()},
              }),
              200,
            );
          }
          if (request.url.path == '/bookings/bk-job-1/complete' &&
              request.method == 'PATCH') {
            bookingStatus = 'completed';
            return http.Response(
              jsonEncode({
                'success': true,
                'data': {'booking': buildBooking()},
              }),
              200,
            );
          }
          if (request.url.path == '/bookings/bk-job-1/status' &&
              request.method == 'PATCH') {
            final body = jsonDecode(request.body) as Map<String, dynamic>;
            bookingStatus = body['status'] as String;
            return http.Response(
              jsonEncode({
                'success': true,
                'data': {'booking': buildBooking()},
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

      // W6 Worker Home shows incoming pending request with Accept -> WM5 Mark Complete -> W9 Job Done.
      expect(find.textContaining('Areeba Khan'), findsAtLeastNWidgets(1));
      expect(find.text('Accept'), findsOneWidget);

      await tester.tap(find.text('Accept'));
      await tester.pumpAndSettle();

      expect(bookingStatus, 'accepted');
      expect(find.text('Mark Complete'), findsOneWidget);

      await tester.tap(find.text('Mark Complete'));
      await tester.pumpAndSettle();
      expect(find.text('Is the job complete?'), findsOneWidget);

      await tester.tap(find.text('Mark Complete').last);
      await tester.pumpAndSettle();

      expect(bookingStatus, 'completed');
      expect(find.text('Well done! Job completed'), findsOneWidget);
    },
  );
}
