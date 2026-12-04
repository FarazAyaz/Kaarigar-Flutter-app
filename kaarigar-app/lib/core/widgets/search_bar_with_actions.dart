import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';

/// M1-style pill search bar with Voice Mic button, Camera hint icon, and Amber arrow submit button.
class SearchBarWithActions extends StatelessWidget {
  const SearchBarWithActions({
    super.key,
    required this.controller,
    this.hintText = 'Fan not working, pipe leak...',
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
    final iconTileBg = isDark ? AppColors.slate700 : AppColors.lavender;
    final iconFg = isDark ? Colors.white : AppColors.primaryDark;

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isDark ? AppColors.slate700 : AppColors.warmBeige,
        ),
        boxShadow: AppSpacing.cardShadow(theme.brightness),
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: controller,
              textInputAction: TextInputAction.search,
              onSubmitted: onSubmit,
              onChanged: onChanged,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: isDark ? Colors.white : AppColors.primaryDark,
              ),
              decoration: InputDecoration(
                hintText: hintText,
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
          const SizedBox(width: 6),
          // Mic Button (Voice Booking Assistant)
          _SquareActionButton(
            tooltip: micEnabled ? 'Voice booking assistant' : 'Voice coming soon',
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
          const SizedBox(width: 6),
          // Camera Button (shown as in M1)
          _SquareActionButton(
            tooltip: cameraEnabled ? 'Scan photo' : 'Photo diagnosis (coming soon)',
            backgroundColor: iconTileBg,
            iconColor: cameraEnabled ? iconFg : iconFg.withValues(alpha: 0.35),
            icon: Icons.camera_alt_outlined,
            onTap: cameraEnabled ? onCameraTap : null,
          ),
          const SizedBox(width: 6),
          // Amber Arrow CTA Button (exact M1)
          Material(
            color: AppColors.accent,
            borderRadius: BorderRadius.circular(14),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () {
                HapticFeedback.lightImpact();
                onSubmit?.call(controller.text);
              },
              child: const SizedBox(
                width: 44,
                height: 44,
                child: Icon(
                  Icons.arrow_forward_rounded,
                  color: AppColors.primaryDark,
                  size: 22,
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
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: SizedBox(
            width: 40,
            height: 40,
            child: Icon(icon, size: 20, color: iconColor),
          ),
        ),
      ),
    );
  }
}
