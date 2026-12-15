import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../models/admin_console_models.dart';

/// A1 — Stacked Weekly Bookings by Trade chart rendered with Flutter CustomPainter.
class WeeklyTradeChart extends StatelessWidget {
  const WeeklyTradeChart({super.key, required this.points});

  final List<WeeklyTradePoint> points;

  static const Color _acCyan = Color(0xFF0891B2);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final sem = context.semanticColors;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 162,
          width: double.infinity,
          child: CustomPaint(
            painter: _WeeklyTradePainter(
              points: points,
              labelColor: sem.textMuted,
              trackColor: sem.border.withValues(alpha: 0.45),
              gridColor: sem.border.withValues(alpha: 0.55),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        const Wrap(
          spacing: 14,
          runSpacing: 6,
          children: [
            _LegendDot(color: AppColors.primary, label: 'Electrician'),
            _LegendDot(color: AppColors.accent, label: 'Plumber'),
            _LegendDot(color: _acCyan, label: 'AC'),
            _LegendDot(color: AppColors.slate400, label: 'Other'),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          'Last 7 days from live PostgreSQL bookings',
          style: theme.textTheme.labelSmall?.copyWith(color: sem.textMuted),
        ),
      ],
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(label, style: Theme.of(context).textTheme.labelSmall),
      ],
    );
  }
}

class _WeeklyTradePainter extends CustomPainter {
  _WeeklyTradePainter({
    required this.points,
    required this.labelColor,
    required this.trackColor,
    required this.gridColor,
  });

  final List<WeeklyTradePoint> points;
  final Color labelColor;
  final Color trackColor;
  final Color gridColor;

  static const Color _acCyan = Color(0xFF0891B2);

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty) return;

    const bottomLabelSpace = 24.0;
    final chartHeight = (size.height - bottomLabelSpace).clamp(40.0, 400.0);
    final maxTotal = points
        .map((p) => p.total)
        .fold<int>(1, (a, b) => a > b ? a : b);

    // Subtle horizontal gridlines
    final gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 0.8;
    for (final factor in [0.25, 0.5, 0.75, 1.0]) {
      final y = chartHeight * factor;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    final slotW = size.width / points.length;
    final barW = (slotW * 0.44).clamp(14.0, 26.0);

    final trackPaint = Paint()..color = trackColor.withValues(alpha: 0.45);

    for (var i = 0; i < points.length; i++) {
      final p = points[i];
      final cx = slotW * i + slotW / 2;
      final left = cx - barW / 2;

      // Subtle background bar track
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(left, 6, barW, chartHeight - 6),
          const Radius.circular(6),
        ),
        trackPaint,
      );

      final segments = <(int count, Color color)>[
        (p.ac, _acCyan),
        (p.plumber, AppColors.accent),
        (p.electrician, AppColors.primary),
        (p.other, AppColors.slate400),
      ];

      double currentBottom = chartHeight;
      for (final seg in segments) {
        if (seg.$1 <= 0) continue;
        final segH =
            ((seg.$1 / maxTotal) * (chartHeight - 10)).clamp(5.0, chartHeight);
        final top = (currentBottom - segH).clamp(4.0, chartHeight);
        final paint = Paint()..color = seg.$2;
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTRB(left, top, left + barW, currentBottom - 1.5),
            const Radius.circular(4.5),
          ),
          paint,
        );
        currentBottom = top;
      }

      // Day label
      final tp = TextPainter(
        text: TextSpan(
          text: p.label,
          style: TextStyle(
            color: labelColor,
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(cx - tp.width / 2, chartHeight + 6));
    }
  }

  @override
  bool shouldRepaint(covariant _WeeklyTradePainter oldDelegate) =>
      oldDelegate.points != points;
}
