import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

class FeedlockLogo extends StatelessWidget {
  final double size;
  final Color color;
  final Color checkColor;

  const FeedlockLogo({
    super.key,
    this.size = 24,
    this.color = AppTheme.success,
    this.checkColor = AppTheme.background,
  });

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _FeedlockLogoPainter(
            color: color,
            checkColor: checkColor,
          ),
        ),
      ),
    );
  }
}

class _FeedlockLogoPainter extends CustomPainter {
  final Color color;
  final Color checkColor;

  const _FeedlockLogoPainter({
    required this.color,
    required this.checkColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / 64.0;
    final sy = size.height / 64.0;

    canvas.save();
    canvas.scale(sx, sy);

    final shieldPath = Path()
      ..moveTo(32, 8)
      ..lineTo(12, 16.5)
      ..lineTo(12, 30.5)
      ..cubicTo(12, 43.2, 20.5, 52.8, 32, 56.5)
      ..cubicTo(43.5, 52.8, 52, 43.2, 52, 30.5)
      ..lineTo(52, 16.5)
      ..close();

    final shieldPaint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    canvas.drawPath(shieldPath, shieldPaint);

    final checkPath = Path()
      ..moveTo(22.5, 32.5)
      ..lineTo(28.8, 38.8)
      ..lineTo(41.5, 26.0);

    final checkPaint = Paint()
      ..color = checkColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5.2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    canvas.drawPath(checkPath, checkPaint);

    canvas.restore();
  }

  @override
  bool shouldRepaint(_FeedlockLogoPainter oldDelegate) {
    return oldDelegate.color != color || oldDelegate.checkColor != checkColor;
  }
}
