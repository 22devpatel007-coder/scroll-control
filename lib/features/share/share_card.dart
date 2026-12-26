import 'dart:math' as math;
import 'dart:ui' show PathMetric;
import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../models/share_data.dart';

class ShareCard extends StatelessWidget {
  final SharePeriod period;
  final ShareCardData data;
  final List<String> dayInitials;

  const ShareCard({
    super.key,
    required this.period,
    required this.data,
    this.dayInitials = const [],
  });

  static const double cardWidth = 270;
  static const double cardHeight = 480;

  static const double _cardRadius = 24;
  static const double _towerAreaHeight = 96;
  static const double _maxTowerHeight = 82;
  static const double _minTowerHeight = 16;
  static const double _mountainAreaHeight = 112;
  static const List<String> _fallbackInitials = [
    'M',
    'T',
    'W',
    'T',
    'F',
    'S',
    'S',
  ];
  static const List<FontFeature> _tabular = [FontFeature.tabularFigures()];

  @override
  Widget build(BuildContext context) {
    final hasSavedHero = data.savedMinutes != null && data.savedMinutes! > 0;
    final headline = _headlineFor(period, hasSavedHero, data.focusDays);
    final heroText = _heroTextFor(period, hasSavedHero, data);
    final heroCaption = _heroCaptionFor(period, hasSavedHero);
    final ctaText = _ctaTextFor(period);
    final streakText =
        '${data.streak} ${data.streak == 1 ? 'day' : 'days'}';

    return MediaQuery(
      data: MediaQuery.of(context).copyWith(textScaler: TextScaler.noScaling),
      child: Container(
        width: cardWidth,
        height: cardHeight,
        decoration: BoxDecoration(
          color: AppTheme.background,
          borderRadius: BorderRadius.circular(_cardRadius),
        ),
        clipBehavior: Clip.antiAlias,
        padding: const EdgeInsets.all(AppTheme.space20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildTopRow(streakText),
            const Spacer(flex: 3),
            _buildCenterHero(
              headline: headline,
              heroText: heroText,
              heroCaption: heroCaption,
            ),
            const Spacer(flex: 2),
            _buildArtSection(),
            const Spacer(flex: 2),
            _buildStatsRow(),
            const Spacer(flex: 2),
            _buildBottomButton(ctaText),
          ],
        ),
      ),
    );
  }

  static String _headlineFor(
    SharePeriod period,
    bool hasSavedHero,
    int focusDays,
  ) {
    switch (period) {
      case SharePeriod.daily:
        return hasSavedHero ? 'Yesterday I chose me.' : 'Building my focus.';
      case SharePeriod.weekly:
        return hasSavedHero ? 'Instagram lost. I won.' : 'Building my focus.';
      case SharePeriod.monthly:
        return (hasSavedHero && focusDays >= 20)
            ? 'I reached the summit.'
            : 'I am climbing.';
    }
  }

  static String _heroTextFor(
    SharePeriod period,
    bool hasSavedHero,
    ShareCardData data,
  ) {
    if (hasSavedHero) {
      return _formatSavedMinutes(data.savedMinutes!);
    }
    if (period == SharePeriod.daily) {
      return '${data.usedMinutes ?? 0} min';
    }
    return '${data.focusDays} ${data.focusDays == 1 ? 'focus day' : 'focus days'}';
  }

  static String _heroCaptionFor(SharePeriod period, bool hasSavedHero) {
    switch (period) {
      case SharePeriod.daily:
        return hasSavedHero ? 'won back yesterday' : 'on Instagram yesterday';
      case SharePeriod.weekly:
        return hasSavedHero ? 'back in my life this week' : 'this week';
      case SharePeriod.monthly:
        return hasSavedHero ? 'won back this month' : 'this month';
    }
  }

  static String _ctaTextFor(SharePeriod period) {
    switch (period) {
      case SharePeriod.daily:
        return 'Can you match it?';
      case SharePeriod.weekly:
        return 'Beat my streak. Try Feedlock';
      case SharePeriod.monthly:
        return 'Start your climb on Feedlock';
    }
  }

  static String _formatSavedMinutes(int minutes) {
    if (minutes < 60) return '$minutes min';
    final hours = minutes ~/ 60;
    final rem = minutes % 60;
    if (rem == 0) return '${hours}h';
    return '${hours}h ${rem}m';
  }

  Widget _buildTopRow(String streakText) {
    return Row(
      children: [
        Expanded(
          child: Text(
            'Feedlock',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTheme.section.copyWith(
              fontSize: 15,
              height: 1.2,
              fontWeight: FontWeight.w600,
              letterSpacing: -0.2,
              color: AppTheme.textPrimary,
            ),
          ),
        ),
        const SizedBox(width: AppTheme.space8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: AppTheme.surface,
            borderRadius: BorderRadius.circular(AppTheme.radiusChip),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.local_fire_department_outlined,
                size: 13,
                color: AppTheme.textPrimary,
              ),
              const SizedBox(width: AppTheme.space4),
              Text(
                streakText,
                maxLines: 1,
                style: AppTheme.label.copyWith(
                  fontSize: 11,
                  height: 1.1,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.textPrimary,
                  fontFeatures: _tabular,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildCenterHero({
    required String headline,
    required String heroText,
    required String heroCaption,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          headline,
          textAlign: TextAlign.center,
          maxLines: 1,
          style: AppTheme.caption.copyWith(
            fontSize: 13,
            height: 1.3,
            fontWeight: FontWeight.w600,
            color: AppTheme.textPrimary,
          ),
        ),
        const SizedBox(height: AppTheme.space8),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            heroText,
            textAlign: TextAlign.center,
            maxLines: 1,
            softWrap: false,
            style: AppTheme.hero.copyWith(
              fontSize: 50,
              height: 1.06,
              fontWeight: FontWeight.w600,
              letterSpacing: -1.8,
              color: AppTheme.textPrimary,
              fontFeatures: _tabular,
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          heroCaption,
          textAlign: TextAlign.center,
          maxLines: 2,
          style: AppTheme.caption.copyWith(
            fontSize: 12.5,
            height: 1.3,
            color: AppTheme.textSecondary,
          ),
        ),
      ],
    );
  }

  Widget _buildArtSection() {
    switch (period) {
      case SharePeriod.daily:
        final day = data.days.isNotEmpty
            ? data.days.last
            : const ShareCardDay(used: null, focus: false);
        return SizedBox(
          height: _towerAreaHeight + 2,
          width: double.infinity,
          child: CustomPaint(
            painter: _DailyTowerPainter(
              day: day,
              reference: data.reference,
              maxTowerHeight: _maxTowerHeight,
              minTowerHeight: _minTowerHeight,
            ),
          ),
        );
      case SharePeriod.weekly:
        final initials =
            dayInitials.length == 7 ? dayInitials : _fallbackInitials;
        final days = _lastSevenDays(data.days);
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              height: _towerAreaHeight + 2,
              width: double.infinity,
              child: CustomPaint(
                painter: _WeeklyTowersPainter(
                  days: days,
                  reference: data.reference,
                  maxTowerHeight: _maxTowerHeight,
                  minTowerHeight: _minTowerHeight,
                ),
              ),
            ),
            const SizedBox(height: 6),
            Row(
              children: List.generate(7, (i) {
                final isRecorded = days[i].used != null || days[i].focus;
                return Expanded(
                  child: Text(
                    initials[i],
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    style: AppTheme.label.copyWith(
                      fontSize: 11,
                      height: 1.2,
                      fontWeight: FontWeight.w600,
                      color: isRecorded
                          ? AppTheme.textPrimary
                          : AppTheme.textSecondary,
                    ),
                  ),
                );
              }),
            ),
          ],
        );
      case SharePeriod.monthly:
        final days = _lastThirtyDays(data.days);
        return SizedBox(
          height: _mountainAreaHeight,
          width: double.infinity,
          child: CustomPaint(
            painter: _MountainClimbPainter(days: days),
          ),
        );
    }
  }

  static List<ShareCardDay> _lastSevenDays(List<ShareCardDay> source) {
    if (source.length >= 7) {
      return source.sublist(source.length - 7);
    }
    return List<ShareCardDay>.generate(7, (i) {
      if (i < source.length) return source[i];
      return const ShareCardDay(used: null, focus: false);
    });
  }

  static List<ShareCardDay> _lastThirtyDays(List<ShareCardDay> source) {
    if (source.length >= 30) {
      return source.sublist(source.length - 30);
    }
    final paddingCount = 30 - source.length;
    return [
      for (int i = 0; i < paddingCount; i++)
        const ShareCardDay(used: null, focus: false),
      ...source,
    ];
  }

  Widget _buildStatsRow() {
    final bool showSteps = data.stepsDone != null && data.stepsTotal != null;

    final List<Widget> cells = [];
    if (period == SharePeriod.monthly) {
      cells.add(
        Expanded(
          child: _StatColumn(
            value: '${data.focusDays}/30',
            label: 'Focus days',
          ),
        ),
      );
      cells.add(_verticalDivider());
      cells.add(
        Expanded(
          child: _StatColumn(
            value: '${data.tasksDone}',
            label: 'Tasks',
          ),
        ),
      );
      cells.add(_verticalDivider());
      cells.add(
        Expanded(
          child: _StatColumn(
            value: 'Lv ${data.level}',
            label: data.levelName,
          ),
        ),
      );
    } else {
      cells.add(
        Expanded(
          child: _StatColumn(
            value: '${data.tasksDone}',
            label: 'Tasks',
          ),
        ),
      );
      if (showSteps) {
        cells.add(_verticalDivider());
        cells.add(
          Expanded(
            child: _StatColumn(
              value: '${data.stepsDone}/${data.stepsTotal}',
              label: 'Steps',
            ),
          ),
        );
      }
      cells.add(_verticalDivider());
      cells.add(
        Expanded(
          child: _StatColumn(
            value: 'Lv ${data.level}',
            label: data.levelName,
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.only(top: AppTheme.space12),
      decoration: const BoxDecoration(
        border: Border(
          top: BorderSide(
            color: AppTheme.divider,
            width: AppTheme.borderWidth,
          ),
        ),
      ),
      child: Row(children: cells),
    );
  }

  Widget _verticalDivider() {
    return Container(
      width: AppTheme.borderWidth,
      height: 28,
      color: AppTheme.divider,
    );
  }

  Widget _buildBottomButton(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: AppTheme.textPrimary,
        borderRadius: BorderRadius.circular(AppTheme.radiusButton),
      ),
      alignment: Alignment.center,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          text,
          maxLines: 1,
          softWrap: false,
          style: AppTheme.label.copyWith(
            fontSize: 12.5,
            height: 1.15,
            fontWeight: FontWeight.w600,
            color: AppTheme.textOnLight,
          ),
        ),
      ),
    );
  }
}

class _StatColumn extends StatelessWidget {
  final String value;
  final String label;

  const _StatColumn({
    required this.value,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppTheme.space4),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              maxLines: 1,
              softWrap: false,
              style: AppTheme.item.copyWith(
                fontSize: 16,
                height: 1.2,
                fontWeight: FontWeight.w600,
                color: AppTheme.textPrimary,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              maxLines: 1,
              softWrap: false,
              style: AppTheme.caption.copyWith(
                fontSize: 11,
                height: 1.2,
                color: AppTheme.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DailyTowerPainter extends CustomPainter {
  final ShareCardDay day;
  final int reference;
  final double maxTowerHeight;
  final double minTowerHeight;

  const _DailyTowerPainter({
    required this.day,
    required this.reference,
    required this.maxTowerHeight,
    required this.minTowerHeight,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final groundY = size.height - 2;
    final groundPaint = Paint()..color = AppTheme.divider;

    final used = day.used;
    if (used != null) {
      final saved = math.max(reference - used, 0);
      final double height;
      if (reference <= 0) {
        height = minTowerHeight;
      } else {
        final ratio = (saved / reference).clamp(0.0, 1.0);
        height = minTowerHeight + (maxTowerHeight - minTowerHeight) * ratio;
      }

      const towerWidth = 52.0;
      final centerX = size.width / 2;
      final left = centerX - towerWidth / 2;
      final topY = groundY - height;

      final towerPaint = Paint()..color = AppTheme.divider;
      final windowPaint = Paint()
        ..color = day.focus
            ? AppTheme.success
            : AppTheme.textSecondary.withValues(alpha: 0.25);

      final towerRect = RRect.fromRectAndCorners(
        Rect.fromLTWH(left, topY, towerWidth, height),
        topLeft: const Radius.circular(AppTheme.radiusBar),
        topRight: const Radius.circular(AppTheme.radiusBar),
      );
      canvas.drawRRect(towerRect, towerPaint);

      const winW = 7.0;
      const winH = 6.0;
      const gapX = 6.0;
      const gapY = 6.0;
      const cols = 3;
      final gridWidth = winW * cols + gapX * (cols - 1);
      final startX = centerX - gridWidth / 2;

      for (double y = topY + 7.0; y + winH <= groundY - 5.0; y += winH + gapY) {
        for (int col = 0; col < cols; col++) {
          final wx = startX + col * (winW + gapX);
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromLTWH(wx, y, winW, winH),
              const Radius.circular(1.2),
            ),
            windowPaint,
          );
        }
      }
    }

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(0, groundY, size.width, 2),
        const Radius.circular(1),
      ),
      groundPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _DailyTowerPainter oldDelegate) {
    return oldDelegate.day.used != day.used ||
        oldDelegate.day.focus != day.focus ||
        oldDelegate.reference != reference ||
        oldDelegate.maxTowerHeight != maxTowerHeight ||
        oldDelegate.minTowerHeight != minTowerHeight;
  }
}

class _WeeklyTowersPainter extends CustomPainter {
  final List<ShareCardDay> days;
  final int reference;
  final double maxTowerHeight;
  final double minTowerHeight;

  const _WeeklyTowersPainter({
    required this.days,
    required this.reference,
    required this.maxTowerHeight,
    required this.minTowerHeight,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final slotWidth = size.width / 7;
    final groundY = size.height - 2;

    final savedValues = List<int?>.generate(7, (i) {
      final used = days[i].used;
      if (used == null) return null;
      return math.max(reference - used, 0);
    });

    int maxSaved = 0;
    for (final s in savedValues) {
      if (s != null && s > maxSaved) maxSaved = s;
    }

    int latestFocusIndex = -1;
    for (int i = 0; i < days.length; i++) {
      if (days[i].focus) latestFocusIndex = i;
    }

    final towerPaint = Paint()..color = AppTheme.divider;
    final litWindowPaint = Paint()..color = AppTheme.success;
    final dimWindowPaint = Paint()
      ..color = AppTheme.textSecondary.withValues(alpha: 0.25);
    final groundPaint = Paint()..color = AppTheme.divider;
    final polePaint = Paint()
      ..color = AppTheme.textPrimary
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round;
    final flagPaint = Paint()..color = AppTheme.success;

    final towerWidth = slotWidth * 0.68;

    for (int i = 0; i < 7; i++) {
      final saved = savedValues[i];
      final centerX = slotWidth * (i + 0.5);
      double topY = groundY;

      if (saved != null) {
        final double height;
        if (maxSaved == 0) {
          height = minTowerHeight;
        } else {
          height = minTowerHeight +
              (maxTowerHeight - minTowerHeight) * (saved / maxSaved);
        }
        topY = groundY - height;
        final left = centerX - towerWidth / 2;

        final towerRect = RRect.fromRectAndCorners(
          Rect.fromLTWH(left, topY, towerWidth, height),
          topLeft: const Radius.circular(3.5),
          topRight: const Radius.circular(3.5),
        );
        canvas.drawRRect(towerRect, towerPaint);

        final windowPaint = days[i].focus ? litWindowPaint : dimWindowPaint;
        const winW = 4.5;
        const winH = 5.0;
        const gapX = 4.0;
        const gapY = 5.0;
        final gridWidth = winW * 2 + gapX;
        final startX = centerX - gridWidth / 2;

        for (double y = topY + 5.0; y + winH <= groundY - 4.0; y += winH + gapY) {
          for (int col = 0; col < 2; col++) {
            final wx = startX + col * (winW + gapX);
            canvas.drawRRect(
              RRect.fromRectAndRadius(
                Rect.fromLTWH(wx, y, winW, winH),
                const Radius.circular(1.0),
              ),
              windowPaint,
            );
          }
        }
      }

      if (i == latestFocusIndex) {
        final poleTopY = topY - 12;
        canvas.drawLine(
          Offset(centerX, topY),
          Offset(centerX, poleTopY),
          polePaint,
        );
        final pennant = Path()
          ..moveTo(centerX, poleTopY)
          ..lineTo(centerX + 8.5, poleTopY + 3.2)
          ..lineTo(centerX, poleTopY + 6.5)
          ..close();
        canvas.drawPath(pennant, flagPaint);
      }
    }

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(0, groundY, size.width, 2),
        const Radius.circular(1),
      ),
      groundPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _WeeklyTowersPainter oldDelegate) {
    if (oldDelegate.reference != reference ||
        oldDelegate.maxTowerHeight != maxTowerHeight ||
        oldDelegate.minTowerHeight != minTowerHeight ||
        oldDelegate.days.length != days.length) {
      return true;
    }
    for (int i = 0; i < days.length; i++) {
      if (oldDelegate.days[i].used != days[i].used ||
          oldDelegate.days[i].focus != days[i].focus) {
        return true;
      }
    }
    return false;
  }
}

class _MountainClimbPainter extends CustomPainter {
  final List<ShareCardDay> days;

  const _MountainClimbPainter({required this.days});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final baseY = h - 2;
    final summitX = w * 0.74;
    final summitY = h * 0.19;

    // Clean mountain silhouette polygon
    final mountain = Path()
      ..moveTo(0, baseY)
      ..lineTo(w * 0.15, h * 0.67)
      ..lineTo(w * 0.36, h * 0.43)
      ..lineTo(summitX, summitY)
      ..lineTo(w, baseY)
      ..close();

    canvas.drawPath(
      mountain,
      Paint()..color = AppTheme.surface,
    );

    // Subtle ground baseline
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(0, baseY, w, 2),
        const Radius.circular(1),
      ),
      Paint()..color = AppTheme.divider,
    );

    // Winding switchback ascent path from base (oldest) to summit (newest)
    final ascentPath = Path()
      ..moveTo(w * 0.08, h * 0.88)
      ..lineTo(w * 0.58, h * 0.79)
      ..quadraticBezierTo(w * 0.65, h * 0.77, w * 0.59, h * 0.71)
      ..lineTo(w * 0.31, h * 0.62)
      ..quadraticBezierTo(w * 0.27, h * 0.60, w * 0.34, h * 0.55)
      ..lineTo(w * 0.68, h * 0.47)
      ..quadraticBezierTo(w * 0.74, h * 0.44, w * 0.68, h * 0.39)
      ..lineTo(w * 0.58, h * 0.36)
      ..quadraticBezierTo(w * 0.54, h * 0.34, w * 0.60, h * 0.31)
      ..lineTo(summitX, summitY + 2);

    canvas.drawPath(
      ascentPath,
      Paint()
        ..color = AppTheme.divider
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );

    // Summit flag
    final poleTopY = summitY - 15;
    canvas.drawLine(
      Offset(summitX, summitY),
      Offset(summitX, poleTopY),
      Paint()
        ..color = AppTheme.textPrimary
        ..strokeWidth = 1.5
        ..strokeCap = StrokeCap.round,
    );
    final flag = Path()
      ..moveTo(summitX, poleTopY)
      ..lineTo(summitX + 10, poleTopY + 3.8)
      ..lineTo(summitX, poleTopY + 7.5)
      ..close();
    canvas.drawPath(flag, Paint()..color = AppTheme.success);

    // 30 dots along the ascent path (oldest at base, newest at summit)
    final metrics = ascentPath.computeMetrics().toList();
    if (metrics.isEmpty) return;

    final totalLength =
        metrics.fold<double>(0.0, (sum, m) => sum + m.length);
    const dotCount = 30;
    const dotRadius = 2.6;

    final focusFill = Paint()..color = AppTheme.success;
    final emptyFill = Paint()..color = AppTheme.background;
    final emptyStroke = Paint()
      ..color = AppTheme.textSecondary
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;

    for (int i = 0; i < dotCount; i++) {
      final distance = totalLength * (i / (dotCount - 1));
      final offset = _positionAt(metrics, distance);
      if (offset == null) continue;

      final isFocus = i < days.length && days[i].focus;
      if (isFocus) {
        canvas.drawCircle(offset, dotRadius + 0.3, focusFill);
      } else {
        canvas.drawCircle(offset, dotRadius, emptyFill);
        canvas.drawCircle(offset, dotRadius, emptyStroke);
      }
    }
  }

  static Offset? _positionAt(List<PathMetric> metrics, double distance) {
    double remaining = distance;
    for (final metric in metrics) {
      if (remaining <= metric.length) {
        return metric.getTangentForOffset(remaining)?.position;
      }
      remaining -= metric.length;
    }
    final last = metrics.last;
    return last.getTangentForOffset(last.length)?.position;
  }

  @override
  bool shouldRepaint(covariant _MountainClimbPainter oldDelegate) {
    if (oldDelegate.days.length != days.length) return true;
    for (int i = 0; i < days.length; i++) {
      if (oldDelegate.days[i].focus != days[i].focus ||
          oldDelegate.days[i].used != days[i].used) {
        return true;
      }
    }
    return false;
  }
}
