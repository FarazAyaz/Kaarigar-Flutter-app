import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:provider/provider.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/localization/locale_provider.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/theme_provider.dart';
import '../../../core/utils/feedback_helpers.dart';
import '../../../core/widgets/widgets.dart';
import '../../auth/providers/auth_provider.dart';
import '../../bookings/models/booking_model.dart';
import '../../bookings/providers/booking_provider.dart';
import '../../chat/providers/chat_provider.dart';
import '../../chat/screens/chat_screen.dart';
import '../../feedback/providers/feedback_provider.dart';
import '../../feedback/widgets/complaint_bottom_sheet.dart';
import '../../feedback/widgets/review_bottom_sheet.dart';
import '../../voice_agent/models/voice_intent_model.dart';
import '../../voice_agent/providers/voice_agent_provider.dart';
import '../../voice_agent/widgets/voice_assistant_sheet.dart';
import '../models/public_worker_model.dart';
import '../providers/customer_provider.dart';
import '../widgets/booking_auth_gate.dart';
import '../widgets/kaarigar_buddy_icon.dart';
import '../widgets/worker_filter_sheet.dart';

/// Customer Shell with 4-tab bottom nav: Home, Search, Bookings, Profile.
class CustomerShellScreen extends StatefulWidget {
  const CustomerShellScreen({
    super.key,
    this.initialTabIndex = 0,
  });

  final int initialTabIndex;

  @override
  State<CustomerShellScreen> createState() => _CustomerShellScreenState();
}

class _CustomerShellScreenState extends State<CustomerShellScreen> {
  late int _currentIndex;
  int _bookingsTabIndex = 0; // 0: Active, 1: Completed, 2: Cancelled
  final _searchController = TextEditingController();
  final _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialTabIndex.clamp(0, 3);
    _scrollController.addListener(_onScroll);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<CustomerProvider>().loadInitial(force: true);
      if (context.read<AuthProvider>().isAuthenticated) {
        context.read<BookingProvider>().loadCustomerBookings();
        context.read<ChatProvider>().loadThreads();
      }
    });
  }

  @override
  void didUpdateWidget(covariant CustomerShellScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialTabIndex != widget.initialTabIndex) {
      _currentIndex = widget.initialTabIndex.clamp(0, 3);
      if (_currentIndex == 2) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && context.read<AuthProvider>().isAuthenticated) {
            context.read<BookingProvider>().loadCustomerBookings();
          }
        });
      }
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_currentIndex != 1) return;
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 220) {
      context.read<CustomerProvider>().loadMore();
    }
  }

  Future<void> _openFilterSheet() async {
    final provider = context.read<CustomerProvider>();
    final isUrdu = context.readIsUrdu;
    final updated = await showAppBottomSheet<WorkerFilters>(
      context,
      title: isUrdu ? 'کاریگر فلٹر کریں' : 'Filter Kaarigars',
      subtitle: isUrdu
          ? 'علاقہ، قیمت، ریٹنگ اور تصدیق کے مطابق تلاش کریں'
          : 'Refine by area, price, rating, and verification',
      child: WorkerFilterSheetContent(initialFilters: provider.filters),
    );
    if (updated != null && mounted) {
      await provider.applyFilters(updated);
    }
  }

  Future<void> _openAreaPicker() async {
    final provider = context.read<CustomerProvider>();
    final isUrdu = context.readIsUrdu;
    final chosen = await showAppBottomSheet<String>(
      context,
      title: isUrdu ? 'سروس کا علاقہ منتخب کریں' : 'Choose Service Area',
      subtitle: isUrdu
          ? 'اسلام آباد اور راولپنڈی کے سروس علاقے'
          : 'Islamabad & Rawalpindi coverage zones',
      child: Wrap(
        spacing: AppSpacing.xs,
        runSpacing: AppSpacing.xs,
        children: [
          ChoiceChip(
            label: Text(isUrdu ? 'تمام علاقے' : 'All Areas'),
            selected: provider.filters.area == null,
            onSelected: (_) => Navigator.of(context).pop(''),
          ),
          for (final area in AppConstants.serviceAreas)
            ChoiceChip(
              label: Text(area),
              selected: provider.filters.area == area,
              onSelected: (_) => Navigator.of(context).pop(area),
            ),
        ],
      ),
    );
    if (chosen == null || !mounted) return;
    await provider.applyFilters(
      chosen.isEmpty
          ? provider.filters.copyWith(clearArea: true)
          : provider.filters.copyWith(area: chosen),
    );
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
    final customerProvider = context.read<CustomerProvider>();
    customerProvider.reset();
    context.read<BookingProvider>().reset();
    context.read<ChatProvider>().reset();
    context.read<FeedbackProvider>().reset();
    context.read<VoiceAgentProvider>().resetAll();
    await context.read<AuthProvider>().logout();
    if (!mounted) return;
    setState(() => _currentIndex = 0);
    customerProvider.loadInitial(force: true);
    showAppSnackBar(
      context,
      message: context.trRead(
        'Signed out successfully.',
        'آپ کامیابی سے سائن آؤٹ ہو گئے ہیں۔',
      ),
      type: AppSnackBarType.info,
    );
  }

  Future<void> _openReviewSheet(BookingModel booking) async {
    final isUrdu = context.readIsUrdu;
    context.read<FeedbackProvider>().clearActionError();
    final submitted = await showAppBottomSheet<bool>(
      context,
      title: isUrdu ? '${booking.workerName} کو ریٹ کریں' : 'Rate ${booking.workerName}',
      subtitle: isUrdu
          ? '${booking.workerName} کے کام کے بارے میں اپنا تجربہ بتائیں'
          : 'Share your experience with ${booking.workerName}',
      child: ReviewFormSheetContent(
        bookingId: booking.id,
        workerName: booking.workerName,
      ),
    );
    if (submitted == true && mounted) {
      showAppSnackBar(
        context,
        message: context.trRead(
          'Thank you! Your review has been published.',
          'شکریہ! آپ کا ریویو شائع کر دیا گیا ہے۔',
        ),
        type: AppSnackBarType.success,
      );
      await context.read<BookingProvider>().loadCustomerBookings();
    }
  }

  Future<void> _openComplaintSheet(BookingModel booking) async {
    final isUrdu = context.readIsUrdu;
    context.read<FeedbackProvider>().clearActionError();
    final filed = await showAppBottomSheet<bool>(
      context,
      title: isUrdu ? 'شکایت درج کریں' : 'File a Complaint',
      subtitle: isUrdu
          ? '${booking.workerName} سے متعلق شکایت درج کریں'
          : 'Report an issue regarding ${booking.workerName}',
      child: ComplaintFormSheetContent(
        workerId: booking.workerId,
        workerName: booking.workerName,
      ),
    );
    if (filed == true && mounted) {
      showAppSnackBar(
        context,
        message: context.trRead(
          'Complaint submitted for admin review.',
          'شکایت ایڈمن کے جائزے کے لیے جمع کر دی گئی ہے۔',
        ),
        type: AppSnackBarType.success,
      );
    }
  }

  Future<void> _openAiDiagnosis({bool autoPickPhoto = false}) async {
    final result = await Navigator.of(context).pushNamed(
      AppRoutes.customerAiDiagnosis,
      arguments: <String, dynamic>{
        'initialText': _searchController.text.trim(),
        'autoPickPhoto': autoPickPhoto,
      },
    );
    if (result == true && mounted) {
      setState(() => _currentIndex = 1);
    }
  }

  Future<void> _openNotificationsSheet() async {
    if (!context.read<AuthProvider>().isAuthenticated) {
      await showChatAuthPrompt(context);
      return;
    }
    final chatProvider = context.read<ChatProvider>();
    await chatProvider.loadThreads();
    if (!mounted) return;
    final isUrdu = context.readIsUrdu;
    await showAppBottomSheet<void>(
      context,
      title: isUrdu ? 'اپ ڈیٹس اور پیغامات' : 'Updates & Messages',
      subtitle: isUrdu
          ? 'حالیہ بکنگ گفتگو اور اسٹیٹس اپ ڈیٹس'
          : 'Recent booking conversations and status updates',
      child: chatProvider.threads.isEmpty
          ? EmptyState(
              icon: Icons.notifications_none_rounded,
              title: isUrdu ? 'کوئی حالیہ پیغام نہیں' : 'No recent messages',
              subtitle: isUrdu
                  ? 'تصدیق شدہ کاریگر سے بات چیت کے لیے بکنگ شروع کریں۔'
                  : 'Start a booking to chat with your verified Kaarigar.',
            )
          : Column(
              mainAxisSize: MainAxisSize.min,
              children: chatProvider.threads.take(6).map((t) {
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: CircleAvatar(
                    backgroundColor: AppColors.avatarBg,
                    child: Text(
                      t.counterpartName.isNotEmpty
                          ? t.counterpartName[0].toUpperCase()
                          : 'K',
                      style: const TextStyle(
                        color: AppColors.avatarText,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  title: Text(t.counterpartName),
                  subtitle: Text(
                    t.lastMessage?.body?.isNotEmpty == true
                        ? t.lastMessage!.body!
                        : t.description,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: t.unreadCount > 0
                      ? Badge(label: Text('${t.unreadCount}'))
                      : const Icon(Icons.chevron_right_rounded),
                  onTap: () {
                    Navigator.of(context).pop();
                    Navigator.of(context).pushNamed(
                      AppRoutes.bookingChat,
                      arguments: ChatScreenArgs(
                        bookingId: t.bookingId,
                        counterpartName: t.counterpartName,
                        counterpartPhone: t.counterpartPhone,
                        initialRate: t.agreedPrice ?? 1000,
                      ),
                    );
                  },
                );
              }).toList(),
            ),
    );
  }

  Future<void> _openVoiceAssistant() async {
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
      title: 'Kaarigar Voice Assistant',
      subtitle: localeProvider.t(
        'Speak in Urdu or English to book, diagnose, or check bookings',
        'اردو یا انگلش میں بول کر کاریگر بک کریں، تشخیص کریں یا بکنگ چیک کریں',
      ),
      child: const VoiceAssistantSheetContent(),
    );

    await _applyAssistantOutcome(outcome, localeProvider);
  }

  Future<void> _openMarketplaceAssistant() async {
    HapticFeedback.lightImpact();
    final localeProvider = context.read<LocaleProvider>();
    final outcome = await Navigator.of(context).pushNamed(
      AppRoutes.customerAssistant,
    );
    if (outcome is VoiceAssistantOutcome) {
      await _applyAssistantOutcome(outcome, localeProvider);
    }
  }

  Future<void> _applyAssistantOutcome(
    VoiceAssistantOutcome? outcome,
    LocaleProvider localeProvider,
  ) async {
    if (outcome == null || !mounted) return;

    // 1. Route to AI Diagnosis Screen
    if (outcome.action == VoiceAssistantActionType.openDiagnosis) {
      Navigator.of(context).pushNamed(
        AppRoutes.customerAiDiagnosis,
        arguments: {
          'initialText': outcome.diagnosisText ?? outcome.intent?.description,
        },
      );
      return;
    }

    // 2. Open / Refresh My Bookings (status check, voice-confirmed create or cancel)
    if (outcome.action == VoiceAssistantActionType.openBookings ||
        outcome.action == VoiceAssistantActionType.bookingCreated ||
        outcome.action == VoiceAssistantActionType.bookingCancelled) {
      await context.read<BookingProvider>().loadCustomerBookings();
      if (!mounted) return;
      setState(() => _currentIndex = 2);
      if (outcome.action == VoiceAssistantActionType.bookingCreated) {
        showAppSnackBar(
          context,
          message: localeProvider.t(
            'Booking request sent via Voice Assistant!',
            'آپ کی بکنگ درخواست کامیابی سے بھیج دی گئی!',
          ),
          type: AppSnackBarType.success,
        );
      } else if (outcome.action == VoiceAssistantActionType.bookingCancelled) {
        showAppSnackBar(
          context,
          message: localeProvider.t(
            'Your booking has been cancelled.',
            'آپ کی بکنگ منسوخ کر دی گئی ہے۔',
          ),
          type: AppSnackBarType.info,
        );
      }
      return;
    }

    // 3. Book a specific verified worker selected inside Voice Assistant
    if (outcome.action == VoiceAssistantActionType.bookSpecificWorker &&
        outcome.workerId != null &&
        outcome.workerId!.isNotEmpty) {
      await handleBookWorkerTap(context, workerId: outcome.workerId!);
      return;
    }

    final intent = outcome.intent;
    if (intent == null) return;

    final customerProvider = context.read<CustomerProvider>();
    final nextFilters = WorkerFilters(
      category: intent.category,
      area: intent.area,
      verifiedOnly: outcome.action == VoiceAssistantActionType.quickBook,
      sort: 'rating',
    );
    _searchController.clear();
    await customerProvider.applyFilters(nextFilters);

    if (!mounted) return;

    if (outcome.action == VoiceAssistantActionType.quickBook &&
        intent.category != null) {
      final verifiedMatches =
          customerProvider.workers.where((w) => w.isVerified).toList();
      if (verifiedMatches.isNotEmpty) {
        final top = verifiedMatches.first;
        await handleBookWorkerTap(context, workerId: top.id, worker: top);
        return;
      }
      showAppSnackBar(
        context,
        message:
            'No exact verified match in that area — showing closest results with your booking draft ready.',
        type: AppSnackBarType.info,
      );
      if (intent.area != null) {
        await customerProvider.applyFilters(
          WorkerFilters(category: intent.category, verifiedOnly: true),
        );
      }
      setState(() => _currentIndex = 1);
      return;
    }

    setState(() => _currentIndex = 1);
    showAppSnackBar(
      context,
      message:
          'Filtered Kaarigars from your voice request. Tap Book Now on any worker to auto-fill details.',
      type: AppSnackBarType.success,
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final isGuest = !auth.isAuthenticated;
    final themeProvider = context.watch<ThemeProvider>();
    final localeProvider = context.watch<LocaleProvider>();
    final customerProvider = context.watch<CustomerProvider>();
    final bookingProvider = context.watch<BookingProvider>();
    final semantic = context.semanticColors;

    final titles = [
      'Kaarigar',
      localeProvider.t('Find Technicians', 'کاریگر تلاش کریں'),
      localeProvider.t('My Bookings', 'میری بکنگز'),
      localeProvider.t('Profile', 'پروفائل'),
    ];

    return Scaffold(
      appBar: _currentIndex == 0
          ? null
          : AppBar(
              automaticallyImplyLeading: false,
              title: Text(titles[_currentIndex]),
              bottom: PreferredSize(
                preferredSize: const Size.fromHeight(1),
                child: Divider(height: 1, color: semantic.border),
              ),
              actions: [
                IconButton(
                  tooltip: themeProvider.isDark
                      ? localeProvider.t('Switch to Light', 'لائٹ موڈ')
                      : localeProvider.t('Switch to Dark', 'ڈارک موڈ'),
                  icon: Icon(
                    themeProvider.isDark
                        ? Icons.light_mode_rounded
                        : Icons.dark_mode_rounded,
                  ),
                  onPressed: themeProvider.toggleTheme,
                ),
                if (isGuest)
                  TextButton.icon(
                    onPressed: () {
                      auth.clearPendingBooking();
                      Navigator.of(context).pushNamed(AppRoutes.login);
                    },
                    icon: const Icon(Icons.login_rounded, size: 18),
                    label: Text(localeProvider.t('Sign In', 'سائن ان')),
                  )
                else
                  IconButton(
                    tooltip: localeProvider.t('Sign Out', 'سائن آؤٹ'),
                    icon: const Icon(Icons.logout_rounded),
                    onPressed: _handleLogout,
                  ),
              ],
            ),
      floatingActionButton: _currentIndex == 0
          ? Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                VoiceBookingFab(
                  key: const ValueKey('home_voice_booking_fab'),
                  tooltip: localeProvider.t(
                    'Voice Booking Assistant',
                    'وائس بکنگ اسسٹنٹ',
                  ),
                  label: localeProvider.t('Voice Booking', 'وائس بکنگ'),
                  onTap: () {
                    HapticFeedback.lightImpact();
                    if (isGuest) {
                      showVoiceBookingAuthPrompt(context);
                    } else {
                      _openVoiceAssistant();
                    }
                  },
                ),
                const SizedBox(height: 10),
                KaarigarBuddyFab(
                  key: const ValueKey('guest_buddy_fab'),
                  tooltip: localeProvider.t(
                    'Chat with Kaarigar Buddy',
                    'کاریگر بڈی سے بات کریں',
                  ),
                  label: localeProvider.t('Kaarigar Buddy', 'کاریگر بڈی'),
                  onTap: () async {
                    HapticFeedback.lightImpact();
                    final result = await Navigator.of(context)
                        .pushNamed(AppRoutes.guestBuddy);
                    if (!mounted) return;
                    if (result is ServiceCategory) {
                      customerProvider.applyFilters(
                        customerProvider.filters.copyWith(category: result),
                      );
                      setState(() => _currentIndex = 1);
                    } else if (result == 'open_bookings' && !isGuest) {
                      bookingProvider.loadCustomerBookings();
                      setState(() => _currentIndex = 2);
                    }
                  },
                ),
              ],
            )
          : null,
      body: switch (_currentIndex) {
        0 => _buildHomeTab(context, customerProvider, localeProvider, themeProvider),
        1 => _buildSearchTab(context, customerProvider),
        2 => _buildBookingsTab(context, bookingProvider),
        _ => _buildProfileTab(context, localeProvider, themeProvider),
      },
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: semantic.border, width: 1)),
        ),
        child: NavigationBar(
          selectedIndex: _currentIndex,
          onDestinationSelected: (index) {
            HapticFeedback.selectionClick();
            setState(() => _currentIndex = index);
            if (index == 2 && !isGuest) {
              bookingProvider.loadCustomerBookings();
            }
          },
          destinations: [
            NavigationDestination(
              icon: const Icon(Icons.home_outlined),
              selectedIcon: const Icon(Icons.home_rounded),
              label: localeProvider.t('Home', 'ہوم'),
            ),
            NavigationDestination(
              icon: const Icon(Icons.search_rounded),
              selectedIcon: const Icon(Icons.search_rounded),
              label: localeProvider.t('Search', 'تلاش'),
            ),
            NavigationDestination(
              icon: Badge(
                isLabelVisible:
                    !isGuest && bookingProvider.activeCustomerBookings.isNotEmpty,
                label: Text('${bookingProvider.activeCustomerBookings.length}'),
                child: const Icon(Icons.calendar_today_outlined),
              ),
              selectedIcon: Badge(
                isLabelVisible:
                    !isGuest && bookingProvider.activeCustomerBookings.isNotEmpty,
                label: Text('${bookingProvider.activeCustomerBookings.length}'),
                child: const Icon(Icons.calendar_today_rounded),
              ),
              label: localeProvider.t('Bookings', 'بکنگز'),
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

  /// Redesigned Customer Home Dashboard matching the Deep Teal reference UI:
  /// Curved Teal Header (Area + EN|اردو + Bell + Search) -> Need Help? Ask AI Banner ->
  /// 6 Service Categories Grid -> Nearby Technicians.
  Widget _buildHomeTab(
    BuildContext context,
    CustomerProvider customerProvider,
    LocaleProvider loc,
    ThemeProvider themeProvider,
  ) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final voiceProvider = context.watch<VoiceAgentProvider>();
    final auth = context.watch<AuthProvider>();
    final isGuest = !auth.isAuthenticated;
    final user = auth.user;
    final firstName = (user?.name ?? 'there').split(' ').first;
    final activePrefill = voiceProvider.activePrefill;
    final filters = customerProvider.filters;
    final featuredWorkers = customerProvider.topVerifiedWorkers.isNotEmpty
        ? customerProvider.topVerifiedWorkers
        : customerProvider.workers;

    return RefreshIndicator(
      onRefresh: () => customerProvider.loadInitial(force: true),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: 140),
        children: [
          // Curved Deep Teal Hero Header
          Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [AppColors.primary, AppColors.primaryDark],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.vertical(
                bottom: Radius.circular(28),
              ),
            ),
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.screenPadding,
                  AppSpacing.sm,
                  AppSpacing.screenPadding,
                  AppSpacing.lg,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Location pill + Language toggle + Notifications + Theme toggle
                    Row(
                      children: [
                        Expanded(
                          flex: 2,
                          child: InkWell(
                            onTap: _openAreaPicker,
                            borderRadius: AppSpacing.borderRadiusPill,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.14),
                                borderRadius: AppSpacing.borderRadiusPill,
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.2),
                                ),
                              ),
                              child: LayoutBuilder(
                                builder: (_, constraints) {
                                  final showChevron = constraints.maxWidth > 54;
                                  return Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(
                                        Icons.location_on_rounded,
                                        size: 15,
                                        color: AppColors.accent,
                                      ),
                                      if (constraints.maxWidth > 28) ...[
                                        const SizedBox(width: 4),
                                        Flexible(
                                          child: Text(
                                            filters.area != null
                                                ? '${filters.area}, Islamabad'
                                                : 'Islamabad & Rawalpindi',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: theme.textTheme.labelMedium
                                                ?.copyWith(
                                              color: Colors.white,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                      ],
                                      if (showChevron) ...[
                                        const SizedBox(width: 2),
                                        const Icon(
                                          Icons.keyboard_arrow_down_rounded,
                                          size: 15,
                                          color: Colors.white70,
                                        ),
                                      ],
                                    ],
                                  );
                                },
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          flex: 3,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: AlignmentDirectional.centerEnd,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                LanguageTogglePill(
                                  isUrdu: loc.isUrdu,
                                  onChanged: loc.setUrdu,
                                  onDarkHeader: true,
                                ),
                                const SizedBox(width: 2),
                                if (isGuest)
                                  Padding(
                                    padding: const EdgeInsets.only(left: 4),
                                    child: FilledButton.tonal(
                                      key: const ValueKey(
                                          'guest_header_sign_in_btn'),
                                      onPressed: () {
                                        auth.clearPendingBooking();
                                        Navigator.of(context)
                                            .pushNamed(AppRoutes.login);
                                      },
                                      style: FilledButton.styleFrom(
                                        backgroundColor: AppColors.accent,
                                        foregroundColor: AppColors.slate900,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 6,
                                        ),
                                        minimumSize: Size.zero,
                                        tapTargetSize:
                                            MaterialTapTargetSize.shrinkWrap,
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              AppSpacing.borderRadiusPill,
                                        ),
                                      ),
                                      child: Text(
                                        loc.t('Sign In', 'سائن ان'),
                                        style: theme.textTheme.labelMedium
                                            ?.copyWith(
                                          color: AppColors.slate900,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  )
                                else
                                  Consumer<ChatProvider>(
                                    builder: (_, chatProv, _) => IconButton(
                                      tooltip: loc.t(
                                        'Notifications & Messages',
                                        'اطلاعات اور پیغامات',
                                      ),
                                      visualDensity: VisualDensity.compact,
                                      color: Colors.white,
                                      onPressed: _openNotificationsSheet,
                                      icon: Badge(
                                        isLabelVisible:
                                            chatProv.totalUnreadCount > 0,
                                        label:
                                            Text('${chatProv.totalUnreadCount}'),
                                        child: const Icon(
                                          Icons.notifications_none_rounded,
                                          size: 21,
                                        ),
                                      ),
                                    ),
                                  ),
                                IconButton(
                                  tooltip: themeProvider.isDark
                                      ? loc.t('Switch to Light', 'لائٹ موڈ')
                                      : loc.t('Switch to Dark', 'ڈارک موڈ'),
                                  visualDensity: VisualDensity.compact,
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints(
                                    minWidth: 34,
                                    minHeight: 34,
                                  ),
                                  color: Colors.white,
                                  icon: Icon(
                                    themeProvider.isDark
                                        ? Icons.light_mode_rounded
                                        : Icons.dark_mode_rounded,
                                    size: 20,
                                  ),
                                  onPressed: themeProvider.toggleTheme,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      isGuest
                          ? loc.t(
                              'Welcome to Kaarigar',
                              'کاریگر میں خوش آمدید',
                            )
                          : loc.t('Hello, $firstName', 'سلام، $firstName'),
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: AppColors.primarySoftLight,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      loc.t(
                        'Something broken? Help is minutes away.',
                        'کچھ خراب ہے؟ تصدیق شدہ کاریگر چند منٹ میں دستیاب ہیں۔',
                      ),
                      style: theme.textTheme.headlineMedium?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        height: 1.22,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    SearchBarWithActions(
                      controller: _searchController,
                      hintText: loc.t(
                        'Search services, AC, electrician...',
                        'اے سی، الیکٹریشن، پلمبر تلاش کریں...',
                      ),
                      micEnabled: !isGuest,
                      cameraEnabled: !isGuest,
                      onMicTap: isGuest ? null : _openVoiceAssistant,
                      onCameraTap: isGuest ? null : () => _openAiDiagnosis(),
                      onSubmit: (query) {
                        customerProvider.updateSearchQuery(query);
                        setState(() => _currentIndex = 1);
                      },
                    ),
                  ],
                ),
              ),
            ),
          ),

          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.screenPadding,
              AppSpacing.md,
              AppSpacing.screenPadding,
              0,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (activePrefill != null) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: colors.primaryContainer,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.graphic_eq_rounded,
                          size: 18,
                          color: colors.onPrimaryContainer,
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        Expanded(
                          child: Text(
                            'Voice draft ready (${activePrefill.category?.label ?? 'Any trade'}${activePrefill.area != null ? ' · ${activePrefill.area}' : ''}) — tap Book Now to pre-fill.',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colors.onPrimaryContainer,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Clear voice draft',
                          visualDensity: VisualDensity.compact,
                          onPressed: voiceProvider.clearActivePrefill,
                          icon: Icon(
                            Icons.close_rounded,
                            size: 18,
                            color: colors.onPrimaryContainer,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],

                if (isGuest) ...[
                  AppCard(
                    key: const ValueKey('guest_welcome_card'),
                    borderRadius: 18,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: context.semanticColors.tealSurface,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(
                                Icons.verified_user_outlined,
                                color: colors.primary,
                                size: 22,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    loc.t(
                                      'Browse freely, sign in to book',
                                      'آزادی سے دیکھیں، بکنگ کے لیے سائن ان کریں',
                                    ),
                                    style: theme.textTheme.titleSmall?.copyWith(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    loc.t(
                                      'Explore verified technicians, ratings, and services across Islamabad & Rawalpindi.',
                                      'اسلام آباد اور راولپنڈی کے تصدیق شدہ کاریگر، ریٹنگز اور سروسز دیکھیں۔',
                                    ),
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color:
                                          context.semanticColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        Row(
                          children: [
                            Expanded(
                              child: AppButton(
                                label: loc.t('Sign In', 'سائن ان کریں'),
                                icon: Icons.login_rounded,
                                onPressed: () {
                                  auth.clearPendingBooking();
                                  Navigator.of(context)
                                      .pushNamed(AppRoutes.login);
                                },
                              ),
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            Expanded(
                              child: AppButton(
                                label: loc.t('Register', 'اکاؤنٹ بنائیں'),
                                variant: AppButtonVariant.outline,
                                onPressed: () {
                                  auth.clearPendingBooking();
                                  Navigator.of(context)
                                      .pushNamed(AppRoutes.roleChoice);
                                },
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ] else ...[
                  // "Need Help? Ask AI" Promotional Card matching reference images
                  _AskAiPromoCard(
                    isUrdu: loc.isUrdu,
                    onTap: () => _openAiDiagnosis(),
                  ),
                  const SizedBox(height: AppSpacing.sm),

                  // Conversational AI Marketplace Assistant (Text + Voice)
                  AppCard(
                    key: const ValueKey('customer_open_assistant_btn'),
                    borderRadius: 18,
                    onTap: _openMarketplaceAssistant,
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
                            color: context.semanticColors.tealSurface,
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
                                  'Chat with AI Marketplace Assistant',
                                  'Kaarigar AI اسسٹنٹ سے بات کریں',
                                ),
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                loc.t(
                                  'Find pros, estimate PKR costs, or check bookings in Urdu & English',
                                  'اردو یا انگلش میں کاریگر، قیمت اور بکنگ کے بارے میں پوچھیں',
                                ),
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: context.semanticColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Icon(
                          Icons.chevron_right_rounded,
                          color: colors.primary,
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: AppSpacing.lg),

                // 6 Service Categories 3x2 Grid
                SectionHeader(
                  title: loc.t('What do you need?', 'آپ کو کون سی سروس چاہیے؟'),
                  subtitle: loc.t(
                    'Verified experts across 6 home trades',
                    '6 شعبوں میں تصدیق شدہ ماہرین',
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                GridView.count(
                  crossAxisCount: 3,
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  childAspectRatio: 0.98,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  children: ServiceCategory.values.map((cat) {
                    return TradeTile(
                      category: cat,
                      isUrdu: loc.isUrdu,
                      isSelected: filters.category == cat,
                      onTap: () {
                        customerProvider.toggleCategory(cat);
                        setState(() => _currentIndex = 1);
                      },
                    );
                  }).toList(),
                ),
                const SizedBox(height: AppSpacing.lg),

                // Nearby Technicians section
                SectionHeader(
                  title: loc.t('Available near you', 'آپ کے قریب دستیاب'),
                  subtitle: loc.t(
                    'Top-rated verified technicians ready to help',
                    'بہترین ریٹنگ والے تصدیق شدہ کاریگر',
                  ),
                  actionLabel: loc.t('See all', 'سب دیکھیں'),
                  onAction: () => setState(() => _currentIndex = 1),
                ),
                const SizedBox(height: AppSpacing.sm),

                if (customerProvider.isLoading && featuredWorkers.isEmpty) ...[
                  ShimmerLoader.workerCard(),
                  const SizedBox(height: AppSpacing.sm),
                  ShimmerLoader.workerCard(),
                ] else if (customerProvider.error != null &&
                    featuredWorkers.isEmpty) ...[
                  ErrorState(
                    isOffline: customerProvider.isOffline,
                    message: customerProvider.error!,
                    onRetry: () => customerProvider.loadInitial(force: true),
                  ),
                ] else if (featuredWorkers.isEmpty) ...[
                  AppCard(
                    child: EmptyState(
                      icon: Icons.search_off_rounded,
                      title: loc.t(
                        'No verified workers found yet',
                        'ابھی کوئی تصدیق شدہ کاریگر نہیں ملا',
                      ),
                      subtitle: loc.t(
                        'Pull down to refresh or tap Search to browse.',
                        'ریفریش کرنے کے لیے نیچے کھینچیں یا تلاش پر ٹیپ کریں۔',
                      ),
                    ),
                  ),
                ] else ...[
                  for (final worker in featuredWorkers) ...[
                    WorkerCard(
                      name: worker.name,
                      category: worker.category,
                      area: worker.area,
                      ratePkr: worker.rate,
                      isVerified: worker.isVerified,
                      rating: worker.avgRating,
                      reviewCount: worker.reviewCount,
                      completedJobs: worker.completedJobs,
                      distanceKm: worker.distanceKm,
                      experienceYears: worker.experienceYears,
                      isAvailable: worker.isAvailable,
                      aiInsight: worker.aiReviewSummary,
                      skills: worker.skills,
                      heroTag: 'worker-avatar-${worker.id}',
                      onTap: () => Navigator.of(context)
                          .pushNamed('/customer/workers/${worker.id}'),
                      onBookTap: worker.isVerified
                          ? () => handleBookWorkerTap(
                                context,
                                workerId: worker.id,
                                worker: worker,
                              )
                          : null,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                  ],
                ],
                const SizedBox(height: AppSpacing.lg),
                _AboutKaarigarCard(isUrdu: loc.isUrdu),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Redesigned Search Results tab: clean search input, filter chips, sort dropdown, elevated worker cards.
  Widget _buildSearchTab(
    BuildContext context,
    CustomerProvider customerProvider,
  ) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final semantic = context.semanticColors;
    final isUrdu = context.isUrduLocale;
    final filters = customerProvider.filters;

    return RefreshIndicator(
      onRefresh: () => customerProvider.applyFilters(filters),
      child: ListView(
        controller: _scrollController,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.screenPadding,
          AppSpacing.sm,
          AppSpacing.screenPadding,
          AppSpacing.xl,
        ),
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _searchController,
                  textInputAction: TextInputAction.search,
                  onSubmitted: (val) => customerProvider.updateSearchQuery(val),
                  decoration: InputDecoration(
                    hintText: isUrdu
                        ? 'الیکٹریشن، اے سی، پلمبر، G-10 تلاش کریں...'
                        : 'Search electrician, AC, plumber, G-10...',
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffixIcon: _searchController.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.close_rounded, size: 18),
                            onPressed: () {
                              _searchController.clear();
                              customerProvider.updateSearchQuery('');
                              setState(() {});
                            },
                          )
                        : null,
                  ),
                  onChanged: (_) => setState(() {}),
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Badge(
                isLabelVisible: filters.activeSheetFilterCount > 0,
                label: Text('${filters.activeSheetFilterCount}'),
                child: IconButton.filledTonal(
                  tooltip: isUrdu ? 'کاریگر فلٹر کریں' : 'Filter workers',
                  onPressed: _openFilterSheet,
                  style: IconButton.styleFrom(
                    backgroundColor: semantic.tealSurface,
                    foregroundColor: colors.primary,
                    minimumSize: const Size(50, 50),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                      side: BorderSide(color: semantic.border),
                    ),
                  ),
                  icon: const Icon(Icons.tune_rounded),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),

          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                FilterChip(
                  label: Text(isUrdu ? 'ابھی دستیاب' : 'Available now'),
                  selected: filters.availableNow,
                  selectedColor: colors.primary,
                  checkmarkColor: colors.onPrimary,
                  labelStyle: theme.textTheme.labelSmall?.copyWith(
                    color: filters.availableNow
                        ? colors.onPrimary
                        : semantic.textPrimary,
                  ),
                  onSelected: (v) => customerProvider.applyFilters(
                    filters.copyWith(availableNow: v),
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                FilterChip(
                  label: Text(isUrdu ? '3 کلومیٹر کے اندر' : 'Under 3 km'),
                  selected: filters.maxDistanceKm == 3,
                  selectedColor: colors.primary,
                  checkmarkColor: colors.onPrimary,
                  labelStyle: theme.textTheme.labelSmall?.copyWith(
                    color: filters.maxDistanceKm == 3
                        ? colors.onPrimary
                        : semantic.textPrimary,
                  ),
                  onSelected: (v) => customerProvider.applyFilters(
                    v
                        ? filters.copyWith(
                            maxDistanceKm: 3,
                            fromArea: filters.area ?? 'G-10',
                          )
                        : filters.copyWith(clearMaxDistance: true),
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                FilterChip(
                  label: Text(isUrdu ? 'صرف تصدیق شدہ' : 'Verified only'),
                  selected: filters.verifiedOnly,
                  selectedColor: colors.primary,
                  checkmarkColor: colors.onPrimary,
                  labelStyle: theme.textTheme.labelSmall?.copyWith(
                    color: filters.verifiedOnly
                        ? colors.onPrimary
                        : semantic.textPrimary,
                  ),
                  onSelected: (v) => customerProvider.applyFilters(
                    filters.copyWith(verifiedOnly: v),
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                ActionChip(
                  avatar: Icon(
                    Icons.location_on_outlined,
                    size: 15,
                    color: colors.primary,
                  ),
                  label: Text(filters.area ?? (isUrdu ? 'کوئی بھی علاقہ' : 'Any area')),
                  onPressed: _openAreaPicker,
                ),
                const SizedBox(width: AppSpacing.xs),
                FilterChip(
                  label: const Text('4+ ★'),
                  selected: (filters.minRating ?? 0) >= 4.0,
                  selectedColor: colors.primary,
                  checkmarkColor: colors.onPrimary,
                  labelStyle: theme.textTheme.labelSmall?.copyWith(
                    color: (filters.minRating ?? 0) >= 4.0
                        ? colors.onPrimary
                        : semantic.textPrimary,
                  ),
                  onSelected: (v) => customerProvider.applyFilters(
                    v
                        ? filters.copyWith(minRating: 4.0)
                        : filters.copyWith(clearMinRating: true),
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                for (final cat in ServiceCategory.values) ...[
                  FilterChip(
                    label: Text(cat.localizedLabel(isUrdu)),
                    selected: filters.category == cat,
                    selectedColor: colors.primary,
                    checkmarkColor: colors.onPrimary,
                    labelStyle: theme.textTheme.labelSmall?.copyWith(
                      color: filters.category == cat
                          ? colors.onPrimary
                          : semantic.textPrimary,
                    ),
                    onSelected: (_) => customerProvider.toggleCategory(cat),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                ],
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),

          Row(
            children: [
              Expanded(
                child: Text(
                  isUrdu
                      ? '${customerProvider.total} کاریگر دستیاب ہیں'
                      : '${customerProvider.total} kaarigars available',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                decoration: BoxDecoration(
                  color: semantic.surfaceElevated,
                  borderRadius: AppSpacing.borderRadiusPill,
                  border: Border.all(color: semantic.border),
                ),
                child: DropdownButton<String>(
                  value: const {'rating', 'rate', 'distance'}.contains(filters.sort)
                      ? filters.sort
                      : 'rating',
                  underline: const SizedBox.shrink(),
                  isDense: true,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: colors.primary,
                  ),
                  items: [
                    DropdownMenuItem(
                      value: 'rating',
                      child: Text(isUrdu ? 'بہترین میچ' : 'Best match'),
                    ),
                    DropdownMenuItem(
                      value: 'distance',
                      child: Text(isUrdu ? 'سب سے قریب' : 'Nearest'),
                    ),
                    DropdownMenuItem(
                      value: 'rate',
                      child: Text(isUrdu ? 'کم ترین نرخ' : 'Lowest rate'),
                    ),
                  ],
                  onChanged: (val) {
                    if (val != null) {
                      customerProvider.applyFilters(
                        filters.copyWith(
                          sort: val,
                          fromArea: val == 'distance'
                              ? (filters.area ?? 'G-10')
                              : filters.fromArea,
                        ),
                      );
                    }
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),

          if (customerProvider.isLoading && customerProvider.workers.isEmpty) ...[
            ShimmerLoader.workerCard(),
            const SizedBox(height: AppSpacing.sm),
            ShimmerLoader.workerCard(),
          ] else if (customerProvider.error != null &&
              customerProvider.workers.isEmpty) ...[
            ErrorState(
              isOffline: customerProvider.isOffline,
              message: customerProvider.error!,
              onRetry: () => customerProvider.applyFilters(filters),
            ),
          ] else if (customerProvider.workers.isEmpty) ...[
            AppCard(
              child: EmptyState(
                icon: Icons.search_off_rounded,
                title: isUrdu
                    ? 'کوئی ملتا جلتا کاریگر نہیں ملا'
                    : 'No matching workers found',
                subtitle: isUrdu
                    ? 'تلاش صاف کریں یا علاقہ/قیمت کے فلٹر وسیع کریں۔'
                    : 'Try clearing your search or widening your area/price filters.',
                actionLabel: isUrdu ? 'فلٹر صاف کریں' : 'Reset Filters',
                onAction: () {
                  _searchController.clear();
                  customerProvider.clearAllFilters();
                },
              ),
            ),
          ] else ...[
            for (final worker in customerProvider.workers) ...[
              WorkerCard(
                name: worker.name,
                category: worker.category,
                area: worker.area,
                ratePkr: worker.rate,
                isVerified: worker.isVerified,
                rating: worker.avgRating,
                reviewCount: worker.reviewCount,
                completedJobs: worker.completedJobs,
                distanceKm: worker.distanceKm,
                experienceYears: worker.experienceYears,
                isAvailable: worker.isAvailable,
                aiInsight: worker.aiReviewSummary,
                skills: worker.skills,
                onTap: () => Navigator.of(context)
                    .pushNamed('/customer/workers/${worker.id}'),
                onBookTap: worker.isVerified
                    ? () => handleBookWorkerTap(
                          context,
                          workerId: worker.id,
                          worker: worker,
                        )
                    : null,
              ),
              const SizedBox(height: AppSpacing.sm),
            ],
            if (customerProvider.isLoadingMore)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: AppSpacing.md),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (customerProvider.hasMore)
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.xs),
                child: AppButton(
                  label: isUrdu ? 'مزید کاریگر لوڈ کریں' : 'Load More Workers',
                  variant: AppButtonVariant.outline,
                  size: AppButtonSize.medium,
                  onPressed: customerProvider.loadMore,
                ),
              ),
          ],
        ],
      ),
    );
  }

  /// Redesigned My Bookings tab with pill segmented control & elevated cards.
  Widget _buildBookingsTab(
    BuildContext context,
    BookingProvider bookingProvider,
  ) {
    final isGuest = !context.watch<AuthProvider>().isAuthenticated;
    final colors = Theme.of(context).colorScheme;
    final semantic = context.semanticColors;
    final isUrdu = context.isUrduLocale;

    if (isGuest) {
      return ListView(
        padding: const EdgeInsets.all(AppSpacing.screenPadding),
        children: [
          AppCard(
            child: Column(
              children: [
                Icon(
                  Icons.event_note_outlined,
                  size: 48,
                  color: colors.primary,
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  isUrdu
                      ? 'اپنی بکنگز دیکھنے کے لیے سائن ان کریں'
                      : 'Sign in to view your bookings',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  isUrdu
                      ? 'سائن ان کرنے کے بعد آپ اپنی جاری اور مکمل بکنگز ٹریک کر سکتے ہیں۔'
                      : 'Sign in or create a free account to track active jobs and completed bookings.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: semantic.textSecondary,
                      ),
                ),
                const SizedBox(height: AppSpacing.md),
                AppButton(
                  label: isUrdu ? 'سائن ان کریں' : 'Sign In',
                  icon: Icons.login_rounded,
                  onPressed: () {
                    context.read<AuthProvider>().clearPendingBooking();
                    Navigator.of(context).pushNamed(AppRoutes.login);
                  },
                ),
                const SizedBox(height: AppSpacing.xs),
                AppButton(
                  label: isUrdu ? 'نیا اکاؤنٹ بنائیں' : 'Create Account',
                  variant: AppButtonVariant.outline,
                  onPressed: () {
                    context.read<AuthProvider>().clearPendingBooking();
                    Navigator.of(context).pushNamed(AppRoutes.roleChoice);
                  },
                ),
              ],
            ),
          ),
        ],
      );
    }

    final tabs = [
      (
        isUrdu ? 'جاری' : 'Active',
        isUrdu ? 'جاری بکنگز نہیں ہیں' : 'No active bookings',
        bookingProvider.activeCustomerBookings,
      ),
      (
        isUrdu ? 'مکمل' : 'Completed',
        isUrdu ? 'کوئی مکمل بکنگ نہیں ہے' : 'No completed bookings',
        bookingProvider.completedCustomerBookings,
      ),
      (
        isUrdu ? 'منسوخ' : 'Cancelled',
        isUrdu ? 'کوئی منسوخ بکنگ نہیں ہے' : 'No cancelled bookings',
        bookingProvider.cancelledCustomerBookings,
      ),
    ];

    final List<BookingModel> visible = tabs[_bookingsTabIndex].$3;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screenPadding,
            AppSpacing.sm,
            AppSpacing.screenPadding,
            AppSpacing.sm,
          ),
          child: Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: semantic.surfaceElevated,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: semantic.border),
            ),
            child: Row(
              children: List.generate(tabs.length, (index) {
                final selected = _bookingsTabIndex == index;
                return Expanded(
                  child: GestureDetector(
                    onTap: () => setState(() => _bookingsTabIndex = index),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      padding: const EdgeInsets.symmetric(
                        vertical: 9,
                        horizontal: 6,
                      ),
                      decoration: BoxDecoration(
                        color: selected ? colors.primary : Colors.transparent,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Center(
                        child: Text(
                          '${tabs[index].$1} (${tabs[index].$3.length})',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                color: selected
                                    ? colors.onPrimary
                                    : semantic.textSecondary,
                                fontWeight: FontWeight.w700,
                              ),
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ),
          ),
        ),
        Expanded(
          child: bookingProvider.isLoadingCustomer &&
                  bookingProvider.customerBookings.isEmpty
              ? ListView(
                  padding: const EdgeInsets.all(AppSpacing.screenPadding),
                  children: [
                    ShimmerLoader.workerCard(),
                    const SizedBox(height: AppSpacing.sm),
                    ShimmerLoader.workerCard(),
                  ],
                )
              : bookingProvider.customerError != null &&
                      bookingProvider.customerBookings.isEmpty
                  ? ErrorState(
                      isOffline: bookingProvider.isOffline,
                      message: bookingProvider.customerError!,
                      onRetry: bookingProvider.loadCustomerBookings,
                    )
                  : RefreshIndicator(
                      onRefresh: bookingProvider.loadCustomerBookings,
                      child: visible.isEmpty
                          ? ListView(
                              physics: const AlwaysScrollableScrollPhysics(),
                              padding: const EdgeInsets.all(
                                AppSpacing.screenPadding,
                              ),
                              children: [
                                AppCard(
                                  child: EmptyState(
                                    icon: Icons.event_note_outlined,
                                    title: tabs[_bookingsTabIndex].$2,
                                    subtitle: isUrdu
                                        ? 'ہوم سے تصدیق شدہ الیکٹریشن، پلمبر، اے سی ٹیکنیشن، کارپینٹر، مکینک اور پینٹر دیکھیں۔'
                                        : 'Browse verified electricians, plumbers, AC technicians, carpenters, mechanics, and painters from Home.',
                                    actionLabel: isUrdu ? 'کاریگر دیکھیں' : 'Explore Workers',
                                    onAction: () =>
                                        setState(() => _currentIndex = 0),
                                  ),
                                ),
                              ],
                            )
                          : ListView.separated(
                              physics: const AlwaysScrollableScrollPhysics(),
                              padding: const EdgeInsets.fromLTRB(
                                AppSpacing.screenPadding,
                                AppSpacing.xs,
                                AppSpacing.screenPadding,
                                AppSpacing.xl,
                              ),
                              itemCount: visible.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(height: AppSpacing.sm),
                              itemBuilder: (context, index) {
                                final booking = visible[index];
                                return _CustomerBookingCard(
                                  booking: booking,
                                  onTrack: () => Navigator.of(context).pushNamed(
                                    AppRoutes.customerBookingTracker,
                                    arguments: booking,
                                  ),
                                  onChat: () => Navigator.of(context).pushNamed(
                                    AppRoutes.bookingChat,
                                    arguments: ChatScreenArgs(
                                      bookingId: booking.id,
                                      counterpartName: booking.workerName,
                                      counterpartPhone: booking.workerPhone,
                                      initialRate: booking.effectivePrice,
                                    ),
                                  ),
                                  onReview: () => _openReviewSheet(booking),
                                  onBookAgain: () => handleBookWorkerTap(
                                    context,
                                    workerId: booking.workerId,
                                  ),
                                  onReport: () => _openComplaintSheet(booking),
                                );
                              },
                            ),
                    ),
        ),
      ],
    );
  }

  Widget _buildProfileTab(
    BuildContext context,
    LocaleProvider loc,
    ThemeProvider themeProvider,
  ) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final semantic = context.semanticColors;
    final auth = context.watch<AuthProvider>();
    final isGuest = !auth.isAuthenticated;
    final user = auth.user;

    if (isGuest) {
      return ListView(
        padding: const EdgeInsets.all(AppSpacing.screenPadding),
        children: [
          Container(
            padding: const EdgeInsets.all(AppSpacing.lg),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [AppColors.primary, AppColors.primaryDark],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(22),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 30,
                  backgroundColor: Colors.white.withValues(alpha: 0.2),
                  child: const Icon(
                    Icons.person_outline_rounded,
                    color: Colors.white,
                    size: 30,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        loc.t('Guest Mode', 'گیسٹ موڈ'),
                        style: theme.textTheme.titleLarge?.copyWith(
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        loc.t(
                          'Sign in to book verified Kaarigars and manage your jobs.',
                          'تصدیق شدہ کاریگر بک کرنے کے لیے سائن ان کریں۔',
                        ),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: Colors.white.withValues(alpha: 0.85),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          AppButton(
            key: const ValueKey('guest_profile_sign_in_btn'),
            label: loc.t('Sign In', 'سائن ان کریں'),
            icon: Icons.login_rounded,
            onPressed: () {
              auth.clearPendingBooking();
              Navigator.of(context).pushNamed(AppRoutes.login);
            },
          ),
          const SizedBox(height: AppSpacing.sm),
          AppButton(
            key: const ValueKey('guest_profile_register_btn'),
            label: loc.t('Create Account', 'نیا اکاؤنٹ بنائیں'),
            icon: Icons.person_add_outlined,
            variant: AppButtonVariant.outline,
            onPressed: () {
              auth.clearPendingBooking();
              Navigator.of(context).pushNamed(AppRoutes.roleChoice);
            },
          ),
          const SizedBox(height: AppSpacing.md),
          AppCard(
            key: const ValueKey('guest_profile_chat_btn'),
            onTap: () => showChatAuthPrompt(context),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: semantic.tealSurface,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.chat_bubble_outline_rounded,
                    size: 20,
                    color: colors.primary,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        loc.t('Messages & Chat', 'پیغامات اور چیٹ'),
                        style: theme.textTheme.titleMedium,
                      ),
                      Text(
                        loc.t(
                          'Sign in to message your booked technicians',
                          'اپنے بک کیے گئے کاریگروں سے بات چیت کے لیے سائن ان کریں',
                        ),
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                Icon(Icons.lock_outline_rounded,
                    size: 18, color: semantic.textMuted),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          _AboutKaarigarCard(isUrdu: loc.isUrdu),
          const SizedBox(height: AppSpacing.sm),
          AppCard(
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: semantic.surfaceSubtle,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.translate_rounded,
                    size: 20,
                    color: colors.primary,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    loc.t('App Language', 'زبان'),
                    style: theme.textTheme.titleMedium,
                  ),
                ),
                LanguageTogglePill(
                  isUrdu: loc.isUrdu,
                  onChanged: loc.setUrdu,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          AppCard(
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: semantic.surfaceSubtle,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    themeProvider.isDark
                        ? Icons.dark_mode_rounded
                        : Icons.light_mode_rounded,
                    size: 20,
                    color: AppColors.accentDark,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    loc.t('Dark Mode', 'ڈارک موڈ'),
                    style: theme.textTheme.titleMedium,
                  ),
                ),
                Switch.adaptive(
                  value: themeProvider.isDark,
                  activeThumbColor: colors.primary,
                  onChanged: (_) => themeProvider.toggleTheme(),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          AppCard(
            onTap: () => Navigator.of(context)
                .pushNamed(AppRoutes.serverDiagnostics),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: semantic.tealSurface,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.wifi_find_rounded,
                    size: 20,
                    color: colors.primary,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    loc.t('Server Connection', 'سرور کنکشن'),
                    style: theme.textTheme.titleMedium,
                  ),
                ),
                Icon(Icons.chevron_right_rounded, color: semantic.textMuted),
              ],
            ),
          ),
        ],
      );
    }

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.screenPadding),
      children: [
        // Elevated Deep Teal Profile Hero Card
        Container(
          padding: const EdgeInsets.all(AppSpacing.lg),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [AppColors.primary, AppColors.primaryDark],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(22),
          ),
          child: Row(
            children: [
              CircleAvatar(
                radius: 30,
                backgroundColor: Colors.white.withValues(alpha: 0.2),
                child: Text(
                  (user?.name.isNotEmpty == true ? user!.name[0] : 'C')
                      .toUpperCase(),
                  style: theme.textTheme.headlineMedium?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      user?.name ?? (loc.isUrdu ? 'صارف' : 'Customer'),
                      style: theme.textTheme.titleLarge?.copyWith(
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: Text(
                        user?.email ?? '',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: Colors.white.withValues(alpha: 0.85),
                        ),
                      ),
                    ),
                    if (user?.phone.isNotEmpty == true) ...[
                      const SizedBox(height: 2),
                      Directionality(
                        textDirection: TextDirection.ltr,
                        child: Text(
                          user!.phone,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: AppColors.primarySoftLight,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        AppCard(
          onTap: () => Navigator.of(context)
              .pushNamed(AppRoutes.customerComplaints),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: semantic.errorSurface,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.flag_outlined,
                  color: semantic.error,
                  size: 20,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      loc.t('My Complaints', 'میری شکایات'),
                      style: theme.textTheme.titleMedium,
                    ),
                    Text(
                      loc.t(
                        'Track submitted complaints and admin remarks',
                        'درج کردہ شکایات اور ایڈمن کی رائے دیکھیں',
                      ),
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: semantic.textMuted),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        AppCard(
          onTap: () => _openAiDiagnosis(),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: semantic.tealSurface,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.auto_awesome_rounded,
                  color: colors.primary,
                  size: 20,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      loc.t('AI Problem Diagnosis', 'AI تشخیص'),
                      style: theme.textTheme.titleMedium,
                    ),
                    Text(
                      loc.t(
                        'Upload a photo or describe an issue for fair pricing',
                        'تصویر یا آواز سے مناسب قیمت معلوم کریں',
                      ),
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: semantic.textMuted),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        AppCard(
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: semantic.surfaceSubtle,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.translate_rounded,
                  size: 20,
                  color: colors.primary,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  loc.t('App Language', 'زبان'),
                  style: theme.textTheme.titleMedium,
                ),
              ),
              LanguageTogglePill(
                isUrdu: loc.isUrdu,
                onChanged: loc.setUrdu,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        AppCard(
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: semantic.surfaceSubtle,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  themeProvider.isDark
                      ? Icons.dark_mode_rounded
                      : Icons.light_mode_rounded,
                  size: 20,
                  color: AppColors.accentDark,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  loc.t('Dark Mode', 'ڈارک موڈ'),
                  style: theme.textTheme.titleMedium,
                ),
              ),
              Switch.adaptive(
                value: themeProvider.isDark,
                activeThumbColor: colors.primary,
                onChanged: (_) => themeProvider.toggleTheme(),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        AppButton(
          label: loc.t('Sign Out', 'سائن آؤٹ کریں'),
          icon: Icons.logout_rounded,
          variant: AppButtonVariant.outline,
          onPressed: _handleLogout,
        ),
      ],
    );
  }
}

/// "Need Help? Ask AI" Deep Teal Promo Card with bundled AI assistant illustration.
class _AskAiPromoCard extends StatelessWidget {
  const _AskAiPromoCard({
    required this.isUrdu,
    required this.onTap,
  });

  final bool isUrdu;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.2),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Material(
          color: AppColors.primaryDark,
          child: InkWell(
            onTap: onTap,
            child: SizedBox(
              height: 132,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.asset(
                    'assets/images/ai_assistant_banner.jpg',
                    fit: BoxFit.cover,
                    alignment: Alignment.centerRight,
                    errorBuilder: (_, _, _) => const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [AppColors.primary, AppColors.primaryDark],
                        ),
                      ),
                    ),
                  ),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          AppColors.primaryDeeper.withValues(alpha: 0.94),
                          AppColors.primaryDark.withValues(alpha: 0.78),
                          Colors.transparent,
                        ],
                        stops: const [0.0, 0.56, 1.0],
                        begin: AlignmentDirectional.centerStart,
                        end: AlignmentDirectional.centerEnd,
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: FractionallySizedBox(
                      widthFactor: 0.68,
                      alignment: AlignmentDirectional.centerStart,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            isUrdu
                                ? 'مدد چاہیے؟ AI سے پوچھیں'
                                : 'Need Help? Ask AI',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleLarge?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            isUrdu
                                ? 'تصویر یا آواز سے مسئلہ اور مناسب قیمت جانیں'
                                : 'Snap a photo or speak for trade match & fair PKR estimate',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: Colors.white.withValues(alpha: 0.85),
                              fontSize: 11.5,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.accent,
                              borderRadius: AppSpacing.borderRadiusPill,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  isUrdu ? 'ابھی آزمائیں' : 'Try AI Diagnosis',
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: AppColors.slate900,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                const Icon(
                                  Icons.arrow_forward_rounded,
                                  size: 14,
                                  color: AppColors.slate900,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Redesigned My Bookings card with trade icon badge, #KRG short ref, status pill, rate, and actions.
class _CustomerBookingCard extends StatelessWidget {
  const _CustomerBookingCard({
    required this.booking,
    required this.onTrack,
    required this.onChat,
    required this.onReview,
    required this.onBookAgain,
    required this.onReport,
  });

  final BookingModel booking;
  final VoidCallback onTrack;
  final VoidCallback onChat;
  final VoidCallback onReview;
  final VoidCallback onBookAgain;
  final VoidCallback onReport;

  static final _dateFormat = DateFormat('dd MMM · hh:mm a');
  static final _rateFormat = NumberFormat('#,##0', 'en_US');

  String get _shortRef {
    final clean = booking.id.replaceAll('-', '').toUpperCase();
    final tail = clean.length >= 4 ? clean.substring(clean.length - 4) : clean;
    return '#KRG$tail';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final semantic = context.semanticColors;
    final isDark = theme.brightness == Brightness.dark;
    final isUrdu = context.isUrduLocale;

    return AppCard(
      onTap: onTrack,
      borderRadius: 18,
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: isDark
                      ? booking.category.tileFg.withValues(alpha: 0.18)
                      : booking.category.tileBg,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  booking.category.icon,
                  color: booking.category.tileFg,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          _shortRef,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: colors.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            '· ${booking.category.localizedLabel(isUrdu)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: semantic.textMuted,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      booking.description,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${booking.workerName} · ${_dateFormat.format(booking.scheduledDate.toLocal())}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              StatusPill(status: booking.status),
            ],
          ),
          if (booking.status == BookingStatus.declined &&
              booking.declineReason != null &&
              booking.declineReason!.trim().isNotEmpty) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              isUrdu
                  ? 'وجہ: ${booking.declineReason}'
                  : 'Reason: ${booking.declineReason}',
              style: theme.textTheme.bodySmall?.copyWith(color: semantic.error),
            ),
          ],
          const SizedBox(height: 12),
          Divider(color: semantic.border, height: 1),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: Text(
                        'PKR ${_rateFormat.format(booking.effectivePrice)}',
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: colors.primary,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    if (booking.status == BookingStatus.completed &&
                        booking.hasReview)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: semantic.successSurface,
                          borderRadius: AppSpacing.borderRadiusPill,
                        ),
                        child: Text(
                          isUrdu ? 'ریویو مکمل' : 'Reviewed',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: semantic.success,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              if (booking.isActive) ...[
                IconButton.outlined(
                  tooltip: isUrdu ? 'چیٹ' : 'Chat',
                  visualDensity: VisualDensity.compact,
                  onPressed: onChat,
                  icon: const Icon(Icons.chat_bubble_outline_rounded, size: 18),
                ),
                const SizedBox(width: 6),
                FilledButton(
                  onPressed: onTrack,
                  style: FilledButton.styleFrom(
                    backgroundColor: colors.primary,
                    foregroundColor: colors.onPrimary,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(11),
                    ),
                  ),
                  child: Text(isUrdu ? 'ٹریک کریں' : 'Track'),
                ),
              ] else if (booking.status == BookingStatus.completed) ...[
                IconButton.outlined(
                  tooltip: isUrdu ? 'مسئلہ رپورٹ کریں' : 'Report an issue',
                  visualDensity: VisualDensity.compact,
                  onPressed: onReport,
                  icon: const Icon(Icons.flag_outlined, size: 18),
                ),
                const SizedBox(width: 6),
                if (booking.hasReview)
                  OutlinedButton(
                    onPressed: onBookAgain,
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(11),
                      ),
                    ),
                    child: Text(isUrdu ? 'دوبارہ بک کریں' : 'Book again'),
                  )
                else
                  FilledButton(
                    onPressed: onReview,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.accent,
                      foregroundColor: AppColors.slate900,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(11),
                      ),
                    ),
                    child: Text(
                      isUrdu ? 'ریویو دیں' : 'Leave Review',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
              ] else ...[
                OutlinedButton(
                  onPressed: onTrack,
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(11),
                    ),
                  ),
                  child: Text(isUrdu ? 'تفصیلات' : 'Details'),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

/// Public "About Kaarigar" information card shown to guests and customers.
class _AboutKaarigarCard extends StatelessWidget {
  const _AboutKaarigarCard({required this.isUrdu});

  final bool isUrdu;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final semantic = context.semanticColors;

    return AppCard(
      key: const ValueKey('about_kaarigar_card'),
      borderRadius: 18,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: semantic.tealSurface,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.handyman_rounded,
                  color: colors.primary,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  isUrdu ? 'کاریگر کے بارے میں' : 'About Kaarigar',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            isUrdu
                ? 'کاریگر اسلام آباد اور راولپنڈی کا قابلِ اعتماد ہوم سروسز پلیٹ فارم ہے جہاں آپ تصدیق شدہ الیکٹریشن، پلمبر، اے سی ٹیکنیشن، کارپینٹر، مکینک اور پینٹر آسانی سے تلاش کر سکتے ہیں۔'
                : 'Kaarigar connects households across Islamabad and Rawalpindi with verified electricians, plumbers, AC technicians, carpenters, mechanics, and painters.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: semantic.textSecondary,
              height: 1.45,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _AboutPill(
                icon: Icons.verified_rounded,
                label: isUrdu ? 'تصدیق شدہ کاریگر' : 'Verified Pros',
              ),
              _AboutPill(
                icon: Icons.star_rounded,
                label: isUrdu ? 'حقیقی ریویوز' : 'Real Reviews',
              ),
              _AboutPill(
                icon: Icons.location_city_rounded,
                label: isUrdu
                    ? 'اسلام آباد و راولپنڈی'
                    : 'Islamabad & Rawalpindi',
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _AboutPill extends StatelessWidget {
  const _AboutPill({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final semantic = context.semanticColors;
    final colors = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: semantic.surfaceSubtle,
        borderRadius: AppSpacing.borderRadiusPill,
        border: Border.all(color: semantic.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: colors.primary),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}
