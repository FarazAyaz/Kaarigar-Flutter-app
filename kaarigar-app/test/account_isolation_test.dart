import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kaarigar_app/app.dart';
import 'package:kaarigar_app/core/constants/app_constants.dart';
import 'package:kaarigar_app/core/network/api_client.dart';
import 'package:kaarigar_app/core/theme/theme_provider.dart';
import 'package:kaarigar_app/features/auth/data/auth_repository.dart';
import 'package:kaarigar_app/features/auth/providers/auth_provider.dart';
import 'widget_test.dart';

/// Simulates an Android Keystore write failure where disk storage keeps an
/// old user's JWT even after saveToken() is called for a new user.
class _StickyDiskStorage extends InMemorySecureStorage {
  _StickyDiskStorage({required this.stuckToken});

  final String stuckToken;

  @override
  Future<String?> readToken() async => stuckToken;
}

Map<String, dynamic> _accountByToken(String? authHeader) {
  final token = (authHeader ?? '').replaceFirst('Bearer ', '').trim();
  if (token == 'jwt-imran') {
    return {
      'id': 'uid-imran-001',
      'name': 'Imran Electrician',
      'email': 'imran.electrician@demo.kaarigar.pk',
      'phone': '+923005552001',
      'role': 'worker',
      'createdAt': '2026-12-01T10:00:00.000Z',
      'workerProfile': {
        'id': 'wp-imran',
        'userId': 'uid-imran-001',
        'category': 'electrician',
        'skills': ['UPS Installation', 'House Wiring'],
        'rate': 1000,
        'city': 'Islamabad',
        'area': 'G-10',
        'workingHours': '9:00 AM - 6:00 PM',
        'bio': 'Imran certified electrician in G-10 Islamabad.',
        'isVerified': true,
        'isAvailable': true,
        'experienceYears': 12,
        'user': {
          'id': 'uid-imran-001',
          'name': 'Imran Electrician',
          'email': 'imran.electrician@demo.kaarigar.pk',
          'phone': '+923005552001',
        },
      },
    };
  }
  if (token == 'jwt-faraz') {
    return {
      'id': 'uid-faraz-002',
      'name': 'Faraz Ijaz',
      'email': 'faraz.ijaz@demo.kaarigar.pk',
      'phone': '+923365853346',
      'role': 'worker',
      'createdAt': '2026-12-02T10:00:00.000Z',
      'workerProfile': {
        'id': 'wp-faraz',
        'userId': 'uid-faraz-002',
        'category': 'plumber',
        'skills': ['Pipe Leak Repair', 'Geyser Installation'],
        'rate': 900,
        'city': 'Peshawar',
        'area': 'Hayatabad',
        'workingHours': '10:00 AM - 7:00 PM',
        'bio': 'Faraz Ijaz plumber in Hayatabad Peshawar.',
        'isVerified': true,
        'isAvailable': true,
        'experienceYears': 5,
        'user': {
          'id': 'uid-faraz-002',
          'name': 'Faraz Ijaz',
          'email': 'faraz.ijaz@demo.kaarigar.pk',
          'phone': '+923365853346',
        },
      },
    };
  }
  if (token == 'jwt-customer') {
    return {
      'id': 'uid-sara-003',
      'name': 'Sara Ahmed',
      'email': 'sara.ahmed@demo.kaarigar.pk',
      'phone': '+923005551004',
      'role': 'customer',
      'createdAt': '2026-12-03T10:00:00.000Z',
    };
  }
  if (token == 'jwt-admin') {
    return {
      'id': 'uid-admin-004',
      'name': 'Kaarigar Admin',
      'email': 'admin@kaarigar.pk',
      'phone': '+923000000001',
      'role': 'admin',
      'createdAt': '2026-12-01T08:00:00.000Z',
    };
  }
  return {};
}

MockClient _buildIsolationMockClient({
  List<String>? seenProfileTokens,
  Completer<void>? delayMeForTokenFaraz,
  bool returnMismatchedMeOnImran = false,
}) {
  return MockClient((request) async {
    final path = request.url.path;
    final authHeader = request.headers['Authorization'];

    if (path == '/auth/login' && request.method == 'POST') {
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      final email = (body['email'] ?? '').toString().toLowerCase();
      final token = email.contains('imran')
          ? 'jwt-imran'
          : email.contains('faraz')
              ? 'jwt-faraz'
              : email.contains('admin')
                  ? 'jwt-admin'
                  : 'jwt-customer';
      final user = _accountByToken('Bearer $token');
      return http.Response(
        jsonEncode({
          'success': true,
          'data': {'token': token, 'user': user},
        }),
        200,
      );
    }

    if (path == '/auth/me') {
      if (delayMeForTokenFaraz != null && authHeader == 'Bearer jwt-faraz') {
        await delayMeForTokenFaraz.future;
      }
      if (returnMismatchedMeOnImran && authHeader == 'Bearer jwt-imran') {
        return http.Response(
          jsonEncode({
            'success': true,
            'data': {'user': _accountByToken('Bearer jwt-faraz')},
          }),
          200,
        );
      }
      final user = _accountByToken(authHeader);
      if (user.isEmpty) {
        return http.Response(
          jsonEncode({'success': false, 'message': 'Unauthorized'}),
          401,
        );
      }
      return http.Response(
        jsonEncode({
          'success': true,
          'data': {'user': user},
        }),
        200,
      );
    }

    if (path == '/auth/logout') {
      return http.Response(jsonEncode({'success': true}), 200);
    }

    if (path == '/workers/me/profile') {
      if (seenProfileTokens != null && authHeader != null) {
        seenProfileTokens.add(authHeader);
      }
      final user = _accountByToken(authHeader);
      return http.Response(
        jsonEncode({
          'success': true,
          'data': {'profile': user['workerProfile']},
        }),
        200,
      );
    }

    if (path == '/verification/me') {
      return http.Response(
        jsonEncode({
          'success': true,
          'data': {
            'hasProfile': true,
            'status': 'approved',
            'isVerified': true,
            'history': [],
          },
        }),
        200,
      );
    }

    if (path == '/admin/stats') {
      return http.Response(
        jsonEncode({
          'success': true,
          'data': {
            'totalUsers': 10,
            'totalCustomers': 4,
            'totalWorkers': 5,
            'verifiedWorkers': 4,
            'pendingVerifications': 0,
            'totalBookings': 2,
            'openComplaints': 0,
            'recentActivity': [],
          },
        }),
        200,
      );
    }

    if (path == '/admin/verifications') {
      return http.Response(
        jsonEncode({'success': true, 'data': {'verifications': []}}),
        200,
      );
    }

    if (path == '/admin/complaints') {
      return http.Response(
        jsonEncode({'success': true, 'data': {'complaints': []}}),
        200,
      );
    }

    if (path == '/workers') {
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

    if (path == '/bookings/me' || path == '/bookings/incoming') {
      return http.Response(
        jsonEncode({'success': true, 'data': {'bookings': []}}),
        200,
      );
    }

    if (path == '/chat/threads') {
      return http.Response(
        jsonEncode({'success': true, 'data': {'threads': []}}),
        200,
      );
    }

    if (path == '/reviews/worker/me') {
      return http.Response(
        jsonEncode({
          'success': true,
          'data': {
            'avgRating': 4.8,
            'reviewCount': 0,
            'distribution': {'5': 0, '4': 0, '3': 0, '2': 0, '1': 0},
            'reviews': [],
          },
        }),
        200,
      );
    }

    return http.Response(jsonEncode({'success': true, 'data': {}}), 200);
  });
}

Future<void> _loginFromGuestHome(
  WidgetTester tester, {
  required String email,
  required String password,
}) async {
  await tester.tap(find.byKey(const ValueKey('guest_header_sign_in_btn')));
  await tester.pumpAndSettle();
  await tester.enterText(find.byType(TextFormField).at(0), email);
  await tester.enterText(find.byType(TextFormField).at(1), password);
  final signInBtn = find.widgetWithText(ElevatedButton, 'Sign In').evaluate().isNotEmpty
      ? find.widgetWithText(ElevatedButton, 'Sign In')
      : find.text('Sign In').last;
  await tester.ensureVisible(signInBtn);
  await tester.tap(signInBtn);
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('Account Isolation & Session Switching Security', () {
    testWidgets(
      'Imran -> Logout -> Faraz -> Logout -> Imran -> Customer -> Admin keeps every account strictly isolated',
      (tester) async {
        final storage = InMemorySecureStorage();
        final seenProfileTokens = <String>[];
        final apiClient = ApiClient(
          storage: storage,
          httpClient: _buildIsolationMockClient(
            seenProfileTokens: seenProfileTokens,
          ),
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

        // 1. Login as Imran Electrician
        await _loginFromGuestHome(
          tester,
          email: 'imran.electrician@demo.kaarigar.pk',
          password: 'Password123',
        );
        expect(authProvider.user?.id, 'uid-imran-001');
        expect(authProvider.user?.name, 'Imran Electrician');
        expect(find.text('Salam, Imran'), findsOneWidget);
        expect(find.text('Electrician · G-10'), findsOneWidget);
        expect(find.text('Salam, Faraz'), findsNothing);
        expect(seenProfileTokens.last, 'Bearer jwt-imran');

        // 2. Logout -> Login as Faraz Ijaz
        await authProvider.logout();
        await tester.pumpAndSettle();
        await _loginFromGuestHome(
          tester,
          email: 'faraz.ijaz@demo.kaarigar.pk',
          password: 'Password123',
        );
        expect(authProvider.user?.id, 'uid-faraz-002');
        expect(authProvider.user?.name, 'Faraz Ijaz');
        expect(find.text('Salam, Faraz'), findsOneWidget);
        expect(find.text('Plumber · Hayatabad'), findsOneWidget);
        expect(find.text('Salam, Imran'), findsNothing);
        expect(seenProfileTokens.last, 'Bearer jwt-faraz');

        // 3. Logout -> Login as Imran Electrician again
        await authProvider.logout();
        await tester.pumpAndSettle();
        await _loginFromGuestHome(
          tester,
          email: 'imran.electrician@demo.kaarigar.pk',
          password: 'Password123',
        );
        expect(authProvider.user?.id, 'uid-imran-001');
        expect(find.text('Salam, Imran'), findsOneWidget);
        expect(find.text('Electrician · G-10'), findsOneWidget);
        expect(find.text('Salam, Faraz'), findsNothing);
        expect(seenProfileTokens.last, 'Bearer jwt-imran');

        // 4. Switch to Customer role
        await authProvider.logout();
        await tester.pumpAndSettle();
        await _loginFromGuestHome(
          tester,
          email: 'sara.ahmed@demo.kaarigar.pk',
          password: 'Password123',
        );
        expect(authProvider.user?.id, 'uid-sara-003');
        expect(authProvider.role, UserRole.customer);

        // 5. Switch to Admin role
        await authProvider.logout();
        await tester.pumpAndSettle();
        await _loginFromGuestHome(
          tester,
          email: 'admin@kaarigar.pk',
          password: 'Password123',
        );
        expect(authProvider.user?.id, 'uid-admin-004');
        expect(authProvider.role, UserRole.admin);
        expect(find.text('Admin Dashboard'), findsOneWidget);
      },
    );

    test(
      'In-memory AuthProvider token takes priority over stale disk token when logging in as Imran',
      () async {
        // Disk storage is stuck returning Faraz's old token even after clear/save!
        final stickyStorage = _StickyDiskStorage(stuckToken: 'jwt-faraz');
        final seenProfileTokens = <String>[];
        final apiClient = ApiClient(
          storage: stickyStorage,
          httpClient: _buildIsolationMockClient(
            seenProfileTokens: seenProfileTokens,
          ),
        );
        final authProvider = AuthProvider(
          repository: AuthRepository(apiClient),
          storage: stickyStorage,
        );
        apiClient.setTokenGetter(() => authProvider.token);

        final ok = await authProvider.login(
          email: 'imran.electrician@demo.kaarigar.pk',
          password: 'Password123',
        );

        expect(ok, isTrue);
        expect(authProvider.token, 'jwt-imran');
        expect(authProvider.user?.id, 'uid-imran-001');
        expect(authProvider.user?.name, 'Imran Electrician');

        // Subsequent authenticated request MUST use Imran's live token, never stuck Faraz disk token!
        await apiClient.get('/workers/me/profile');
        expect(seenProfileTokens, ['Bearer jwt-imran']);
      },
    );

    test(
      'Slow restoreSession() for Faraz completing after Imran logs in NEVER overwrites Imran',
      () async {
        final storage = InMemorySecureStorage();
        await storage.saveToken('jwt-faraz');
        final delayFarazMe = Completer<void>();

        final apiClient = ApiClient(
          storage: storage,
          httpClient: _buildIsolationMockClient(
            delayMeForTokenFaraz: delayFarazMe,
          ),
        );
        final authProvider = AuthProvider(
          repository: AuthRepository(apiClient),
          storage: storage,
        );
        apiClient.setTokenGetter(() => authProvider.token);

        // Start slow restoreSession for Faraz
        final restoreFuture = authProvider.restoreSession();
        await Future<void>.delayed(Duration.zero);

        // Before restoreSession completes, Imran logs in
        final ok = await authProvider.login(
          email: 'imran.electrician@demo.kaarigar.pk',
          password: 'Password123',
        );
        expect(ok, isTrue);
        expect(authProvider.user?.id, 'uid-imran-001');

        // Now Faraz's stale /auth/me finally resolves -> MUST be ignored!
        delayFarazMe.complete();
        await restoreFuture;

        expect(authProvider.user?.id, 'uid-imran-001');
        expect(authProvider.user?.name, 'Imran Electrician');
        expect(authProvider.token, 'jwt-imran');
      },
    );

    test(
      'Session identity mismatch between /auth/login and /auth/me aborts login instead of opening wrong account',
      () async {
        final storage = InMemorySecureStorage();
        final apiClient = ApiClient(
          storage: storage,
          httpClient: _buildIsolationMockClient(
            returnMismatchedMeOnImran: true,
          ),
        );
        final authProvider = AuthProvider(
          repository: AuthRepository(apiClient),
          storage: storage,
        );
        apiClient.setTokenGetter(() => authProvider.token);

        final ok = await authProvider.login(
          email: 'imran.electrician@demo.kaarigar.pk',
          password: 'Password123',
        );

        expect(ok, isFalse);
        expect(authProvider.isAuthenticated, isFalse);
        expect(authProvider.user, isNull);
        expect(authProvider.token, isNull);
        expect(await storage.readToken(), isNull);
      },
    );
  });
}
