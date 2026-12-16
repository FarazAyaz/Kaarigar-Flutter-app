import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/localization/locale_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/widgets.dart';
import '../models/public_worker_model.dart';

class WorkerFilterSheetContent extends StatefulWidget {
  const WorkerFilterSheetContent({
    super.key,
    required this.initialFilters,
  });

  final WorkerFilters initialFilters;

  @override
  State<WorkerFilterSheetContent> createState() =>
      _WorkerFilterSheetContentState();
}

class _WorkerFilterSheetContentState extends State<WorkerFilterSheetContent> {
  String? _area;
  bool _verifiedOnly = false;
  double _minRating = 0;
  double _maxRate = 5000;
  bool _useMaxRate = false;
  String _sort = 'rating';

  static final _rateFormat = NumberFormat('#,##0', 'en_US');

  @override
  void initState() {
    super.initState();
    _area = widget.initialFilters.area;
    _verifiedOnly = widget.initialFilters.verifiedOnly;
    _minRating = widget.initialFilters.minRating ?? 0;
    _useMaxRate = widget.initialFilters.maxRate != null;
    _maxRate = (widget.initialFilters.maxRate ?? 2500).toDouble().clamp(
          500,
          5000,
        );
    _sort = widget.initialFilters.sort;
  }

  void _reset() {
    setState(() {
      _area = null;
      _verifiedOnly = false;
      _minRating = 0;
      _useMaxRate = false;
      _maxRate = 2500;
      _sort = 'rating';
    });
  }

  void _apply() {
    Navigator.of(context).pop(
      widget.initialFilters.copyWith(
        area: _area,
        clearArea: _area == null,
        verifiedOnly: _verifiedOnly,
        minRating: _minRating > 0 ? _minRating : null,
        clearMinRating: _minRating <= 0,
        maxRate: _useMaxRate ? _maxRate.round() : null,
        clearMaxRate: !_useMaxRate,
        sort: _sort,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final semantic = context.semanticColors;
    final isUrdu = context.isUrduLocale;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          isUrdu ? 'علاقہ (اسلام آباد / راولپنڈی)' : 'Area (Islamabad / Rawalpindi)',
          style: theme.textTheme.labelLarge,
        ),
        const SizedBox(height: AppSpacing.xs),
        Wrap(
          spacing: AppSpacing.xs,
          runSpacing: AppSpacing.xs,
          children: [
            ChoiceChip(
              label: Text(isUrdu ? 'تمام علاقے' : 'All Areas'),
              selected: _area == null,
              selectedColor: colors.primary,
              labelStyle: theme.textTheme.labelMedium?.copyWith(
                color: _area == null ? colors.onPrimary : semantic.textPrimary,
                fontWeight: FontWeight.w600,
              ),
              side: BorderSide(
                color: _area == null ? colors.primary : semantic.border,
              ),
              onSelected: (_) => setState(() => _area = null),
            ),
            ...AppConstants.serviceAreas.map((area) {
              final selected = _area == area;
              return ChoiceChip(
                label: Text(area),
                selected: selected,
                selectedColor: colors.primary,
                labelStyle: theme.textTheme.labelMedium?.copyWith(
                  color: selected ? colors.onPrimary : semantic.textPrimary,
                  fontWeight: FontWeight.w600,
                ),
                side: BorderSide(
                  color: selected ? colors.primary : semantic.border,
                ),
                onSelected: (_) => setState(() => _area = selected ? null : area),
              );
            }),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        Text(isUrdu ? 'ترتیب دیں' : 'Sort By', style: theme.textTheme.labelLarge),
        const SizedBox(height: AppSpacing.xs),
        Wrap(
          spacing: AppSpacing.xs,
          children: [
            ChoiceChip(
              label: Text(isUrdu ? 'بہترین ریٹنگ' : 'Top Rated'),
              selected: _sort == 'rating',
              selectedColor: colors.primary,
              labelStyle: theme.textTheme.labelMedium?.copyWith(
                color:
                    _sort == 'rating' ? colors.onPrimary : semantic.textPrimary,
                fontWeight: FontWeight.w600,
              ),
              side: BorderSide(
                color: _sort == 'rating' ? colors.primary : semantic.border,
              ),
              onSelected: (_) => setState(() => _sort = 'rating'),
            ),
            ChoiceChip(
              label: Text(isUrdu ? 'کم ترین نرخ' : 'Lowest Rate'),
              selected: _sort == 'rate',
              selectedColor: colors.primary,
              labelStyle: theme.textTheme.labelMedium?.copyWith(
                color:
                    _sort == 'rate' ? colors.onPrimary : semantic.textPrimary,
                fontWeight: FontWeight.w600,
              ),
              side: BorderSide(
                color: _sort == 'rate' ? colors.primary : semantic.border,
              ),
              onSelected: (_) => setState(() => _sort = 'rate'),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        Row(
          children: [
            Expanded(
              child: Text(
                _useMaxRate
                    ? (isUrdu
                        ? 'زیادہ سے زیادہ ابتدائی نرخ: PKR ${_rateFormat.format(_maxRate.round())}'
                        : 'Max Starting Rate: Rs. ${_rateFormat.format(_maxRate.round())}')
                    : (isUrdu
                        ? 'زیادہ سے زیادہ ابتدائی نرخ: کوئی حد نہیں'
                        : 'Max Starting Rate: Any'),
                style: theme.textTheme.labelLarge,
              ),
            ),
            Switch(
              value: _useMaxRate,
              activeThumbColor: colors.primary,
              onChanged: (val) => setState(() => _useMaxRate = val),
            ),
          ],
        ),
        if (_useMaxRate)
          Slider(
            value: _maxRate,
            min: 500,
            max: 5000,
            divisions: 18,
            label: 'PKR ${_rateFormat.format(_maxRate.round())}',
            onChanged: (v) => setState(() => _maxRate = v),
          ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          isUrdu ? 'کم از کم ریٹنگ' : 'Minimum Rating',
          style: theme.textTheme.labelLarge,
        ),
        const SizedBox(height: AppSpacing.xs),
        Wrap(
          spacing: AppSpacing.xs,
          children: [0.0, 3.0, 4.0, 4.5].map((rating) {
            final selected = _minRating == rating;
            return ChoiceChip(
              label: Text(
                rating == 0 ? (isUrdu ? 'کوئی بھی' : 'Any') : '$rating+ ★',
              ),
              selected: selected,
              selectedColor: colors.primary,
              labelStyle: theme.textTheme.labelMedium?.copyWith(
                color: selected ? colors.onPrimary : semantic.textPrimary,
                fontWeight: FontWeight.w600,
              ),
              side: BorderSide(
                color: selected ? colors.primary : semantic.border,
              ),
              onSelected: (_) => setState(() => _minRating = rating),
            );
          }).toList(),
        ),
        const SizedBox(height: AppSpacing.sm),
        SwitchListTile.adaptive(
          contentPadding: EdgeInsets.zero,
          title: Text(isUrdu ? 'صرف تصدیق شدہ کاریگر' : 'Verified Workers Only'),
          subtitle: Text(
            isUrdu
                ? 'صرف ایڈمن سے منظور شدہ کاریگر دکھائیں'
                : 'Show only admin-approved Kaarigars',
          ),
          value: _verifiedOnly,
          activeThumbColor: colors.primary,
          onChanged: (val) => setState(() => _verifiedOnly = val),
        ),
        const SizedBox(height: AppSpacing.md),
        Row(
          children: [
            Expanded(
              child: AppButton(
                label: isUrdu ? 'ری سیٹ' : 'Reset',
                variant: AppButtonVariant.outline,
                onPressed: _reset,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              flex: 2,
              child: AppButton(
                label: isUrdu ? 'فلٹر لاگو کریں' : 'Apply Filters',
                icon: Icons.check_rounded,
                onPressed: _apply,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
