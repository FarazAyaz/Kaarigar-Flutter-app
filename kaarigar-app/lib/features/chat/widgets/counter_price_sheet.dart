import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';

/// WM3 — No-keyboard Counter-Price Bottom Sheet (+/- Rs 100 steps + presets).
class CounterPriceSheet extends StatefulWidget {
  const CounterPriceSheet({
    super.key,
    required this.initialAmount,
    this.priceMin,
    this.priceMax,
    this.isUrdu = false,
  });

  final int initialAmount;
  final int? priceMin;
  final int? priceMax;
  final bool isUrdu;

  static Future<int?> show(
    BuildContext context, {
    required int initialAmount,
    int? priceMin,
    int? priceMax,
    bool isUrdu = false,
  }) {
    return showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => CounterPriceSheet(
        initialAmount: initialAmount,
        priceMin: priceMin,
        priceMax: priceMax,
        isUrdu: isUrdu,
      ),
    );
  }

  @override
  State<CounterPriceSheet> createState() => _CounterPriceSheetState();
}

class _CounterPriceSheetState extends State<CounterPriceSheet> {
  static const _step = 100;
  static const _minAllowed = 300;
  static const _maxAllowed = 100000;
  static const _presets = [800, 1000, 1200, 1500, 2000, 3000];

  late int _amount;
  final _numFormat = NumberFormat('#,##0');

  @override
  void initState() {
    super.initState();
    final rounded = ((widget.initialAmount / _step).round() * _step)
        .clamp(_minAllowed, _maxAllowed);
    _amount = rounded;
  }

  void _adjust(int delta) {
    HapticFeedback.selectionClick();
    setState(() {
      _amount = (_amount + delta).clamp(_minAllowed, _maxAllowed);
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final sem = context.semanticColors;
    final isDark = theme.brightness == Brightness.dark;
    final aiBg = isDark ? AppColors.aiPinkDark : AppColors.aiPink;
    final aiInk = isDark ? AppColors.aiPinkInkDark : AppColors.aiPinkInk;
    final hasRange = widget.priceMin != null && widget.priceMax != null;
    final inFairRange = !hasRange ||
        (_amount >= widget.priceMin! && _amount <= widget.priceMax!);
    final aboveFair = hasRange && _amount > widget.priceMax!;

    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        child: Container(
          decoration: BoxDecoration(
            color: sem.surfaceElevated,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          ),
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 44,
                height: 4,
                decoration: BoxDecoration(
                  color: sem.border,
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              widget.isUrdu ? 'اپنی قیمت تجویز کریں' : 'Suggest a price',
              textAlign: TextAlign.center,
              style: theme.textTheme.headlineMedium,
            ),
            const SizedBox(height: 6),
            if (hasRange)
              Container(
                margin: const EdgeInsets.only(top: 6),
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: aboveFair
                      ? sem.errorSurface
                      : (inFairRange ? aiBg : sem.warningSurface),
                  borderRadius: AppSpacing.borderRadiusMd,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      aboveFair
                          ? Icons.warning_amber_rounded
                          : Icons.auto_awesome_rounded,
                      size: 16,
                      color: aboveFair ? sem.error : aiInk,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        widget.isUrdu
                            ? 'مناسب قیمت: Rs ${_numFormat.format(widget.priceMin)} – ${_numFormat.format(widget.priceMax)}'
                            : 'Fair range: Rs ${_numFormat.format(widget.priceMin)} – ${_numFormat.format(widget.priceMax)}',
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: aboveFair ? sem.error : aiInk,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _StepCircleButton(
                  icon: Icons.remove_rounded,
                  tooltip: '-Rs 100',
                  onTap: () => _adjust(-_step),
                ),
                const SizedBox(width: 12),
                Flexible(
                  child: Container(
                    constraints: const BoxConstraints(minWidth: 132),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: sem.creamCard,
                      borderRadius: AppSpacing.borderRadiusLg,
                      border: Border.all(color: sem.border),
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        'Rs ${_numFormat.format(_amount)}',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.headlineLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                _StepCircleButton(
                  icon: Icons.add_rounded,
                  tooltip: '+Rs 100',
                  onTap: () => _adjust(_step),
                ),
              ],
            ),
            const SizedBox(height: 18),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: _presets.map((preset) {
                final selected = _amount == preset;
                return ChoiceChip(
                  label: Text('Rs ${_numFormat.format(preset)}'),
                  selected: selected,
                  selectedColor: AppColors.primary,
                  labelStyle: TextStyle(
                    color: selected ? Colors.white : sem.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                  onSelected: (_) {
                    HapticFeedback.selectionClick();
                    setState(() => _amount = preset);
                  },
                );
              }).toList(),
            ),
            const SizedBox(height: 22),
            ElevatedButton(
              onPressed: () {
                HapticFeedback.mediumImpact();
                Navigator.of(context).pop(_amount);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                minimumSize: const Size.fromHeight(52),
                shape: RoundedRectangleBorder(
                  borderRadius: AppSpacing.borderRadiusMd,
                ),
              ),
              child: Text(
                widget.isUrdu
                    ? 'Rs ${_numFormat.format(_amount)} کی قیمت بھیجیں'
                    : 'Send offer — Rs ${_numFormat.format(_amount)}',
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                ),
              ),
            ),
          ],
        ),
      ),
      ),
    );
  }
}

class _StepCircleButton extends StatelessWidget {
  const _StepCircleButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.primary,
      shape: const CircleBorder(),
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: Tooltip(
          message: tooltip,
          child: SizedBox(
            width: 52,
            height: 52,
            child: Icon(icon, color: Colors.white, size: 28),
          ),
        ),
      ),
    );
  }
}
