import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kaarigar_app/app.dart';
import 'package:kaarigar_app/core/localization/locale_provider.dart';
import 'package:kaarigar_app/core/router/app_routes.dart';
import 'package:kaarigar_app/core/network/api_client.dart';
import 'package:kaarigar_app/core/theme/app_theme.dart';
import 'package:kaarigar_app/core/theme/theme_provider.dart';
import 'package:kaarigar_app/features/auth/data/auth_repository.dart';
import 'package:kaarigar_app/features/auth/providers/auth_provider.dart';
import 'package:kaarigar_app/features/voice_agent/models/voice_intent_model.dart';
import 'package:kaarigar_app/features/voice_agent/services/voice_service.dart';
import 'package:kaarigar_app/features/worker/data/worker_repository.dart';
import 'package:kaarigar_app/features/worker/providers/worker_provider.dart';
import 'package:kaarigar_app/features/worker/screens/verification_form_screen.dart';
import 'package:kaarigar_app/services/id_scanner_service.dart';
import 'package:provider/provider.dart';
import 'widget_test.dart';

class _FakeVoiceService implements VoiceService {
  _FakeVoiceService({
    this.permissionDenied = false,
  });

  final bool permissionDenied;

  final List<String> spokenTexts = [];
  VoiceLocale? lastSpokenLocale;
  bool _listening = false;

  @override
  bool get isListening => _listening;

  @override
  Future<VoiceInitResult> initializeSpeech() async {
    if (permissionDenied) {
      return const VoiceInitResult(
        available: false,
        permissionDenied: true,
        message: 'Microphone permission denied in test.',
      );
    }
    return const VoiceInitResult(available: true);
  }

  @override
  Future<void> startListening({
    required VoiceLocale locale,
    required void Function(String words, bool isFinal) onResult,
    void Function(String errorMessage, bool isPermissionError)? onError,
    VoidCallback? onDone,
  }) async {
    _listening = true;
  }

  @override
  Future<void> stopListening() async {
    _listening = false;
  }

  @override
  Future<void> speak(String text, {required VoiceLocale locale}) async {
    spokenTexts.add(text);
    lastSpokenLocale = locale;
  }

  @override
  Future<void> stopSpeaking() async {}

  @override
  Future<void> dispose() async {}
}

class _FakeIdScannerService implements IdScannerService {
  _FakeIdScannerService(this.result);
  final IdScanResult result;

  @override
  bool get isAvailable => true;

  @override
  String get statusHint => 'Test OCR ready';

  @override
  Future<IdScanResult?> scanIdDocument(
    Uint8List imageBytes, {
    String? fileName,
    String? imagePath,
  }) async {
    return result;
  }

  @override
  Future<void> dispose() async {}
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('Phase 9a — CNIC OCR Parser Unit Tests', () {
    test('extracts 5-7-1 CNIC number and holder name with high confidence', () {
      const sampleOcr = '''
PAKISTAN
National Identity Card
ISLAMIC REPUBLIC OF PAKISTAN
Name
Imran Ali Khan
Father Name
Muhammad Tariq
Gender   Country of Stay
M        Pakistan
Identity Number
61101-1234567-1
Date of Birth
12.05.1992
''';

      final result = CnicTextParser.parse(sampleOcr);
      expect(result.cnicNumber, '61101-1234567-1');
      expect(result.fullName, 'Imran Ali Khan');
      expect(result.confidenceLevel, ScanConfidenceLevel.high);
      expect(result.confidence, greaterThanOrEqualTo(0.85));
      expect(result.toIdentityDetailsString(), 'CNIC: 61101-1234567-1 | Name: Imran Ali Khan');
    });

    test('recovers 5-7-1 CNIC from 13 compact digits or OCR letter noise', () {
      final compact = CnicTextParser.parse('Name: Tariq Mehmood\n3740512345679');
      expect(compact.cnicNumber, '37405-1234567-9');
      expect(compact.fullName, 'Tariq Mehmood');

      final noisy = CnicTextParser.parse('CNIC 6llO1-1234567-l');
      expect(noisy.cnicNumber, '61101-1234567-1');
    });

    test('returns low-confidence hint when neither CNIC nor name matches', () {
      final low = CnicTextParser.parse('PAKISTAN NATIONAL IDENTITY CARD 2026');
      expect(low.hasCnic, isFalse);
      expect(low.confidenceLevel, ScanConfidenceLevel.low);
      expect(low.displayHint.toLowerCase(), contains('low confidence'));
    });

    test('MlKitIdScannerService fake returns parsed result cleanly', () async {
      final scanner = _FakeIdScannerService(
        CnicTextParser.parse('Name\nBilal Ahmed\n61101-7654321-3'),
      );
      final res = await scanner.scanIdDocument(Uint8List.fromList([1, 2, 3]));
      expect(res?.cnicNumber, '61101-7654321-3');
      expect(res?.fullName, 'Bilal Ahmed');
    });

    test('IdScanResult.fromBackendJson & CnicTextParser map Full Name (Imran Ahmed) and Father Name (Abdul Rauf) accurately', () {
      const sample = '''
PAKISTAN National Identity Card
Name
Imran Ahmed
Father Name
Abdul Rauf
Identity Number
61101-1234567-1
Date of Birth
15.05.1992
''';
      final parsed = CnicTextParser.parse(sample);
      expect(parsed.fullName, 'Imran Ahmed');
      expect(parsed.fatherOrHusbandName, 'Abdul Rauf');
      expect(parsed.cnicNumber, '61101-1234567-1');

      final fromApi = IdScanResult.fromBackendJson({
        'fullName': 'Imran Ahmed',
        'fatherOrHusbandName': 'Abdul Rauf',
        'cnicNumber': '61101-1234567-1',
        'dateOfBirth': '15/05/1992',
        'confidence': 0.88,
        'ocrEngine': 'tesseract.js',
      });
      expect(fromApi.fullName, 'Imran Ahmed');
      expect(fromApi.fatherOrHusbandName, 'Abdul Rauf');
      expect(fromApi.cnicNumber, '61101-1234567-1');
      expect(fromApi.dateOfBirth, '15/05/1992');
    });

    testWidgets(
      'VerificationFormScreen UI: Scan CNIC uploads front image and populates Imran Ahmed & Abdul Rauf in visible fields',
      (tester) async {
        tester.view.physicalSize = const Size(430, 1600);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        bool scanCalled = false;
        String? capturedAuth;

        final mockClient = MockClient((req) async {
          if (req.url.path == '/verification/scan-cnic' &&
              req.method == 'POST') {
            scanCalled = true;
            capturedAuth = req.headers['Authorization'];
            return http.Response(
              jsonEncode({
                'success': true,
                'data': {
                  'fullName': 'Imran Ahmed',
                  'fatherOrHusbandName': 'Abdul Rauf',
                  'cnicNumber': '61101-1234567-1',
                  'dateOfBirth': '15/05/1992',
                  'confidence': 0.88,
                  'ocrEngine': 'tesseract.js',
                  'rawText':
                      'PAKISTAN National Identity Card\nName\nImran Ahmed\nFather Name\nAbdul Rauf\n61101-1234567-1\n15.05.1992',
                  'missingFields': ['issueDate', 'expiryDate'],
                  'warnings': [],
                },
              }),
              200,
              headers: {'content-type': 'application/json; charset=utf-8'},
            );
          }
          return http.Response('{}', 404);
        });

        final storage = InMemorySecureStorage();
        await storage.saveToken('worker-jwt');
        final api = ApiClient(storage: storage, httpClient: mockClient);
        final authProvider = AuthProvider(
          repository: AuthRepository(api),
          storage: storage,
        );
        final workerProvider = WorkerProvider(
          repository: WorkerRepository(api),
          authProvider: authProvider,
        );

        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider<LocaleProvider>.value(
                value: LocaleProvider(),
              ),
              ChangeNotifierProvider<AuthProvider>.value(value: authProvider),
              ChangeNotifierProvider<WorkerProvider>.value(
                value: workerProvider,
              ),
              Provider<IdScannerService>.value(
                value: const PlaceholderIdScannerService(),
              ),
            ],
            child: MaterialApp(
              theme: AppTheme.light,
              home: VerificationFormScreen(
                initialFrontImage: (
                  bytes: Uint8List.fromList([0x89, 0x50, 0x4E, 0x47, 1, 2, 3]),
                  fileName: 'imran_cnic.png',
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('cnic_scan_btn')),
          250,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(find.byKey(const ValueKey('cnic_scan_btn')));
        await tester.pumpAndSettle();

        expect(scanCalled, isTrue);
        expect(capturedAuth, 'Bearer worker-jwt');

        final nameField = tester.widget<TextFormField>(
          find.descendant(
            of: find.byKey(const ValueKey('cnic_field_name')),
            matching: find.byType(TextFormField),
          ),
        );
        final fatherField = tester.widget<TextFormField>(
          find.descendant(
            of: find.byKey(const ValueKey('cnic_field_father')),
            matching: find.byType(TextFormField),
          ),
        );
        final numberField = tester.widget<TextFormField>(
          find.descendant(
            of: find.byKey(const ValueKey('cnic_field_number')),
            matching: find.byType(TextFormField),
          ),
        );

        expect(nameField.controller?.text, 'Imran Ahmed');
        expect(fatherField.controller?.text, 'Abdul Rauf');
        expect(numberField.controller?.text, '61101-1234567-1');
        expect(find.text('15/05/1992'), findsWidgets);
      },
    );
  });

  group('Phase 9a — Admin OCR Extracted Text Display', () {
    testWidgets('Admin verification detail shows OCR Extracted Text panel & CNIC Match', (
      tester,
    ) async {
      final storage = InMemorySecureStorage();
      await storage.saveToken('admin-jwt');
      await storage.saveOnboardingSeen(true);

      const sampleOcr =
          'PAKISTAN\nNational Identity Card\nName\nBilal Ahmed\nIdentity Number\n61101-7654321-3';

      final verificationPayload = {
        'id': 'ver-ocr-1',
        'workerId': 'wp-ocr-1',
        'identityDetails': 'CNIC: 61101-7654321-3 | Name: Bilal Ahmed',
        'extractedText': sampleOcr,
        'skillDetails': '10 years electrical & UPS installation experience.',
        'documentUrl': null,
        'status': 'pending',
        'adminRemark': null,
        'createdAt': DateTime.now().toIso8601String(),
        'worker': {
          'id': 'wp-ocr-1',
          'category': 'electrician',
          'skills': ['UPS Setup'],
          'rate': 1500,
          'area': 'G-10',
          'bio': 'Licensed electrician',
          'isVerified': false,
          'user': {
            'id': 'u-w1',
            'name': 'Bilal Ahmed',
            'email': 'bilal@demo.kaarigar.pk',
            'phone': '0301-5551234',
          },
        },
      };

      final mockClient = MockClient((req) async {
        if (req.url.path == '/auth/me') {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'user': {
                  'id': 'admin-1',
                  'name': 'Kaarigar Admin',
                  'email': 'admin@kaarigar.pk',
                  'phone': '+923001112233',
                  'role': 'admin',
                  'createdAt': DateTime.now().toIso8601String(),
                },
              },
            }),
            200,
          );
        }
        if (req.url.path == '/admin/verifications/ver-ocr-1') {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {'verification': verificationPayload},
            }),
            200,
          );
        }
        return http.Response(jsonEncode({'success': true, 'data': {}}), 200);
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
          initialRoute: '/admin/verifications/ver-ocr-1',
        ),
      );
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('OCR Extracted Text'),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();

      expect(find.text('OCR Scanned'), findsOneWidget);
      expect(find.text('OCR Extracted Text'), findsOneWidget);
      expect(find.text('CNIC Match'), findsOneWidget);
      expect(find.textContaining('61101-7654321-3'), findsWidgets);
    });
  });

  group('Phase 9b — Customer Voice Agent (STT, /agent/parse, Pre-fill & TTS)', () {
    testWidgets(
      'Handles permission denial gracefully, parses typed/voice intent, shows low-confidence warning, speaks TTS & pre-fills BookingForm',
      (tester) async {
        final storage = InMemorySecureStorage();
        await storage.saveToken('cust-jwt');
        await storage.saveOnboardingSeen(true);

        final fakeVoice = _FakeVoiceService(permissionDenied: true);
        final futureDate = DateTime.now().add(const Duration(days: 2));

        final verifiedWorker = {
          'id': 'wp-elec-1',
          'userId': 'u-elec-1',
          'name': 'Imran Electrician',
          'phone': '0300-1112233',
          'category': 'electrician',
          'skills': ['UPS Setup', 'Wiring'],
          'rate': 1400,
          'area': 'G-10',
          'bio': 'Verified electrician in G-10',
          'isVerified': true,
          'avgRating': 4.9,
          'reviewCount': 12,
        };

        final mockClient = MockClient((req) async {
          if (req.url.path == '/auth/me') {
            return http.Response(
              jsonEncode({
                'success': true,
                'data': {
                  'user': {
                    'id': 'cust-1',
                    'name': 'Areeba Khan',
                    'email': 'areeba@demo.kaarigar.pk',
                    'phone': '0300-9998877',
                    'role': 'customer',
                    'createdAt': DateTime.now().toIso8601String(),
                  },
                },
              }),
              200,
            );
          }
          if (req.url.path == '/workers') {
            return http.Response(
              jsonEncode({
                'success': true,
                'data': {
                  'workers': [verifiedWorker],
                  'pagination': {'page': 1, 'limit': 10, 'total': 1, 'totalPages': 1},
                },
              }),
              200,
            );
          }
          if (req.url.path == '/bookings/me') {
            return http.Response(
              jsonEncode({'success': true, 'data': {'bookings': []}}),
              200,
            );
          }
          if (req.url.path == '/agent/parse' && req.method == 'POST') {
            final body = jsonDecode(req.body) as Map<String, dynamic>;
            final transcript = (body['transcript'] as String).toLowerCase();
            if (transcript.contains('unclear')) {
              return http.Response(
                jsonEncode({
                  'success': true,
                  'data': {
                    'category': 'electrician',
                    'area': 'G-10',
                    'date': futureDate.toUtc().toIso8601String(),
                    'description': 'Fix UPS inverter wiring in G-10',
                    'confidence': 0.52,
                    'lowConfidence': true,
                    'replyText': 'Please verify the details before continuing.',
                    'transcript': body['transcript'],
                    'locale': body['locale'],
                    'source': 'fallback',
                  },
                }),
                200,
              );
            }
            return http.Response(
              jsonEncode({
                'success': true,
                'data': {
                  'category': 'electrician',
                  'area': 'G-10',
                  'date': futureDate.toUtc().toIso8601String(),
                  'description': 'Install UPS in G-10',
                  'confidence': 0.92,
                  'lowConfidence': false,
                  'replyText': 'Got it! Looking for a verified electrician in G-10.',
                  'transcript': body['transcript'],
                  'locale': body['locale'],
                  'source': 'fallback',
                },
              }),
              200,
            );
          }
          return http.Response(jsonEncode({'success': true, 'data': {}}), 200);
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
            voiceService: fakeVoice,
            initialRoute: AppRoutes.customerHome,
          ),
        );
        await tester.pumpAndSettle();

        // Floating mic button is visible on Customer Home
        expect(find.text('Voice Booking'), findsOneWidget);
        await tester.tap(find.text('Voice Booking'));
        await tester.pumpAndSettle();

        expect(find.text('Kaarigar Voice Assistant'), findsOneWidget);
        expect(find.text('English (EN)'), findsOneWidget);
        expect(find.text('اردو (Urdu)'), findsOneWidget);

        // Tap mic button -> permission denied handled gracefully
        await tester.tap(find.byIcon(Icons.mic_rounded).last);
        await tester.pumpAndSettle();
        expect(find.text('Microphone Permission Needed'), findsOneWidget);

        // Fallback typed input -> triggers POST /agent/parse with low confidence
        final manualInput = find.byType(TextField).last;
        await tester.enterText(manualInput, 'unclear ups wiring g-10');
        await tester.tap(find.byIcon(Icons.auto_awesome_rounded));
        await tester.pumpAndSettle();

        // Low confidence banner & TTS confirmation triggered
        expect(find.textContaining('Low Confidence'), findsOneWidget);
        expect(fakeVoice.spokenTexts, isNotEmpty);

        // Tap "Pre-fill Booking" -> jumps into BookingFormScreen with pre-filled description & area!
        final prefillBtn = find.text('Pre-fill Booking');
        await tester.ensureVisible(prefillBtn);
        await tester.tap(prefillBtn);
        await tester.pumpAndSettle();

        expect(find.text('Request Booking'), findsOneWidget);
        expect(find.textContaining('Pre-filled from your Voice Assistant'), findsOneWidget);
        expect(find.text('Fix UPS inverter wiring in G-10'), findsOneWidget);
        expect(find.text('G-10, Islamabad / Rawalpindi'), findsOneWidget);
      },
    );
  });
}
