import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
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
    _routeObserver = _AppRouteObserver(
      onTopRouteChanged: _handleTopRouteChanged,
    );
    _authProvider.addListener(_onAuthChanged);
  }

  final AuthProvider _authProvider;
  final String initialRoute;
  final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();
  late final _AppRouteObserver _routeObserver;

  NavigatorObserver get routeObserver => _routeObserver;

  String _currentPath = AppRoutes.splash;
  AuthStatus? _lastAuthStatus;
  UserRole? _lastRole;
  bool _pendingRedirectScheduled = false;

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

  bool _isProtectedToolRoute(String path) {
    return path == AppRoutes.designGallery ||
        path == AppRoutes.serverDiagnostics;
  }

  void _handleTopRouteChanged(String? topPath, {required String? poppedPath}) {
    if (topPath != null && topPath.isNotEmpty) {
      _currentPath = topPath;
    }

    // If the user returned from Server Diagnostics or Design Gallery while
    // already authenticated on an auth/splash screen, redirect immediately.
    if (poppedPath != null &&
        _isProtectedToolRoute(poppedPath) &&
        _authProvider.isBootstrapped &&
        _authProvider.isAuthenticated &&
        _authProvider.role != null &&
        (_currentPath == AppRoutes.splash ||
            _publicAuthRoutes.contains(_currentPath))) {
      _scheduleOrRunRedirect(wasAuthenticated: false);
    }
  }

  void dispose() {
    _authProvider.removeListener(_onAuthChanged);
  }

  void _onAuthChanged() {
    final status = _authProvider.status;
    final role = _authProvider.role;

    // Only redirect when auth state meaningfully transitions (bootstrap, login, logout).
    final changed = status != _lastAuthStatus || role != _lastRole;
    if (!changed) return;

    final wasAuthenticated = _lastAuthStatus == AuthStatus.authenticated;
    _lastAuthStatus = status;
    _lastRole = role;

    if (!_authProvider.isBootstrapped) return;

    // Never hijack navigation while the user is actively viewing Design Gallery or Server Diagnostics.
    if (_isProtectedToolRoute(_currentPath)) {
      return;
    }

    _scheduleOrRunRedirect(wasAuthenticated: wasAuthenticated);
  }

  void _scheduleOrRunRedirect({required bool wasAuthenticated}) {
    final nav = navigatorKey.currentState;
    final inBuildPhase = WidgetsBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks;

    // If Navigator is not mounted yet or Flutter is mid-build, run right after this frame.
    if (nav == null || inBuildPhase) {
      if (_pendingRedirectScheduled) return;
      _pendingRedirectScheduled = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _pendingRedirectScheduled = false;
        _performRedirect(wasAuthenticated: wasAuthenticated);
      });
      return;
    }

    _performRedirect(wasAuthenticated: wasAuthenticated);
  }

  void _performRedirect({required bool wasAuthenticated}) {
    final nav = navigatorKey.currentState;
    if (nav == null || !_authProvider.isBootstrapped) return;
    if (_isProtectedToolRoute(_currentPath)) return;

    final role = _authProvider.role;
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

      // Always clear Login/Register/Splash/Guest routes and open the role dashboard
      // immediately after login or when outside the user's role home stack.
      final onAuthOrSplash = _currentPath == AppRoutes.splash ||
          _publicAuthRoutes.contains(_currentPath);
      if (!wasAuthenticated ||
          onAuthOrSplash ||
          !_currentPath.startsWith(home)) {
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
    final resolvedSettings = RouteSettings(name: resolved, arguments: args);
    _currentPath = path;

    // 1. Design Gallery & Server Connection Diagnostics
    if (path == AppRoutes.designGallery) {
      return _buildPage(resolvedSettings, const DesignGalleryScreen());
    }
    if (path == AppRoutes.serverDiagnostics) {
      return _buildPage(resolvedSettings, const ServerDiagnosticsScreen());
    }
    if (path == AppRoutes.guestBuddy) {
      return _fadeSlideRoute(resolvedSettings, const KaarigarBuddyScreen());
    }

    // 2. Auth & Public routes
    if (path == AppRoutes.splash) {
      return _buildPage(resolvedSettings, const SplashScreen());
    }
    if (path == AppRoutes.onboarding) {
      return _buildPage(resolvedSettings, const OnboardingScreen());
    }
    if (path == AppRoutes.roleChoice) {
      return _buildPage(resolvedSettings, const RoleChoiceScreen());
    }
    if (path == AppRoutes.login) {
      return _buildPage(resolvedSettings, const LoginScreen());
    }
    if (path == AppRoutes.register) {
      final roleParam = uri.queryParameters['role'] ??
          (args is UserRole ? args.apiValue : null);
      final parsed = UserRole.fromApi(roleParam);
      final initialRole = parsed == UserRole.worker
          ? UserRole.worker
          : UserRole.customer;
      return _buildPage(
        resolvedSettings,
        RegisterScreen(initialRole: initialRole),
      );
    }
    if (path == AppRoutes.forgotPassword) {
      return _buildPage(resolvedSettings, const ForgotPasswordScreen());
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
      return _buildPage(
        resolvedSettings,
        CustomerShellScreen(initialTabIndex: index),
      );
    }

    if (path == AppRoutes.customerComplaints) {
      return _fadeSlideRoute(resolvedSettings, const MyComplaintsScreen());
    }

    if (path == AppRoutes.customerAiDiagnosis) {
      final mapArgs = args is Map<String, dynamic> ? args : null;
      return _fadeSlideRoute(
        resolvedSettings,
        AiDiagnosisScreen(
          initialText: mapArgs?['initialText'] as String?,
          autoPickPhoto: mapArgs?['autoPickPhoto'] == true,
        ),
      );
    }

    if (path == AppRoutes.customerAssistant) {
      return _fadeSlideRoute(
        resolvedSettings,
        const MarketplaceAssistantScreen(isWorkerMode: false),
      );
    }

    if (path == AppRoutes.customerBookingConfirmed) {
      return _fadeSlideRoute(
        resolvedSettings,
        args is BookingModel
            ? BookingConfirmationScreen(booking: args)
            : const CustomerShellScreen(initialTabIndex: 2),
      );
    }

    if (path == AppRoutes.customerBookingTracker) {
      return _fadeSlideRoute(
        resolvedSettings,
        args is BookingModel
            ? BookingTrackerScreen(booking: args)
            : const CustomerShellScreen(initialTabIndex: 2),
      );
    }

    // /customer/workers/:id/book
    final bookMatch = RegExp(r'^/customer/workers/([^/]+)/book$').firstMatch(path);
    if (bookMatch != null) {
      return _fadeSlideRoute(
        resolvedSettings,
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
        resolvedSettings,
        WorkerDetailScreen(workerId: workerDetailMatch.group(1)!),
      );
    }

    // Shared Booking Chat route (Customer & Worker)
    if (path == AppRoutes.bookingChat) {
      if (args is ChatScreenArgs) {
        return _fadeSlideRoute(resolvedSettings, ChatScreen(args: args));
      }
      final bookingId = uri.queryParameters['bookingId'] ?? '';
      return _fadeSlideRoute(
        resolvedSettings,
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
      return _buildPage(resolvedSettings, const WorkerShellScreen());
    }
    if (path == AppRoutes.workerProfileSetup) {
      return _fadeSlideRoute(
        resolvedSettings,
        const WorkerProfileWizardScreen(),
      );
    }
    if (path == AppRoutes.workerVoiceOnboarding) {
      return _fadeSlideRoute(
        resolvedSettings,
        const WorkerVoiceOnboardingScreen(),
      );
    }
    if (path == AppRoutes.workerActiveJob) {
      return _fadeSlideRoute(
        resolvedSettings,
        args is BookingModel
            ? WorkerActiveJobScreen(booking: args)
            : const WorkerShellScreen(),
      );
    }
    if (path == AppRoutes.workerEditProfile) {
      return _fadeSlideRoute(resolvedSettings, const WorkerProfileEditScreen());
    }
    if (path == AppRoutes.workerVerification) {
      return _fadeSlideRoute(resolvedSettings, const VerificationFormScreen());
    }
    if (path == AppRoutes.workerAssistant) {
      return _fadeSlideRoute(
        resolvedSettings,
        const MarketplaceAssistantScreen(isWorkerMode: true),
      );
    }
    if (path == AppRoutes.workerJobDone) {
      return _fadeSlideRoute(
        resolvedSettings,
        args is BookingModel
            ? WorkerJobDoneScreen(booking: args)
            : const WorkerShellScreen(),
      );
    }

    // 5. Admin routes
    if (path == AppRoutes.adminHome) {
      return _buildPage(resolvedSettings, const AdminShellScreen());
    }
    final adminVerMatch =
        RegExp(r'^/admin/verifications/([^/]+)$').firstMatch(path);
    if (adminVerMatch != null) {
      return _fadeSlideRoute(
        resolvedSettings,
        AdminVerificationDetailScreen(verificationId: adminVerMatch.group(1)!),
      );
    }

    // Fallback
    return _buildPage(resolvedSettings, const SplashScreen());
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

/// Tracks the actual stack of PageRoutes on the root Navigator so `_currentPath`
/// always stays accurate after `push`, `pop`, `replace`, and `remove` calls
/// (while ignoring temporary dialogs and bottom sheets).
class _AppRouteObserver extends NavigatorObserver {
  _AppRouteObserver({required this.onTopRouteChanged});

  final void Function(String? topPath, {required String? poppedPath})
      onTopRouteChanged;

  final List<PageRoute<dynamic>> _pageStack = [];

  String? _pathOf(Route<dynamic>? route) {
    final name = route?.settings.name;
    if (name == null || name.isEmpty) return null;
    return Uri.tryParse(name)?.path ?? name;
  }

  void _notify({String? poppedPath}) {
    final top = _pageStack.isNotEmpty ? _pathOf(_pageStack.last) : null;
    onTopRouteChanged(top, poppedPath: poppedPath);
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (route is PageRoute<dynamic>) {
      _pageStack.add(route);
      _notify();
    }
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (route is PageRoute<dynamic>) {
      _pageStack.remove(route);
      _notify(poppedPath: _pathOf(route));
    }
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (route is PageRoute<dynamic>) {
      _pageStack.remove(route);
      _notify();
    }
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    if (oldRoute is PageRoute<dynamic>) {
      final index = _pageStack.indexOf(oldRoute);
      if (index >= 0) {
        if (newRoute is PageRoute<dynamic>) {
          _pageStack[index] = newRoute;
        } else {
          _pageStack.removeAt(index);
        }
        _notify();
        return;
      }
    }
    if (newRoute is PageRoute<dynamic>) {
      _pageStack.add(newRoute);
      _notify();
    }
  }
}
