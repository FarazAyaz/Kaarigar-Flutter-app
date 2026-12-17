import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../localization/locale_provider.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';

/// Clean elevated search pill with search icon, Voice Mic, Camera AI Diagnosis, and action CTA.
class SearchBarWithActions extends StatelessWidget {
  const SearchBarWithActions({
    super.key,
    required this.controller,
    this.hintText = 'Search services, electrician, AC...',
    this.onSubmit,
    this.onChanged,
    this.onMicTap,
    this.onCameraTap,
    this.micEnabled = true,
    this.cameraEnabled = false,
  });

  final TextEditingController controller;
  final String hintText;
  final ValueChanged<String>? onSubmit;
  final ValueChanged<String>? onChanged;
  final VoidCallback? onMicTap;
  final VoidCallback? onCameraTap;
  final bool micEnabled;
  final bool cameraEnabled;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final bg = isDark ? AppColors.slate800 : Colors.white;
    final iconTileBg = isDark
        ? AppColors.primaryContainerDark
        : AppColors.primarySurfaceLight;
    final iconFg = isDark ? AppColors.primaryDarkMode : AppColors.primary;

    return Container(
      padding: const EdgeInsetsDirectional.fromSTEB(12, 5, 5, 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? const Color(0xFF283548) : AppColors.slate200,
        ),
        boxShadow: AppSpacing.cardShadow(theme.brightness),
      ),
      child: Row(
        children: [
          Icon(
            Icons.search_rounded,
            size: 20,
            color: isDark ? AppColors.slate400 : AppColors.slate400,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              controller: controller,
              textInputAction: TextInputAction.search,
              onSubmitted: onSubmit,
              onChanged: onChanged,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: isDark ? Colors.white : AppColors.slate900,
              ),
              decoration: InputDecoration(
                hintText: hintText == 'Search services, electrician, AC...'
                    ? context.tr(
                        'Search services, electrician, AC...',
                        'سروسز، الیکٹریشن، اے سی تلاش کریں...',
                      )
                    : hintText,
                hintStyle: theme.textTheme.bodyMedium?.copyWith(
                  color: AppColors.slate400,
                ),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                filled: false,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(vertical: 10),
              ),
            ),
          ),
          const SizedBox(width: 4),
          _SquareActionButton(
            tooltip: micEnabled
                ? context.tr('Voice booking assistant', 'آواز سے بکنگ اسسٹنٹ')
                : context.tr(
                    'Sign in to use voice assistant',
                    'وائس اسسٹنٹ کے لیے سائن ان کریں',
                  ),
            backgroundColor: iconTileBg,
            iconColor: micEnabled ? iconFg : iconFg.withValues(alpha: 0.4),
            icon: Icons.mic_none_rounded,
            onTap: micEnabled
                ? () {
                    HapticFeedback.lightImpact();
                    onMicTap?.call();
                  }
                : null,
          ),
          const SizedBox(width: 5),
          _SquareActionButton(
            tooltip: cameraEnabled
                ? context.tr('AI photo diagnosis', 'تصویر سے AI تشخیص')
                : context.tr(
                    'Sign in for AI diagnosis',
                    'AI تشخیص کے لیے سائن ان کریں',
                  ),
            backgroundColor: iconTileBg,
            iconColor: cameraEnabled ? iconFg : iconFg.withValues(alpha: 0.35),
            icon: Icons.camera_alt_outlined,
            onTap: cameraEnabled
                ? () {
                    HapticFeedback.lightImpact();
                    onCameraTap?.call();
                  }
                : null,
          ),
          const SizedBox(width: 5),
          Material(
            color: AppColors.accent,
            borderRadius: BorderRadius.circular(12),
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () {
                HapticFeedback.lightImpact();
                onSubmit?.call(controller.text);
              },
              child: const SizedBox(
                width: 40,
                height: 40,
                child: Icon(
                  Icons.arrow_forward_rounded,
                  color: AppColors.slate900,
                  size: 20,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SquareActionButton extends StatelessWidget {
  const _SquareActionButton({
    required this.tooltip,
    required this.backgroundColor,
    required this.iconColor,
    required this.icon,
    this.onTap,
  });

  final String tooltip;
  final Color backgroundColor;
  final Color iconColor;
  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(11),
        child: InkWell(
          borderRadius: BorderRadius.circular(11),
          onTap: onTap,
          child: SizedBox(
            width: 38,
            height: 38,
            child: Icon(icon, size: 19, color: iconColor),
          ),
        ),
      ),
    );
  }
}
