import 'package:flutter/material.dart';
import '../../features/admin/screens/admin_shell_screen.dart';
import '../../features/admin/screens/admin_verification_detail_screen.dart';
import '../../features/auth/providers/auth_provider.dart';
import '../../features/auth/screens/forgot_password_screen.dart';
import '../../features/auth/screens/login_screen.dart';
import '../../features/auth/screens/onboarding_screen.dart';
import '../../features/auth/screens/register_screen.dart';
import '../../features/auth/screens/role_choice_screen.dart';
import '../../features/auth/screens/splash_screen.dart';
import '../../features/bookings/models/booking_model.dart';
import '../../features/chat/screens/chat_screen.dart';
import '../../features/customer/models/public_worker_model.dart';
import '../../features/customer/screens/ai_diagnosis_screen.dart';
import '../../features/customer/screens/booking_confirmation_screen.dart';
import '../../features/customer/screens/booking_form_screen.dart';
import '../../features/customer/screens/booking_tracker_screen.dart';
import '../../features/customer/screens/customer_shell_screen.dart';
import '../../features/customer/screens/kaarigar_buddy_screen.dart';
import '../../features/customer/screens/worker_detail_screen.dart';
import '../../features/design_gallery/screens/design_gallery_screen.dart';
import '../../features/feedback/screens/my_complaints_screen.dart';
import '../../features/voice_agent/screens/marketplace_assistant_screen.dart';
import '../../features/worker/screens/verification_form_screen.dart';
import '../../features/worker/screens/worker_active_job_screen.dart';
import '../../features/worker/screens/worker_job_done_screen.dart';
import '../../features/worker/screens/worker_profile_edit_screen.dart';
import '../../features/worker/screens/worker_profile_wizard_screen.dart';
import '../../features/worker/screens/worker_shell_screen.dart';
import '../../features/worker/screens/worker_voice_onboarding_screen.dart';
import '../constants/app_constants.dart';
import '../widgets/server_diagnostics_screen.dart';
import 'app_routes.dart';

/// Built-in Flutter Navigator named-route router with role-aware route guards.
class AppRouter {
  AppRouter(this._authProvider, {String? initialLocation})
      : initialRoute = initialLocation ??
            const String.fromEnvironment(
              'INITIAL_ROUTE',
              defaultValue: AppRoutes.splash,
            ),
        _lastAuthStatus = _authProvider.status,
        _lastRole = _authProvider.role {
    _authProvider.addListener(_onAuthChanged);
  }

  final AuthProvider _authProvider;
  final String initialRoute;
  final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

  String _currentPath = AppRoutes.splash;
  AuthStatus? _lastAuthStatus;
  UserRole? _lastRole;

  static const _publicAuthRoutes = {
    AppRoutes.onboarding,
    AppRoutes.roleChoice,
    AppRoutes.login,
    AppRoutes.register,
    AppRoutes.forgotPassword,
  };

  /// Public customer browsing routes accessible without signing in.
  /// Keeps bookings, chat, complaints, AI tools, worker, and admin routes protected.
  bool _isPublicGuestRoute(String path) {
    if (path == AppRoutes.customerHome || path == AppRoutes.guestBuddy) {
      return true;
    }
    if (path.startsWith('${AppRoutes.customerWorkerDetail}/') &&
        !path.endsWith('/book')) {
      return true;
    }
    return false;
  }

  void dispose() {
    _authProvider.removeListener(_onAuthChanged);
  }

  void _onAuthChanged() {
    final status = _authProvider.status;
    final role = _authProvider.role;

    // Never hijack navigation away from the hidden Design Gallery or Server Diagnostics.
    if (_currentPath == AppRoutes.designGallery ||
        _currentPath == AppRoutes.serverDiagnostics) {
      return;
    }

    // Only redirect when auth state meaningfully transitions (bootstrap, login, logout).
    final changed = status != _lastAuthStatus || role != _lastRole;
    if (!changed) return;

    final wasAuthenticated = _lastAuthStatus == AuthStatus.authenticated;
    _lastAuthStatus = status;
    _lastRole = role;

    if (!_authProvider.isBootstrapped) return;

    final nav = navigatorKey.currentState;
    if (nav == null) return;

    if (_authProvider.isAuthenticated && role != null) {
      final home = AppRoutes.homeForRole(role);
      final pending = _authProvider.consumePendingBooking();

      // Resume the guest's intended booking only when authenticated as a customer.
      if (pending != null && role == UserRole.customer) {
        final bookingRoute = '/customer/workers/${pending.workerId}/book';
        _currentPath = bookingRoute;
        nav.pushNamedAndRemoveUntil(home, (_) => false);
        nav.pushNamed(bookingRoute, arguments: pending.worker);
        return;
      }

      if (!_currentPath.startsWith(home)) {
        _currentPath = home;
        nav.pushNamedAndRemoveUntil(home, (_) => false);
      }
    } else {
      // On logout/session-expiry, ALWAYS clear the entire navigation stack back to Public Home
      // so no previously visited protected screen remains reachable via the back button.
      if (wasAuthenticated ||
          (!_publicAuthRoutes.contains(_currentPath) &&
              !_isPublicGuestRoute(_currentPath))) {
        _currentPath = AppRoutes.customerHome;
        nav.pushNamedAndRemoveUntil(AppRoutes.customerHome, (_) => false);
      }
    }
  }

  String _resolveGuardedRoute(String requestedName) {
    final uri = Uri.tryParse(requestedName);
    final path = uri?.path ?? requestedName;

    if (path == AppRoutes.designGallery ||
        path == AppRoutes.serverDiagnostics) {
      return requestedName;
    }

    if (!_authProvider.isBootstrapped) {
      return AppRoutes.splash;
    }

    if (!_authProvider.isAuthenticated) {
      if (path == AppRoutes.splash) {
        return AppRoutes.customerHome;
      }
      if (_publicAuthRoutes.contains(path) || _isPublicGuestRoute(path)) {
        return requestedName;
      }
      return AppRoutes.login;
    }

    final role = _authProvider.role!;
    final roleHome = AppRoutes.homeForRole(role);

    if (path == AppRoutes.splash || _publicAuthRoutes.contains(path)) {
      return roleHome;
    }
    if (path.startsWith(AppRoutes.customerHome) && role != UserRole.customer) {
      return roleHome;
    }
    if (path == AppRoutes.guestBuddy && role != UserRole.customer) {
      return roleHome;
    }
    if (path.startsWith(AppRoutes.workerHome) && role != UserRole.worker) {
      return roleHome;
    }
    if (path.startsWith(AppRoutes.adminHome) && role != UserRole.admin) {
      return roleHome;
    }

    return requestedName;
  }

  Route<dynamic> onGenerateRoute(RouteSettings settings) {
    final rawName = settings.name ?? initialRoute;
    final resolved = _resolveGuardedRoute(rawName);
    final uri = Uri.parse(resolved);
    final path = uri.path;
    final args = settings.arguments;
    _currentPath = path;

    // 1. Design Gallery & Server Connection Diagnostics
    if (path == AppRoutes.designGallery) {
      return _buildPage(settings, const DesignGalleryScreen());
    }
    if (path == AppRoutes.serverDiagnostics) {
      return _buildPage(settings, const ServerDiagnosticsScreen());
    }
    if (path == AppRoutes.guestBuddy) {
      return _fadeSlideRoute(settings, const KaarigarBuddyScreen());
    }

    // 2. Auth & Public routes
    if (path == AppRoutes.splash) {
      return _buildPage(settings, const SplashScreen());
    }
    if (path == AppRoutes.onboarding) {
      return _buildPage(settings, const OnboardingScreen());
    }
    if (path == AppRoutes.roleChoice) {
      return _buildPage(settings, const RoleChoiceScreen());
    }
    if (path == AppRoutes.login) {
      return _buildPage(settings, const LoginScreen());
    }
    if (path == AppRoutes.register) {
      final roleParam = uri.queryParameters['role'] ??
          (args is UserRole ? args.apiValue : null);
      final parsed = UserRole.fromApi(roleParam);
      final initialRole = parsed == UserRole.worker
          ? UserRole.worker
          : UserRole.customer;
      return _buildPage(settings, RegisterScreen(initialRole: initialRole));
    }
    if (path == AppRoutes.forgotPassword) {
      return _buildPage(settings, const ForgotPasswordScreen());
    }

    // 3. Customer routes
    if (path == AppRoutes.customerHome) {
      final tab = uri.queryParameters['tab'];
      final index = switch (tab) {
        'search' => 1,
        'bookings' => 2,
        'profile' => 3,
        _ => 0,
      };
      return _buildPage(settings, CustomerShellScreen(initialTabIndex: index));
    }

    if (path == AppRoutes.customerComplaints) {
      return _fadeSlideRoute(settings, const MyComplaintsScreen());
    }

    if (path == AppRoutes.customerAiDiagnosis) {
      final mapArgs = args is Map<String, dynamic> ? args : null;
      return _fadeSlideRoute(
        settings,
        AiDiagnosisScreen(
          initialText: mapArgs?['initialText'] as String?,
          autoPickPhoto: mapArgs?['autoPickPhoto'] == true,
        ),
      );
    }

    if (path == AppRoutes.customerAssistant) {
      return _fadeSlideRoute(
        settings,
        const MarketplaceAssistantScreen(isWorkerMode: false),
      );
    }

    if (path == AppRoutes.customerBookingConfirmed) {
      return _fadeSlideRoute(
        settings,
        args is BookingModel
            ? BookingConfirmationScreen(booking: args)
            : const CustomerShellScreen(initialTabIndex: 2),
      );
    }

    if (path == AppRoutes.customerBookingTracker) {
      return _fadeSlideRoute(
        settings,
        args is BookingModel
            ? BookingTrackerScreen(booking: args)
            : const CustomerShellScreen(initialTabIndex: 2),
      );
    }

    // /customer/workers/:id/book
    final bookMatch = RegExp(r'^/customer/workers/([^/]+)/book$').firstMatch(path);
    if (bookMatch != null) {
      return _fadeSlideRoute(
        settings,
        BookingFormScreen(
          workerId: bookMatch.group(1)!,
          initialWorker: args is PublicWorkerModel ? args : null,
        ),
      );
    }

    // /customer/workers/:id
    final workerDetailMatch =
        RegExp(r'^/customer/workers/([^/]+)$').firstMatch(path);
    if (workerDetailMatch != null) {
      return _fadeSlideRoute(
        settings,
        WorkerDetailScreen(workerId: workerDetailMatch.group(1)!),
      );
    }

    // Shared Booking Chat route (Customer & Worker)
    if (path == AppRoutes.bookingChat) {
      if (args is ChatScreenArgs) {
        return _fadeSlideRoute(settings, ChatScreen(args: args));
      }
      final bookingId = uri.queryParameters['bookingId'] ?? '';
      return _fadeSlideRoute(
        settings,
        ChatScreen(
          args: ChatScreenArgs(
            bookingId: bookingId,
            counterpartName: uri.queryParameters['name'] ?? 'Kaarigar',
          ),
        ),
      );
    }

    // 4. Worker routes
    if (path == AppRoutes.workerHome) {
      return _buildPage(settings, const WorkerShellScreen());
    }
    if (path == AppRoutes.workerProfileSetup) {
      return _fadeSlideRoute(settings, const WorkerProfileWizardScreen());
    }
    if (path == AppRoutes.workerVoiceOnboarding) {
      return _fadeSlideRoute(settings, const WorkerVoiceOnboardingScreen());
    }
    if (path == AppRoutes.workerActiveJob) {
      return _fadeSlideRoute(
        settings,
        args is BookingModel
            ? WorkerActiveJobScreen(booking: args)
            : const WorkerShellScreen(),
      );
    }
    if (path == AppRoutes.workerEditProfile) {
      return _fadeSlideRoute(settings, const WorkerProfileEditScreen());
    }
    if (path == AppRoutes.workerVerification) {
      return _fadeSlideRoute(settings, const VerificationFormScreen());
    }
    if (path == AppRoutes.workerAssistant) {
      return _fadeSlideRoute(
        settings,
        const MarketplaceAssistantScreen(isWorkerMode: true),
      );
    }
    if (path == AppRoutes.workerJobDone) {
      return _fadeSlideRoute(
        settings,
        args is BookingModel
            ? WorkerJobDoneScreen(booking: args)
            : const WorkerShellScreen(),
      );
    }

    // 5. Admin routes
    if (path == AppRoutes.adminHome) {
      return _buildPage(settings, const AdminShellScreen());
    }
    final adminVerMatch =
        RegExp(r'^/admin/verifications/([^/]+)$').firstMatch(path);
    if (adminVerMatch != null) {
      return _fadeSlideRoute(
        settings,
        AdminVerificationDetailScreen(verificationId: adminVerMatch.group(1)!),
      );
    }

    // Fallback
    return _buildPage(settings, const SplashScreen());
  }

  static MaterialPageRoute<dynamic> _buildPage(
    RouteSettings settings,
    Widget child,
  ) {
    return MaterialPageRoute<dynamic>(
      settings: settings,
      builder: (_) => child,
    );
  }

  static PageRouteBuilder<dynamic> _fadeSlideRoute(
    RouteSettings settings,
    Widget child,
  ) {
    return PageRouteBuilder<dynamic>(
      settings: settings,
      transitionDuration: const Duration(milliseconds: 220),
      pageBuilder: (_, _, _) => child,
      transitionsBuilder: (_, animation, _, child) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
        );
        return FadeTransition(
          opacity: curved,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 0.04),
              end: Offset.zero,
            ).animate(curved),
            child: child,
          ),
        );
      },
    );
  }
}
