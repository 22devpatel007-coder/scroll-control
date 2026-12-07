import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

class DayUsage {
  final DateTime date;
  final int minutes;
  final int opens;

  const DayUsage({
    required this.date,
    required this.minutes,
    required this.opens,
  });
}

class UsageBarChart extends StatelessWidget {
  static const double totalHeight = 78.0;
  static const double maxBarHeight = 56.0;
  static const double minBarHeight = 2.0;
  static const double labelHeight = 16.0;

  static const List<String> _weekdays = [
    'Mon',
    'Tue',
    'Wed',
    'Thu',
    'Fri',
    'Sat',
    'Sun',
  ];

  final List<DayUsage> days;

  const UsageBarChart({
    super.key,
    required this.days,
  });

  static double computeBarHeight(int value, int maxValue) {
    if (value <= 0) return minBarHeight;
    final denom = math.max(maxValue, 1);
    final raw = (value / denom) * maxBarHeight;
    return raw.clamp(minBarHeight, maxBarHeight);
  }

  @override
  Widget build(BuildContext context) {
    final visibleDays = days.length > 7 ? days.sublist(days.length - 7) : days;
    final maxValue = visibleDays.fold<int>(
      0,
      (prev, item) => math.max(prev, item.minutes),
    );
    final summary = visibleDays.isEmpty
        ? 'No data'
        : visibleDays
            .asMap()
            .entries
            .map((e) {
              final label = e.key == visibleDays.length - 1
                  ? 'Today'
                  : _weekdays[e.value.date.weekday - 1];
              return '$label ${e.value.minutes} min';
            })
            .join(', ');

    return Semantics(
      label: 'Scroll minutes per day, last 7 days: $summary',
      child: SizedBox(
        width: double.infinity,
        height: totalHeight,
        child: CustomPaint(
          painter: _UsageBarChartPainter(
            days: visibleDays,
            maxValue: maxValue,
          ),
        ),
      ),
    );
  }
}

class _UsageBarChartPainter extends CustomPainter {
  final List<DayUsage> days;
  final int maxValue;

  const _UsageBarChartPainter({
    required this.days,
    required this.maxValue,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const slotCount = 7;
    final slotWidth = size.width / slotCount;
    final barWidth = math.min(28.0, slotWidth * 0.56);
    final startIndex = slotCount - days.length;

    for (var i = 0; i < days.length; i++) {
      final slotIndex = startIndex + i;
      final isToday = i == days.length - 1;
      final day = days[i];
      final barHeight = UsageBarChart.computeBarHeight(day.minutes, maxValue);
      final left = slotIndex * slotWidth + (slotWidth - barWidth) / 2;
      final top = UsageBarChart.maxBarHeight - barHeight;

      final barPaint = Paint()
        ..color = isToday ? AppTheme.textPrimary : AppTheme.barMuted
        ..style = PaintingStyle.fill;

      final rrect = RRect.fromRectAndRadius(
        Rect.fromLTWH(left, top, barWidth, barHeight),
        const Radius.circular(AppTheme.radiusBar),
      );
      canvas.drawRRect(rrect, barPaint);

      final labelText = isToday
          ? 'Today'
          : UsageBarChart._weekdays[day.date.weekday - 1];
      final textPainter = TextPainter(
        text: TextSpan(
          text: labelText,
          style: AppTheme.label.copyWith(
            color: isToday ? AppTheme.textPrimary : AppTheme.textSecondary,
          ),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout(maxWidth: slotWidth);

      final textX = slotIndex * slotWidth + (slotWidth - textPainter.width) / 2;
      final textY = UsageBarChart.totalHeight - UsageBarChart.labelHeight;
      textPainter.paint(canvas, Offset(textX, textY));
    }
  }

  @override
  bool shouldRepaint(covariant _UsageBarChartPainter oldDelegate) {
    return oldDelegate.days != days || oldDelegate.maxValue != maxValue;
  }
}
