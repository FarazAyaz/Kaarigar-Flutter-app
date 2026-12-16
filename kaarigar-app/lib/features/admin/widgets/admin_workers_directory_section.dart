import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/localization/locale_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/feedback_helpers.dart';
import '../../../core/widgets/widgets.dart';
import '../providers/admin_provider.dart';

/// A2 — Admin Workers Directory section (All / Waiting / Free / Busy / Suspended)
/// with search filter, live status badges, and confirmed Suspend / Unsuspend controls.
class AdminWorkersDirectorySection extends StatefulWidget {
  const AdminWorkersDirectorySection({
    super.key,
    required this.onReviewVerification,
  });

  final void Function(String verificationId) onReviewVerification;

  @override
  State<AdminWorkersDirectorySection> createState() =>
      _AdminWorkersDirectorySectionState();
}

class _AdminWorkersDirectorySectionState
    extends State<AdminWorkersDirectorySection> {
  final _searchCtrl = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final sem = context.semanticColors;
    final isUrdu = context.isUrduLocale;
    final admin = context.watch<AdminProvider>();

    final tabs = [
      ('all', isUrdu ? 'تمام' : 'All'),
      ('waiting', isUrdu ? 'منتظر' : 'Waiting'),
      ('free', isUrdu ? 'ابھی دستیاب' : 'Free now'),
      ('busy', isUrdu ? 'مصروف' : 'Busy'),
      ('suspended', isUrdu ? 'معطل' : 'Suspended'),
    ];

    final q = _query.trim().toLowerCase();
    final filteredWorkers = q.isEmpty
        ? admin.workers
        : admin.workers.where((w) {
            return w.name.toLowerCase().contains(q) ||
                w.category.toLowerCase().contains(q) ||
                w.area.toLowerCase().contains(q);
          }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(
          title: isUrdu ? 'کاریگروں کی ڈائریکٹری' : 'Workers Directory',
          subtitle: isUrdu
              ? 'لائیو دستیابی، اعتماد اسکور اور اکاؤنٹ نگرانی'
              : 'Live availability, trust score, and account moderation',
        ),
        const SizedBox(height: AppSpacing.sm),
        TextField(
          controller: _searchCtrl,
          onChanged: (v) => setState(() => _query = v),
          decoration: InputDecoration(
            hintText: isUrdu
                ? 'نام، پیشہ یا علاقہ کے لحاظ سے کاریگر تلاش کریں...'
                : 'Search workers by name, trade, or area...',
            prefixIcon: const Icon(Icons.search_rounded, size: 20),
            suffixIcon: _query.isNotEmpty
                ? IconButton(
                    icon: const Icon(Icons.close_rounded, size: 18),
                    onPressed: () {
                      _searchCtrl.clear();
                      setState(() => _query = '');
                    },
                  )
                : null,
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: tabs.map((t) {
              final sel = admin.workerTab == t.$1;
              return Padding(
                padding: const EdgeInsets.only(right: 6),
                child: ChoiceChip(
                  label: Text(t.$2),
                  selected: sel,
                  selectedColor: colors.primary,
                  labelStyle: theme.textTheme.labelMedium?.copyWith(
                    color: sel ? colors.onPrimary : sem.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                  side: BorderSide(
                    color: sel ? colors.primary : sem.border,
                  ),
                  onSelected: (_) => admin.loadWorkers(tab: t.$1),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        if (admin.isLoadingWorkers && admin.workers.isEmpty)
          ShimmerLoader.workerCard()
        else if (filteredWorkers.isEmpty)
          AppCard(
            child: EmptyState(
              icon: Icons.engineering_outlined,
              title: q.isNotEmpty
                  ? (isUrdu
                      ? '"$_query" سے کوئی کاریگر نہیں ملا'
                      : 'No workers match "$_query"')
                  : (isUrdu ? 'اس فلٹر میں کوئی کاریگر نہیں' : 'No workers in this filter'),
              subtitle: q.isNotEmpty
                  ? (isUrdu ? 'تلاش صاف کر کے دوبارہ دیکھیں۔' : 'Try clearing your search filter.')
                  : (isUrdu ? 'ٹیب بدلیں یا ریفریش کریں۔' : 'Switch tabs or pull down to refresh.'),
            ),
          )
        else
          for (final w in filteredWorkers) ...[
            AppCard(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: sem.tealSurface,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: colors.primary.withValues(alpha: 0.16),
                      ),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      w.name.isNotEmpty ? w.name[0].toUpperCase() : 'W',
                      style: TextStyle(
                        color: colors.primary,
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                w.name,
                                style: theme.textTheme.titleSmall,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (w.isVerified) ...[
                              const SizedBox(width: 5),
                              const VerifiedBadge(compact: true),
                            ],
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${w.category.toUpperCase()} · ${w.area}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: sem.textSecondary,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            _LiveStateBadge(
                              liveStatus: w.liveStatus,
                              isSuspended: w.isSuspended,
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: sem.surfaceSubtle,
                                borderRadius: AppSpacing.borderRadiusPill,
                              ),
                              child: Text(
                                isUrdu
                                    ? 'اعتماد ${w.trustScore}/100'
                                    : 'Trust ${w.trustScore}/100',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: sem.textSecondary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (!w.isVerified && w.latestVerificationId != null)
                    FilledButton(
                      onPressed: () =>
                          widget.onReviewVerification(w.latestVerificationId!),
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        minimumSize: const Size(0, 36),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      child: Text(isUrdu ? 'جائزہ لیں' : 'Review'),
                    )
                  else
                    OutlinedButton(
                      onPressed: () async {
                        final willSuspend = !w.isSuspended;
                        final confirmed = await showAppConfirmDialog(
                          context,
                          title: willSuspend
                              ? (isUrdu ? 'کاریگر کو معطل کریں؟' : 'Suspend Worker?')
                              : (isUrdu ? 'معطلی ختم کریں؟' : 'Unsuspend Worker?'),
                          message: willSuspend
                              ? (isUrdu
                                  ? 'کیا آپ واقعی ${w.name} کو معطل کرنا چاہتے ہیں؟ وہ صارفین کی تلاش سے چھپ جائیں گے اور بکنگ قبول نہیں کر سکیں گے۔'
                                  : 'Are you sure you want to suspend ${w.name}? They will be hidden from customer search and unable to accept bookings.')
                              : (isUrdu
                                  ? 'کیا ${w.name} کا اکاؤنٹ بحال کیا جائے تاکہ وہ دوبارہ بکنگ حاصل کر سکیں؟'
                                  : 'Restore ${w.name}\'s account so they can receive bookings again?'),
                          confirmLabel: willSuspend
                              ? (isUrdu ? 'معطل کریں' : 'Suspend')
                              : (isUrdu ? 'بحال کریں' : 'Unsuspend'),
                          cancelLabel: isUrdu ? 'منسوخ' : 'Cancel',
                          isDestructive: willSuspend,
                          isWarning: willSuspend,
                        );
                        if (!confirmed || !context.mounted) return;
                        final ok = await admin.toggleWorkerSuspended(
                          w.id,
                          willSuspend,
                        );
                        if (context.mounted) {
                          showAppSnackBar(
                            context,
                            message: ok
                                ? (willSuspend
                                    ? (isUrdu
                                        ? '${w.name} کو معطل کر دیا گیا۔'
                                        : '${w.name} suspended.')
                                    : (isUrdu
                                        ? '${w.name} کو بحال کر دیا گیا۔'
                                        : '${w.name} unsuspended.'))
                                : (admin.actionError ??
                                    (isUrdu ? 'اپ ڈیٹ ناکام رہا۔' : 'Update failed.')),
                            type: ok
                                ? AppSnackBarType.info
                                : AppSnackBarType.error,
                          );
                        }
                      },
                      style: OutlinedButton.styleFrom(
                        foregroundColor:
                            w.isSuspended ? sem.success : sem.error,
                        side: BorderSide(
                          color: (w.isSuspended ? sem.success : sem.error)
                              .withValues(alpha: 0.45),
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        minimumSize: const Size(0, 36),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      child: Text(
                        w.isSuspended
                            ? (isUrdu ? 'بحال کریں' : 'Unsuspend')
                            : (isUrdu ? 'معطل کریں' : 'Suspend'),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.xs + 2),
          ],
      ],
    );
  }
}

class _LiveStateBadge extends StatelessWidget {
  const _LiveStateBadge({
    required this.liveStatus,
    required this.isSuspended,
  });

  final String liveStatus;
  final bool isSuspended;

  @override
  Widget build(BuildContext context) {
    final sem = context.semanticColors;
    final isUrdu = context.isUrduLocale;
    final (Color bg, Color fg, String label) = isSuspended
        ? (sem.errorSurface, sem.error, isUrdu ? 'معطل' : 'Suspended')
        : switch (liveStatus) {
            'free' => (sem.successSurface, sem.success, isUrdu ? 'دستیاب' : 'Free'),
            'busy' => (sem.warningSurface, sem.warning, isUrdu ? 'مصروف' : 'Busy'),
            _ => (sem.surfaceSubtle, sem.textMuted, isUrdu ? 'آف لائن' : 'Offline'),
          };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: AppSpacing.borderRadiusPill,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: fg, shape: BoxShape.circle),
          ),
          const SizedBox(width: 4),
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: fg,
                  fontWeight: FontWeight.w700,
                ),
          ),
        ],
      ),
    );
  }
}
