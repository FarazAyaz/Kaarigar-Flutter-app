import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';

enum AppButtonVariant { primary, secondary, outline, danger }

enum AppButtonSize { medium, large }

class AppButton extends StatelessWidget {
  const AppButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.variant = AppButtonVariant.primary,
    this.size = AppButtonSize.large,
    this.icon,
    this.trailingIcon,
    this.isLoading = false,
    this.fullWidth = true,
  });

  final String label;
  final VoidCallback? onPressed;
  final AppButtonVariant variant;
  final AppButtonSize size;
  final IconData? icon;
  final IconData? trailingIcon;
  final bool isLoading;
  final bool fullWidth;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final semantic = context.semanticColors;
    final isEnabled = onPressed != null && !isLoading;

    final height = size == AppButtonSize.large ? 52.0 : 42.0;
    final horizontalPadding =
        size == AppButtonSize.large ? AppSpacing.lg : AppSpacing.md;

    Color backgroundColor;
    Color foregroundColor;
    BorderSide? borderSide;

    switch (variant) {
      case AppButtonVariant.primary:
        backgroundColor = colors.primary;
        foregroundColor = colors.onPrimary;
        borderSide = null;
      case AppButtonVariant.secondary:
        backgroundColor = AppColors.accent;
        foregroundColor = AppColors.slate900;
        borderSide = null;
      case AppButtonVariant.danger:
        backgroundColor = semantic.error;
        foregroundColor = Colors.white;
        borderSide = null;
      case AppButtonVariant.outline:
        backgroundColor = Colors.transparent;
        foregroundColor = colors.primary;
        borderSide = BorderSide(
          color: isEnabled ? colors.primary.withValues(alpha: 0.7) : semantic.border,
          width: 1.4,
        );
    }

    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
      side: borderSide ?? BorderSide.none,
    );

    final child = isLoading
        ? SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(
              strokeWidth: 2.2,
              valueColor: AlwaysStoppedAnimation<Color>(foregroundColor),
            ),
          )
        : Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[
                Icon(icon, size: size == AppButtonSize.large ? 19 : 17),
                const SizedBox(width: AppSpacing.xs),
              ],
              Flexible(
                child: Text(
                  label,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: foregroundColor,
                    fontSize: size == AppButtonSize.large ? 15 : 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (trailingIcon != null) ...[
                const SizedBox(width: AppSpacing.xs),
                Icon(trailingIcon, size: size == AppButtonSize.large ? 19 : 17),
              ],
            ],
          );

    final style = ButtonStyle(
      minimumSize: WidgetStatePropertyAll(
        Size(fullWidth ? double.infinity : 0, height),
      ),
      padding: WidgetStatePropertyAll(
        EdgeInsets.symmetric(horizontal: horizontalPadding),
      ),
      backgroundColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.disabled)) {
          return variant == AppButtonVariant.outline
              ? Colors.transparent
              : backgroundColor.withValues(alpha: 0.45);
        }
        return backgroundColor;
      }),
      foregroundColor: WidgetStatePropertyAll(foregroundColor),
      elevation: const WidgetStatePropertyAll(0),
      shape: WidgetStatePropertyAll(shape),
      overlayColor: WidgetStatePropertyAll(
        foregroundColor.withValues(alpha: 0.08),
      ),
    );

    final button = ElevatedButton(
      onPressed: isEnabled
          ? () {
              HapticFeedback.lightImpact();
              onPressed?.call();
            }
          : null,
      style: style,
      child: child,
    );

    return fullWidth ? SizedBox(width: double.infinity, child: button) : button;
  }
}
