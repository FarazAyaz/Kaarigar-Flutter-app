import 'dart:convert';
import 'dart:typed_data';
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
import 'package:kaarigar_app/features/worker/screens/verification_form_screen.dart';
import 'package:kaarigar_app/features/worker/data/worker_repository.dart';
import 'package:kaarigar_app/features/worker/providers/worker_provider.dart';
import 'package:kaarigar_app/services/id_scanner_service.dart';
import 'package:provider/provider.dart';
import 'widget_test.dart';

// Minimal valid 1x1 PNG bytes for Image.memory preview
final _tinyPng = Uint8List.fromList(
  base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
  ),
);

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  const utf8Json = {'content-type': 'application/json; charset=utf-8'};

  testWidgets(
    'Worker CNIC Scan: previews front/back -> runs backend OCR -> edits all 6 fields -> submits',
    (tester) async {
      tester.view.physicalSize = const Size(430, 1500);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final storage = InMemorySecureStorage();
      await storage.saveToken('worker-jwt');
      await storage.saveOnboardingSeen(true);

      bool scanCalled = false;
      bool submitCalled = false;
      String? submittedBody;

      final mockClient = MockClient((req) async {
        if (req.url.path == '/verification/scan-cnic' && req.method == 'POST') {
          scanCalled = true;
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'fullName': 'Muhammad Bilal Khan',
                'fatherOrHusbandName': 'Abdul Rehman',
                'cnicNumber': '61101-4829103-7',
                'dateOfBirth': '14/08/1993',
                'issueDate': '20/06/2020',
                'expiryDate': '20/06/2030',
                'rawText':
                    'Name\nMuhammad Bilal Khan\nFather Name\nAbdul Rehman\n61101-4829103-7',
                'confidence': 0.94,
                'ocrEngine': 'tesseract.js',
                'missingFields': [],
                'warnings': [],
                'nadraVerified': false,
              },
            }),
            200,
            headers: utf8Json,
          );
        }

        if (req.url.path == '/verification' && req.method == 'POST') {
          submitCalled = true;
          submittedBody = utf8.decode(req.bodyBytes, allowMalformed: true);
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'verification': {
                  'id': 'ver-100',
                  'workerId': 'wp-1',
                  'identityDetails':
                      'CNIC: 61101-4829103-7 | Name: Muhammad Bilal Khan',
                  'skillDetails':
                      '8 years experience in house wiring and UPS installations.',
                  'documentUrl': '/verification/documents/cnic-front.png',
                  'backDocumentUrl': '/verification/documents/cnic-back.png',
                  'status': 'pending',
                  'createdAt': DateTime.now().toIso8601String(),
                },
              },
            }),
            201,
            headers: utf8Json,
          );
        }

        if (req.url.path == '/verification/me') {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'hasProfile': true,
                'status': submitCalled ? 'pending' : 'not_submitted',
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

      final apiClient = ApiClient(
        storage: storage,
        httpClient: mockClient,
        baseUrl: 'http://localhost:5000',
      );
      final authProvider = AuthProvider(
        repository: AuthRepository(apiClient),
        storage: storage,
      );
      final workerProvider = WorkerProvider(
        repository: WorkerRepository(apiClient),
        authProvider: authProvider,
      );

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthProvider>.value(value: authProvider),
            ChangeNotifierProvider<WorkerProvider>.value(value: workerProvider),
            Provider<IdScannerService>.value(value: MlKitIdScannerService()),
          ],
          child: MaterialApp(
            home: VerificationFormScreen(
              initialFrontImage: (bytes: _tinyPng, fileName: 'cnic_front.png'),
              initialBackImage: (bytes: _tinyPng, fileName: 'cnic_back.png'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 1. Both CNIC Front & Back cards show previews + Retake/Remove buttons
      expect(find.byKey(const ValueKey('cnic_front_card')), findsOneWidget);
      expect(find.byKey(const ValueKey('cnic_back_card')), findsOneWidget);
      expect(find.text('Retake'), findsNWidgets(2));

      // 2. Tap "Scan CNIC" -> calls POST /verification/scan-cnic & auto-fills all 6 fields!
      await tester.tap(find.byKey(const ValueKey('cnic_scan_btn')));
      await tester.pumpAndSettle();

      expect(scanCalled, isTrue);
      expect(find.byKey(const ValueKey('cnic_ocr_summary_card')), findsOneWidget);
      expect(find.text('Muhammad Bilal Khan'), findsWidgets);
      expect(find.text('Abdul Rehman'), findsWidgets);
      expect(find.text('61101-4829103-7'), findsWidgets);
      expect(find.text('14/08/1993'), findsWidgets);
      expect(find.text('20/06/2020'), findsWidgets);
      expect(find.text('20/06/2030'), findsWidgets);

      // 3. Edit Father/Husband Name & enter skills, then submit!
      await tester.drag(find.byType(SingleChildScrollView), const Offset(0, -700));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const ValueKey('cnic_field_father')),
        'Abdul Rehman Khan',
      );
      await tester.enterText(
        find.byKey(const ValueKey('cnic_field_skills')),
        '8 years experience in house wiring and UPS installations.',
      );

      await tester.drag(find.byType(SingleChildScrollView), const Offset(0, -600));
      // Let the extraction SnackBar finish before tapping Submit at the bottom
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('cnic_submit_btn')));
      await tester.pumpAndSettle();

      expect(submitCalled, isTrue);
      expect(submittedBody, contains('Abdul Rehman Khan'));
      expect(submittedBody, contains('14/08/1993'));
      expect(submittedBody, contains('cnic_back.png'));
    },
  );

  testWidgets(
    'Admin Verification Detail shows CNIC Front/Back labels, all 6 extracted CNIC fields & non-NADRA notice',
    (tester) async {
      tester.view.physicalSize = const Size(520, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final storage = InMemorySecureStorage();
      await storage.saveToken('admin-jwt');
      await storage.saveOnboardingSeen(true);

      final mockClient = MockClient((req) async {
        if (req.url.path == '/auth/me') {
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
                  'createdAt': DateTime.now().toIso8601String(),
                },
              },
            }),
            200,
            headers: utf8Json,
          );
        }
        if (req.url.path == '/admin/verifications/ver-200') {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'verification': {
                  'id': 'ver-200',
                  'workerId': 'wp-2',
                  'identityDetails':
                      'CNIC: 61101-4829103-7 | Name: Muhammad Bilal Khan',
                  'extractedText':
                      'Name\nMuhammad Bilal Khan\nFather Name\nAbdul Rehman\n61101-4829103-7',
                  'extractedFields': {
                    'fullName': 'Muhammad Bilal Khan',
                    'fatherOrHusbandName': 'Abdul Rehman',
                    'cnicNumber': '61101-4829103-7',
                    'dateOfBirth': '14/08/1993',
                    'issueDate': '20/06/2020',
                    'expiryDate': '20/06/2030',
                    'ocrEngine': 'tesseract.js',
                  },
                  'skillDetails': '8 years UPS & wiring specialist.',
                  'documentUrl': '/verification/documents/cnic-front.png',
                  'backDocumentUrl': '/verification/documents/cnic-back.png',
                  'status': 'pending',
                  'createdAt': DateTime.now().toIso8601String(),
                  'worker': {
                    'id': 'wp-2',
                    'category': 'electrician',
                    'skills': ['House Wiring'],
                    'rate': 1100,
                    'area': 'G-10',
                    'bio': 'Verified candidate',
                    'isVerified': false,
                    'user': {
                      'id': 'u-w2',
                      'name': 'Muhammad Bilal Khan',
                      'email': 'bilal@demo.kaarigar.pk',
                      'phone': '+923005559876',
                    },
                  },
                },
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
          initialRoute: '${AppRoutes.adminVerificationDetail}/ver-200',
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('CNIC Front'), findsOneWidget);
      expect(find.text('CNIC Back'), findsOneWidget);
      expect(find.text('CNIC Match'), findsOneWidget);
      expect(find.text('Father/Husband: Abdul Rehman'), findsOneWidget);
      expect(find.text('DOB: 14/08/1993'), findsOneWidget);
      expect(find.text('Issue: 20/06/2020'), findsOneWidget);
      expect(find.text('Expiry: 20/06/2030'), findsOneWidget);
      expect(
        find.textContaining('Manual admin verification required'),
        findsOneWidget,
      );
    },
  );
}
