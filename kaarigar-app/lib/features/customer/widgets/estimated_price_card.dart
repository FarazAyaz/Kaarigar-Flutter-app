import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show NumberFormat;
import '../../../core/localization/locale_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/widgets.dart';
import '../models/public_worker_model.dart';

/// Displays a transparent, preliminary PKR Fair Price Estimation result.
///
/// Shows minimum/maximum/expected range, labor & material breakdown (only when
/// supported by data), confidence/reliability notice, assumptions, variance
/// factors, follow-up refinement, and clear preliminary disclaimer.
class EstimatedPriceCard extends StatefulWidget {
  const EstimatedPriceCard({
    super.key,
    required this.localeProvider,
    this.estimate,
    this.isLoading = false,
    this.error,
    this.onRetry,
    this.onSubmitFollowUp,
  });

  final LocaleProvider localeProvider;
  final FairPriceEstimateModel? estimate;
  final bool isLoading;
  final String? error;
  final VoidCallback? onRetry;
  final void Function(String field, String answer)? onSubmitFollowUp;

  @override
  State<EstimatedPriceCard> createState() => _EstimatedPriceCardState();
}

class _EstimatedPriceCardState extends State<EstimatedPriceCard> {
  final TextEditingController _followUpCtrl = TextEditingController();
  static final _numFmt = NumberFormat('#,##0', 'en_US');

  @override
  void dispose() {
    _followUpCtrl.dispose();
    super.dispose();
  }

  void _sendFollowUp(String field, [String? preset]) {
    final text = (preset ?? _followUpCtrl.text).trim();
    if (text.isEmpty || widget.onSubmitFollowUp == null) return;
    _followUpCtrl.clear();
    widget.onSubmitFollowUp!(field, text);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final sem = context.semanticColors;
    final loc = widget.localeProvider;
    final isUrdu = loc.isUrdu;

    if (widget.isLoading) {
      return AppCard(
        key: const ValueKey('price_estimate_loading'),
        borderRadius: 20,
        backgroundColor: sem.tealSurface,
        borderColor: colors.primary.withValues(alpha: 0.3),
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Row(
          children: [
            SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(
                strokeWidth: 2.5,
                color: colors.primary,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                loc.t(
                  'Calculating preliminary PKR price range from Kaarigar rates...',
                  'Kaarigar ریٹس کی بنیاد پر ابتدائی تخمینہ لگایا جا رہا ہے...',
                ),
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colors.primary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      );
    }

    if (widget.error != null) {
      return AppCard(
        key: const ValueKey('price_estimate_error'),
        borderRadius: 20,
        backgroundColor: sem.errorSurface,
        borderColor: sem.error.withValues(alpha: 0.35),
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.error_outline_rounded, color: sem.error, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    widget.error!,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: sem.error,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            if (widget.onRetry != null) ...[
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerRight,
                child: OutlinedButton.icon(
                  key: const ValueKey('price_estimate_retry_btn'),
                  onPressed: widget.onRetry,
                  icon: const Icon(Icons.refresh_rounded, size: 17),
                  label: Text(loc.t('Retry Estimate', 'دوبارہ کوشش کریں')),
                ),
              ),
            ],
          ],
        ),
      );
    }

    final est = widget.estimate;
    if (est == null) return const SizedBox.shrink();

    final badgeColor = est.confidenceLevel == 'high'
        ? sem.success
        : est.confidenceLevel == 'medium'
            ? colors.primary
            : sem.warning;
    final badgeBg = est.confidenceLevel == 'high'
        ? sem.successSurface
        : est.confidenceLevel == 'medium'
            ? sem.tealSurface
            : sem.warningSurface;

    final assumptions = est.localizedAssumptions(isUrdu);
    final factors = est.localizedPriceFactors(isUrdu);

    return AppCard(
      key: const ValueKey('price_estimate_result_card'),
      borderRadius: 20,
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header + Confidence badge
          Row(
            children: [
              Icon(Icons.payments_outlined, color: colors.primary, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  loc.t('Estimated Price Range (PKR)', 'متوقع قیمت کا اندازہ (PKR)'),
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: badgeBg,
                  borderRadius: AppSpacing.borderRadiusPill,
                ),
                child: Text(
                  est.localizedConfidenceLabel(isUrdu),
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: badgeColor,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),

          // Insufficient data vs Estimated PKR range
          if (!est.canEstimate || est.minPrice == null || est.maxPrice == null) ...[
            Container(
              key: const ValueKey('price_estimate_insufficient_box'),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: sem.warningSurface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: sem.warning.withValues(alpha: 0.4)),
              ),
              child: Text(
                est.localizedReliabilityNotice(isUrdu),
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ] else ...[
            // Main Expected Price Range box
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: sem.tealSurface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: colors.primary.withValues(alpha: 0.25),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    loc.t('Expected Range', 'متوقع رینج'),
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: colors.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    est.expectedRangeLabel ??
                        'PKR ${_numFmt.format(est.minPrice)} – ${_numFmt.format(est.maxPrice)}',
                    style: theme.textTheme.headlineSmall?.copyWith(
                      color: colors.primary,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: _MinMaxPill(
                          label: loc.t('Minimum', 'کم از کم'),
                          value: 'PKR ${_numFmt.format(est.minPrice)}',
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _MinMaxPill(
                          label: loc.t('Maximum', 'زیادہ سے زیادہ'),
                          value: 'PKR ${_numFmt.format(est.maxPrice)}',
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // Labor & Material Breakdown (material shown ONLY when supported by data)
            if (est.laborCost != null || est.materialCost != null) ...[
              const SizedBox(height: AppSpacing.md),
              Text(
                loc.t('Cost Breakdown', 'لاگت کی تفصیل'),
                style: theme.textTheme.titleSmall,
              ),
              const SizedBox(height: 6),
              if (est.laborCost != null)
                _BreakdownTile(
                  key: const ValueKey('price_labor_breakdown'),
                  icon: Icons.handyman_outlined,
                  title: loc.t('Labor / Visit Estimate', 'مزدوری / وزٹ کا اندازہ'),
                  rangeText:
                      'PKR ${_numFmt.format(est.laborCost!.min)} – ${_numFmt.format(est.laborCost!.max)}',
                  note: est.laborCost!.localizedNote(isUrdu),
                ),
              if (est.materialCost != null) ...[
                const SizedBox(height: 6),
                _BreakdownTile(
                  key: const ValueKey('price_material_breakdown'),
                  icon: Icons.inventory_2_outlined,
                  title: loc.t(
                    'Possible Materials / Parts',
                    'ممکنہ سامان / پرزے',
                  ),
                  rangeText:
                      'PKR ${_numFmt.format(est.materialCost!.min)} – ${_numFmt.format(est.materialCost!.max)}',
                  note: est.materialCost!.localizedNote(isUrdu),
                ),
              ],
            ],

            // Honest Reliability / Data Source Notice
            if (est.localizedReliabilityNotice(isUrdu).isNotEmpty) ...[
              const SizedBox(height: AppSpacing.md),
              Container(
                key: const ValueKey('price_reliability_notice'),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: sem.infoSurface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: sem.info.withValues(alpha: 0.3)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.info_outline_rounded, size: 17, color: sem.info),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        est.localizedReliabilityNotice(isUrdu),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: sem.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],

          // Follow-up Questions (when scope, city/area, or complexity is missing)
          if (est.needsFollowUp &&
              est.followUpQuestions.isNotEmpty &&
              widget.onSubmitFollowUp != null) ...[
            const SizedBox(height: AppSpacing.md),
            Container(
              key: const ValueKey('price_followup_box'),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: sem.warningSurface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: sem.warning.withValues(alpha: 0.4)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    loc.t(
                      'Refine Estimate (Quick Question)',
                      'اندازہ بہتر بنانے کے لیے سوال',
                    ),
                    style: theme.textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    est.followUpQuestions.first.localizedQuestion(isUrdu),
                    style: theme.textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final opt in est.followUpQuestions.first
                          .localizedQuickAnswers(isUrdu))
                        ActionChip(
                          label: Text(opt, style: theme.textTheme.labelSmall),
                          onPressed: () => _sendFollowUp(
                            est.followUpQuestions.first.field,
                            opt,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          key: const ValueKey('price_followup_input'),
                          controller: _followUpCtrl,
                          decoration: InputDecoration(
                            isDense: true,
                            hintText: loc.t(
                              'Or type your answer...',
                              'یا اپنا جواب لکھیں...',
                            ),
                          ),
                          onSubmitted: (_) =>
                              _sendFollowUp(est.followUpQuestions.first.field),
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton(
                        key: const ValueKey('price_followup_submit'),
                        onPressed: () =>
                            _sendFollowUp(est.followUpQuestions.first.field),
                        child: Text(loc.t('Update', 'اپڈیٹ')),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],

          // Assumptions
          if (assumptions.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            Text(
              loc.t('Important Assumptions', 'اہم مفروضات'),
              style: theme.textTheme.titleSmall,
            ),
            const SizedBox(height: 6),
            for (final item in assumptions)
              _BulletLine(text: item, color: colors.primary),
          ],

          // Factors that may increase or decrease final price
          if (factors.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              loc.t(
                'What May Increase or Decrease Final Price',
                'کون سی باتیں قیمت کم یا زیادہ کر سکتی ہیں',
              ),
              style: theme.textTheme.titleSmall,
            ),
            const SizedBox(height: 6),
            for (final item in factors)
              _BulletLine(text: item, color: sem.warning),
          ],

          // Clear Preliminary Disclaimer
          const SizedBox(height: AppSpacing.sm),
          Container(
            key: const ValueKey('price_disclaimer_box'),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: sem.surfaceSubtle,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: sem.border),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.gavel_outlined,
                  size: 16,
                  color: sem.textSecondary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    est.localizedDisclaimer(isUrdu),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: sem.textSecondary,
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

class _MinMaxPill extends StatelessWidget {
  const _MinMaxPill({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final sem = context.semanticColors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: sem.surfaceElevated,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: sem.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: theme.textTheme.labelSmall),
          const SizedBox(height: 2),
          Text(
            value,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _BreakdownTile extends StatelessWidget {
  const _BreakdownTile({
    super.key,
    required this.icon,
    required this.title,
    required this.rangeText,
    required this.note,
  });

  final IconData icon;
  final String title;
  final String rangeText;
  final String note;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final sem = context.semanticColors;
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: sem.surfaceSubtle,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: colors.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Text(
                      rangeText,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colors.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                if (note.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    note,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: sem.textSecondary,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BulletLine extends StatelessWidget {
  const _BulletLine({required this.text, required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(text, style: Theme.of(context).textTheme.bodySmall),
          ),
        ],
      ),
    );
  }
}
