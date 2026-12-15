import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/theme_provider.dart';
import '../../../core/utils/feedback_helpers.dart';
import '../../../core/widgets/widgets.dart';
import '../../auth/providers/auth_provider.dart';
import '../../auth/widgets/auth_brand_mark.dart';
import '../../feedback/models/complaint_model.dart';
import '../../feedback/providers/feedback_provider.dart';
import '../../feedback/widgets/complaint_card.dart';
import '../models/admin_console_models.dart';
import '../models/admin_stats_model.dart';
import '../providers/admin_provider.dart';
import '../widgets/admin_bookings_tab.dart';
import '../widgets/admin_flags_tab.dart';
import '../widgets/admin_stat_card.dart';
import '../widgets/admin_workers_directory_section.dart';
import '../widgets/verification_list_tile.dart';
import '../widgets/weekly_trade_chart.dart';

class AdminShellScreen extends StatefulWidget {
  const AdminShellScreen({super.key});

  @override
  State<AdminShellScreen> createState() => _AdminShellScreenState();
}

class _AdminShellScreenState extends State<AdminShellScreen> {
  int _currentIndex = 0;
  bool _showWorkersDirectory = false;

  static const _verificationFilters = [
    ('pending', 'Pending'),
    ('approved', 'Approved'),
    ('rejected', 'Rejected'),
    ('all', 'All'),
  ];

  static const _complaintFilters = [
    ('open', 'Open'),
    ('resolved', 'Resolved'),
    ('dismissed', 'Dismissed'),
    ('all', 'All'),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final adminProvider = context.read<AdminProvider>();
      final feedbackProvider = context.read<FeedbackProvider>();
      adminProvider.loadDashboard(force: true);
      adminProvider.loadVerifications(status: 'pending');
      feedbackProvider.loadAdminComplaints(status: 'open');
    });
  }

  Future<void> _handleLogout() async {
    final confirmed = await showAppConfirmDialog(
      context,
      title: 'Sign out of Admin Portal?',
      message: 'Your session token will be cleared from this device.',
      confirmLabel: 'Sign Out',
      isWarning: true,
      icon: Icons.logout_rounded,
    );

    if (!confirmed || !mounted) return;
    context.read<AdminProvider>().reset();
    context.read<FeedbackProvider>().reset();
    await context.read<AuthProvider>().logout();
    if (!mounted) return;
    showAppSnackBar(
      context,
      message: 'Signed out successfully.',
      type: AppSnackBarType.info,
    );
  }

  void _openVerificationDetail(String id) {
    Navigator.of(context).pushNamed('/admin/verifications/$id');
  }

  void _jumpToVerifications({String status = 'pending'}) {
    setState(() => _currentIndex = 1);
    context.read<AdminProvider>().loadVerifications(status: status);
  }

  void _jumpToComplaints({String status = 'open'}) {
    setState(() => _currentIndex = 2);
    context.read<FeedbackProvider>().loadAdminComplaints(status: status);
  }

  Future<void> _handleComplaintDecision(
    ComplaintModel complaint,
    ComplaintStatusType decision,
  ) async {
    final isResolve = decision == ComplaintStatusType.resolved;

    final remark = await showAppBottomSheet<String>(
      context,
      title: isResolve ? 'Resolve Complaint' : 'Dismiss Complaint',
      subtitle:
          'Complaint by ${complaint.customerName} against ${complaint.workerName}',
      child: _ComplaintRemarkForm(isResolve: isResolve),
    );

    if (remark == null || !mounted) return;

    final semantic = context.semanticColors;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        icon: Container(
          width: 52,
          height: 52,
          decoration: BoxDecoration(
            color: isResolve ? semantic.tealSurface : semantic.errorSurface,
            shape: BoxShape.circle,
          ),
          child: Icon(
            isResolve
                ? Icons.check_circle_outline_rounded
                : Icons.warning_amber_rounded,
            color: isResolve
                ? Theme.of(context).colorScheme.primary
                : semantic.error,
            size: 28,
          ),
        ),
        title: Text(isResolve ? 'Confirm Resolution' : 'Confirm Dismissal'),
        content: Text(
          isResolve
              ? 'Mark this complaint as Resolved? The customer will see your resolution remark.'
              : 'Dismiss this complaint? The customer will see your explanation remark.',
          textAlign: TextAlign.center,
        ),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          OutlinedButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: isResolve
                  ? Theme.of(context).colorScheme.primary
                  : semantic.error,
              foregroundColor: Colors.white,
            ),
            child: Text(isResolve ? 'Resolve' : 'Dismiss'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    final feedbackProvider = context.read<FeedbackProvider>();
    final ok = await feedbackProvider.resolveAdminComplaint(
      complaintId: complaint.id,
      status: decision,
      adminRemark: remark,
    );

    if (!mounted) return;
    if (ok) {
      context.read<AdminProvider>().loadDashboard(force: true);
      showAppSnackBar(
        context,
        message: 'Complaint marked as ${decision.label}.',
        type: isResolve ? AppSnackBarType.success : AppSnackBarType.warning,
      );
    } else if (feedbackProvider.actionError != null) {
      showAppSnackBar(
        context,
        message: feedbackProvider.actionError!,
        type: AppSnackBarType.error,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final themeProvider = context.watch<ThemeProvider>();
    final adminProvider = context.watch<AdminProvider>();
    final feedbackProvider = context.watch<FeedbackProvider>();
    final pendingCount = adminProvider.stats?.pendingVerifications ?? 0;
    final openComplaints = adminProvider.stats?.openComplaints ?? 0;
    final openFlags = adminProvider.overview?.openFlagsCount ?? 0;
    final width = MediaQuery.sizeOf(context).width;
    final isWide = width >= 900;
    final isExtended = width >= 1140;

    final titles = [
      'Admin Dashboard',
      'Worker Verifications',
      'Complaints',
      'Bookings',
      'Reviews & Flags',
    ];

    void onSelectTab(int index) {
      setState(() => _currentIndex = index);
      if (index == 0) {
        adminProvider.loadDashboard(force: true);
      } else if (index == 1) {
        adminProvider.loadVerifications();
        adminProvider.loadWorkers();
      } else if (index == 2) {
        feedbackProvider.loadAdminComplaints();
      } else if (index == 3) {
        adminProvider.loadBookings();
      } else if (index == 4) {
        adminProvider.loadFlags();
      }
    }

    final bodyContent = switch (_currentIndex) {
      0 => _buildDashboardTab(context, adminProvider, isWide: isWide),
      1 => _buildVerificationsTab(context, adminProvider),
      2 => _buildComplaintsTab(context, feedbackProvider),
      3 => const AdminBookingsTab(),
      _ => const AdminFlagsTab(),
    };

    return Scaffold(
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!isWide) ...[
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.primary,
                  borderRadius: BorderRadius.circular(9),
                ),
                child: const Icon(
                  Icons.admin_panel_settings_rounded,
                  color: Colors.white,
                  size: 17,
                ),
              ),
              const SizedBox(width: 10),
            ],
            Flexible(
              child: Text(
                titles[_currentIndex],
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        actions: [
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
      body: isWide
          ? Row(
              children: [
                NavigationRail(
                  backgroundColor: AppColors.primaryDeeper,
                  selectedIndex: _currentIndex,
                  onDestinationSelected: onSelectTab,
                  extended: isExtended,
                  minExtendedWidth: 230,
                  selectedIconTheme:
                      const IconThemeData(color: AppColors.accent),
                  unselectedIconTheme:
                      const IconThemeData(color: Colors.white70),
                  selectedLabelTextStyle: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 13.5,
                  ),
                  unselectedLabelTextStyle: const TextStyle(
                    color: Colors.white70,
                    fontWeight: FontWeight.w500,
                    fontSize: 13.5,
                  ),
                  indicatorColor: AppColors.primary,
                  leading: Padding(
                    padding: EdgeInsets.fromLTRB(
                      isExtended ? 14 : 8,
                      16,
                      isExtended ? 14 : 8,
                      20,
                    ),
                    child: isExtended
                        ? Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const AuthBrandMark(
                                size: 38,
                                onDarkBackground: true,
                              ),
                              const SizedBox(width: 10),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Text(
                                    AppConstants.appName,
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w800,
                                      fontSize: 16,
                                    ),
                                  ),
                                  Text(
                                    'Admin Console',
                                    style: TextStyle(
                                      color:
                                          Colors.white.withValues(alpha: 0.7),
                                      fontSize: 11,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          )
                        : Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              color: AppColors.primary,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.16),
                              ),
                            ),
                            child: const Icon(
                              Icons.home_repair_service_rounded,
                              color: AppColors.accent,
                              size: 22,
                            ),
                          ),
                  ),
                  destinations: [
                    const NavigationRailDestination(
                      icon: Icon(Icons.dashboard_outlined),
                      selectedIcon: Icon(Icons.dashboard_rounded),
                      label: Text('Dashboard'),
                    ),
                    NavigationRailDestination(
                      icon: Badge(
                        isLabelVisible: pendingCount > 0,
                        backgroundColor: AppColors.accent,
                        textColor: AppColors.primaryDeeper,
                        label: Text('$pendingCount'),
                        child: const Icon(Icons.fact_check_outlined),
                      ),
                      selectedIcon: const Icon(Icons.fact_check_rounded),
                      label: const Text('Verifications'),
                    ),
                    NavigationRailDestination(
                      icon: Badge(
                        isLabelVisible: openComplaints > 0,
                        backgroundColor: AppColors.error,
                        label: Text('$openComplaints'),
                        child: const Icon(Icons.report_gmailerrorred_outlined),
                      ),
                      selectedIcon: const Icon(Icons.report_rounded),
                      label: const Text('Complaints'),
                    ),
                    const NavigationRailDestination(
                      icon: Icon(Icons.calendar_month_outlined),
                      selectedIcon: Icon(Icons.calendar_month_rounded),
                      label: Text('Bookings'),
                    ),
                    NavigationRailDestination(
                      icon: Badge(
                        isLabelVisible: openFlags > 0,
                        backgroundColor: AppColors.error,
                        label: Text('$openFlags'),
                        child: const Icon(Icons.flag_outlined),
                      ),
                      selectedIcon: const Icon(Icons.flag_rounded),
                      label: const Text('Flags'),
                    ),
                  ],
                ),
                Expanded(child: bodyContent),
              ],
            )
          : bodyContent,
      bottomNavigationBar: isWide
          ? null
          : NavigationBar(
              selectedIndex: _currentIndex,
              onDestinationSelected: onSelectTab,
              destinations: [
                const NavigationDestination(
                  icon: Icon(Icons.dashboard_outlined),
                  selectedIcon: Icon(Icons.dashboard_rounded),
                  label: 'Dashboard',
                ),
                NavigationDestination(
                  icon: Badge(
                    isLabelVisible: pendingCount > 0,
                    label: Text('$pendingCount'),
                    child: const Icon(Icons.fact_check_outlined),
                  ),
                  selectedIcon: Badge(
                    isLabelVisible: pendingCount > 0,
                    label: Text('$pendingCount'),
                    child: const Icon(Icons.fact_check_rounded),
                  ),
                  label: 'Verifications',
                ),
                NavigationDestination(
                  icon: Badge(
                    isLabelVisible: openComplaints > 0,
                    label: Text('$openComplaints'),
                    child: const Icon(Icons.report_gmailerrorred_outlined),
                  ),
                  selectedIcon: Badge(
                    isLabelVisible: openComplaints > 0,
                    label: Text('$openComplaints'),
                    child: const Icon(Icons.report_rounded),
                  ),
                  label: 'Complaints',
                ),
                const NavigationDestination(
                  icon: Icon(Icons.calendar_month_outlined),
                  selectedIcon: Icon(Icons.calendar_month_rounded),
                  label: 'Bookings',
                ),
                NavigationDestination(
                  icon: Badge(
                    isLabelVisible: openFlags > 0,
                    label: Text('$openFlags'),
                    child: const Icon(Icons.flag_outlined),
                  ),
                  selectedIcon: Badge(
                    isLabelVisible: openFlags > 0,
                    label: Text('$openFlags'),
                    child: const Icon(Icons.flag_rounded),
                  ),
                  label: 'Flags',
                ),
              ],
            ),
    );
  }

  Widget _buildDashboardTab(
    BuildContext context,
    AdminProvider adminProvider, {
    required bool isWide,
  }) {
    final semantic = context.semanticColors;
    final colors = Theme.of(context).colorScheme;
    final stats = adminProvider.stats;

    if (stats == null) {
      if (adminProvider.dashboardError != null) {
        return ErrorState(
          title: adminProvider.isForbidden
              ? 'Admin Access Required'
              : 'Failed to Load Dashboard',
          isOffline: adminProvider.isOffline,
          message: adminProvider.dashboardError!,
          onRetry: () => adminProvider.loadDashboard(force: true),
        );
      }
      return ListView(
        padding: const EdgeInsets.all(AppSpacing.screenPadding),
        children: [
          Row(
            children: [
              Expanded(child: ShimmerLoader.box(height: 124)),
              const SizedBox(width: AppSpacing.sm),
              Expanded(child: ShimmerLoader.box(height: 124)),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              Expanded(child: ShimmerLoader.box(height: 124)),
              const SizedBox(width: AppSpacing.sm),
              Expanded(child: ShimmerLoader.box(height: 124)),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          ShimmerLoader.box(height: 180),
        ],
      );
    }

    final data = stats;

    final totalUsersCard = AdminStatCard(
      label: 'Total Users',
      value: data.totalUsers,
      subtitle: '${data.totalCustomers} customers',
      icon: Icons.people_outline_rounded,
      accentColor: colors.primary,
    );
    final workersCard = AdminStatCard(
      label: 'Workers',
      value: data.totalWorkers,
      subtitle: '${data.verifiedWorkers} verified',
      icon: Icons.engineering_outlined,
      accentColor: semantic.success,
      onTap: () => _jumpToVerifications(status: 'approved'),
    );
    final pendingCard = AdminStatCard(
      label: 'Pending Reviews',
      value: data.pendingVerifications,
      subtitle: data.pendingVerifications > 0 ? 'Needs action' : 'All caught up',
      icon: Icons.pending_actions_rounded,
      accentColor: AppColors.accent,
      highlighted: data.pendingVerifications > 0,
      onTap: () => _jumpToVerifications(status: 'pending'),
    );
    final bookingsCard = AdminStatCard(
      label: 'Bookings',
      value: data.totalBookings,
      subtitle: 'All statuses',
      icon: Icons.calendar_month_outlined,
      accentColor: semantic.info,
      onTap: () => setState(() => _currentIndex = 3),
    );

    return RefreshIndicator(
      onRefresh: () => adminProvider.loadDashboard(force: true),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.all(isWide ? AppSpacing.lg : AppSpacing.screenPadding),
        children: [
          const SectionHeader(
            title: 'Platform Overview',
            subtitle: 'Live metrics across Islamabad & Rawalpindi',
          ),
          const SizedBox(height: AppSpacing.sm),
          if (isWide)
            Row(
              children: [
                Expanded(child: totalUsersCard),
                const SizedBox(width: AppSpacing.sm),
                Expanded(child: workersCard),
                const SizedBox(width: AppSpacing.sm),
                Expanded(child: pendingCard),
                const SizedBox(width: AppSpacing.sm),
                Expanded(child: bookingsCard),
              ],
            )
          else ...[
            Row(
              children: [
                Expanded(child: totalUsersCard),
                const SizedBox(width: AppSpacing.sm),
                Expanded(child: workersCard),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                Expanded(child: pendingCard),
                const SizedBox(width: AppSpacing.sm),
                Expanded(child: bookingsCard),
              ],
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          // A1 — Live Worker Status + Donut + Weekly Trade CustomPainter Chart
          if (adminProvider.overview != null) ...[
            _A1OverviewAnalyticsSection(
              overview: adminProvider.overview!,
              isWide: isWide,
            ),
            const SizedBox(height: AppSpacing.md),
          ],
          // Bookings by Category Bar Chart
          _BookingsByCategoryChartCard(
            bookingsByCategory: data.bookingsByCategory,
          ),
          const SizedBox(height: AppSpacing.sm),
          AdminStatCard(
            label: 'Open Complaints',
            value: data.openComplaints,
            subtitle: data.openComplaints > 0
                ? 'Tap to review and resolve'
                : 'No open complaints',
            icon: Icons.report_problem_outlined,
            accentColor: semantic.error,
            highlighted: data.openComplaints > 0,
            onTap: () => _jumpToComplaints(status: 'open'),
          ),
          const SizedBox(height: AppSpacing.lg),
          SectionHeader(
            title: 'Recent Activity',
            subtitle: 'Latest verification requests & platform events',
            actionLabel: 'Review all',
            onAction: () => _jumpToVerifications(status: 'all'),
          ),
          const SizedBox(height: AppSpacing.sm),
          if (data.recentActivity.isEmpty)
            const AppCard(
              child: EmptyState(
                icon: Icons.history_rounded,
                title: 'No recent activity',
                subtitle:
                    'Verification requests, bookings, and complaints will appear here.',
              ),
            )
          else
            AppCard(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
              child: Column(
                children: List.generate(data.recentActivity.length, (index) {
                  final activity = data.recentActivity[index];
                  return Column(
                    children: [
                      _ActivityRow(
                        activity: activity,
                        onTap: activity.type == 'verification'
                            ? () =>
                                _openVerificationDetail(activity.referenceId)
                            : activity.type == 'complaint'
                                ? () => _jumpToComplaints(status: 'all')
                                : null,
                      ),
                      if (index < data.recentActivity.length - 1)
                        Divider(color: semantic.border, height: 1),
                    ],
                  );
                }),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildVerificationsTab(
    BuildContext context,
    AdminProvider adminProvider,
  ) {
    final colors = Theme.of(context).colorScheme;
    final semantic = context.semanticColors;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screenPadding,
            AppSpacing.sm,
            AppSpacing.screenPadding,
            6,
          ),
          child: Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: semantic.surfaceSubtle,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: semantic.border),
            ),
            child: Row(
              children: [
                Expanded(
                  child: _SegmentButton(
                    label: 'Queue',
                    selected: !_showWorkersDirectory,
                    onTap: () => setState(() => _showWorkersDirectory = false),
                  ),
                ),
                Expanded(
                  child: _SegmentButton(
                    label: 'All Workers',
                    selected: _showWorkersDirectory,
                    onTap: () {
                      setState(() => _showWorkersDirectory = true);
                      adminProvider.loadWorkers();
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
        if (_showWorkersDirectory)
          Expanded(
            child: RefreshIndicator(
              onRefresh: () => adminProvider.loadWorkers(),
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(AppSpacing.screenPadding),
                children: [
                  AdminWorkersDirectorySection(
                    onReviewVerification: _openVerificationDetail,
                  ),
                ],
              ),
            ),
          )
        else ...[
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.screenPadding,
              AppSpacing.xs,
              AppSpacing.screenPadding,
              AppSpacing.sm,
            ),
            child: Row(
              children: _verificationFilters.map((entry) {
                final selected = adminProvider.selectedFilter == entry.$1;
                return Padding(
                  padding: const EdgeInsets.only(right: AppSpacing.xs),
                  child: ChoiceChip(
                    label: Text(entry.$2),
                    selected: selected,
                    selectedColor: colors.primary,
                    labelStyle:
                        Theme.of(context).textTheme.labelMedium?.copyWith(
                              color: selected
                                  ? colors.onPrimary
                                  : semantic.textPrimary,
                              fontWeight: FontWeight.w700,
                            ),
                    side: BorderSide(
                      color: selected ? colors.primary : semantic.border,
                    ),
                    onSelected: (_) =>
                        adminProvider.loadVerifications(status: entry.$1),
                  ),
                );
              }).toList(),
            ),
          ),
          Expanded(
            child: _buildVerificationsBody(context, adminProvider),
          ),
        ],
      ],
    );
  }

  Widget _buildVerificationsBody(
    BuildContext context,
    AdminProvider adminProvider,
  ) {
    if (adminProvider.isLoadingVerifications) {
      return ListView(
        padding: const EdgeInsets.all(AppSpacing.screenPadding),
        children: [
          ShimmerLoader.workerCard(),
          const SizedBox(height: AppSpacing.sm),
          ShimmerLoader.workerCard(),
        ],
      );
    }

    if (adminProvider.verificationsError != null) {
      return ErrorState(
        title: adminProvider.isForbidden
            ? 'Admin Access Required'
            : 'Could Not Load Verifications',
        isOffline: adminProvider.isOffline,
        message: adminProvider.verificationsError!,
        onRetry: () => adminProvider.loadVerifications(),
      );
    }

    if (adminProvider.verifications.isEmpty) {
      return RefreshIndicator(
        onRefresh: () => adminProvider.loadVerifications(),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(AppSpacing.screenPadding),
          children: [
            AppCard(
              child: EmptyState(
                icon: Icons.verified_user_outlined,
                title: 'No ${adminProvider.selectedFilter} verifications',
                subtitle:
                    'Worker verification requests matching this filter will appear here.',
              ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () => adminProvider.loadVerifications(),
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.screenPadding,
          AppSpacing.xs,
          AppSpacing.screenPadding,
          AppSpacing.xl,
        ),
        itemCount: adminProvider.verifications.length,
        separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
        itemBuilder: (context, index) {
          final item = adminProvider.verifications[index];
          return VerificationListTile(
            item: item,
            onTap: () => _openVerificationDetail(item.id),
          );
        },
      ),
    );
  }

  Widget _buildComplaintsTab(
    BuildContext context,
    FeedbackProvider feedbackProvider,
  ) {
    final colors = Theme.of(context).colorScheme;
    final semantic = context.semanticColors;

    return Column(
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screenPadding,
            AppSpacing.sm,
            AppSpacing.screenPadding,
            AppSpacing.sm,
          ),
          child: Row(
            children: _complaintFilters.map((entry) {
              final selected = feedbackProvider.adminComplaintFilter == entry.$1;
              return Padding(
                padding: const EdgeInsets.only(right: AppSpacing.xs),
                child: ChoiceChip(
                  label: Text(entry.$2),
                  selected: selected,
                  selectedColor: colors.primary,
                  labelStyle: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: selected
                            ? colors.onPrimary
                            : semantic.textPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                  side: BorderSide(
                    color: selected ? colors.primary : semantic.border,
                  ),
                  onSelected: (_) =>
                      feedbackProvider.loadAdminComplaints(status: entry.$1),
                ),
              );
            }).toList(),
          ),
        ),
        Expanded(
          child: feedbackProvider.isLoadingAdminComplaints
              ? ListView(
                  padding: const EdgeInsets.all(AppSpacing.screenPadding),
                  children: [
                    ShimmerLoader.workerCard(),
                    const SizedBox(height: AppSpacing.sm),
                    ShimmerLoader.workerCard(),
                  ],
                )
              : feedbackProvider.adminComplaintsError != null
                  ? ErrorState(
                      title: feedbackProvider.isForbidden
                          ? 'Admin Access Required'
                          : 'Could Not Load Complaints',
                      isOffline: feedbackProvider.isOffline,
                      message: feedbackProvider.adminComplaintsError!,
                      onRetry: feedbackProvider.loadAdminComplaints,
                    )
                  : RefreshIndicator(
                      onRefresh: feedbackProvider.loadAdminComplaints,
                      child: feedbackProvider.adminComplaints.isEmpty
                          ? ListView(
                              physics: const AlwaysScrollableScrollPhysics(),
                              padding: const EdgeInsets.all(
                                AppSpacing.screenPadding,
                              ),
                              children: [
                                AppCard(
                                  child: EmptyState(
                                    icon: Icons.support_agent_rounded,
                                    title:
                                        'No ${feedbackProvider.adminComplaintFilter} complaints',
                                    subtitle:
                                        'Customer complaints matching this filter will appear here.',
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
                              itemCount:
                                  feedbackProvider.adminComplaints.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(height: AppSpacing.sm),
                              itemBuilder: (context, index) {
                                final item =
                                    feedbackProvider.adminComplaints[index];
                                return ComplaintCard(
                                  complaint: item,
                                  isAdminView: true,
                                  isResolving:
                                      feedbackProvider.resolvingComplaintId ==
                                          item.id,
                                  onResolve: () => _handleComplaintDecision(
                                    item,
                                    ComplaintStatusType.resolved,
                                  ),
                                  onDismiss: () => _handleComplaintDecision(
                                    item,
                                    ComplaintStatusType.dismissed,
                                  ),
                                );
                              },
                            ),
                    ),
        ),
      ],
    );
  }
}

class _SegmentButton extends StatelessWidget {
  const _SegmentButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final sem = context.semanticColors;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 9),
        decoration: BoxDecoration(
          color: selected ? colors.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: theme.textTheme.labelLarge?.copyWith(
            color: selected ? Colors.white : sem.textSecondary,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class _ComplaintRemarkForm extends StatefulWidget {
  const _ComplaintRemarkForm({required this.isResolve});

  final bool isResolve;

  @override
  State<_ComplaintRemarkForm> createState() => _ComplaintRemarkFormState();
}

class _ComplaintRemarkFormState extends State<_ComplaintRemarkForm> {
  final _formKey = GlobalKey<FormState>();
  final _remarkController = TextEditingController();

  @override
  void dispose() {
    _remarkController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppTextField(
            label: 'Admin Resolution Remark',
            hint: widget.isResolve
                ? 'e.g. Spoke with worker and issued formal warning.'
                : 'e.g. Reviewed booking records; no violation found.',
            controller: _remarkController,
            maxLines: 3,
            validator: (v) {
              if (v == null || v.trim().length < 5) {
                return 'Please enter at least 5 characters';
              }
              return null;
            },
          ),
          const SizedBox(height: AppSpacing.lg),
          AppButton(
            label: widget.isResolve
                ? 'Continue to Resolve'
                : 'Continue to Dismiss',
            icon: widget.isResolve
                ? Icons.check_circle_outline_rounded
                : Icons.cancel_outlined,
            variant: widget.isResolve
                ? AppButtonVariant.primary
                : AppButtonVariant.danger,
            onPressed: () {
              if (!_formKey.currentState!.validate()) return;
              Navigator.of(context).pop(_remarkController.text.trim());
            },
          ),
        ],
      ),
    );
  }
}

class _ActivityRow extends StatelessWidget {
  const _ActivityRow({
    required this.activity,
    this.onTap,
  });

  final AdminActivityItem activity;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = context.semanticColors;

    final IconData icon = switch (activity.type) {
      'booking' => Icons.calendar_today_outlined,
      'complaint' => Icons.report_outlined,
      _ => Icons.verified_user_outlined,
    };

    final Color color = switch (activity.status) {
      'approved' || 'completed' || 'resolved' => semantic.success,
      'rejected' || 'declined' || 'dismissed' => semantic.error,
      'pending' || 'open' => AppColors.accent,
      _ => semantic.info,
    };

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm + 2,
        ),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(11),
              ),
              child: Icon(icon, size: 18, color: color),
            ),
            const SizedBox(width: AppSpacing.sm + 2),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    activity.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelLarge,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    activity.subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            Text(
              DateFormat('dd MMM').format(activity.createdAt.toLocal()),
              style: theme.textTheme.labelSmall?.copyWith(
                color: semantic.textMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Bookings by Category bar chart drawn purely with Flutter widgets.
class _BookingsByCategoryChartCard extends StatelessWidget {
  const _BookingsByCategoryChartCard({required this.bookingsByCategory});

  final Map<String, int> bookingsByCategory;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = context.semanticColors;

    final entries = ServiceCategory.values.map((cat) {
      return (cat, bookingsByCategory[cat.apiValue] ?? 0);
    }).toList();

    final maxVal = entries.fold<int>(
      1,
      (prev, e) => e.$2 > prev ? e.$2 : prev,
    );

    const barColors = {
      ServiceCategory.electrician: AppColors.primary,
      ServiceCategory.plumber: Color(0xFF0284C7),
      ServiceCategory.ac: Color(0xFF0891B2),
      ServiceCategory.carpenter: AppColors.accent,
      ServiceCategory.mechanic: AppColors.slate600,
      ServiceCategory.painter: Color(0xFF7C3AED),
    };

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Bookings by Trade',
                  style: theme.textTheme.titleMedium,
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
                  'By category',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          SizedBox(
            height: 126,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: entries.map((entry) {
                final cat = entry.$1;
                final count = entry.$2;
                final heightFactor = count == 0
                    ? 0.08
                    : (count / maxVal).clamp(0.18, 1.0);
                final color = barColors[cat] ?? AppColors.primary;

                return Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Text(
                        '$count',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: semantic.textPrimary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 350),
                        width: 24,
                        height: 74 * heightFactor,
                        decoration: BoxDecoration(
                          color: color,
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(8),
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        cat.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelSmall,
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }
}

class _A1OverviewAnalyticsSection extends StatelessWidget {
  const _A1OverviewAnalyticsSection({
    required this.overview,
    required this.isWide,
  });

  final AdminOverviewModel overview;
  final bool isWide;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final sem = context.semanticColors;
    final total = overview.totalWorkers.clamp(1, 999999);

    final weeklyCard = AppCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Bookings this week',
                  style: theme.textTheme.titleMedium,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: sem.tealSurface,
                  borderRadius: AppSpacing.borderRadiusPill,
                ),
                child: Text(
                  'By trade',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colors.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          WeeklyTradeChart(points: overview.weeklyByTrade),
        ],
      ),
    );

    final workerStatusCard = AppCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Live Worker Status',
                  style: theme.textTheme.titleMedium,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: sem.successSurface,
                  borderRadius: AppSpacing.borderRadiusPill,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: sem.success,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'Live',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: sem.success,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              SizedBox(
                width: 82,
                height: 82,
                child: CustomPaint(
                  painter: _WorkerStatusDonutPainter(
                    free: overview.freeWorkers,
                    busy: overview.busyWorkers,
                    offline: overview.offlineWorkers,
                    emptyColor: sem.border,
                  ),
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '${overview.totalWorkers}',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          'Total',
                          style: theme.textTheme.labelSmall?.copyWith(
                            fontSize: 10,
                            color: sem.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  children: [
                    _StatusBarRow(
                      label: 'Free',
                      count: overview.freeWorkers,
                      ratio: overview.freeWorkers / total,
                      color: AppColors.primary,
                    ),
                    const SizedBox(height: 8),
                    _StatusBarRow(
                      label: 'Busy (on a job)',
                      count: overview.busyWorkers,
                      ratio: overview.busyWorkers / total,
                      color: AppColors.accent,
                    ),
                    const SizedBox(height: 8),
                    _StatusBarRow(
                      label: 'Offline / Unverified',
                      count: overview.offlineWorkers,
                      ratio: overview.offlineWorkers / total,
                      color: AppColors.slate400,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              color: overview.doubleBookingCount == 0
                  ? sem.tealSurface
                  : sem.errorSurface,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Icon(
                  overview.doubleBookingCount == 0
                      ? Icons.check_circle_outline_rounded
                      : Icons.warning_amber_rounded,
                  size: 18,
                  color: overview.doubleBookingCount == 0
                      ? colors.primary
                      : sem.error,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    overview.doubleBookingCount == 0
                        ? '0 double-bookings — every worker has at most 1 active job'
                        : '${overview.doubleBookingCount} double-booking alerts detected!',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: overview.doubleBookingCount == 0
                          ? sem.textPrimary
                          : sem.error,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );

    if (isWide) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(flex: 6, child: weeklyCard),
          const SizedBox(width: AppSpacing.md),
          Expanded(flex: 4, child: workerStatusCard),
        ],
      );
    }

    return Column(
      children: [
        weeklyCard,
        const SizedBox(height: AppSpacing.sm),
        workerStatusCard,
      ],
    );
  }
}

class _WorkerStatusDonutPainter extends CustomPainter {
  _WorkerStatusDonutPainter({
    required this.free,
    required this.busy,
    required this.offline,
    required this.emptyColor,
  });

  final int free;
  final int busy;
  final int offline;
  final Color emptyColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) / 2) - 7;
    final rect = Rect.fromCircle(center: center, radius: radius);
    const stroke = 11.0;

    final total = free + busy + offline;
    if (total <= 0) {
      canvas.drawCircle(
        center,
        radius,
        Paint()
          ..color = emptyColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke,
      );
      return;
    }

    final segments = [
      (free, AppColors.primary),
      (busy, AppColors.accent),
      (offline, AppColors.slate400),
    ];

    double startAngle = -math.pi / 2;
    for (final seg in segments) {
      if (seg.$1 <= 0) continue;
      final sweep = (seg.$1 / total) * math.pi * 2;
      final paint = Paint()
        ..color = seg.$2
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.butt;
      canvas.drawArc(rect, startAngle, sweep - 0.04, false, paint);
      startAngle += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _WorkerStatusDonutPainter oldDelegate) =>
      oldDelegate.free != free ||
      oldDelegate.busy != busy ||
      oldDelegate.offline != offline;
}

class _StatusBarRow extends StatelessWidget {
  const _StatusBarRow({
    required this.label,
    required this.count,
    required this.ratio,
    required this.color,
  });

  final String label;
  final int count;
  final double ratio;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final sem = context.semanticColors;
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall,
              ),
            ),
            Text(
              '$count',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: AppSpacing.borderRadiusPill,
          child: LinearProgressIndicator(
            value: ratio.clamp(0.0, 1.0),
            minHeight: 7,
            backgroundColor: sem.surfaceSubtle,
            valueColor: AlwaysStoppedAnimation<Color>(color),
          ),
        ),
      ],
    );
  }
}
