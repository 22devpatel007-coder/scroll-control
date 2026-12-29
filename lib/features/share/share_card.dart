import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/feedlock_logo.dart';
import '../../models/share_data.dart';

class ShareCard extends StatelessWidget {
  final SharePeriod period;
  final ShareCardData data;
  final List<String> dayInitials;
  final double revealProgress;

  const ShareCard({
    super.key,
    required this.period,
    required this.data,
    this.dayInitials = const [],
    this.revealProgress = 1.0,
  });

  static const double cardWidth = 270;
  static const double cardHeight = 480;

  static const double _cardRadius = 24;
  static const double _headerHeight = 56;
  static const double _receiptHeight = 360;
  static const double _receiptMarginH = 24;
  static const double _toothWidth = 14;
  static const double _toothDepth = 9;
  static const double _boxHeight = 60;
  static const double _boxGap = 10;
  static const double _boxRadius = 10;

  // Token mapping (Section 3)
  static const Color _paper = AppTheme.textPrimary;
  static const Color _ink = AppTheme.textOnLight;
  static const Color _softInk = AppTheme.barMuted;
  static const Color _dashedLine = AppTheme.textSecondary;
  static const Color _boxNumber = AppTheme.success;
  static const Color _footerSecondary = AppTheme.textSecondary;

  static const List<FontFeature> _tabular = [FontFeature.tabularFigures()];

  static String formatDuration(int minutes) {
    final safe = minutes < 0 ? 0 : minutes;
    if (safe < 60) return '${safe}m';
    final hours = safe ~/ 60;
    final rem = safe % 60;
    return '${hours}h ${rem}m';
  }

  static String _periodLabel(SharePeriod period) {
    switch (period) {
      case SharePeriod.daily:
        return 'Yesterday';
      case SharePeriod.weekly:
        return 'This week';
      case SharePeriod.monthly:
        return 'This month';
    }
  }

  @override
  Widget build(BuildContext context) {
    final clampedReveal = revealProgress.clamp(0.0, 1.0);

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
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildHeader(),
            SizedBox(
              height: _receiptHeight,
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: _receiptMarginH),
                child: ClipRect(
                  child: Align(
                    alignment: Alignment.topCenter,
                    heightFactor: clampedReveal,
                    child: _buildReceipt(),
                  ),
                ),
              ),
            ),
            Expanded(child: _buildFooter()),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return SizedBox(
      height: _headerHeight,
      child: Center(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const FeedlockLogo(size: 16),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                'Feedlock',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTheme.section.copyWith(
                  fontSize: 15,
                  height: 1.2,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.textPrimary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildReceipt() {
    final savedMinutes = data.savedMinutes;
    final hasSavedData = savedMinutes != null;
    final savedText = hasSavedData
        ? formatDuration(savedMinutes < 0 ? 0 : savedMinutes)
        : 'No data';
    final hasProjectSteps = data.stepsTotal != null && data.stepsTotal! > 0;
    final spentText = data.spentMinutes == null
        ? 'No data'
        : formatDuration(data.spentMinutes!);
    final taskLabel = data.tasksDone == 1 ? 'task' : 'tasks';

    return ClipPath(
      clipper: const _ZigzagBottomClipper(
        toothWidth: _toothWidth,
        toothDepth: _toothDepth,
      ),
      child: Container(
        height: _receiptHeight,
        width: double.infinity,
        color: _paper,
        padding: const EdgeInsets.fromLTRB(
          AppTheme.space16,
          AppTheme.space14,
          AppTheme.space16,
          AppTheme.space14 + _toothDepth,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              _periodLabel(period),
              textAlign: TextAlign.center,
              maxLines: 1,
              style: AppTheme.item.copyWith(
                fontSize: 14,
                height: 1.2,
                fontWeight: FontWeight.w600,
                color: _ink,
              ),
            ),
            const _DashedDivider(color: _dashedLine),
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Time saved',
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  style: AppTheme.caption.copyWith(
                    fontSize: 12,
                    height: 1.2,
                    color: _ink,
                  ),
                ),
                const SizedBox(height: 2),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    savedText,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    softWrap: false,
                    style: AppTheme.hero.copyWith(
                      fontSize: hasSavedData ? 39 : 28,
                      height: 1.1,
                      fontWeight: FontWeight.w600,
                      letterSpacing: hasSavedData ? -1.0 : -0.4,
                      color: _ink,
                      fontFeatures: _tabular,
                    ),
                  ),
                ),
                const SizedBox(height: 2),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    'under my daily goal',
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    softWrap: false,
                    style: AppTheme.caption.copyWith(
                      fontSize: 10,
                      height: 1.2,
                      color: _softInk,
                    ),
                  ),
                ),
              ],
            ),
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'And I completed',
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  style: AppTheme.caption.copyWith(
                    fontSize: 11,
                    height: 1.2,
                    color: _softInk,
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: _ReceiptBox(
                        value: '${data.tasksDone}',
                        label: taskLabel,
                      ),
                    ),
                    if (hasProjectSteps) ...[
                      const SizedBox(width: _boxGap),
                      Expanded(
                        child: _ReceiptBox(
                          value: '${data.stepsDone ?? 0}/${data.stepsTotal}',
                          label: 'project steps',
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
            const _DashedDivider(color: _dashedLine),
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _ReceiptRow(
                  label: 'Time on Instagram',
                  value: spentText,
                ),
                const SizedBox(height: 6),
                _ReceiptRow(
                  label: 'Level',
                  value: '${data.level} ${data.levelName}',
                ),
              ],
            ),
            const _DashedDivider(color: _dashedLine),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                'Less scrolling. More building.',
                textAlign: TextAlign.center,
                maxLines: 1,
                softWrap: false,
                style: AppTheme.item.copyWith(
                  fontSize: 13,
                  height: 1.2,
                  fontWeight: FontWeight.w600,
                  color: _ink,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFooter() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppTheme.space16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Feedlock locks Instagram',
              textAlign: TextAlign.center,
              maxLines: 1,
              style: AppTheme.caption.copyWith(
                fontSize: 11,
                height: 1.3,
                color: AppTheme.textPrimary,
              ),
            ),
            Text(
              'when you scroll too long.',
              textAlign: TextAlign.center,
              maxLines: 1,
              style: AppTheme.caption.copyWith(
                fontSize: 11,
                height: 1.3,
                color: _footerSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ReceiptBox extends StatelessWidget {
  final String value;
  final String label;

  const _ReceiptBox({
    required this.value,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: ShareCard._boxHeight,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: ShareCard._ink,
        borderRadius: BorderRadius.circular(ShareCard._boxRadius),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              maxLines: 1,
              softWrap: false,
              style: AppTheme.item.copyWith(
                fontSize: 22,
                height: 1.15,
                fontWeight: FontWeight.w600,
                color: ShareCard._boxNumber,
                fontFeatures: ShareCard._tabular,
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
                fontSize: 10,
                height: 1.15,
                color: AppTheme.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ReceiptRow extends StatelessWidget {
  final String label;
  final String value;

  const _ReceiptRow({
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTheme.caption.copyWith(
              fontSize: 12,
              height: 1.2,
              color: ShareCard._ink,
            ),
          ),
        ),
        const SizedBox(width: AppTheme.space8),
        Flexible(
          child: Align(
            alignment: Alignment.centerRight,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                value,
                maxLines: 1,
                softWrap: false,
                style: AppTheme.caption.copyWith(
                  fontSize: 12,
                  height: 1.2,
                  fontWeight: FontWeight.w600,
                  color: ShareCard._ink,
                  fontFeatures: ShareCard._tabular,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _DashedDivider extends StatelessWidget {
  final Color color;

  const _DashedDivider({required this.color});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 1,
      width: double.infinity,
      child: CustomPaint(
        painter: _DashedLinePainter(color: color),
      ),
    );
  }
}

class _DashedLinePainter extends CustomPainter {
  final Color color;

  const _DashedLinePainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1;
    const dashWidth = 4.0;
    const dashSpace = 3.0;
    double x = 0;
    while (x < size.width) {
      final endX = (x + dashWidth).clamp(0.0, size.width);
      canvas.drawLine(Offset(x, 0.5), Offset(endX, 0.5), paint);
      x += dashWidth + dashSpace;
    }
  }

  @override
  bool shouldRepaint(covariant _DashedLinePainter oldDelegate) =>
      oldDelegate.color != color;
}

class _ZigzagBottomClipper extends CustomClipper<Path> {
  final double toothWidth;
  final double toothDepth;

  const _ZigzagBottomClipper({
    required this.toothWidth,
    required this.toothDepth,
  });

  @override
  Path getClip(Size size) {
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width, size.height - toothDepth);

    final count = (size.width / toothWidth).round().clamp(1, 100);
    final step = size.width / count;

    for (int i = count; i > 0; i--) {
      final xMid = (i - 0.5) * step;
      final xStart = (i - 1) * step;
      path.lineTo(xMid, size.height);
      path.lineTo(xStart, size.height - toothDepth);
    }

    path.close();
    return path;
  }

  @override
  bool shouldReclip(covariant _ZigzagBottomClipper oldClipper) {
    return oldClipper.toothWidth != toothWidth ||
        oldClipper.toothDepth != toothDepth;
  }
}
