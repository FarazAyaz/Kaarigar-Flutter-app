import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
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
import '../../voice_agent/providers/voice_agent_provider.dart';
import '../../voice_agent/widgets/voice_assistant_sheet.dart';
import '../models/public_worker_model.dart';
import '../providers/customer_provider.dart';
import '../widgets/worker_filter_sheet.dart';

/// M1 / M3 / M8 Customer Shell with 4-tab bottom nav: Home, Search, Bookings, Profile.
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
  int _bookingsTabIndex = 0; // 0: Active, 1: Past (Completed), 2: Cancelled
  final _searchController = TextEditingController();
  final _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialTabIndex.clamp(0, 3);
    _scrollController.addListener(_onScroll);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<CustomerProvider>().loadInitial(force: true);
      context.read<BookingProvider>().loadCustomerBookings();
      context.read<ChatProvider>().loadThreads();
    });
  }

  @override
  void didUpdateWidget(covariant CustomerShellScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialTabIndex != widget.initialTabIndex) {
      _currentIndex = widget.initialTabIndex.clamp(0, 3);
      if (_currentIndex == 2) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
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
    final updated = await showAppBottomSheet<WorkerFilters>(
      context,
      title: 'Filter Kaarigars',
      subtitle: 'Refine by area, price, rating, and verification',
      child: WorkerFilterSheetContent(initialFilters: provider.filters),
    );
    if (updated != null && mounted) {
      await provider.applyFilters(updated);
    }
  }

  Future<void> _openAreaPicker() async {
    final provider = context.read<CustomerProvider>();
    final chosen = await showAppBottomSheet<String>(
      context,
      title: 'Choose Area',
      subtitle: 'Islamabad & Rawalpindi service areas',
      child: Wrap(
        spacing: AppSpacing.xs,
        runSpacing: AppSpacing.xs,
        children: [
          ChoiceChip(
            label: const Text('All Areas'),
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
    final confirmed = await showAppBottomSheet<bool>(
      context,
      title: 'Sign out of Kaarigar?',
      subtitle: 'Your session token will be cleared from this device.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppButton(
            label: 'Sign Out',
            icon: Icons.logout_rounded,
            onPressed: () => Navigator.of(context).pop(true),
          ),
          const SizedBox(height: AppSpacing.sm),
          AppButton(
            label: 'Cancel',
            variant: AppButtonVariant.outline,
            onPressed: () => Navigator.of(context).pop(false),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    context.read<CustomerProvider>().reset();
    context.read<BookingProvider>().reset();
    context.read<FeedbackProvider>().reset();
    context.read<VoiceAgentProvider>().resetAll();
    await context.read<AuthProvider>().logout();
    if (!mounted) return;
    showAppSnackBar(
      context,
      message: 'Signed out successfully.',
      type: AppSnackBarType.info,
    );
  }

  Future<void> _openReviewSheet(BookingModel booking) async {
    context.read<FeedbackProvider>().clearActionError();
    final submitted = await showAppBottomSheet<bool>(
      context,
      title: 'Rate ${booking.workerName}',
      subtitle: 'Booking with ${booking.workerName}',
      child: ReviewFormSheetContent(
        bookingId: booking.id,
        workerName: booking.workerName,
      ),
    );
    if (submitted == true && mounted) {
      showAppSnackBar(
        context,
        message: 'Thank you! Your review has been published.',
        type: AppSnackBarType.success,
      );
      await context.read<BookingProvider>().loadCustomerBookings();
    }
  }

  Future<void> _openComplaintSheet(BookingModel booking) async {
    context.read<FeedbackProvider>().clearActionError();
    final filed = await showAppBottomSheet<bool>(
      context,
      title: 'File a Complaint',
      subtitle: 'Report an issue regarding ${booking.workerName}',
      child: ComplaintFormSheetContent(
        workerId: booking.workerId,
        workerName: booking.workerName,
      ),
    );
    if (filed == true && mounted) {
      showAppSnackBar(
        context,
        message: 'Complaint submitted for admin review.',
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
    final chatProvider = context.read<ChatProvider>();
    await chatProvider.loadThreads();
    if (!mounted) return;
    await showAppBottomSheet<void>(
      context,
      title: 'Updates & Messages',
      subtitle: 'Recent booking conversations and status updates',
      child: chatProvider.threads.isEmpty
          ? const EmptyState(
              icon: Icons.notifications_none_rounded,
              title: 'No recent messages',
              subtitle: 'Start a booking to chat with your verified Kaarigar.',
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
    await voiceProvider.resetSession();
    if (!mounted) return;

    final outcome = await showAppBottomSheet<VoiceAssistantOutcome>(
      context,
      title: 'Kaarigar Voice Assistant',
      subtitle: 'Speak in English or Urdu to find & book a verified pro',
      child: const VoiceAssistantSheetContent(),
    );

    if (outcome == null || !mounted) return;

    final intent = outcome.intent;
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

    if (outcome.action == VoiceAssistantActionType.quickBook) {
      final verifiedMatches =
          customerProvider.workers.where((w) => w.isVerified).toList();
      if (verifiedMatches.isNotEmpty) {
        final top = verifiedMatches.first;
        Navigator.of(context).pushNamed(
          '/customer/workers/${top.id}/book',
          arguments: top,
        );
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
          'Filtered Kaarigars from your voice request. Tap Request on any worker to auto-fill details.',
      type: AppSnackBarType.success,
    );
  }

  @override
  Widget build(BuildContext context) {
    final themeProvider = context.watch<ThemeProvider>();
    final localeProvider = context.watch<LocaleProvider>();
    final customerProvider = context.watch<CustomerProvider>();
    final bookingProvider = context.watch<BookingProvider>();

    final titles = [
      'Kaarigar',
      localeProvider.t('Search Kaarigars', 'کاریگر تلاش کریں'),
      localeProvider.t('My Bookings', 'میری بکنگز'),
      localeProvider.t('Profile', 'پروفائل'),
    ];

    return Scaffold(
      appBar: _currentIndex == 0
          ? null
          : AppBar(
              title: Text(titles[_currentIndex]),
              actions: [
                IconButton(
                  tooltip: themeProvider.isDark
                      ? 'Switch to Light'
                      : 'Switch to Dark',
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
      floatingActionButton: _currentIndex == 0
          ? FloatingActionButton.extended(
              heroTag: 'customer-voice-mic-fab',
              tooltip: 'Voice Booking Assistant',
              onPressed: _openVoiceAssistant,
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.mic_rounded),
              label: Text(localeProvider.t('Voice Book', 'وائس بک')),
            )
          : null,
      body: switch (_currentIndex) {
        0 => _buildHomeTab(context, customerProvider, localeProvider, themeProvider),
        1 => _buildSearchTab(context, customerProvider),
        2 => _buildBookingsTab(context, bookingProvider),
        _ => _buildProfileTab(context, localeProvider, themeProvider),
      },
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: (index) {
          setState(() => _currentIndex = index);
          if (index == 2) {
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
              isLabelVisible: bookingProvider.activeCustomerBookings.isNotEmpty,
              label: Text('${bookingProvider.activeCustomerBookings.length}'),
              child: const Icon(Icons.calendar_today_outlined),
            ),
            selectedIcon: Badge(
              isLabelVisible: bookingProvider.activeCustomerBookings.isNotEmpty,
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
    );
  }

  /// M1-style Customer Home: Navy Hero + Location/EN-Urdu + SearchBarWithActions + 4 TradeTiles + Available near you.
  Widget _buildHomeTab(
    BuildContext context,
    CustomerProvider customerProvider,
    LocaleProvider loc,
    ThemeProvider themeProvider,
  ) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final semantic = context.semanticColors;
    final voiceProvider = context.watch<VoiceAgentProvider>();
    final activePrefill = voiceProvider.activePrefill;
    final filters = customerProvider.filters;
    final featuredWorkers = customerProvider.topVerifiedWorkers.isNotEmpty
        ? customerProvider.topVerifiedWorkers
        : customerProvider.workers;

    return RefreshIndicator(
      onRefresh: () => customerProvider.loadInitial(force: true),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.only(bottom: AppSpacing.xl * 3),
        children: [
          // M1 Deep Navy Hero Header
          Container(
            color: semantic.heroNavy,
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
                    // Location chip + EN|اردو toggle + Dark/Light button
                    Row(
                      children: [
                        Expanded(
                          child: InkWell(
                            onTap: _openAreaPicker,
                            borderRadius: AppSpacing.borderRadiusPill,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.location_on_outlined,
                                  size: 17,
                                  color: AppColors.accent,
                                ),
                                const SizedBox(width: 4),
                                Flexible(
                                  child: Text(
                                    filters.area != null
                                        ? '${filters.area}, Islamabad'
                                        : 'Islamabad & Rawalpindi',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.labelMedium?.copyWith(
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                                const Icon(
                                  Icons.keyboard_arrow_down_rounded,
                                  size: 16,
                                  color: Colors.white70,
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        LanguageTogglePill(
                          isUrdu: loc.isUrdu,
                          onChanged: loc.setUrdu,
                        ),
                        const SizedBox(width: 2),
                        Consumer<ChatProvider>(
                          builder: (_, chatProv, _) => IconButton(
                            tooltip: 'Notifications & Messages',
                            visualDensity: VisualDensity.compact,
                            color: Colors.white,
                            onPressed: _openNotificationsSheet,
                            icon: Badge(
                              isLabelVisible: chatProv.totalUnreadCount > 0,
                              label: Text('${chatProv.totalUnreadCount}'),
                              child: const Icon(
                                Icons.notifications_none_rounded,
                                size: 20,
                              ),
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: themeProvider.isDark
                              ? 'Switch to Light'
                              : 'Switch to Dark',
                          visualDensity: VisualDensity.compact,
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
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      loc.t(
                        'Something broken? Help is minutes away.',
                        'کچھ خراب ہے؟ تصدیق شدہ کاریگر چند منٹ میں دستیاب ہیں۔',
                      ),
                      style: theme.textTheme.headlineLarge?.copyWith(
                        color: Colors.white,
                        height: 1.2,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    // M1 SearchBarWithActions (Mic + Camera AI Diagnosis enabled!)
                    SearchBarWithActions(
                      controller: _searchController,
                      hintText: loc.t(
                        'AC not cooling, fan noise, pipe leak...',
                        'اے سی ٹھنڈا نہیں، پنکھا خراب، نل لیک...',
                      ),
                      micEnabled: true,
                      cameraEnabled: true,
                      onMicTap: _openVoiceAssistant,
                      onCameraTap: () => _openAiDiagnosis(),
                      onSubmit: (query) {
                        customerProvider.updateSearchQuery(query);
                        setState(() => _currentIndex = 1);
                      },
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    InkWell(
                      onTap: _openAiDiagnosis,
                      borderRadius: AppSpacing.borderRadiusPill,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.14),
                          borderRadius: AppSpacing.borderRadiusPill,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.photo_camera_outlined,
                              size: 15,
                              color: AppColors.accent,
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                loc.t(
                                  'Snap a photo for AI Diagnosis & Fair Price →',
                                  'تصویر سے AI تشخیص اور مناسب قیمت جانیں ←',
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: Colors.white,
                                ),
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
                      horizontal: AppSpacing.sm + 2,
                      vertical: AppSpacing.xs + 2,
                    ),
                    decoration: BoxDecoration(
                      color: colors.primaryContainer,
                      borderRadius: AppSpacing.borderRadiusMd,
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
                            'Voice draft ready (${activePrefill.category?.label ?? 'Any trade'}${activePrefill.area != null ? ' · ${activePrefill.area}' : ''}) — tap Request to pre-fill.',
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

                // M1 "What do you need?" 6 Trade Tiles (3x2 grid)
                SectionHeader(
                  title: loc.t('What do you need?', 'آپ کو کون سی سروس چاہیے؟'),
                ),
                const SizedBox(height: AppSpacing.sm),
                GridView.count(
                  crossAxisCount: 3,
                  mainAxisSpacing: AppSpacing.sm,
                  crossAxisSpacing: AppSpacing.sm,
                  childAspectRatio: 0.96,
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

                // M1 "Available near you" + See all
                SectionHeader(
                  title: loc.t('Available near you', 'آپ کے قریب دستیاب'),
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
                  const AppCard(
                    child: EmptyState(
                      icon: Icons.search_off_rounded,
                      title: 'No verified workers found yet',
                      subtitle: 'Pull down to refresh or tap Search to browse.',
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
                      skills: worker.skills,
                      heroTag: 'worker-avatar-${worker.id}',
                      onTap: () => Navigator.of(context)
                          .pushNamed('/customer/workers/${worker.id}'),
                      onBookTap: worker.isVerified
                          ? () => Navigator.of(context).pushNamed(
                                '/customer/workers/${worker.id}/book',
                                arguments: worker,
                              )
                          : null,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                  ],
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// M3-style Search Results tab (without map): Search field, filter chips, count + sort, worker list.
  Widget _buildSearchTab(
    BuildContext context,
    CustomerProvider customerProvider,
  ) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final semantic = context.semanticColors;
    final filters = customerProvider.filters;

    return RefreshIndicator(
      onRefresh: () => customerProvider.applyFilters(filters),
      child: ListView(
        controller: _scrollController,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.screenPadding,
          AppSpacing.xs,
          AppSpacing.screenPadding,
          AppSpacing.xl,
        ),
        children: [
          // Search Bar + Filter Button (M3)
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _searchController,
                  textInputAction: TextInputAction.search,
                  onSubmitted: (val) => customerProvider.updateSearchQuery(val),
                  decoration: InputDecoration(
                    hintText: 'Search electrician, UPS, G-10...',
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
                  tooltip: 'Filter workers',
                  onPressed: _openFilterSheet,
                  style: IconButton.styleFrom(
                    minimumSize: const Size(50, 50),
                    shape: RoundedRectangleBorder(
                      borderRadius: AppSpacing.borderRadiusMd,
                    ),
                  ),
                  icon: const Icon(Icons.tune_rounded),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),

          // M3 Quick Filter Chips (Available now, Under 3 km, Verified only, Area, 4+ stars, Category)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                FilterChip(
                  label: const Text('Available now'),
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
                  label: const Text('Under 3 km'),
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
                  label: const Text('Verified only'),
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
                  avatar: const Icon(Icons.location_on_outlined, size: 15),
                  label: Text(filters.area ?? 'Any area'),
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
                    label: Text(cat.label),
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

          // M3 Result count + Sort selector
          Row(
            children: [
              Expanded(
                child: Text(
                  '${customerProvider.total} kaarigars available',
                  style: theme.textTheme.titleMedium,
                ),
              ),
              DropdownButton<String>(
                value: const {'rating', 'rate', 'distance'}.contains(filters.sort)
                    ? filters.sort
                    : 'rating',
                underline: const SizedBox.shrink(),
                style: theme.textTheme.labelMedium?.copyWith(
                  color: colors.primary,
                ),
                items: const [
                  DropdownMenuItem(value: 'rating', child: Text('Best match')),
                  DropdownMenuItem(value: 'distance', child: Text('Nearest')),
                  DropdownMenuItem(value: 'rate', child: Text('Lowest rate')),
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
            ],
          ),
          const SizedBox(height: AppSpacing.xs),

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
                title: 'No matching workers found',
                subtitle:
                    'Try clearing your search or widening your area/price filters.',
                actionLabel: 'Reset Filters',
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
                skills: worker.skills,
                onTap: () => Navigator.of(context)
                    .pushNamed('/customer/workers/${worker.id}'),
                onBookTap: worker.isVerified
                    ? () => Navigator.of(context).pushNamed(
                          '/customer/workers/${worker.id}/book',
                          arguments: worker,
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
                  label: 'Load More Workers',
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

  /// M8-style My Bookings tab: Active / Past / Cancelled tabs + Trade icon + Status pill + Track/Review/Book again.
  Widget _buildBookingsTab(
    BuildContext context,
    BookingProvider bookingProvider,
  ) {
    final colors = Theme.of(context).colorScheme;
    final semantic = context.semanticColors;

    final tabs = [
      ('Active', bookingProvider.activeCustomerBookings),
      ('Completed', bookingProvider.completedCustomerBookings),
      ('Cancelled', bookingProvider.cancelledCustomerBookings),
    ];

    final List<BookingModel> visible = tabs[_bookingsTabIndex].$2;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screenPadding,
            AppSpacing.xs,
            AppSpacing.screenPadding,
            AppSpacing.sm,
          ),
          child: Row(
            children: List.generate(tabs.length, (index) {
              final selected = _bookingsTabIndex == index;
              return Expanded(
                child: Padding(
                  padding: EdgeInsets.only(right: index < 2 ? AppSpacing.xs : 0),
                  child: ChoiceChip(
                    label: Center(
                      child: Text(
                        '${tabs[index].$1} (${tabs[index].$2.length})',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    selected: selected,
                    selectedColor: colors.primary,
                    labelStyle: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: selected
                              ? colors.onPrimary
                              : semantic.textPrimary,
                          fontWeight: FontWeight.w700,
                        ),
                    side: BorderSide(
                      color: selected ? colors.primary : semantic.border,
                    ),
                    onSelected: (_) =>
                        setState(() => _bookingsTabIndex = index),
                  ),
                ),
              );
            }),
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
                                    title:
                                        'No ${tabs[_bookingsTabIndex].$1.toLowerCase()} bookings',
                                    subtitle:
                                        'Browse verified electricians, plumbers, carpenters, and painters from Home.',
                                    actionLabel: 'Explore Workers',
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
                                return _M8BookingCard(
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
                                  onBookAgain: () => Navigator.of(context)
                                      .pushNamed(
                                        '/customer/workers/${booking.workerId}/book',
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
    final semantic = context.semanticColors;
    final user = context.watch<AuthProvider>().user;

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.screenPadding),
      children: [
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 28,
                    backgroundColor: AppColors.avatarBg,
                    child: Text(
                      (user?.name.isNotEmpty == true ? user!.name[0] : 'C')
                          .toUpperCase(),
                      style: theme.textTheme.headlineSmall?.copyWith(
                        color: AppColors.avatarText,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          user?.name ?? 'Customer',
                          style: theme.textTheme.titleLarge,
                        ),
                        Text(
                          user?.email ?? '',
                          style: theme.textTheme.bodySmall,
                        ),
                        if (user?.phone.isNotEmpty == true)
                          Text(
                            user!.phone,
                            style: theme.textTheme.bodySmall,
                          ),
                      ],
                    ),
                  ),
                ],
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
                  borderRadius: AppSpacing.borderRadiusSm,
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
                    Text('My Complaints', style: theme.textTheme.titleMedium),
                    Text(
                      'Track submitted complaints and admin remarks',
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
              const Icon(Icons.translate_rounded, size: 20),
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
        const SizedBox(height: AppSpacing.lg),
        AppButton(
          label: 'Sign Out',
          icon: Icons.logout_rounded,
          variant: AppButtonVariant.outline,
          onPressed: _handleLogout,
        ),
      ],
    );
  }
}

/// M8-style Booking card with pastel trade icon square, status pill, rate, and Track/Review/Book again action.
class _M8BookingCard extends StatelessWidget {
  const _M8BookingCard({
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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final semantic = context.semanticColors;

    return AppCard(
      onTap: onTrack,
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
                  color: booking.category.tileBg,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  booking.category.icon,
                  color: booking.category.tileFg,
                  size: 22,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      booking.description,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium,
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
              'Reason: ${booking.declineReason}',
              style: theme.textTheme.bodySmall?.copyWith(color: semantic.error),
            ),
          ],
          const SizedBox(height: AppSpacing.sm + 2),
          Row(
            children: [
              Expanded(
                child: Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      'Rs ${_rateFormat.format(booking.workerRate)}',
                      style: theme.textTheme.titleMedium,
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
                          'Reviewed',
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
                  tooltip: 'Chat',
                  visualDensity: VisualDensity.compact,
                  onPressed: onChat,
                  icon: const Icon(Icons.chat_bubble_outline_rounded, size: 18),
                ),
                const SizedBox(width: 4),
                FilledButton(
                  onPressed: onTrack,
                  style: FilledButton.styleFrom(
                    backgroundColor: colors.primary,
                    foregroundColor: colors.onPrimary,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: AppSpacing.borderRadiusSm,
                    ),
                  ),
                  child: const Text('Track'),
                ),
              ] else if (booking.status == BookingStatus.completed) ...[
                IconButton.outlined(
                  tooltip: 'Report an issue',
                  visualDensity: VisualDensity.compact,
                  onPressed: onReport,
                  icon: const Icon(Icons.flag_outlined, size: 18),
                ),
                const SizedBox(width: 4),
                if (booking.hasReview)
                  OutlinedButton(
                    onPressed: onBookAgain,
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: AppSpacing.borderRadiusSm,
                      ),
                    ),
                    child: const Text('Book again'),
                  )
                else
                  FilledButton.tonal(
                    onPressed: onReview,
                    style: FilledButton.styleFrom(
                      backgroundColor: semantic.lavenderSurface,
                      foregroundColor: colors.primary,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: AppSpacing.borderRadiusSm,
                      ),
                    ),
                    child: const Text('Leave Review'),
                  ),
              ] else ...[
                OutlinedButton(
                  onPressed: onTrack,
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: AppSpacing.borderRadiusSm,
                    ),
                  ),
                  child: const Text('Details'),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
