import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:provider/provider.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/localization/locale_provider.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/services/polling_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/theme_provider.dart';
import '../../../core/utils/feedback_helpers.dart';
import '../../../core/widgets/widgets.dart';
import '../../auth/providers/auth_provider.dart';
import '../../bookings/models/booking_model.dart';
import '../../bookings/providers/booking_provider.dart';
import '../../bookings/widgets/booking_card.dart';
import '../../chat/providers/chat_provider.dart';
import '../../feedback/providers/feedback_provider.dart';
import '../../feedback/widgets/worker_feedback_insights_card.dart';
import '../../voice_agent/models/voice_intent_model.dart';
import '../../voice_agent/providers/voice_agent_provider.dart';
import '../../voice_agent/widgets/voice_assistant_sheet.dart';
import '../providers/worker_provider.dart';
import '../widgets/incoming_call_alert_sheet.dart';
import '../widgets/unverified_notice_banner.dart';
import '../widgets/verification_status_card.dart';
import '../widgets/worker_job_sheets.dart';

/// Worker Shell with 4-tab bottom nav: Home, Jobs, Reviews, Profile.
class WorkerShellScreen extends StatefulWidget {
  const WorkerShellScreen({super.key});

  @override
  State<WorkerShellScreen> createState() => _WorkerShellScreenState();
}

class _WorkerShellScreenState extends State<WorkerShellScreen> {
  int _currentIndex = 0;
  bool _initialTabChosen = false;
  String _jobFilter = 'all';
  late final PollingService _poller;
  final Set<String> _alertedBookingIds = {};
  bool _alertShowing = false;

  static const _jobFilters = [
    ('all', 'All', 'سب'),
    ('pending', 'Pending', 'زیر التواء'),
    ('accepted', 'Accepted', 'قبول شدہ'),
    ('completed', 'Completed', 'مکمل'),
    ('declined', 'Declined', 'مسترد'),
  ];

  String _jobFilterLabel(String key, LocaleProvider loc) {
    for (final entry in _jobFilters) {
      if (entry.$1 == key) return loc.t(entry.$2, entry.$3);
    }
    return key;
  }

  @override
  void initState() {
    super.initState();
    _poller = PollingService(
      baseInterval: const Duration(seconds: 4),
      onPoll: _pollIncomingRequests,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final workerProvider = context.read<WorkerProvider>();
      final bookingProvider = context.read<BookingProvider>();
      final feedbackProvider = context.read<FeedbackProvider>();
      await Future.wait([
        workerProvider.loadWorkspace(force: true),
        bookingProvider.loadIncomingBookings(),
        feedbackProvider.loadWorkerReviews(),
        feedbackProvider.loadWorkerFeedbackAnalysis(),
      ]);
      if (!mounted) return;
      for (final b in bookingProvider.incomingBookings) {
        _alertedBookingIds.add(b.id);
      }
      _poller.start();
      if (_initialTabChosen) return;
      _initialTabChosen = true;
      setState(() {
        _currentIndex = workerProvider.hasProfile ? 0 : 3;
      });
    });
  }

  @override
  void dispose() {
    _poller.dispose();
    super.dispose();
  }

  Future<void> _pollIncomingRequests() async {
    if (!mounted || _alertShowing) return;
    final bookingProvider = context.read<BookingProvider>();
    await bookingProvider.loadIncomingBookings(silent: true);
    if (!mounted || _alertShowing) return;

    final freshUrgent = bookingProvider.pendingIncomingBookings
        .where(
          (b) =>
              b.urgency == BookingUrgency.now &&
              !_alertedBookingIds.contains(b.id),
        )
        .firstOrNull;
    if (freshUrgent != null) {
      _alertedBookingIds.add(freshUrgent.id);
      _alertShowing = true;
      final choice = await IncomingCallAlertSheet.show(
        context,
        booking: freshUrgent,
      );
      _alertShowing = false;
      if (!mounted) return;
      if (choice == IncomingAlertChoice.accept) {
        await _handleJobStatusChange(freshUrgent, BookingStatus.accepted);
      } else if (choice == IncomingAlertChoice.decline) {
        await _handleJobStatusChange(freshUrgent, BookingStatus.declined);
      }
    }
  }

  void _speakText(String text, LocaleProvider loc) {
    try {
      final voice = context.read<VoiceAgentProvider>();
      voice.setLocale(loc.isUrdu ? VoiceLocale.urdu : VoiceLocale.english);
      voice.speakConfirmation(text);
    } catch (_) {}
  }

  Future<void> _handleLogout() async {
    final isUrdu = context.readIsUrdu;
    final confirmed = await showAppConfirmDialog(
      context,
      title: isUrdu ? 'کاریگر سے سائن آؤٹ کریں؟' : 'Sign out of Kaarigar?',
      message: isUrdu
          ? 'آپ کا سیشن اس ڈیوائس سے ہٹا دیا جائے گا۔'
          : 'Your session token will be cleared from this device.',
      confirmLabel: isUrdu ? 'سائن آؤٹ' : 'Sign Out',
      cancelLabel: isUrdu ? 'منسوخ' : 'Cancel',
      isDestructive: true,
      icon: Icons.logout_rounded,
    );

    if (!confirmed || !mounted) return;
    context.read<WorkerProvider>().reset();
    context.read<BookingProvider>().reset();
    context.read<ChatProvider>().reset();
    context.read<FeedbackProvider>().reset();
    await context.read<AuthProvider>().logout();
    if (!mounted) return;
    showAppSnackBar(
      context,
      message: isUrdu ? 'کامیابی سے سائن آؤٹ ہو گئے۔' : 'Signed out successfully.',
      type: AppSnackBarType.info,
    );
  }

  Future<void> _openProfileWizard() async {
    final saved =
        await Navigator.of(context).pushNamed(AppRoutes.workerProfileSetup);
    if (saved == true && mounted) {
      await context.read<WorkerProvider>().loadWorkspace(force: true);
    }
  }

  Future<void> _openEditProfile() async {
    final saved =
        await Navigator.of(context).pushNamed(AppRoutes.workerEditProfile);
    if (saved == true && mounted) {
      await context.read<WorkerProvider>().loadWorkspace(force: true);
    }
  }

  Future<void> _openVerificationForm() async {
    final submitted =
        await Navigator.of(context).pushNamed(AppRoutes.workerVerification);
    if (submitted == true && mounted) {
      await context.read<WorkerProvider>().loadWorkspace(force: true);
    }
  }

  String _mapDeclineReasonCode(String? reason) {
    final lower = (reason ?? '').toLowerCase();
    if (lower.contains('far')) return 'too_far';
    if (lower.contains('busy')) return 'busy';
    if (lower.contains('trade')) return 'wrong_trade';
    if (lower.contains('budget') || lower.contains('price')) return 'price_low';
    return 'other';
  }

  Future<void> _openVoiceOnboarding() async {
    final saved =
        await Navigator.of(context).pushNamed(AppRoutes.workerVoiceOnboarding);
    if (saved == true && mounted) {
      await context.read<WorkerProvider>().loadWorkspace(force: true);
    }
  }

  Future<void> _openActiveJob(BookingModel booking) async {
    await Navigator.of(context).pushNamed(
      AppRoutes.workerActiveJob,
      arguments: booking,
    );
    if (!mounted) return;
    await Future.wait([
      context.read<WorkerProvider>().loadWorkspace(force: true),
      context.read<BookingProvider>().loadIncomingBookings(silent: true),
    ]);
  }

  Future<void> _handleJobStatusChange(
    BookingModel booking,
    BookingStatus nextStatus,
  ) async {
    String? declineReason;

    if (nextStatus == BookingStatus.declined) {
      final loc = context.read<LocaleProvider>();
      declineReason = await showAppBottomSheet<String>(
        context,
        title: loc.t('Why decline?', 'کیوں نہیں؟'),
        subtitle: booking.customerName,
        child: DeclineReasonSheetContent(customerName: booking.customerName),
      );
      if (declineReason == null || !mounted) return;
    } else if (nextStatus == BookingStatus.completed) {
      final loc = context.read<LocaleProvider>();
      final confirmed = await showAppBottomSheet<bool>(
        context,
        title: loc.t('Is the job complete?', 'کیا کام مکمل ہو گیا؟'),
        subtitle: '${booking.customerName} · ${booking.description}',
        child: ConfirmJobCompleteSheetContent(booking: booking),
      );
      if (confirmed != true || !mounted) return;
    }

    final bookingProvider = context.read<BookingProvider>();
    BookingModel? updated;
    if (nextStatus == BookingStatus.accepted) {
      updated = await bookingProvider.acceptIncomingBooking(booking.id);
    } else if (nextStatus == BookingStatus.declined) {
      updated = await bookingProvider.declineIncomingBooking(
        booking.id,
        declineReasonCode: _mapDeclineReasonCode(declineReason),
        declineReason: declineReason,
      );
    } else if (nextStatus == BookingStatus.completed) {
      updated = await bookingProvider.completeIncomingBooking(
        booking.id,
        cashReceived: booking.effectivePrice,
      );
    } else {
      final ok = await bookingProvider.updateIncomingStatus(
        bookingId: booking.id,
        status: nextStatus,
        declineReason: declineReason,
      );
      if (ok) {
        updated = bookingProvider.incomingBookings
            .where((b) => b.id == booking.id)
            .firstOrNull;
      }
    }

    if (!mounted) return;
    if (updated != null) {
      unawaited(context.read<WorkerProvider>().loadWorkspace(force: true));
      if (nextStatus == BookingStatus.completed) {
        Navigator.of(context).pushNamed(
          AppRoutes.workerJobDone,
          arguments: updated,
        );
      } else if (nextStatus == BookingStatus.accepted) {
        showAppSnackBar(
          context,
          message: 'Job accepted! Tap the Active Job banner for ETA & Start Code.',
          type: AppSnackBarType.success,
        );
      } else {
        showAppSnackBar(
          context,
          message: 'Booking marked as ${nextStatus.label}.',
          type: nextStatus == BookingStatus.declined
              ? AppSnackBarType.warning
              : AppSnackBarType.success,
        );
      }
    } else if (bookingProvider.actionError != null) {
      showAppSnackBar(
        context,
        message: bookingProvider.actionError!,
        type: AppSnackBarType.error,
      );
    }
  }

  Future<void> _openWorkerVoiceAssistant() async {
    HapticFeedback.lightImpact();
    final voiceProvider = context.read<VoiceAgentProvider>();
    final localeProvider = context.read<LocaleProvider>();
    await voiceProvider.resetSession();
    voiceProvider.setLocale(
      localeProvider.isUrdu ? VoiceLocale.urdu : VoiceLocale.english,
    );
    if (!mounted) return;

    final outcome = await showAppBottomSheet<VoiceAssistantOutcome>(
      context,
      title: localeProvider.t('Kaarigar Worker Assistant', 'کاریگر وائس اسسٹنٹ'),
      subtitle: localeProvider.t(
        'Ask about bookings, schedule, availability, or how to finish jobs',
        'آنے والے کام، شیڈول، دستیابی یا کام مکمل کرنے کے بارے میں پوچھیں',
      ),
      child: const VoiceAssistantSheetContent(isWorkerMode: true),
    );

    await _applyWorkerAssistantOutcome(outcome, localeProvider);
  }

  Future<void> _openWorkerMarketplaceAssistant() async {
    HapticFeedback.lightImpact();
    final localeProvider = context.read<LocaleProvider>();
    final outcome = await Navigator.of(context).pushNamed(
      AppRoutes.workerAssistant,
    );
    if (outcome is VoiceAssistantOutcome) {
      await _applyWorkerAssistantOutcome(outcome, localeProvider);
    }
  }

  Future<void> _applyWorkerAssistantOutcome(
    VoiceAssistantOutcome? outcome,
    LocaleProvider localeProvider,
  ) async {
    if (outcome == null || !mounted) return;

    if (outcome.action == VoiceAssistantActionType.availabilityUpdated) {
      await context.read<WorkerProvider>().loadWorkspace(force: true);
      if (!mounted) return;
      showAppSnackBar(
        context,
        message: localeProvider.t(
          'Your availability status has been updated.',
          'آپ کی دستیابی تبدیل کر دی گئی ہے۔',
        ),
        type: AppSnackBarType.success,
      );
    } else if (outcome.action == VoiceAssistantActionType.openWorkerJobs) {
      await context.read<BookingProvider>().loadIncomingBookings();
      if (!mounted) return;
      setState(() => _currentIndex = 1);
    } else if (outcome.action == VoiceAssistantActionType.openWorkerProfile) {
      await context.read<WorkerProvider>().loadWorkspace(force: true);
      if (!mounted) return;
      setState(() => _currentIndex = 3);
    }
  }

  @override
  Widget build(BuildContext context) {
    final themeProvider = context.watch<ThemeProvider>();
    final localeProvider = context.watch<LocaleProvider>();
    final workerProvider = context.watch<WorkerProvider>();
    final bookingProvider = context.watch<BookingProvider>();
    final semantic = context.semanticColors;

    final pendingJobsCount = bookingProvider.incomingBookings
        .where((b) => b.status == BookingStatus.pending)
        .length;

    final titles = [
      localeProvider.t('Worker Dashboard', 'کاریگر ہوم'),
      localeProvider.t('My Jobs', 'میرے کام'),
      localeProvider.t('My Reviews', 'ریویوز'),
      localeProvider.t('Worker Profile', 'پروفائل'),
    ];

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: Text(titles[_currentIndex]),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(height: 1, color: semantic.border),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: Center(
              child: LanguageTogglePill(
                isUrdu: localeProvider.isUrdu,
                onChanged: localeProvider.setUrdu,
              ),
            ),
          ),
          IconButton(
            tooltip:
                themeProvider.isDark ? 'Switch to Light' : 'Switch to Dark',
            icon: Icon(
              themeProvider.isDark
                  ? Icons.light_mode_rounded
                  : Icons.dark_mode_rounded,
            ),
            onPressed: themeProvider.toggleTheme,
          ),
          IconButton(
            tooltip: 'Sign Out',
            icon: const Icon(Icons.logout_rounded),
            onPressed: _handleLogout,
          ),
        ],
      ),
      body: _buildBody(context, workerProvider, bookingProvider, localeProvider),
      floatingActionButton: _currentIndex == 0
          ? FloatingActionButton.extended(
              heroTag: 'worker_voice_fab',
              backgroundColor: Theme.of(context).colorScheme.primary,
              foregroundColor: Colors.white,
              onPressed: _openWorkerVoiceAssistant,
              icon: const Icon(Icons.mic_rounded),
              label: Text(localeProvider.t('Voice Help', 'آواز سے مدد')),
            )
          : null,
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: semantic.border, width: 1)),
        ),
        child: NavigationBar(
          selectedIndex: _currentIndex,
          onDestinationSelected: (index) {
            HapticFeedback.selectionClick();
            setState(() => _currentIndex = index);
            if (index == 0 || index == 1) {
              bookingProvider.loadIncomingBookings();
            } else if (index == 2) {
              final feedback = context.read<FeedbackProvider>();
              feedback.loadWorkerReviews();
              feedback.loadWorkerFeedbackAnalysis();
            }
          },
          destinations: [
            NavigationDestination(
              icon: const Icon(Icons.home_outlined),
              selectedIcon: const Icon(Icons.home_rounded),
              label: localeProvider.t('Home', 'ہوم'),
            ),
            NavigationDestination(
              icon: Badge(
                isLabelVisible: pendingJobsCount > 0,
                label: Text('$pendingJobsCount'),
                child: const Icon(Icons.work_outline_rounded),
              ),
              selectedIcon: Badge(
                isLabelVisible: pendingJobsCount > 0,
                label: Text('$pendingJobsCount'),
                child: const Icon(Icons.work_rounded),
              ),
              label: localeProvider.t('Jobs', 'کام'),
            ),
            NavigationDestination(
              icon: const Icon(Icons.star_outline_rounded),
              selectedIcon: const Icon(Icons.star_rounded),
              label: localeProvider.t('Reviews', 'ریویوز'),
            ),
            NavigationDestination(
              icon: const Icon(Icons.person_outline_rounded),
              selectedIcon: const Icon(Icons.person_rounded),
              label: localeProvider.t('Profile', 'پروفائل'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    WorkerProvider workerProvider,
    BookingProvider bookingProvider,
    LocaleProvider loc,
  ) {
    if (workerProvider.isLoading && !workerProvider.hasLoadedOnce) {
      return ListView(
        padding: const EdgeInsets.all(AppSpacing.screenPadding),
        children: [
          ShimmerLoader.workerCard(),
          const SizedBox(height: AppSpacing.md),
          ShimmerLoader.box(height: 150, borderRadius: AppSpacing.radiusLg),
        ],
      );
    }

    if (workerProvider.loadError != null && !workerProvider.hasLoadedOnce) {
      return ErrorState(
        isOffline: workerProvider.isOfflineError,
        message: workerProvider.loadError!,
        onRetry: () => workerProvider.loadWorkspace(force: true),
      );
    }

    return RefreshIndicator(
      onRefresh: () => Future.wait([
        workerProvider.loadWorkspace(force: true),
        bookingProvider.loadIncomingBookings(),
        context.read<FeedbackProvider>().loadWorkerReviews(),
        context.read<FeedbackProvider>().loadWorkerFeedbackAnalysis(),
      ]),
      child: switch (_currentIndex) {
        0 => _buildHomeTab(context, workerProvider, bookingProvider, loc),
        1 => _buildJobsTab(context, workerProvider, bookingProvider, loc),
        2 => _buildReviewsTab(context, workerProvider, loc),
        _ => _buildProfileTab(context, workerProvider, loc),
      },
    );
  }

  /// Redesigned Worker Dashboard matching the Deep Teal commercial reference:
  /// Greeting + Availability Hero Card + Active Job Spotlight + 2x2 Metrics Grid + Incoming Requests.
  Widget _buildHomeTab(
    BuildContext context,
    WorkerProvider workerProvider,
    BookingProvider bookingProvider,
    LocaleProvider loc,
  ) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final semantic = context.semanticColors;
    final user = context.watch<AuthProvider>().user;
    final profile = workerProvider.profile;
    final feedback = context.watch<FeedbackProvider>();
    final firstName = (user?.name ?? 'Worker').split(' ').first;
    final initials = (user?.name.isNotEmpty == true ? user!.name[0] : 'W')
        .toUpperCase();
    final rateFormat = NumberFormat('#,##0', 'en_US');

    final pendingJobs = bookingProvider.incomingBookings
        .where((b) => b.status == BookingStatus.pending)
        .toList();
    final activeJobs = bookingProvider.incomingBookings
        .where(
          (b) =>
              b.status == BookingStatus.accepted ||
              b.status == BookingStatus.onTheWay ||
              b.status == BookingStatus.inProgress,
        )
        .toList();
    final completedJobs = bookingProvider.incomingBookings
        .where((b) => b.status == BookingStatus.completed)
        .toList();
    final completedCount = completedJobs.length;
    final totalEarnings =
        completedJobs.fold<int>(0, (sum, b) => sum + b.effectivePrice);
    final activeJob = bookingProvider.activeWorkerJob;

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(AppSpacing.screenPadding),
      children: [
        // Greeting Header + Listen Button
        Row(
          children: [
            CircleAvatar(
              radius: 26,
              backgroundColor: semantic.tealSurface,
              child: Text(
                initials,
                style: theme.textTheme.titleLarge?.copyWith(
                  color: colors.primary,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    loc.t('Salam, $firstName', 'سلام، $firstName'),
                    style: theme.textTheme.headlineMedium,
                  ),
                  Text(
                    profile != null
                        ? '${profile.category.label} · ${profile.area}'
                        : loc.t(
                            'Set up your worker profile',
                            'اپنا پروفائل مکمل کریں',
                          ),
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            ListenButton(
              isUrdu: loc.isUrdu,
              onTap: () => _speakText(
                loc.isUrdu
                    ? 'سلام $firstName! آپ کے پاس ${pendingJobs.length} نئی درخواستیں اور ${activeJobs.length} جاری کام ہیں۔'
                    : 'Salam $firstName! You have ${pendingJobs.length} pending job requests and ${activeJobs.length} active jobs.',
                loc,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),

        // Deep Teal Availability Hero Card
        Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [AppColors.primary, AppColors.primaryDark],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: AppColors.primary.withValues(alpha: 0.22),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: workerProvider.isAvailable
                      ? AppColors.accent
                      : Colors.white.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  workerProvider.isAvailable
                      ? Icons.bolt_rounded
                      : (profile?.category.icon ?? Icons.verified_user_rounded),
                  color: workerProvider.isAvailable
                      ? AppColors.slate900
                      : Colors.white,
                  size: 24,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: workerProvider.isAvailable
                                ? AppColors.success
                                : AppColors.accent,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            !workerProvider.isVerified
                                ? loc.t(
                                    'Verification required',
                                    'تصدیق درکار ہے',
                                  )
                                : activeJob != null
                                    ? loc.t(
                                        'Busy on active job',
                                        'جاری کام میں مصروف',
                                      )
                                    : workerProvider.isAvailable
                                        ? loc.t(
                                            'Available for Work',
                                            'کام کے لیے دستیاب',
                                          )
                                        : loc.t('Offline', 'آف لائن'),
                            style: theme.textTheme.titleMedium?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      !workerProvider.isVerified
                          ? loc.t(
                              'Submit CNIC & skills to earn your Verified badge.',
                              'شناختی کارڈ اور مہارت کی تفصیلات جمع کروائیں۔',
                            )
                          : activeJob != null
                              ? loc.t(
                                  'Tap your active job card below to update ETA or complete.',
                                  'جاری کام مکمل کرنے کے لیے نیچے ٹیپ کریں۔',
                                )
                              : workerProvider.isAvailable
                                  ? loc.t(
                                      'Visible to customers in ${profile?.area ?? 'Islamabad'}.',
                                      'گاہک آپ کو ابھی بک کر سکتے ہیں۔',
                                    )
                                  : loc.t(
                                      'Toggle on to receive live job requests.',
                                      'نئی درخواستیں لینے کے لیے آن کریں۔',
                                    ),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: Colors.white.withValues(alpha: 0.8),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              if (!workerProvider.isVerified)
                FilledButton(
                  onPressed: workerProvider.hasProfile
                      ? _openVerificationForm
                      : _openProfileWizard,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.accent,
                    foregroundColor: AppColors.slate900,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(11),
                    ),
                  ),
                  child: Text(
                    workerProvider.hasProfile ? 'Verify' : 'Setup',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                )
              else
                Switch(
                  value: workerProvider.isAvailable,
                  activeThumbColor: Colors.white,
                  activeTrackColor: AppColors.success,
                  onChanged: (workerProvider.isTogglingAvailability ||
                          activeJob != null)
                      ? null
                      : (val) async {
                          final ok =
                              await workerProvider.toggleAvailability(val);
                          if (!ok &&
                              context.mounted &&
                              workerProvider.actionError != null) {
                            showAppSnackBar(
                              context,
                              message: workerProvider.actionError!,
                              type: AppSnackBarType.warning,
                            );
                          }
                        },
                ),
            ],
          ),
        ),

        if (activeJob != null) ...[
          const SizedBox(height: AppSpacing.sm),
          AppCard(
            onTap: () => _openActiveJob(activeJob),
            backgroundColor: semantic.warningSurface,
            borderColor: AppColors.accent.withValues(alpha: 0.5),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: AppColors.accent.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.handyman_rounded,
                    color: AppColors.accentDark,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        loc.t(
                          'Active job: ${activeJob.customerName}',
                          'جاری کام: ${activeJob.customerName}',
                        ),
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: semantic.textPrimary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        loc.t(
                          'Tap to update ETA, enter start code, or complete',
                          'راستہ، اسٹارٹ کوڈ یا کام مکمل کرنے کے لیے ٹیپ کریں',
                        ),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: semantic.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.chevron_right_rounded,
                  color: semantic.textPrimary,
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.md),

        // 2x2 Metrics Dashboard Grid matching Worker Dashboard reference
        Row(
          children: [
            Expanded(
              child: _WorkerMetricCard(
                icon: Icons.account_balance_wallet_outlined,
                iconBg: semantic.tealSurface,
                iconColor: colors.primary,
                label: loc.t('Today\'s Earnings', 'کمائی'),
                value: totalEarnings > 0
                    ? 'PKR ${rateFormat.format(totalEarnings)}'
                    : (profile != null
                        ? 'PKR ${rateFormat.format(profile.rate)}'
                        : 'PKR 0'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _WorkerMetricCard(
                icon: Icons.task_alt_rounded,
                iconBg: semantic.successSurface,
                iconColor: semantic.success,
                label: loc.t('Completed Jobs', 'مکمل کام'),
                value: '$completedCount',
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _WorkerMetricCard(
                icon: Icons.star_rounded,
                iconBg: semantic.warningSurface,
                iconColor: AppColors.accentDark,
                label: loc.t('Rating', 'ریٹنگ'),
                value: feedback.workerReviews.avgRating > 0
                    ? '${feedback.workerReviews.avgRating.toStringAsFixed(1)} ★'
                    : 'New',
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _WorkerMetricCard(
                icon: Icons.notifications_active_outlined,
                iconBg: pendingJobs.isNotEmpty
                    ? semantic.errorSurface
                    : semantic.surfaceSubtle,
                iconColor:
                    pendingJobs.isNotEmpty ? semantic.error : semantic.textMuted,
                label: loc.t('Pending Requests', 'نئی درخواستیں'),
                value: '${pendingJobs.length}',
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),

        // Incoming Requests Section
        Row(
          children: [
            Expanded(
              child: Row(
                children: [
                  Flexible(
                    child: Text(
                      loc.t('Incoming Requests', 'نئی درخواستیں'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.headlineSmall,
                    ),
                  ),
                  if (pendingJobs.isNotEmpty) ...[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: semantic.errorSurface,
                        borderRadius: AppSpacing.borderRadiusPill,
                      ),
                      child: Text(
                        '${pendingJobs.length} New',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: semantic.error,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            TextButton(
              onPressed: () => setState(() => _currentIndex = 1),
              child: Text(loc.t('View Jobs', 'سب کام')),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),

        if (pendingJobs.isEmpty && activeJobs.isEmpty)
          AppCard(
            child: EmptyState(
              icon: Icons.assignment_outlined,
              title: workerProvider.hasProfile
                  ? loc.t(
                      'No new requests right now',
                      'ابھی کوئی نئی درخواست نہیں',
                    )
                  : loc.t(
                      'Complete your profile first',
                      'پہلے اپنا پروفائل بنائیں',
                    ),
              subtitle: workerProvider.hasProfile
                  ? loc.t(
                      'Incoming booking requests from customers will appear here.',
                      'گاہکوں کی بکنگ درخواستیں یہاں نظر آئیں گی۔',
                    )
                  : loc.t(
                      'Set up your trade, area, skills, and starting rate in 3 steps.',
                      'تین آسان مراحل میں اپنا پروفائل مکمل کریں۔',
                    ),
              actionLabel:
                  workerProvider.hasProfile ? null : 'Start Profile Setup',
              onAction: workerProvider.hasProfile ? null : _openProfileWizard,
            ),
          )
        else ...[
          for (final job in pendingJobs) ...[
            _IncomingRequestCard(
              booking: job,
              isUrdu: loc.isUrdu,
              isUpdating: bookingProvider.updatingBookingId == job.id,
              onListen: () => _speakText(
                loc.isUrdu
                    ? '${job.customerName} نے ${job.address} سے درخواست بھیجی ہے: ${job.description}'
                    : 'New request from ${job.customerName} at ${job.address}: ${job.description}',
                loc,
              ),
              onAccept: () => _handleJobStatusChange(job, BookingStatus.accepted),
              onDecline: () =>
                  _handleJobStatusChange(job, BookingStatus.declined),
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
          if (activeJobs.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              loc.t('Accepted jobs', 'قبول شدہ کام'),
              style: theme.textTheme.headlineSmall,
            ),
            const SizedBox(height: AppSpacing.xs),
            for (final job in activeJobs) ...[
              BookingCard(
                booking: job,
                isWorkerView: true,
                isUpdating: bookingProvider.updatingBookingId == job.id,
                onComplete: () =>
                    _handleJobStatusChange(job, BookingStatus.completed),
              ),
              const SizedBox(height: AppSpacing.sm),
            ],
          ],
        ],
        const SizedBox(height: AppSpacing.md),

        // AI Worker Assistant (Text + Voice Chat) Card
        AppCard(
          key: const ValueKey('worker_open_assistant_btn'),
          borderRadius: 18,
          onTap: _openWorkerMarketplaceAssistant,
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: 12,
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: semantic.tealSurface,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.forum_outlined,
                  color: colors.primary,
                  size: 21,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      loc.t(
                        'AI Worker Assistant (Chat & Voice)',
                        'کاریگر AI اسسٹنٹ (چیٹ اور آواز)',
                      ),
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      loc.t(
                        'Ask about your bookings, availability, or CNIC verification',
                        'اپنے کام، دستیابی یا شناختی تصدیق کے بارے میں پوچھیں',
                      ),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: semantic.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: colors.primary),
            ],
          ),
        ),
        const SizedBox(height: 80),
      ],
    );
  }

  Widget _buildJobsTab(
    BuildContext context,
    WorkerProvider workerProvider,
    BookingProvider bookingProvider,
    LocaleProvider loc,
  ) {
    final colors = Theme.of(context).colorScheme;
    final semantic = context.semanticColors;

    final filteredJobs = _jobFilter == 'all'
        ? bookingProvider.incomingBookings
        : bookingProvider.incomingBookings
            .where((b) => b.status.apiValue == _jobFilter)
            .toList();

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(AppSpacing.screenPadding),
      children: [
        if (!workerProvider.isVerified) ...[
          UnverifiedNoticeBanner(
            hasProfile: workerProvider.hasProfile,
            status: workerProvider.verification.status,
            onActionTap: workerProvider.hasProfile
                ? _openVerificationForm
                : _openProfileWizard,
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: _jobFilters.map((entry) {
              final selected = _jobFilter == entry.$1;
              return Padding(
                padding: const EdgeInsetsDirectional.only(end: AppSpacing.xs),
                child: ChoiceChip(
                  label: Text(loc.t(entry.$2, entry.$3)),
                  selected: selected,
                  selectedColor: colors.primary,
                  labelStyle: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color:
                            selected ? colors.onPrimary : semantic.textPrimary,
                      ),
                  side: BorderSide(
                    color: selected ? colors.primary : semantic.border,
                  ),
                  onSelected: (_) => setState(() => _jobFilter = entry.$1),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        if (bookingProvider.isLoadingIncoming &&
            bookingProvider.incomingBookings.isEmpty) ...[
          ShimmerLoader.workerCard(),
          const SizedBox(height: AppSpacing.sm),
          ShimmerLoader.workerCard(),
        ] else if (bookingProvider.incomingError != null &&
            bookingProvider.incomingBookings.isEmpty) ...[
          ErrorState(
            isOffline: bookingProvider.isOffline,
            message: bookingProvider.incomingError!,
            onRetry: bookingProvider.loadIncomingBookings,
          ),
        ] else if (filteredJobs.isEmpty) ...[
          AppCard(
            child: EmptyState(
              icon: Icons.assignment_outlined,
              title: workerProvider.hasProfile
                  ? (_jobFilter == 'all'
                      ? loc.t(
                          'No incoming job requests yet',
                          'ابھی کوئی نئی کام کی درخواست نہیں',
                        )
                      : loc.t(
                          'No $_jobFilter jobs',
                          '${_jobFilterLabel(_jobFilter, loc)} کام موجود نہیں',
                        ))
                  : loc.t(
                      'Complete your profile to receive jobs',
                      'کام حاصل کرنے کے لیے اپنا پروفائل مکمل کریں',
                    ),
              subtitle: workerProvider.hasProfile
                  ? loc.t(
                      'Customer booking requests will appear here. Pull down to refresh.',
                      'کسٹمر کی درخواستیں یہاں نظر آئیں گی۔ ریفریش کرنے کے لیے نیچے کھینچیں۔',
                    )
                  : loc.t(
                      'Set up your skills, area, and starting rate in 3 quick steps so customers can discover you.',
                      '3 آسان مراحل میں اپنی مہارت، علاقہ اور ریٹ شامل کریں تاکہ کسٹمر آپ کو ڈھونڈ سکیں۔',
                    ),
              actionLabel: workerProvider.hasProfile
                  ? null
                  : loc.t('Start Profile Setup', 'پروفائل سیٹ اپ شروع کریں'),
              onAction: workerProvider.hasProfile ? null : _openProfileWizard,
            ),
          ),
        ] else ...[
          for (int i = 0; i < filteredJobs.length; i++) ...[
            BookingCard(
              booking: filteredJobs[i],
              isWorkerView: true,
              isUpdating:
                  bookingProvider.updatingBookingId == filteredJobs[i].id,
              onAccept: () => _handleJobStatusChange(
                filteredJobs[i],
                BookingStatus.accepted,
              ),
              onDecline: () => _handleJobStatusChange(
                filteredJobs[i],
                BookingStatus.declined,
              ),
              onComplete: () => _handleJobStatusChange(
                filteredJobs[i],
                BookingStatus.completed,
              ),
            ),
            if (i < filteredJobs.length - 1)
              const SizedBox(height: AppSpacing.sm),
          ],
        ],
      ],
    );
  }

  Widget _buildProfileTab(
    BuildContext context,
    WorkerProvider workerProvider,
    LocaleProvider loc,
  ) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final semantic = context.semanticColors;
    final user = context.watch<AuthProvider>().user;
    final profile = workerProvider.profile;
    final rateFormat = NumberFormat('#,##0', 'en_US');

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(AppSpacing.screenPadding),
      children: [
        if (!workerProvider.isVerified) ...[
          UnverifiedNoticeBanner(
            hasProfile: workerProvider.hasProfile,
            status: workerProvider.verification.status,
            onActionTap: workerProvider.hasProfile
                ? _openVerificationForm
                : _openProfileWizard,
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        if (profile == null) ...[
          AppCard(
            borderRadius: 22,
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              children: [
                Container(
                  width: 68,
                  height: 68,
                  decoration: BoxDecoration(
                    color: semantic.tealSurface,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.engineering_rounded,
                    size: 34,
                    color: colors.primary,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  loc.t(
                    'Set Up Your Kaarigar Profile',
                    'اپنا کاریگر پروفائل مکمل کریں',
                  ),
                  style: theme.textTheme.headlineSmall,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  loc.t(
                    'Choose your trade, Islamabad/Rawalpindi area, skills, and starting rate in PKR to start receiving customer bookings.',
                    'کام حاصل کرنے کے لیے اپنا پیشہ، اسلام آباد/راولپنڈی کا علاقہ، مہارت اور کم از کم ریٹ منتخب کریں۔',
                  ),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: semantic.textSecondary,
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                AppButton(
                  label: loc.t(
                    'Start 3-Step Profile Wizard',
                    '3 مراحل میں پروفائل بنائیں',
                  ),
                  icon: Icons.auto_fix_high_rounded,
                  onPressed: _openProfileWizard,
                ),
                const SizedBox(height: AppSpacing.sm),
                AppButton(
                  label: loc.t(
                    'Or Build Profile with Voice (AI)',
                    'یا آواز کے ذریعے پروفائل بنائیں (AI)',
                  ),
                  icon: Icons.mic_rounded,
                  variant: AppButtonVariant.outline,
                  onPressed: _openVoiceOnboarding,
                ),
              ],
            ),
          ),
        ] else ...[
          if (!workerProvider.isVerified) ...[
            VerificationStatusCard(
              verification: workerProvider.verification,
              resolveDocumentUrl: workerProvider.resolveDocumentUrl,
              onApplyTap: _openVerificationForm,
            ),
            const SizedBox(height: AppSpacing.md),
          ],
          AppCard(
            borderRadius: 20,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CircleAvatar(
                      radius: 28,
                      backgroundColor: semantic.tealSurface,
                      child: Text(
                        (user?.name.isNotEmpty == true ? user!.name[0] : 'W')
                            .toUpperCase(),
                        style: theme.textTheme.headlineSmall?.copyWith(
                          color: colors.primary,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: AppSpacing.xs,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                user?.name ?? loc.t('Worker', 'کاریگر'),
                                style: theme.textTheme.titleLarge,
                              ),
                              if (profile.isVerified) const VerifiedBadge(),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${profile.category.localizedLabel(loc.isUrdu)} · ${profile.area}, ${profile.city}',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: colors.primary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          if (profile.experienceYears > 0 ||
                              profile.workingHours.isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(
                              [
                                if (profile.experienceYears > 0)
                                  loc.t(
                                    '${profile.experienceYears} yrs exp',
                                    '${profile.experienceYears} سال کا تجربہ',
                                  ),
                                if (profile.workingHours.isNotEmpty)
                                  profile.workingHours,
                              ].join(' · '),
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: semantic.textSecondary,
                              ),
                            ),
                          ],
                          const SizedBox(height: 2),
                          Directionality(
                            textDirection: TextDirection.ltr,
                            child: Text(
                              user?.phone ?? '',
                              style: theme.textTheme.bodySmall,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: loc.t('Edit Profile', 'پروفائل میں ترمیم'),
                      onPressed: _openEditProfile,
                      icon: const Icon(Icons.edit_outlined),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                Divider(color: semantic.border, height: 1),
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            loc.t('Starting Rate', 'ابتدائی ریٹ'),
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: semantic.textMuted,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Directionality(
                            textDirection: TextDirection.ltr,
                            child: Text(
                              loc.t(
                                'PKR ${rateFormat.format(profile.rate)} / visit',
                                'PKR ${rateFormat.format(profile.rate)} / وزٹ',
                              ),
                              style: theme.textTheme.titleLarge?.copyWith(
                                color: colors.primary,
                                fontWeight: FontWeight.w800,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    AppButton(
                      label: loc.t('Edit Profile', 'پروفائل میں ترمیم'),
                      icon: Icons.edit_outlined,
                      variant: AppButtonVariant.outline,
                      size: AppButtonSize.medium,
                      fullWidth: false,
                      onPressed: _openEditProfile,
                    ),
                  ],
                ),
                if (profile.skills.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.md),
                  Text(loc.t('Skills', 'مہارتیں'), style: theme.textTheme.labelMedium),
                  const SizedBox(height: AppSpacing.xs),
                  Wrap(
                    spacing: AppSpacing.xs,
                    runSpacing: AppSpacing.xs,
                    children: profile.skills.map((skill) {
                      return Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: semantic.tealSurface,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          skill,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: colors.primary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ],
                if (profile.bio.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.md),
                  Text(loc.t('About', 'تعارف'), style: theme.textTheme.labelMedium),
                  const SizedBox(height: 4),
                  Text(profile.bio, style: theme.textTheme.bodyMedium),
                ],
              ],
            ),
          ),
          if (workerProvider.isVerified) ...[
            const SizedBox(height: AppSpacing.md),
            VerificationStatusCard(
              verification: workerProvider.verification,
              resolveDocumentUrl: workerProvider.resolveDocumentUrl,
              onApplyTap: _openVerificationForm,
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          AppButton(
            label: loc.t(
              'Voice Profile & Work Photos (AI)',
              'وائس پروفائل اور کام کی تصاویر (AI)',
            ),
            icon: Icons.mic_rounded,
            variant: AppButtonVariant.outline,
            onPressed: _openVoiceOnboarding,
          ),
        ],
      ],
    );
  }

  Widget _buildReviewsTab(
    BuildContext context,
    WorkerProvider workerProvider,
    LocaleProvider loc,
  ) {
    final theme = Theme.of(context);
    final semantic = context.semanticColors;
    final feedback = context.watch<FeedbackProvider>();
    final summary = feedback.workerReviews;
    final dateFormat = DateFormat('dd MMM yyyy');

    if (feedback.isLoadingWorkerReviews && summary.reviews.isEmpty) {
      return ListView(
        padding: const EdgeInsets.all(AppSpacing.screenPadding),
        children: [
          ShimmerLoader.box(height: 150, borderRadius: AppSpacing.radiusLg),
          const SizedBox(height: AppSpacing.sm),
          ShimmerLoader.workerCard(),
        ],
      );
    }

    if (feedback.workerReviewsError != null && summary.reviews.isEmpty) {
      return ErrorState(
        isOffline: feedback.isOffline,
        message: feedback.workerReviewsError!,
        onRetry: feedback.loadWorkerReviews,
      );
    }

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(AppSpacing.screenPadding),
      children: [
        WorkerFeedbackInsightsCard(
          insights: feedback.workerReviewInsights,
          isLoading: feedback.isLoadingWorkerInsights,
          error: feedback.workerInsightsError,
          isOffline: feedback.isWorkerInsightsOffline,
          onRetry: feedback.loadWorkerFeedbackAnalysis,
        ),
        const SizedBox(height: AppSpacing.md),
        AppCard(
          borderRadius: 20,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        summary.avgRating.toStringAsFixed(1),
                        style: theme.textTheme.displayLarge,
                      ),
                      const SizedBox(height: 2),
                      RatingStars(
                        rating: summary.avgRating,
                        reviewCount: summary.reviewCount,
                        showNumeric: false,
                        starSize: 18,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        loc.t(
                          '${summary.reviewCount} verified review(s)',
                          '${summary.reviewCount} تصدیق شدہ آراء',
                        ),
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                  const SizedBox(width: AppSpacing.lg),
                  Expanded(
                    child: Column(
                      children: [5, 4, 3, 2, 1].map((star) {
                        final count = summary.distribution[star] ?? 0;
                        final ratio = summary.reviewCount > 0
                            ? count / summary.reviewCount
                            : 0.0;
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 2),
                          child: Row(
                            children: [
                              SizedBox(
                                width: 16,
                                child: Text(
                                  '$star',
                                  style: theme.textTheme.labelSmall,
                                ),
                              ),
                              const Icon(
                                Icons.star_rounded,
                                size: 12,
                                color: AppColors.accent,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: ClipRRect(
                                  borderRadius: AppSpacing.borderRadiusPill,
                                  child: LinearProgressIndicator(
                                    value: ratio,
                                    minHeight: 6,
                                    backgroundColor: semantic.surfaceSubtle,
                                    valueColor:
                                        const AlwaysStoppedAnimation<Color>(
                                      AppColors.accent,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              SizedBox(
                                width: 20,
                                child: Text(
                                  '$count',
                                  textAlign: TextAlign.right,
                                  style: theme.textTheme.labelSmall,
                                ),
                              ),
                            ],
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ],
              ),
              if (workerProvider.isVerified) ...[
                const SizedBox(height: AppSpacing.sm),
                const VerifiedBadge(),
              ],
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        SectionHeader(
          title: loc.t('Reviews Received', 'موصول شدہ آراء'),
          subtitle: loc.t(
            'Submitted by customers on completed jobs',
            'مکمل شدہ کاموں پر کسٹمرز کی آراء',
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        if (summary.reviews.isEmpty)
          AppCard(
            child: EmptyState(
              icon: Icons.reviews_outlined,
              title: loc.t(
                'No customer reviews yet',
                'ابھی تک کوئی کسٹمر ریویو نہیں ملا',
              ),
              subtitle: loc.t(
                'Customers can rate and review your work once a booking is marked Completed.',
                'کام مکمل ہونے پر کسٹمرز آپ کے کام پر رائے دے سکتے ہیں۔',
              ),
            ),
          )
        else
          for (final review in summary.reviews) ...[
            AppCard(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          review.customerName,
                          style: theme.textTheme.titleSmall,
                        ),
                      ),
                      Text(
                        dateFormat.format(review.createdAt.toLocal()),
                        style: theme.textTheme.bodySmall,
                      ),
                      const SizedBox(width: 4),
                      IconButton(
                        tooltip: loc.t('Listen to review', 'ریویو سنیں'),
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(Icons.volume_up_outlined, size: 18),
                        onPressed: () => _speakText(
                          loc.t(
                            '${review.customerName} rated ${review.rating} stars: ${review.comment}',
                            '${review.customerName} نے ${review.rating} اسٹار دیے: ${review.comment}',
                          ),
                          loc,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  RatingStars(
                    rating: review.rating.toDouble(),
                    showNumeric: false,
                    starSize: 15,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(review.comment, style: theme.textTheme.bodyMedium),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
      ],
    );
  }
}

class _WorkerMetricCard extends StatelessWidget {
  const _WorkerMetricCard({
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = context.semanticColors;

    return AppCard(
      borderRadius: 18,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: iconBg,
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(icon, size: 19, color: iconColor),
          ),
          const SizedBox(height: 10),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelSmall?.copyWith(
              color: semantic.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

/// High-contrast incoming job request card with trade badge, TTS listen, Accept & Decline.
class _IncomingRequestCard extends StatelessWidget {
  const _IncomingRequestCard({
    required this.booking,
    required this.isUrdu,
    required this.isUpdating,
    required this.onListen,
    required this.onAccept,
    required this.onDecline,
  });

  final BookingModel booking;
  final bool isUrdu;
  final bool isUpdating;
  final VoidCallback onListen;
  final VoidCallback onAccept;
  final VoidCallback onDecline;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final semantic = context.semanticColors;
    final dateFormat = DateFormat('EEE, dd MMM · hh:mm a');

    return AppCard(
      borderRadius: 18,
      borderColor: colors.primary.withValues(alpha: 0.28),
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: booking.category.tileBg,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  booking.category.icon,
                  color: booking.category.tileFg,
                  size: 24,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      booking.description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${booking.customerName} · ${booking.address}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              ListenButton(
                compact: true,
                isUrdu: isUrdu,
                onTap: onListen,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Icon(Icons.schedule_rounded, size: 15, color: semantic.textMuted),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  dateFormat.format(booking.scheduledDate.toLocal()),
                  style: theme.textTheme.bodySmall,
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: semantic.tealSurface,
                  borderRadius: AppSpacing.borderRadiusPill,
                ),
                child: Text(
                  'PKR ${booking.effectivePrice}',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: colors.primary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: AppButton(
                  label: isUrdu ? 'قبول کریں' : 'Accept',
                  icon: Icons.check_rounded,
                  size: AppButtonSize.medium,
                  isLoading: isUpdating,
                  onPressed: isUpdating ? null : onAccept,
                ),
              ),
              const SizedBox(width: 10),
              Material(
                color: semantic.errorSurface,
                borderRadius: BorderRadius.circular(14),
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: isUpdating ? null : onDecline,
                  child: SizedBox(
                    width: 48,
                    height: 42,
                    child: Icon(
                      Icons.close_rounded,
                      color: semantic.error,
                      size: 22,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
