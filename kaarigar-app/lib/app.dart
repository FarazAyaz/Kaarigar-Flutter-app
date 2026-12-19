import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'core/constants/app_constants.dart';
import 'core/localization/locale_provider.dart';
import 'core/network/api_client.dart';
import 'core/router/app_router.dart';
import 'core/storage/secure_storage_service.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/theme_provider.dart';
import 'features/admin/data/admin_repository.dart';
import 'features/admin/providers/admin_provider.dart';
import 'features/auth/providers/auth_provider.dart';
import 'features/bookings/data/booking_repository.dart';
import 'features/bookings/providers/booking_provider.dart';
import 'features/chat/data/chat_repository.dart';
import 'features/chat/providers/chat_provider.dart';
import 'features/customer/data/customer_repository.dart';
import 'features/customer/providers/customer_provider.dart';
import 'features/feedback/data/feedback_repository.dart';
import 'features/feedback/providers/feedback_provider.dart';
import 'features/voice_agent/data/voice_agent_repository.dart';
import 'features/voice_agent/providers/voice_agent_provider.dart';
import 'features/voice_agent/services/voice_service.dart';
import 'features/worker/data/worker_repository.dart';
import 'features/worker/providers/worker_provider.dart';
import 'services/id_scanner_service.dart';

class KaarigarApp extends StatefulWidget {
  const KaarigarApp({
    super.key,
    required this.storage,
    required this.themeProvider,
    required this.authProvider,
    required this.apiClient,
    this.idScannerService,
    this.voiceService,
    this.initialRoute,
  });

  final SecureStorageService storage;
  final ThemeProvider themeProvider;
  final AuthProvider authProvider;
  final ApiClient apiClient;
  final IdScannerService? idScannerService;
  final VoiceService? voiceService;
  final String? initialRoute;

  @override
  State<KaarigarApp> createState() => _KaarigarAppState();
}

class _KaarigarAppState extends State<KaarigarApp> {
  late final AppRouter _appRouter;
  late final LocaleProvider _localeProvider;
  late final IdScannerService _idScannerService;
  late final bool _ownsIdScanner;
  late final VoiceService _voiceService;
  late final bool _ownsVoiceService;
  late final WorkerRepository _workerRepository;
  late final WorkerProvider _workerProvider;
  late final AdminRepository _adminRepository;
  late final AdminProvider _adminProvider;
  late final CustomerRepository _customerRepository;
  late final CustomerProvider _customerProvider;
  late final BookingRepository _bookingRepository;
  late final BookingProvider _bookingProvider;
  late final ChatRepository _chatRepository;
  late final ChatProvider _chatProvider;
  late final FeedbackRepository _feedbackRepository;
  late final FeedbackProvider _feedbackProvider;
  late final VoiceAgentRepository _voiceAgentRepository;
  late final VoiceAgentProvider _voiceAgentProvider;

  @override
  void initState() {
    super.initState();
    _appRouter = AppRouter(
      widget.authProvider,
      initialLocation: widget.initialRoute,
    );
    _localeProvider = LocaleProvider(widget.storage)..loadSavedLanguage();
    widget.apiClient.setTokenGetter(() => widget.authProvider.token);
    widget.apiClient.setLanguageGetter(
      () => _localeProvider.isUrdu ? 'ur' : 'en',
    );
    _ownsIdScanner = widget.idScannerService == null;
    _idScannerService = widget.idScannerService ?? MlKitIdScannerService();
    _ownsVoiceService = widget.voiceService == null;
    _voiceService = widget.voiceService ?? DeviceVoiceService();

    _workerRepository = WorkerRepository(widget.apiClient);
    _workerProvider = WorkerProvider(
      repository: _workerRepository,
      authProvider: widget.authProvider,
    );
    _adminRepository = AdminRepository(widget.apiClient);
    _adminProvider = AdminProvider(repository: _adminRepository);
    _customerRepository = CustomerRepository(widget.apiClient);
    _customerProvider = CustomerProvider(repository: _customerRepository);
    _bookingRepository = BookingRepository(widget.apiClient);
    _bookingProvider = BookingProvider(repository: _bookingRepository);
    _chatRepository = ChatRepository(widget.apiClient);
    _chatProvider = ChatProvider(repository: _chatRepository);
    _feedbackRepository = FeedbackRepository(widget.apiClient);
    _feedbackProvider = FeedbackProvider(repository: _feedbackRepository);
    _voiceAgentRepository = VoiceAgentRepository(widget.apiClient);
    _voiceAgentProvider = VoiceAgentProvider(
      repository: _voiceAgentRepository,
      voiceService: _voiceService,
    );
    widget.authProvider.setSessionResetHandler(_resetUserScopedProviders);
  }

  /// Clears all account-specific provider caches whenever a user logs out,
  /// loses authorization, or signs into a different account.
  void _resetUserScopedProviders() {
    _workerProvider.reset();
    _adminProvider.reset();
    _customerProvider.reset();
    _bookingProvider.reset();
    _chatProvider.reset();
    _feedbackProvider.reset();
    _voiceAgentProvider.resetAll();
  }

  @override
  void dispose() {
    widget.authProvider.setSessionResetHandler(null);
    _appRouter.dispose();
    _localeProvider.dispose();
    if (_ownsIdScanner) {
      _idScannerService.dispose();
    }
    if (_ownsVoiceService) {
      _voiceService.dispose();
    }
    _workerProvider.dispose();
    _adminProvider.dispose();
    _customerProvider.dispose();
    _bookingProvider.dispose();
    _chatProvider.dispose();
    _feedbackProvider.dispose();
    _voiceAgentProvider.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider<SecureStorageService>.value(value: widget.storage),
        Provider<ApiClient>.value(value: widget.apiClient),
        Provider<IdScannerService>.value(value: _idScannerService),
        Provider<VoiceService>.value(value: _voiceService),
        Provider<WorkerRepository>.value(value: _workerRepository),
        Provider<AdminRepository>.value(value: _adminRepository),
        Provider<CustomerRepository>.value(value: _customerRepository),
        Provider<BookingRepository>.value(value: _bookingRepository),
        Provider<ChatRepository>.value(value: _chatRepository),
        Provider<FeedbackRepository>.value(value: _feedbackRepository),
        Provider<VoiceAgentRepository>.value(value: _voiceAgentRepository),
        ChangeNotifierProvider<ThemeProvider>.value(
          value: widget.themeProvider,
        ),
        ChangeNotifierProvider<LocaleProvider>.value(
          value: _localeProvider,
        ),
        ChangeNotifierProvider<AuthProvider>.value(
          value: widget.authProvider,
        ),
        ChangeNotifierProvider<WorkerProvider>.value(value: _workerProvider),
        ChangeNotifierProvider<AdminProvider>.value(value: _adminProvider),
        ChangeNotifierProvider<CustomerProvider>.value(
          value: _customerProvider,
        ),
        ChangeNotifierProvider<BookingProvider>.value(value: _bookingProvider),
        ChangeNotifierProvider<ChatProvider>.value(value: _chatProvider),
        ChangeNotifierProvider<FeedbackProvider>.value(
          value: _feedbackProvider,
        ),
        ChangeNotifierProvider<VoiceAgentProvider>.value(
          value: _voiceAgentProvider,
        ),
      ],
      child: Consumer2<ThemeProvider, LocaleProvider>(
        builder: (context, themeProvider, localeProvider, _) {
          return MaterialApp(
            title: AppConstants.appName,
            debugShowCheckedModeBanner: false,
            theme: AppTheme.lightFor(isUrdu: localeProvider.isUrdu),
            darkTheme: AppTheme.darkFor(isUrdu: localeProvider.isUrdu),
            themeMode: themeProvider.themeMode,
            navigatorKey: _appRouter.navigatorKey,
            navigatorObservers: [_appRouter.routeObserver],
            initialRoute: _appRouter.initialRoute,
            onGenerateRoute: _appRouter.onGenerateRoute,
            builder: (context, child) {
              return Directionality(
                textDirection: localeProvider.textDirection,
                child: child ?? const SizedBox.shrink(),
              );
            },
          );
        },
      ),
    );
  }
}
