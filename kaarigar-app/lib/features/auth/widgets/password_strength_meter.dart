import 'package:flutter/material.dart';
import '../../../core/localization/locale_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/validators.dart';

class PasswordStrengthMeter extends StatelessWidget {
  const PasswordStrengthMeter({
    super.key,
    required this.password,
  });

  final String password;

  @override
  Widget build(BuildContext context) {
    final isUrdu = context.isUrduLocale;
    final strength = AppValidators.evaluatePasswordStrength(
      password,
      isUrdu: isUrdu,
    );
    if (strength.level == PasswordStrengthLevel.empty) {
      return const SizedBox.shrink();
    }

    final theme = Theme.of(context);
    final semantic = context.semanticColors;

    final Color activeColor = switch (strength.level) {
      PasswordStrengthLevel.empty => semantic.border,
      PasswordStrengthLevel.weak => semantic.error,
      PasswordStrengthLevel.fair => AppColors.accent,
      PasswordStrengthLevel.good => theme.colorScheme.primary,
      PasswordStrengthLevel.strong => semantic.success,
    };

    final activeBars = switch (strength.level) {
      PasswordStrengthLevel.empty => 0,
      PasswordStrengthLevel.weak => 1,
      PasswordStrengthLevel.fair => 2,
      PasswordStrengthLevel.good => 3,
      PasswordStrengthLevel.strong => 4,
    };

    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.xs),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              for (int i = 1; i <= 4; i++) ...[
                Expanded(
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    height: 5,
                    decoration: BoxDecoration(
                      color: i <= activeBars ? activeColor : semantic.border,
                      borderRadius: AppSpacing.borderRadiusPill,
                    ),
                  ),
                ),
                if (i < 4) const SizedBox(width: 6),
              ],
              const SizedBox(width: AppSpacing.sm),
              Text(
                strength.label,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: activeColor,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: 4,
            children: [
              _RequirementCheck(
                label: isUrdu ? '8+ حروف' : '8+ chars',
                met: strength.hasMinLength,
              ),
              _RequirementCheck(
                label: isUrdu ? 'انگریزی حرف' : 'Letter',
                met: strength.hasLetter,
              ),
              _RequirementCheck(
                label: isUrdu ? 'ہندسہ' : 'Number',
                met: strength.hasNumber,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _RequirementCheck extends StatelessWidget {
  const _RequirementCheck({
    required this.label,
    required this.met,
  });

  final String label;
  final bool met;

  @override
  Widget build(BuildContext context) {
    final semantic = context.semanticColors;
    final color = met ? semantic.success : semantic.textMuted;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          met ? Icons.check_circle_rounded : Icons.radio_button_unchecked,
          size: 13,
          color: color,
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: color,
                fontSize: 11.5,
                fontWeight: met ? FontWeight.w600 : FontWeight.w400,
              ),
        ),
      ],
    );
  }
}
