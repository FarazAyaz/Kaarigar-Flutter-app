import 'package:flutter/material.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_colors.dart';

/// Kaarigar brand emblem. Long-pressing opens the hidden Design Gallery for UI review.
class AuthBrandMark extends StatelessWidget {
  const AuthBrandMark({
    super.key,
    this.size = 64,
    this.enableGalleryShortcut = true,
  });

  final double size;
  final bool enableGalleryShortcut;

  @override
  Widget build(BuildContext context) {
    final mark = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.primary, AppColors.primaryLight],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(size * 0.28),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.28),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Icon(
            Icons.handyman_rounded,
            color: Colors.white,
            size: size * 0.5,
          ),
          Positioned(
            right: size * 0.14,
            bottom: size * 0.14,
            child: Container(
              width: size * 0.22,
              height: size * 0.22,
              decoration: BoxDecoration(
                color: AppColors.accent,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 1.8),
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
