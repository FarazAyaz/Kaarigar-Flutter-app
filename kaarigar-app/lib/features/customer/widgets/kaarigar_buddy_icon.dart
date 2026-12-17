import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';

/// Custom vector-drawn Kaarigar Buddy mascot combining a friendly Deep Teal
/// speech-bubble character, smiling face, Warm Amber wrench tool detail, and
/// sparkle accents — works offline and scales cleanly in light and dark modes.
class KaarigarBuddyIcon extends StatelessWidget {
  const KaarigarBuddyIcon({
    super.key,
    this.size = 38,
    this.showBadgeRing = false,
  });

  final double size;
  final bool showBadgeRing;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bubbleColor = isDark ? AppColors.primaryDarkMode : AppColors.primary;
    final bubbleHighlight =
        isDark ? const Color(0xFF2DD4BF) : const Color(0xFF14B8A6);
    final accentColor = isDark ? const Color(0xFFFBBF24) : AppColors.accent;
    final faceColor = isDark ? AppColors.slate900 : Colors.white;

    return Semantics(
      label: 'Kaarigar Buddy Assistant',
      child: SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _KaarigarBuddyPainter(
            bubbleColor: bubbleColor,
            bubbleHighlight: bubbleHighlight,
            accentColor: accentColor,
            faceColor: faceColor,
            ringColor: showBadgeRing
                ? accentColor.withValues(alpha: 0.35)
                : Colors.transparent,
          ),
        ),
      ),
    );
  }
}

class _KaarigarBuddyPainter extends CustomPainter {
  const _KaarigarBuddyPainter({
    required this.bubbleColor,
    required this.bubbleHighlight,
    required this.accentColor,
    required this.faceColor,
    required this.ringColor,
  });

  final Color bubbleColor;
  final Color bubbleHighlight;
  final Color accentColor;
  final Color faceColor;
  final Color ringColor;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    if (ringColor.a > 0) {
      final ringPaint = Paint()
        ..color = ringColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.06;
      canvas.drawCircle(Offset(w * 0.5, h * 0.5), w * 0.47, ringPaint);
    }

    // 1. Speech-bubble character body with soft gradient
    final bodyRect = Rect.fromLTWH(w * 0.10, h * 0.16, w * 0.72, h * 0.64);
    final bubbleRRect = RRect.fromRectAndRadius(
      bodyRect,
      Radius.circular(w * 0.24),
    );
    final bubblePath = Path()..addRRect(bubbleRRect);

    // Speech tail at bottom-left
    bubblePath.moveTo(w * 0.26, h * 0.76);
    bubblePath.lineTo(w * 0.16, h * 0.90);
    bubblePath.lineTo(w * 0.40, h * 0.78);
    bubblePath.close();

    final bodyPaint = Paint()
      ..shader = LinearGradient(
        colors: [bubbleHighlight, bubbleColor],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ).createShader(bodyRect);
    canvas.drawPath(bubblePath, bodyPaint);

    // 2. Cute friendly eyes + rosy/amber cheeks + happy smile
    final eyePaint = Paint()..color = faceColor;
    final eyeRadius = w * 0.055;
    canvas.drawCircle(Offset(w * 0.35, h * 0.43), eyeRadius, eyePaint);
    canvas.drawCircle(Offset(w * 0.57, h * 0.43), eyeRadius, eyePaint);

    // Tiny warm amber cheek dots
    final cheekPaint = Paint()..color = accentColor.withValues(alpha: 0.65);
    canvas.drawCircle(Offset(w * 0.27, h * 0.52), w * 0.032, cheekPaint);
    canvas.drawCircle(Offset(w * 0.65, h * 0.52), w * 0.032, cheekPaint);

    // Friendly curved smile
    final smilePaint = Paint()
      ..color = faceColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.055
      ..strokeCap = StrokeCap.round;
    final smileRect = Rect.fromCenter(
      center: Offset(w * 0.46, h * 0.51),
      width: w * 0.24,
      height: h * 0.18,
    );
    canvas.drawArc(smileRect, 0.2, math.pi - 0.4, false, smilePaint);

    // 3. Warm Amber handyman wrench badge at top-right
    final badgeCenter = Offset(w * 0.77, h * 0.24);
    final badgeRadius = w * 0.19;
    canvas.drawCircle(badgeCenter, badgeRadius, Paint()..color = accentColor);

    // Draw crisp miniature wrench silhouette inside the amber badge
    canvas.save();
    canvas.translate(badgeCenter.dx, badgeCenter.dy);
    canvas.rotate(-math.pi / 4);
    final wrenchPaint = Paint()
      ..color = AppColors.slate900
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.05
      ..strokeCap = StrokeCap.round;
    // Wrench handle
    canvas.drawLine(
      Offset(-badgeRadius * 0.45, 0),
      Offset(badgeRadius * 0.25, 0),
      wrenchPaint,
    );
    // Open C-jaw head
    final jawRect = Rect.fromCircle(
      center: Offset(badgeRadius * 0.38, 0),
      radius: badgeRadius * 0.26,
    );
    canvas.drawArc(jawRect, 0.7, math.pi * 1.55, false, wrenchPaint);
    canvas.restore();

    // 4. Tasteful 4-point sparkle accent at top-left
    _drawSparkle(
      canvas,
      Offset(w * 0.14, h * 0.14),
      w * 0.085,
      accentColor,
    );
  }

  void _drawSparkle(Canvas canvas, Offset c, double r, Color color) {
    final path = Path()
      ..moveTo(c.dx, c.dy - r)
      ..quadraticBezierTo(c.dx, c.dy, c.dx + r, c.dy)
      ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy + r)
      ..quadraticBezierTo(c.dx, c.dy, c.dx - r, c.dy)
      ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy - r)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _KaarigarBuddyPainter oldDelegate) {
    return oldDelegate.bubbleColor != bubbleColor ||
        oldDelegate.accentColor != accentColor ||
        oldDelegate.faceColor != faceColor;
  }
}

/// Compact Deep Teal floating button for launching Kaarigar Buddy (Guests & Customers).
class KaarigarBuddyFab extends StatelessWidget {
  const KaarigarBuddyFab({
    super.key,
    required this.onTap,
    required this.tooltip,
    this.label = 'Kaarigar Buddy',
  });

  final VoidCallback onTap;
  final String tooltip;
  final String label;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? AppColors.primaryDark : AppColors.primary;
    final borderColor = Colors.white.withValues(alpha: isDark ? 0.22 : 0.18);

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.9, end: 1.0),
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutBack,
      builder: (context, scale, child) =>
          Transform.scale(scale: scale, child: child),
      child: Tooltip(
        message: tooltip,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 190),
          child: Material(
            color: bg,
            elevation: 5,
            shadowColor: AppColors.primary.withValues(alpha: 0.35),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
              side: BorderSide(color: borderColor, width: 1),
            ),
            child: InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(18),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(2),
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                      ),
                      child: const KaarigarBuddyIcon(size: 26),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.labelLarge?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                            ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Compact Warm Amber floating button for launching Voice Booking on Customer Home.
class VoiceBookingFab extends StatelessWidget {
  const VoiceBookingFab({
    super.key,
    required this.onTap,
    required this.tooltip,
    this.label = 'Voice Booking',
  });

  final VoidCallback onTap;
  final String tooltip;
  final String label;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? const Color(0xFFFBBF24) : AppColors.accent;

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.9, end: 1.0),
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutBack,
      builder: (context, scale, child) =>
          Transform.scale(scale: scale, child: child),
      child: Tooltip(
        message: tooltip,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 190),
          child: Material(
            color: bg,
            elevation: 5,
            shadowColor: AppColors.accent.withValues(alpha: 0.35),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
            ),
            child: InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(18),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.mic_rounded,
                      size: 20,
                      color: AppColors.slate900,
                    ),
                    const SizedBox(width: 7),
                    Flexible(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.labelLarge?.copyWith(
                              color: AppColors.slate900,
                              fontWeight: FontWeight.w800,
                              fontSize: 13,
                            ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
