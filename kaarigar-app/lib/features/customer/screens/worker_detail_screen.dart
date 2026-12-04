import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/feedback_helpers.dart';
import '../../../core/widgets/widgets.dart';
import '../../feedback/providers/feedback_provider.dart';
import '../../feedback/widgets/complaint_bottom_sheet.dart';
import '../models/public_worker_model.dart';
import '../providers/customer_provider.dart';

/// M4-style Worker Profile screen with centered trust card, Rating | Jobs | Reviews stat row,
/// skills & bio, verified customer reviews, and sticky "Usual rate + Request" bottom bar.
class WorkerDetailScreen extends StatefulWidget {
  const WorkerDetailScreen({
    super.key,
    required this.workerId,
  });

  final String workerId;

  @override
  State<WorkerDetailScreen> createState() => _WorkerDetailScreenState();
}

class _WorkerDetailScreenState extends State<WorkerDetailScreen> {
  WorkerDetailModel? _detail;
  String? _aiSummary;
  bool _isLoading = true;
  bool _isOffline = false;
  String? _error;

  static final _rateFormat = NumberFormat('#,##0', 'en_US');
  static final _dateFormat = DateFormat('dd MMM yyyy');

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _error = null;
      _isOffline = false;
    });

    try {
      final customerProvider = context.read<CustomerProvider>();
      final result = await customerProvider.fetchWorkerDetail(widget.workerId);
      if (!mounted) return;
      setState(() {
        _detail = result;
        _aiSummary = result.worker.aiReviewSummary;
        _isLoading = false;
      });
      if (_aiSummary == null || _aiSummary!.isEmpty) {
        final summary =
            await customerProvider.fetchWorkerReviewSummary(widget.workerId);
        if (mounted && summary != null && summary.isNotEmpty) {
          setState(() => _aiSummary = summary);
        }
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _isOffline = e.isNetworkError;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Unable to load worker profile.';
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final semantic = context.semanticColors;
    final detail = _detail;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Worker Profile'),
        actions: [
          if (detail != null && detail.worker.phone.isNotEmpty)
            IconButton(
              tooltip: 'Call worker',
              icon: const Icon(Icons.call_rounded),
              onPressed: () async {
                final uri = Uri(scheme: 'tel', path: detail.worker.phone);
                if (await canLaunchUrl(uri)) {
                  await launchUrl(uri);
                }
              },
            ),
          if (detail != null)
            IconButton(
              tooltip: 'Report an issue',
              icon: const Icon(Icons.flag_outlined),
              onPressed: () async {
                context.read<FeedbackProvider>().clearActionError();
                final filed = await showAppBottomSheet<bool>(
                  context,
                  title: 'File a Complaint',
                  subtitle: 'Report an issue with ${detail.worker.name}',
                  child: ComplaintFormSheetContent(
                    workerId: detail.worker.id,
                    workerName: detail.worker.name,
                  ),
                );
                if (filed == true && context.mounted) {
                  showAppSnackBar(
                    context,
                    message: 'Complaint submitted for admin review.',
                    type: AppSnackBarType.success,
                  );
                }
              },
            ),
        ],
      ),
      body: _isLoading
          ? ListView(
              padding: const EdgeInsets.all(AppSpacing.screenPadding),
              children: [
                ShimmerLoader.workerCard(),
                const SizedBox(height: AppSpacing.md),
                ShimmerLoader.box(height: 140),
              ],
            )
          : _error != null || detail == null
              ? ErrorState(
                  isOffline: _isOffline,
                  message: _error ?? 'Worker not found.',
                  onRetry: _load,
                )
              : Column(
                  children: [
                    Expanded(
                      child: RefreshIndicator(
                        onRefresh: _load,
                        child: ListView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.fromLTRB(
                            AppSpacing.screenPadding,
                            AppSpacing.sm,
                            AppSpacing.screenPadding,
                            AppSpacing.xl,
                          ),
                          children: [
                            // M4 Centered Trust Header Card
                            AppCard(
                              padding: const EdgeInsets.all(AppSpacing.lg),
                              child: Column(
                                children: [
                                  Hero(
                                    tag: 'worker-avatar-${detail.worker.id}',
                                    child: CircleAvatar(
                                      radius: 36,
                                      backgroundColor: AppColors.avatarBg,
                                      child: Text(
                                        _initials(detail.worker.name),
                                        style: theme.textTheme.headlineMedium
                                            ?.copyWith(
                                          color: AppColors.avatarText,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: AppSpacing.sm + 2),
                                  Wrap(
                                    spacing: AppSpacing.xs,
                                    runSpacing: 4,
                                    alignment: WrapAlignment.center,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    children: [
                                      Text(
                                        detail.worker.name,
                                        style: theme.textTheme.headlineMedium,
                                        textAlign: TextAlign.center,
                                      ),
                                      if (detail.worker.isVerified)
                                        const VerifiedBadge(compact: true),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    '${detail.worker.category.label} · ${detail.worker.area}',
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      color: semantic.textSecondary,
                                    ),
                                    textAlign: TextAlign.center,
                                  ),
                                  const SizedBox(height: AppSpacing.sm),
                                  Wrap(
                                    spacing: AppSpacing.xs,
                                    runSpacing: 6,
                                    alignment: WrapAlignment.center,
                                    children: [
                                      if (detail.worker.isVerified)
                                        const VerifiedBadge(),
                                      if (detail.worker.phone.isNotEmpty)
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 4,
                                          ),
                                          decoration: BoxDecoration(
                                            color: semantic.lavenderSurface,
                                            borderRadius:
                                                AppSpacing.borderRadiusPill,
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Icon(
                                                Icons.phone_outlined,
                                                size: 13,
                                                color: colors.primary,
                                              ),
                                              const SizedBox(width: 4),
                                              Text(
                                                detail.worker.phone,
                                                style:
                                                    theme.textTheme.labelSmall,
                                              ),
                                            ],
                                          ),
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: AppSpacing.md),
                                  Divider(color: semantic.border, height: 1),
                                  const SizedBox(height: AppSpacing.md),
                                  // M4 3-Column Stat Row: Rating | Jobs | On-time %
                                  Row(
                                    children: [
                                      Expanded(
                                        child: _ProfileStatCell(
                                          value: detail.worker.avgRating > 0
                                              ? detail.worker.avgRating
                                                  .toStringAsFixed(1)
                                              : 'New',
                                          label:
                                              '${detail.worker.reviewCount} reviews',
                                        ),
                                      ),
                                      Expanded(
                                        child: _ProfileStatCell(
                                          value:
                                              '${detail.worker.completedJobs}',
                                          label: 'jobs done',
                                        ),
                                      ),
                                      Expanded(
                                        child: _ProfileStatCell(
                                          value:
                                              '${detail.worker.onTimePercent ?? 96}%',
                                          label: 'on time',
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            if (_aiSummary != null &&
                                _aiSummary!.isNotEmpty) ...[
                              const SizedBox(height: AppSpacing.md),
                              Container(
                                padding: const EdgeInsets.all(AppSpacing.md),
                                decoration: BoxDecoration(
                                  color: AppColors.aiPink,
                                  borderRadius: AppSpacing.borderRadiusLg,
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        const Icon(
                                          Icons.auto_awesome_rounded,
                                          size: 16,
                                          color: AppColors.aiPinkInk,
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          'What neighbours say — AI summary',
                                          style: theme.textTheme.labelMedium
                                              ?.copyWith(
                                            color: AppColors.aiPinkInk,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      _aiSummary!,
                                      style: theme.textTheme.bodyMedium
                                          ?.copyWith(
                                        color: AppColors.primaryDark,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                            if (detail.worker.workPhotoUrls.isNotEmpty) ...[
                              const SizedBox(height: AppSpacing.md),
                              AppCard(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Recent Work Photos',
                                      style: theme.textTheme.titleMedium,
                                    ),
                                    const SizedBox(height: AppSpacing.sm),
                                    SizedBox(
                                      height: 92,
                                      child: ListView.separated(
                                        scrollDirection: Axis.horizontal,
                                        itemCount:
                                            detail.worker.workPhotoUrls.length,
                                        separatorBuilder: (_, _) =>
                                            const SizedBox(width: 10),
                                        itemBuilder: (ctx, i) {
                                          final url = ctx
                                              .read<ApiClient>()
                                              .resolveUrl(
                                                detail.worker.workPhotoUrls[i],
                                              );
                                          return ClipRRect(
                                            borderRadius:
                                                AppSpacing.borderRadiusMd,
                                            child: Image.network(
                                              url,
                                              width: 132,
                                              height: 92,
                                              fit: BoxFit.cover,
                                              errorBuilder: (_, _, _) =>
                                                  Container(
                                                width: 132,
                                                height: 92,
                                                color: semantic.lavenderSurface,
                                                child: const Icon(
                                                  Icons.handyman_outlined,
                                                ),
                                              ),
                                            ),
                                          );
                                        },
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                            const SizedBox(height: AppSpacing.md),

                            // Skills & Bio
                            AppCard(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Skills & Expertise',
                                    style: theme.textTheme.titleMedium,
                                  ),
                                  const SizedBox(height: AppSpacing.sm),
                                  Wrap(
                                    spacing: AppSpacing.xs,
                                    runSpacing: AppSpacing.xs,
                                    children: detail.worker.skills.map((skill) {
                                      return Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: AppSpacing.sm,
                                          vertical: AppSpacing.xxs + 2,
                                        ),
                                        decoration: BoxDecoration(
                                          color: semantic.lavenderSurface,
                                          borderRadius:
                                              AppSpacing.borderRadiusSm,
                                        ),
                                        child: Text(
                                          skill,
                                          style: theme.textTheme.labelSmall
                                              ?.copyWith(
                                            color: semantic.textPrimary,
                                          ),
                                        ),
                                      );
                                    }).toList(),
                                  ),
                                  if (detail.worker.bio.isNotEmpty) ...[
                                    const SizedBox(height: AppSpacing.md),
                                    Text(
                                      'About',
                                      style: theme.textTheme.titleMedium,
                                    ),
                                    const SizedBox(height: AppSpacing.xxs),
                                    Text(
                                      detail.worker.bio,
                                      style: theme.textTheme.bodyMedium,
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            const SizedBox(height: AppSpacing.lg),
                            SectionHeader(
                              title:
                                  'Customer Reviews (${detail.reviews.length})',
                              subtitle: 'Verified from completed bookings only',
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            if (detail.reviews.isEmpty)
                              const AppCard(
                                child: EmptyState(
                                  icon: Icons.rate_review_outlined,
                                  title: 'No reviews yet',
                                  subtitle:
                                      'Be the first customer to review after completing a booking.',
                                ),
                              )
                            else
                              for (final review in detail.reviews) ...[
                                AppCard(
                                  padding: const EdgeInsets.all(AppSpacing.md),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      CircleAvatar(
                                        radius: 18,
                                        backgroundColor:
                                            semantic.lavenderSurface,
                                        child: Text(
                                          _initials(review.customerName),
                                          style: theme.textTheme.labelSmall
                                              ?.copyWith(
                                            color: colors.primary,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: AppSpacing.sm),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              children: [
                                                Expanded(
                                                  child: Text(
                                                    review.customerName,
                                                    style: theme
                                                        .textTheme.titleSmall,
                                                  ),
                                                ),
                                                Text(
                                                  _dateFormat.format(
                                                    review.createdAt.toLocal(),
                                                  ),
                                                  style:
                                                      theme.textTheme.bodySmall,
                                                ),
                                              ],
                                            ),
                                            const SizedBox(height: 2),
                                            RatingStars(
                                              rating: review.rating.toDouble(),
                                              showNumeric: false,
                                              starSize: 14,
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              review.comment,
                                              style: theme.textTheme.bodyMedium,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: AppSpacing.sm),
                              ],
                          ],
                        ),
                      ),
                    ),
                    // M4 Sticky Bottom Bar: Usual rate + Request ->
                    Container(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.screenPadding,
                        AppSpacing.sm,
                        AppSpacing.screenPadding,
                        AppSpacing.md,
                      ),
                      decoration: BoxDecoration(
                        color: semantic.surfaceElevated,
                        border: Border(top: BorderSide(color: semantic.border)),
                      ),
                      child: SafeArea(
                        top: false,
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    'Usual rate',
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: semantic.textMuted,
                                    ),
                                  ),
                                  Text(
                                    'Rs ${_rateFormat.format(detail.worker.rate)}',
                                    style: theme.textTheme.titleLarge,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: AppSpacing.md),
                            Expanded(
                              flex: 2,
                              child: AppButton(
                                label: detail.worker.isVerified
                                    ? 'Book Now · Request'
                                    : 'Verification Pending',
                                icon: detail.worker.isVerified
                                    ? Icons.arrow_forward_rounded
                                    : Icons.lock_clock_outlined,
                                onPressed: detail.worker.isVerified
                                    ? () => Navigator.of(context).pushNamed(
                                          '/customer/workers/${detail.worker.id}/book',
                                          arguments: detail.worker,
                                        )
                                    : null,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
    );
  }

  String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return 'K';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return '${parts.first[0]}${parts[1][0]}'.toUpperCase();
  }
}

class _ProfileStatCell extends StatelessWidget {
  const _ProfileStatCell({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = context.semanticColors;
    return Column(
      children: [
        Text(value, style: theme.textTheme.headlineSmall),
        const SizedBox(height: 2),
        Text(
          label,
          style: theme.textTheme.bodySmall?.copyWith(color: semantic.textMuted),
        ),
      ],
    );
  }
}
