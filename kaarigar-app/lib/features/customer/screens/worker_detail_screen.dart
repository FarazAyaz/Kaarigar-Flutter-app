import 'package:flutter/material.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/localization/locale_provider.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/feedback_helpers.dart';
import '../../../core/widgets/widgets.dart';
import '../../auth/providers/auth_provider.dart';
import '../../feedback/providers/feedback_provider.dart';
import '../../feedback/widgets/complaint_bottom_sheet.dart';
import '../models/public_worker_model.dart';
import '../providers/customer_provider.dart';
import '../widgets/booking_auth_gate.dart';

/// Redesigned Technician Profile Screen matching the reference Deep Teal & Warm Amber design.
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
        _error = context.trRead(
          'Unable to load worker profile.',
          'کاریگر کی پروفائل لوڈ نہیں ہو سکی۔',
        );
        _isLoading = false;
      });
    }
  }

  Future<void> _callWorker(String phone) async {
    if (phone.trim().isEmpty) return;
    final uri = Uri(scheme: 'tel', path: phone.trim());
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final semantic = context.semanticColors;
    final isDark = theme.brightness == Brightness.dark;
    final isUrdu = context.isUrduLocale;
    final isGuest = !(context.watch<AuthProvider?>()?.isAuthenticated ?? false);
    final detail = _detail;

    return Scaffold(
      appBar: AppBar(
        leading: const AppBackButton(),
        title: Text(isUrdu ? 'کاریگر پروفائل' : 'Worker Profile'),
        actions: [
          if (detail != null && detail.worker.phone.isNotEmpty)
            IconButton(
              tooltip: isUrdu ? 'کاریگر کو کال کریں' : 'Call worker',
              icon: const Icon(Icons.call_rounded),
              onPressed: () => _callWorker(detail.worker.phone),
            ),
          if (detail != null && !isGuest)
            IconButton(
              tooltip: isUrdu ? 'مسئلہ رپورٹ کریں' : 'Report an issue',
              icon: const Icon(Icons.flag_outlined),
              onPressed: () async {
                context.read<FeedbackProvider>().clearActionError();
                final filed = await showAppBottomSheet<bool>(
                  context,
                  title: isUrdu ? 'شکایت درج کریں' : 'File a Complaint',
                  subtitle: isUrdu
                      ? '${detail.worker.name} سے متعلق شکایت درج کریں'
                      : 'Report an issue with ${detail.worker.name}',
                  child: ComplaintFormSheetContent(
                    workerId: detail.worker.id,
                    workerName: detail.worker.name,
                  ),
                );
                if (filed == true && context.mounted) {
                  showAppSnackBar(
                    context,
                    message: context.trRead(
                      'Complaint submitted for admin review.',
                      'شکایت ایڈمن کے جائزے کے لیے جمع کر دی گئی ہے۔',
                    ),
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
                  message: _error ?? (isUrdu ? 'کاریگر نہیں ملا۔' : 'Worker not found.'),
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
                            // Hero Technician Card with subtle teal gradient top band
                            AppCard(
                              borderRadius: 22,
                              padding: EdgeInsets.zero,
                              child: Column(
                                children: [
                                  Container(
                                    height: 64,
                                    decoration: const BoxDecoration(
                                      gradient: LinearGradient(
                                        colors: [
                                          AppColors.primary,
                                          AppColors.primaryDark,
                                        ],
                                        begin: Alignment.topLeft,
                                        end: Alignment.bottomRight,
                                      ),
                                    ),
                                  ),
                                  Transform.translate(
                                    offset: const Offset(0, -34),
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: AppSpacing.lg,
                                      ),
                                      child: Column(
                                        children: [
                                          Hero(
                                            tag:
                                                'worker-avatar-${detail.worker.id}',
                                            child: Container(
                                              width: 78,
                                              height: 78,
                                              decoration: BoxDecoration(
                                                color: isDark
                                                    ? AppColors
                                                        .primaryContainerDark
                                                    : AppColors.avatarBg,
                                                shape: BoxShape.circle,
                                                border: Border.all(
                                                  color:
                                                      semantic.surfaceElevated,
                                                  width: 4,
                                                ),
                                                boxShadow: AppSpacing.cardShadow(
                                                  theme.brightness,
                                                ),
                                              ),
                                              alignment: Alignment.center,
                                              child: Text(
                                                _initials(detail.worker.name),
                                                style: theme
                                                    .textTheme.headlineMedium
                                                    ?.copyWith(
                                                  color: isDark
                                                      ? AppColors.primaryDarkMode
                                                      : AppColors.primary,
                                                  fontWeight: FontWeight.w800,
                                                ),
                                              ),
                                            ),
                                          ),
                                          const SizedBox(height: 10),
                                          Wrap(
                                            spacing: 6,
                                            runSpacing: 4,
                                            alignment: WrapAlignment.center,
                                            crossAxisAlignment:
                                                WrapCrossAlignment.center,
                                            children: [
                                              Text(
                                                detail.worker.name,
                                                style: theme
                                                    .textTheme.headlineMedium,
                                                textAlign: TextAlign.center,
                                              ),
                                              if (detail.worker.isVerified)
                                                const VerifiedBadge(
                                                  compact: true,
                                                ),
                                            ],
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            '${detail.worker.category.localizedLabel(isUrdu)} · ${detail.worker.area}${detail.worker.experienceYears > 0 ? (isUrdu ? ' · ${detail.worker.experienceYears}+ سال' : ' · ${detail.worker.experienceYears}+ Years') : ''}',
                                            style: theme.textTheme.bodyMedium
                                                ?.copyWith(
                                              color: semantic.textSecondary,
                                            ),
                                            textAlign: TextAlign.center,
                                          ),
                                          const SizedBox(height: 10),
                                          Wrap(
                                            spacing: 8,
                                            runSpacing: 6,
                                            alignment: WrapAlignment.center,
                                            children: [
                                              if (detail.worker.isVerified)
                                                const VerifiedBadge(),
                                              if (detail.worker.isAvailable)
                                                Container(
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                    horizontal: 10,
                                                    vertical: 4,
                                                  ),
                                                  decoration: BoxDecoration(
                                                    color:
                                                        semantic.successSurface,
                                                    borderRadius: AppSpacing
                                                        .borderRadiusPill,
                                                  ),
                                                  child: Text(
                                                    isUrdu ? 'ابھی دستیاب' : 'Available Now',
                                                    style: theme
                                                        .textTheme.labelSmall
                                                        ?.copyWith(
                                                      color: semantic.success,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                    ),
                                                  ),
                                                ),
                                              if (detail
                                                  .worker.phone.isNotEmpty)
                                                Container(
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                    horizontal: 10,
                                                    vertical: 4,
                                                  ),
                                                  decoration: BoxDecoration(
                                                    color: semantic.tealSurface,
                                                    borderRadius: AppSpacing
                                                        .borderRadiusPill,
                                                  ),
                                                  child: Row(
                                                    mainAxisSize:
                                                        MainAxisSize.min,
                                                    children: [
                                                      Icon(
                                                        Icons.phone_outlined,
                                                        size: 13,
                                                        color: colors.primary,
                                                      ),
                                                      const SizedBox(width: 4),
                                                      Directionality(
                                                        textDirection:
                                                            TextDirection.ltr,
                                                        child: Text(
                                                          detail.worker.phone,
                                                          style: theme.textTheme
                                                              .labelSmall
                                                              ?.copyWith(
                                                            color:
                                                                colors.primary,
                                                          ),
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                            ],
                                          ),
                                          const SizedBox(height: AppSpacing.md),
                                          Divider(
                                            color: semantic.border,
                                            height: 1,
                                          ),
                                          const SizedBox(height: AppSpacing.md),
                                          Row(
                                            children: [
                                              Expanded(
                                                child: _ProfileStatCell(
                                                  icon: Icons.star_rounded,
                                                  iconColor: AppColors.accent,
                                                  value: detail
                                                              .worker.avgRating >
                                                          0
                                                      ? detail.worker.avgRating
                                                          .toStringAsFixed(1)
                                                      : (isUrdu ? 'نیا' : 'New'),
                                                  label: isUrdu
                                                      ? '${detail.worker.reviewCount} آراء'
                                                      : '${detail.worker.reviewCount} reviews',
                                                ),
                                              ),
                                              Expanded(
                                                child: _ProfileStatCell(
                                                  icon: Icons
                                                      .check_circle_outline_rounded,
                                                  iconColor: colors.primary,
                                                  value:
                                                      '${detail.worker.completedJobs}',
                                                  label: isUrdu ? 'مکمل کام' : 'jobs done',
                                                ),
                                              ),
                                              Expanded(
                                                child: _ProfileStatCell(
                                                  icon: Icons.schedule_rounded,
                                                  iconColor: semantic.info,
                                                  value:
                                                      '${detail.worker.onTimePercent ?? 96}%',
                                                  label: isUrdu ? 'بروقت آمد' : 'on time',
                                                ),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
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
                                  color: isDark
                                      ? AppColors.aiPinkDark
                                      : AppColors.aiPink,
                                  borderRadius: BorderRadius.circular(18),
                                  border: Border.all(
                                    color: colors.primary.withValues(alpha: 0.2),
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Icon(
                                          Icons.auto_awesome_rounded,
                                          size: 16,
                                          color: colors.primary,
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          isUrdu
                                              ? 'پڑوسیوں کی رائے — AI خلاصہ'
                                              : 'What neighbours say — AI summary',
                                          style: theme.textTheme.labelMedium
                                              ?.copyWith(
                                            color: colors.primary,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      _aiSummary!,
                                      style:
                                          theme.textTheme.bodyMedium?.copyWith(
                                        color: semantic.textPrimary,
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
                                      isUrdu ? 'حالیہ کام کی تصاویر' : 'Recent Work Photos',
                                      style: theme.textTheme.titleMedium,
                                    ),
                                    const SizedBox(height: AppSpacing.sm),
                                    SizedBox(
                                      height: 96,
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
                                                BorderRadius.circular(14),
                                            child: Image.network(
                                              url,
                                              width: 136,
                                              height: 96,
                                              fit: BoxFit.cover,
                                              errorBuilder: (_, _, _) =>
                                                  Container(
                                                width: 136,
                                                height: 96,
                                                color: semantic.tealSurface,
                                                child: Icon(
                                                  Icons.handyman_outlined,
                                                  color: colors.primary,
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
                                    isUrdu ? 'مہارتیں اور تجربہ' : 'Skills & Expertise',
                                    style: theme.textTheme.titleMedium,
                                  ),
                                  const SizedBox(height: AppSpacing.sm),
                                  Wrap(
                                    spacing: AppSpacing.xs,
                                    runSpacing: AppSpacing.xs,
                                    children: detail.worker.skills.map((skill) {
                                      return Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 11,
                                          vertical: 6,
                                        ),
                                        decoration: BoxDecoration(
                                          color: semantic.tealSurface,
                                          borderRadius:
                                              BorderRadius.circular(10),
                                        ),
                                        child: Text(
                                          skill,
                                          style: theme.textTheme.labelSmall
                                              ?.copyWith(
                                            color: colors.primary,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      );
                                    }).toList(),
                                  ),
                                  if (detail.worker.bio.isNotEmpty) ...[
                                    const SizedBox(height: AppSpacing.md),
                                    Text(
                                      isUrdu ? 'تعارف' : 'About',
                                      style: theme.textTheme.titleMedium,
                                    ),
                                    const SizedBox(height: 4),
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
                              title: isUrdu
                                  ? 'صارفین کی آراء (${detail.reviews.length})'
                                  : 'Customer Reviews (${detail.reviews.length})',
                              subtitle: isUrdu
                                  ? 'صرف مکمل ہونے والی بکنگز سے تصدیق شدہ'
                                  : 'Verified from completed bookings only',
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            if (detail.reviews.isEmpty)
                              AppCard(
                                child: EmptyState(
                                  icon: Icons.rate_review_outlined,
                                  title: isUrdu ? 'ابھی تک کوئی رائے نہیں' : 'No reviews yet',
                                  subtitle: isUrdu
                                      ? 'کام مکمل کرنے کے بعد پہلا ریویو دینے والے بنیں۔'
                                      : 'Be the first customer to review after completing a booking.',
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
                                        radius: 19,
                                        backgroundColor: semantic.tealSurface,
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
                                            const SizedBox(height: 3),
                                            RatingStars(
                                              rating: review.rating.toDouble(),
                                              showNumeric: false,
                                              starSize: 14,
                                            ),
                                            const SizedBox(height: 5),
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
                    // Sticky Bottom Bar: Starting rate + Call + Book Now CTA
                    Container(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.screenPadding,
                        12,
                        AppSpacing.screenPadding,
                        14,
                      ),
                      decoration: BoxDecoration(
                        color: semantic.surfaceElevated,
                        border: Border(top: BorderSide(color: semantic.border)),
                        boxShadow: AppSpacing.cardShadow(theme.brightness),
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
                                    isUrdu ? 'ابتدائی نرخ' : 'Starting rate',
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: semantic.textMuted,
                                    ),
                                  ),
                                  Directionality(
                                    textDirection: TextDirection.ltr,
                                    child: Text(
                                      'PKR ${_rateFormat.format(detail.worker.rate)}',
                                      style: theme.textTheme.titleLarge?.copyWith(
                                        color: colors.primary,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (detail.worker.phone.isNotEmpty) ...[
                              const SizedBox(width: 8),
                              IconButton.outlined(
                                tooltip: isUrdu ? 'کال کریں' : 'Call',
                                onPressed: () =>
                                    _callWorker(detail.worker.phone),
                                style: IconButton.styleFrom(
                                  foregroundColor: colors.primary,
                                  side: BorderSide(
                                    color: colors.primary.withValues(alpha: 0.5),
                                  ),
                                  minimumSize: const Size(48, 48),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                                icon: const Icon(Icons.call_rounded, size: 20),
                              ),
                            ],
                            const SizedBox(width: 10),
                            Expanded(
                              flex: 2,
                              child: AppButton(
                                label: detail.worker.isVerified
                                    ? (isUrdu ? 'بک کریں' : 'Book Now · Request')
                                    : (isUrdu ? 'تصدیق زیر التواء' : 'Verification Pending'),
                                trailingIcon: detail.worker.isVerified
                                    ? Icons.arrow_forward_rounded
                                    : Icons.lock_clock_outlined,
                                onPressed: detail.worker.isVerified
                                    ? () => handleBookWorkerTap(
                                          context,
                                          workerId: detail.worker.id,
                                          worker: detail.worker,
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
  const _ProfileStatCell({
    required this.icon,
    required this.iconColor,
    required this.value,
    required this.label,
  });

  final IconData icon;
  final Color iconColor;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = context.semanticColors;
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 17, color: iconColor),
            const SizedBox(width: 4),
            Text(value, style: theme.textTheme.titleLarge),
          ],
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: theme.textTheme.bodySmall?.copyWith(color: semantic.textMuted),
        ),
      ],
    );
  }
}
