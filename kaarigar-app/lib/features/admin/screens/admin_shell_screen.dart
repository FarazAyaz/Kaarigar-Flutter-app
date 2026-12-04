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
import '../../feedback/models/complaint_model.dart';
import '../../feedback/providers/feedback_provider.dart';
import '../../feedback/widgets/complaint_card.dart';
import '../models/admin_stats_model.dart';
import '../providers/admin_provider.dart';
import '../widgets/admin_stat_card.dart';
import '../widgets/verification_list_tile.dart';

class AdminShellScreen extends StatefulWidget {
  const AdminShellScreen({super.key});

  @override
  State<AdminShellScreen> createState() => _AdminShellScreenState();
}

class _AdminShellScreenState extends State<AdminShellScreen> {
  int _currentIndex = 0;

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
    final confirmed = await showAppBottomSheet<bool>(
      context,
      title: 'Sign out of Admin Portal?',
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
      subtitle: 'Complaint by ${complaint.customerName} against ${complaint.workerName}',
      child: _ComplaintRemarkForm(isResolve: isResolve),
    );

    if (remark == null || !mounted) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isResolve ? 'Confirm Resolution' : 'Confirm Dismissal'),
        content: Text(
          isResolve
              ? 'Mark this complaint as Resolved? The customer will see your resolution remark.'
              : 'Dismiss this complaint? The customer will see your explanation remark.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: isResolve
                  ? Theme.of(context).colorScheme.primary
                  : context.semanticColors.error,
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

    final titles = [
      'Admin Dashboard',
      'Worker Verifications',
      'Complaints',
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text(titles[_currentIndex]),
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
      body: switch (_currentIndex) {
        0 => _buildDashboardTab(context, adminProvider),
        1 => _buildVerificationsTab(context, adminProvider),
        _ => _buildComplaintsTab(context, feedbackProvider),
      },
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: (index) {
          setState(() => _currentIndex = index);
          if (index == 0) {
            adminProvider.loadDashboard(force: true);
          } else if (index == 1) {
            adminProvider.loadVerifications();
          } else if (index == 2) {
            feedbackProvider.loadAdminComplaints();
          }
        },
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
        ],
      ),
    );
  }

  Widget _buildDashboardTab(BuildContext context, AdminProvider adminProvider) {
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
              Expanded(child: ShimmerLoader.box(height: 120)),
              const SizedBox(width: AppSpacing.sm),
              Expanded(child: ShimmerLoader.box(height: 120)),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              Expanded(child: ShimmerLoader.box(height: 120)),
              const SizedBox(width: AppSpacing.sm),
              Expanded(child: ShimmerLoader.box(height: 120)),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          ShimmerLoader.box(height: 180),
        ],
      );
    }

    final data = stats;
    return RefreshIndicator(
      onRefresh: () => adminProvider.loadDashboard(force: true),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(AppSpacing.screenPadding),
        children: [
          const SectionHeader(
            title: 'Platform Overview',
            subtitle: 'Live counts across Islamabad & Rawalpindi',
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              Expanded(
                child: AdminStatCard(
                  label: 'Total Users',
                  value: data.totalUsers,
                  subtitle: '${data.totalCustomers} customers',
                  icon: Icons.people_outline_rounded,
                  accentColor: colors.primary,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: AdminStatCard(
                  label: 'Workers',
                  value: data.totalWorkers,
                  subtitle: '${data.verifiedWorkers} verified',
                  icon: Icons.engineering_outlined,
                  accentColor: semantic.success,
                  onTap: () => _jumpToVerifications(status: 'approved'),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              Expanded(
                child: AdminStatCard(
                  label: 'Pending Reviews',
                  value: data.pendingVerifications,
                  subtitle: data.pendingVerifications > 0
                      ? 'Needs action'
                      : 'All caught up',
                  icon: Icons.pending_actions_rounded,
                  accentColor: AppColors.accent,
                  highlighted: data.pendingVerifications > 0,
                  onTap: () => _jumpToVerifications(status: 'pending'),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: AdminStatCard(
                  label: 'Bookings',
                  value: data.totalBookings,
                  subtitle: 'All statuses',
                  icon: Icons.calendar_month_outlined,
                  accentColor: semantic.info,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          // A1-style Bookings by Category Bar Chart (pure Flutter widgets, live DB data)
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
                  labelStyle: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: selected
                            ? colors.onPrimary
                            : semantic.textPrimary,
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
            AppSpacing.xs,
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
            label: widget.isResolve ? 'Continue to Resolve' : 'Continue to Dismiss',
            icon: widget.isResolve
                ? Icons.check_circle_outline_rounded
                : Icons.cancel_outlined,
            variant: widget.isResolve
                ? AppButtonVariant.primary
                : AppButtonVariant.outline,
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
      'pending' || 'open' => semantic.warning,
      _ => semantic.info,
    };

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm,
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: AppSpacing.borderRadiusSm,
              ),
              child: Icon(icon, size: 18, color: color),
            ),
            const SizedBox(width: AppSpacing.sm),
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

/// A1-style Bookings by Category bar chart drawn purely with Flutter widgets.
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
      ServiceCategory.plumber: AppColors.accent,
      ServiceCategory.carpenter: AppColors.carpenterFg,
      ServiceCategory.painter: AppColors.info,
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
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                decoration: BoxDecoration(
                  color: semantic.creamCard,
                  borderRadius: AppSpacing.borderRadiusPill,
                  border: Border.all(color: semantic.border),
                ),
                child: Text(
                  'By category',
                  style: theme.textTheme.labelSmall,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          SizedBox(
            height: 120,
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
                        width: 28,
                        height: 70 * heightFactor,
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
