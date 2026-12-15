import 'package:flutter/material.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_colors.dart';

/// Kaarigar House + Wrench Brand Mark matching the commercial Deep Teal & Warm Amber logo.
/// Long-pressing opens the hidden Design Gallery for UI review.
class AuthBrandMark extends StatelessWidget {
  const AuthBrandMark({
    super.key,
    this.size = 64,
    this.enableGalleryShortcut = true,
    this.onDarkBackground = false,
  });

  final double size;
  final bool enableGalleryShortcut;
  final bool onDarkBackground;

  @override
  Widget build(BuildContext context) {
    final mark = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: onDarkBackground
            ? LinearGradient(
                colors: [
                  Colors.white.withValues(alpha: 0.2),
                  Colors.white.withValues(alpha: 0.1),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              )
            : const LinearGradient(
                colors: [AppColors.primary, AppColors.primaryDark],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
        borderRadius: BorderRadius.circular(size * 0.28),
        border: onDarkBackground
            ? Border.all(color: Colors.white.withValues(alpha: 0.3), width: 1.5)
            : null,
        boxShadow: onDarkBackground
            ? null
            : [
                BoxShadow(
                  color: AppColors.primary.withValues(alpha: 0.26),
                  blurRadius: 18,
                  offset: const Offset(0, 8),
                ),
              ],
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Icon(
            Icons.home_rounded,
            color: Colors.white,
            size: size * 0.56,
          ),
          Positioned(
            right: size * 0.13,
            bottom: size * 0.13,
            child: Container(
              width: size * 0.34,
              height: size * 0.34,
              decoration: BoxDecoration(
                color: AppColors.accent,
                shape: BoxShape.circle,
                border: Border.all(
                  color: onDarkBackground ? AppColors.primaryDark : Colors.white,
                  width: 1.8,
                ),
              ),
              child: Icon(
                Icons.build_rounded,
                size: size * 0.18,
                color: AppColors.slate900,
              ),
            ),
          ),
        ],
      ),
    );

    if (!enableGalleryShortcut) return mark;

    return GestureDetector(
      onLongPress: () =>
          Navigator.of(context).pushNamed(AppRoutes.designGallery),
      child: mark,
    );
  }
}
