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

Map<String, dynamic> _workerMeResponse({bool withProfile = false}) {
  return {
    'success': true,
    'data': {
      'user': {
        'id': 'w-user-1',
        'name': 'Salman Raza',
        'email': 'salman.electrician@demo.kaarigar.pk',
        'phone': '+923005552005',
        'role': 'worker',
        'createdAt': '2026-12-03T16:38:00.000Z',
        'workerProfile': withProfile
            ? {
                'id': 'wp-1',
                'category': 'electrician',
                'skills': ['AC Wiring', 'LED Lighting'],
                'rate': 1300,
                'area': 'Satellite Town',
                'bio': 'Quick troubleshooting.',
                'isVerified': false,
              }
            : null,
      },
    },
  };
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets(
    'New worker without profile sees unverified banner & completes 3-step Profile Setup Wizard',
    (tester) async {
      tester.view.physicalSize = const Size(430, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final storage = InMemorySecureStorage();
      await storage.saveOnboardingSeen(true);
      await storage.saveToken('worker-jwt');

      Map<String, dynamic>? savedProfile;

      final apiClient = ApiClient(
        storage: storage,
        httpClient: MockClient((request) async {
          if (request.url.path == '/auth/me') {
            return http.Response(jsonEncode(_workerMeResponse()), 200);
          }
          if (request.url.path == '/workers/me/profile' &&
              request.method == 'GET') {
            return http.Response(
              jsonEncode({'success': true, 'data': {'profile': savedProfile}}),
              200,
            );
          }
          if (request.url.path == '/workers/me/profile' &&
              request.method == 'PUT') {
            final body = jsonDecode(request.body) as Map<String, dynamic>;
            savedProfile = {
              'id': 'wp-new',
              'userId': 'w-user-1',
              'category': body['category'],
              'skills': body['skills'],
              'rate': body['rate'],
              'area': body['area'],
              'bio': body['bio'] ?? '',
              'isVerified': false,
            };
            return http.Response(
              jsonEncode({'success': true, 'data': {'profile': savedProfile}}),
              200,
            );
          }
          if (request.url.path == '/verification/me') {
            return http.Response(
              jsonEncode({
                'success': true,
                'data': {
                  'hasProfile': savedProfile != null,
                  'status': 'not_submitted',
                  'isVerified': false,
                  'adminRemark': null,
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
                  'avgRating': 0,
                  'reviewCount': 0,
                  'distribution': {'5': 0, '4': 0, '3': 0, '2': 0, '1': 0},
                  'reviews': [],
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

      // Lands on Profile tab since no profile exists yet, with Unverified banner visible.
      expect(find.text('Complete Your Profile to Get Verified'), findsOneWidget);
      expect(find.text('Start 3-Step Profile Wizard'), findsOneWidget);

      await tester.tap(find.text('Start 3-Step Profile Wizard'));
      await tester.pumpAndSettle();

      // Step 1 of 3
      expect(find.textContaining('Step 1 of 3'), findsOneWidget);
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();

      // Step 2 of 3 — select skill & keep rate
      expect(find.textContaining('Step 2 of 3'), findsOneWidget);
      await tester.tap(find.text('UPS Installation'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();

      // Step 3 of 3 — save profile
      expect(find.textContaining('Step 3 of 3'), findsOneWidget);
      await tester.tap(find.text('Save Profile'));
      await tester.pumpAndSettle();

      expect(savedProfile, isNotNull);
      expect(find.text('Verification Status'), findsOneWidget);
      expect(find.text('Not Submitted'), findsOneWidget);
      expect(find.text('Apply for Verification'), findsOneWidget);
    },
  );

  testWidgets(
    'Rejected worker sees admin remark, opens Verification Form with OCR hook, and submits request',
    (tester) async {
      tester.view.physicalSize = const Size(430, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final storage = InMemorySecureStorage();
      await storage.saveOnboardingSeen(true);
      await storage.saveToken('worker-jwt');

      String verificationStatus = 'rejected';
      String? adminRemark = 'CNIC photo was blurry. Please upload a clear front photo.';

      final apiClient = ApiClient(
        storage: storage,
        httpClient: MockClient((request) async {
          if (request.url.path == '/auth/me') {
            return http.Response(
              jsonEncode(_workerMeResponse(withProfile: true)),
              200,
            );
          }
          if (request.url.path == '/workers/me/profile') {
            return http.Response(
              jsonEncode({
                'success': true,
                'data': {
                  'profile': {
                    'id': 'wp-1',
                    'userId': 'w-user-1',
                    'category': 'electrician',
                    'skills': ['AC Wiring', 'LED Lighting'],
                    'rate': 1300,
                    'area': 'Satellite Town',
                    'bio': 'Quick troubleshooting.',
                    'isVerified': false,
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
                  'status': verificationStatus,
                  'isVerified': false,
                  'adminRemark': adminRemark,
                  'latestRequest': {
                    'id': 'vr-1',
                    'workerId': 'wp-1',
                    'identityDetails': 'CNIC: 37405-5678901-9',
                    'skillDetails': '5 years electrical work in Satellite Town',
                    'documentUrl': null,
                    'status': verificationStatus,
                    'adminRemark': adminRemark,
                    'createdAt': '2026-12-03T16:38:00.000Z',
                  },
                  'history': [],
                },
              }),
              200,
            );
          }
          if (request.url.path == '/verification' && request.method == 'POST') {
            verificationStatus = 'pending';
            adminRemark = null;
            return http.Response(
              jsonEncode({
                'success': true,
                'data': {
                  'verification': {
                    'id': 'vr-2',
                    'workerId': 'wp-1',
                    'identityDetails': 'CNIC: 37405-5678901-9',
                    'skillDetails': '5 years electrical work in Satellite Town',
                    'documentUrl': null,
                    'status': 'pending',
                    'adminRemark': null,
                    'createdAt': '2026-12-03T17:50:00.000Z',
                  },
                },
              }),
              201,
            );
          }
          if (request.url.path == '/reviews/worker/me') {
            return http.Response(
              jsonEncode({
                'success': true,
                'data': {
                  'avgRating': 0,
                  'reviewCount': 0,
                  'distribution': {'5': 0, '4': 0, '3': 0, '2': 0, '1': 0},
                  'reviews': [],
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

      // Switch to Profile tab
      await tester.tap(find.text('Profile'));
      await tester.pumpAndSettle();

      expect(find.text('Rejected'), findsOneWidget);
      expect(find.text('Admin Remark'), findsOneWidget);
      expect(
        find.text('CNIC photo was blurry. Please upload a clear front photo.'),
        findsOneWidget,
      );

      // Open Verification Form
      final resubmitBtn = find.text('Resubmit Verification Request');
      await tester.ensureVisible(resubmitBtn);
      await tester.tap(resubmitBtn);
      await tester.pumpAndSettle();

      expect(find.text('Scan CNIC'), findsOneWidget);

      // Fill Name (CNIC is pre-populated from previous rejected request)
      final nameField = find.widgetWithText(
        TextFormField,
        'e.g. Imran Ali Khan',
      );
      await tester.ensureVisible(nameField);
      await tester.enterText(nameField, 'Imran Ali');

      // Submit verification request
      final submitBtn = find.text('Submit Verification Request');
      await tester.ensureVisible(submitBtn);
      await tester.tap(submitBtn);
      await tester.pumpAndSettle();

      expect(find.text('Pending Review'), findsOneWidget);
      expect(
        find.text(
          'A request is already pending review. Duplicate requests are disabled.',
        ),
        findsOneWidget,
      );
    },
  );
}
