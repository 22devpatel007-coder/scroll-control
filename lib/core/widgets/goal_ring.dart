import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

class GoalRing extends StatelessWidget {
  static const double size = 80.0;
  static const double strokeWidth = 8.0;

  final double progress;
  final bool over;
  final Widget? child;
  final String? semanticsLabel;

  const GoalRing({
    super.key,
    required this.progress,
    required this.over,
    this.child,
    this.semanticsLabel,
  });

  double get clampedProgress => progress.isNaN ? 0.0 : progress.clamp(0.0, 1.0);

  @override
  Widget build(BuildContext context) {
    final ring = SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _GoalRingPainter(
          progress: clampedProgress,
          over: over,
        ),
        child: child != null ? Center(child: child) : null,
      ),
    );

    if (semanticsLabel == null) return ring;
    return Semantics(
      label: semanticsLabel,
      child: ring,
    );
  }
}

class _GoalRingPainter extends CustomPainter {
  final double progress;
  final bool over;

  const _GoalRingPainter({
    required this.progress,
    required this.over,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) - GoalRing.strokeWidth) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);

    final trackPaint = Paint()
      ..color = AppTheme.mutedFill
      ..style = PaintingStyle.stroke
      ..strokeWidth = GoalRing.strokeWidth
      ..strokeCap = StrokeCap.round;

    canvas.drawCircle(center, radius, trackPaint);

    if (progress > 0) {
      final progressPaint = Paint()
        ..color = over ? AppTheme.dangerText : AppTheme.textPrimary
        ..style = PaintingStyle.stroke
        ..strokeWidth = GoalRing.strokeWidth
        ..strokeCap = StrokeCap.round;

      canvas.drawArc(
        rect,
        -math.pi / 2,
        2 * math.pi * progress,
        false,
        progressPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _GoalRingPainter oldDelegate) {
    return oldDelegate.progress != progress || oldDelegate.over != over;
  }
}
