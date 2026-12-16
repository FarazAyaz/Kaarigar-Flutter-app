import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/localization/locale_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/widgets.dart';
import '../providers/admin_provider.dart';

/// A3 — Admin Bookings Tab: status counts, live booking rows with worker
/// free/busy state & start-code badge, plus server rule notice.
class AdminBookingsTab extends StatelessWidget {
  const AdminBookingsTab({super.key});

  static final _numFmt = NumberFormat('#,##0');
  static final _timeFmt = DateFormat('dd MMM · hh:mm a');

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final sem = context.semanticColors;
    final isUrdu = context.isUrduLocale;
    final admin = context.watch<AdminProvider>();
    final counts = admin.bookingCounts;

    final pending = counts['pending'] ?? 0;
    final active = (counts['accepted'] ?? 0) + (counts['on_the_way'] ?? 0);
    final working = counts['in_progress'] ?? 0;
    final completed = counts['completed'] ?? 0;
    final cancelled = (counts['cancelled'] ?? 0) +
        (counts['declined'] ?? 0) +
        (counts['expired'] ?? 0);

    return RefreshIndicator(
      onRefresh: () => admin.loadBookings(),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(AppSpacing.screenPadding),
        children: [
          SectionHeader(
            title: isUrdu
                ? 'بکنگز اور کاریگر کی لائیو صورتحال'
                : 'Bookings & Live Worker State',
            subtitle: isUrdu
                ? 'ہر بکنگ اور کاریگر کی دستیاب / مصروف حالت'
                : 'Every booking and whether the worker is Free or Busy',
          ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _CountPill(
                label: isUrdu ? 'درخواستیں' : 'Requested',
                count: pending,
                color: sem.warning,
              ),
              _CountPill(
                label: isUrdu ? 'جاری' : 'Active',
                count: active,
                color: sem.info,
              ),
              _CountPill(
                label: isUrdu ? 'کام میں' : 'Working',
                count: working,
                color: colors.primary,
              ),
              _CountPill(
                label: isUrdu ? 'مکمل' : 'Done',
                count: completed,
                color: sem.success,
              ),
              _CountPill(
                label: isUrdu ? 'منسوخ' : 'Cancelled',
                count: cancelled,
                color: sem.error,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          if (admin.isLoadingBookings && admin.bookings.isEmpty)
            ShimmerLoader.workerCard()
          else if (admin.bookings.isEmpty)
            AppCard(
              child: EmptyState(
                icon: Icons.calendar_today_outlined,
                title: isUrdu ? 'ابھی تک کوئی بکنگ نہیں ہے' : 'No bookings recorded yet',
                subtitle: isUrdu
                    ? 'صارفین کی نئی درخواستیں یہاں لائیو نظر آئیں گی۔'
                    : 'New customer requests will appear here live.',
              ),
            )
          else ...[
            for (final b in admin.bookings) ...[
              AppCard(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: sem.tealSurface,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            '#KRG${b.id.length >= 4 ? b.id.substring(b.id.length - 4).toUpperCase() : b.id.toUpperCase()}',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: colors.primary,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            b.category.toUpperCase(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: sem.textSecondary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        StatusPill(status: BookingStatus.fromApi(b.status)),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      b.description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall,
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Icon(
                          Icons.person_outline_rounded,
                          size: 15,
                          color: sem.textMuted,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            '${b.customerName}  →  ${b.workerName}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: sem.textSecondary,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Divider(height: 1, color: sem.border),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 10,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          'PKR ${_numFmt.format(b.agreedPrice)}',
                          style: theme.textTheme.titleSmall?.copyWith(
                            color: colors.primary,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        _WorkerLivePill(status: b.workerLiveStatus),
                        if (b.startedAt != null)
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.verified_rounded,
                                size: 14,
                                color: sem.success,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                isUrdu
                                    ? 'کوڈ تصدیق شدہ: ${_timeFmt.format(b.startedAt!.toLocal())}'
                                    : 'Code verified ${_timeFmt.format(b.startedAt!.toLocal())}',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: sem.success,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
            ],
          ],
          const SizedBox(height: AppSpacing.sm),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: sem.tealSurface,
              borderRadius: AppSpacing.borderRadiusMd,
              border: Border.all(
                color: colors.primary.withValues(alpha: 0.16),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.shield_outlined,
                  size: 20,
                  color: colors.primary,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    isUrdu
                        ? 'سرور کا اصول: بکنگ قبول کرنے پر کاریگر کی سطر ڈیٹا بیس ٹرانزیکشن میں لاک ہو کر مصروف ہو جاتی ہے۔ مصروف کاریگر بیک وقت دوسرا کام قبول نہیں کر سکتے۔'
                        : 'Rule enforced by the server: accepting a booking locks the worker row in a DB transaction and sets them Busy. Busy workers cannot accept overlapping jobs.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: sem.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CountPill extends StatelessWidget {
  const _CountPill({
    required this.label,
    required this.count,
    required this.color,
  });

  final String label;
  final int count;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final sem = context.semanticColors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: sem.surfaceElevated,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: sem.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text('$label: ', style: Theme.of(context).textTheme.labelSmall),
          Text(
            '$count',
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
          ),
        ],
      ),
    );
  }
}

class _WorkerLivePill extends StatelessWidget {
  const _WorkerLivePill({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final sem = context.semanticColors;
    final isUrdu = context.isUrduLocale;
    final (bg, fg, label) = switch (status) {
      'free' => (
          sem.successSurface,
          sem.success,
          isUrdu ? 'کاریگر: دستیاب' : 'Worker: Free',
        ),
      'busy' => (
          sem.warningSurface,
          sem.warning,
          isUrdu ? 'کاریگر: مصروف' : 'Worker: Busy',
        ),
      'suspended' => (
          sem.errorSurface,
          sem.error,
          isUrdu ? 'معطل' : 'Suspended',
        ),
      _ => (
          sem.surfaceSubtle,
          sem.textMuted,
          isUrdu ? 'کاریگر: آف لائن' : 'Worker: Offline',
        ),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: AppSpacing.borderRadiusPill,
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: fg,
              fontWeight: FontWeight.w700,
            ),
      ),
    );
  }
}
