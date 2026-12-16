import 'package:flutter/material.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/localization/locale_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';

class SkillsSelector extends StatefulWidget {
  const SkillsSelector({
    super.key,
    required this.category,
    required this.selectedSkills,
    required this.onChanged,
    this.errorText,
  });

  final ServiceCategory category;
  final List<String> selectedSkills;
  final ValueChanged<List<String>> onChanged;
  final String? errorText;

  static const Map<ServiceCategory, List<String>> suggestedSkills = {
    ServiceCategory.electrician: [
      'UPS Installation',
      'House Wiring',
      'Circuit Breaker Repair',
      'AC Wiring',
      'LED Lighting',
      'Distribution Board',
    ],
    ServiceCategory.plumber: [
      'Pipe Leak Repair',
      'Geyser Installation',
      'Water Motor Repair',
      'Bathroom Renovation',
      'Sanitary Fitting',
      'Drain Unclogging',
    ],
    ServiceCategory.ac: [
      'Split AC Service',
      'Inverter AC Gas Refill',
      'AC Water Leak Fix',
      'Compressor Repair',
      'AC Installation',
      'PCB Card Repair',
    ],
    ServiceCategory.carpenter: [
      'Custom Cabinets',
      'Door Fitting',
      'Furniture Repair',
      'Wardrobe Work',
      'Lock Installation',
      'Kitchen Woodwork',
    ],
    ServiceCategory.mechanic: [
      'Car Battery & Jumpstart',
      'Engine Diagnostics',
      'Brake & Suspension',
      'Oil Change & Tuning',
      'Bike Repair',
      'Alternator & Starter',
    ],
    ServiceCategory.painter: [
      'Interior Wall Painting',
      'Weather Shield Exterior',
      'Wood Polish',
      'Dampness Treatment',
      'Ceiling Distemper',
      'Texture Finish',
    ],
  };

  @override
  State<SkillsSelector> createState() => _SkillsSelectorState();
}

class _SkillsSelectorState extends State<SkillsSelector> {
  final _customController = TextEditingController();

  @override
  void dispose() {
    _customController.dispose();
    super.dispose();
  }

  void _toggleSkill(String skill) {
    final next = List<String>.from(widget.selectedSkills);
    final idx = next.indexWhere((s) => s.toLowerCase() == skill.toLowerCase());
    if (idx >= 0) {
      next.removeAt(idx);
    } else if (next.length < 12) {
      next.add(skill);
    }
    widget.onChanged(next);
  }

  void _addCustomSkill() {
    final text = _customController.text.trim();
    if (text.length < 2) return;
    final exists = widget.selectedSkills.any(
      (s) => s.toLowerCase() == text.toLowerCase(),
    );
    if (!exists && widget.selectedSkills.length < 12) {
      widget.onChanged([...widget.selectedSkills, text]);
    }
    _customController.clear();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final semantic = context.semanticColors;
    final isUrdu = context.isUrduLocale;
    final suggestions =
        SkillsSelector.suggestedSkills[widget.category] ?? const [];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          isUrdu
              ? '${widget.category.urduLabel} کی تجویز کردہ مہارتیں'
              : 'Suggested ${widget.category.label} Skills',
          style: theme.textTheme.labelLarge,
        ),
        const SizedBox(height: AppSpacing.xs),
        Wrap(
          spacing: AppSpacing.xs,
          runSpacing: AppSpacing.xs,
          children: suggestions.map((skill) {
            final selected = widget.selectedSkills.any(
              (s) => s.toLowerCase() == skill.toLowerCase(),
            );
            return FilterChip(
              label: Text(skill),
              selected: selected,
              onSelected: (_) => _toggleSkill(skill),
              selectedColor: colors.primaryContainer,
              checkmarkColor: colors.primary,
              side: BorderSide(
                color: selected ? colors.primary : semantic.border,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: AppSpacing.borderRadiusSm,
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: AppSpacing.md),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _customController,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _addCustomSkill(),
                decoration: InputDecoration(
                  hintText: isUrdu
                      ? 'اپنی مہارت شامل کریں (مثلاً سولر وائرنگ)'
                      : 'Add a custom skill (e.g. Solar Wiring)',
                  isDense: true,
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            IconButton.filled(
              tooltip: isUrdu ? 'مہارت شامل کریں' : 'Add skill',
              onPressed: _addCustomSkill,
              style: IconButton.styleFrom(
                backgroundColor: colors.primary,
                foregroundColor: colors.onPrimary,
                shape: RoundedRectangleBorder(
                  borderRadius: AppSpacing.borderRadiusMd,
                ),
                minimumSize: const Size(46, 46),
              ),
              icon: const Icon(Icons.add_rounded),
            ),
          ],
        ),
        if (widget.selectedSkills.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.sm),
          Text(
            isUrdu
                ? 'منتخب شدہ (${widget.selectedSkills.length}/12)'
                : 'Selected (${widget.selectedSkills.length}/12)',
            style: theme.textTheme.labelSmall?.copyWith(
              color: semantic.textSecondary,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: widget.selectedSkills.map((skill) {
              return InputChip(
                label: Text(skill),
                onDeleted: () => _toggleSkill(skill),
                deleteIconColor: semantic.textSecondary,
                backgroundColor: semantic.surfaceSubtle,
                side: BorderSide(color: semantic.border),
              );
            }).toList(),
          ),
        ],
        if (widget.errorText != null) ...[
          const SizedBox(height: AppSpacing.xs),
          Text(
            widget.errorText!,
            style: theme.textTheme.bodySmall?.copyWith(
              color: semantic.error,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ],
    );
  }
}
