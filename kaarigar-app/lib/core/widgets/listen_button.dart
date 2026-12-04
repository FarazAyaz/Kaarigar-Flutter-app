import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';

/// W1 / W5 / WM5 warm cream-amber TTS Listen button ("Listen" / "سنیں").
class ListenButton extends StatelessWidget {
  const ListenButton({
    super.key,
    required this.onTap,
    this.isUrdu = false,
    this.compact = false,
  });

  final VoidCallback onTap;
  final bool isUrdu;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final bg = isDark ? AppColors.accentSoftDark : AppColors.accentSoftLight;
    final fg = isDark ? AppColors.accent : AppColors.electricFg;

    return Tooltip(
      message: isUrdu ? 'آواز میں سنیں' : 'Listen aloud',
      child: Material(
        color: bg,
        borderRadius: compact
            ? BorderRadius.circular(14)
            : AppSpacing.borderRadiusPill,
        child: InkWell(
          borderRadius: compact
              ? BorderRadius.circular(14)
              : AppSpacing.borderRadiusPill,
          onTap: () {
            HapticFeedback.lightImpact();
            onTap();
          },
          child: Padding(
            padding: compact
                ? const EdgeInsets.all(12)
                : const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.volume_up_rounded, size: 18, color: fg),
                if (!compact) ...[
                  const SizedBox(width: 6),
                  Text(
                    isUrdu ? 'سنیں' : 'Listen',
                    style: theme.textTheme.labelMedium?.copyWith(color: fg),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
