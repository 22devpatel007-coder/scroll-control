import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../models/daily_stats.dart';

class StatsCard extends StatelessWidget {
  static const int _highUsageThresholdMillis = 5 * 60 * 1000;

  final List<DailyStats> stats;
  final bool countingEnabled;
  final String? errorMessage;
  final VoidCallback onRetry;
  final VoidCallback onEnableCounting;

  const StatsCard({
    super.key,
    required this.stats,
    required this.countingEnabled,
    required this.errorMessage,
    required this.onRetry,
    required this.onEnableCounting,
  });

  @override
  Widget build(BuildContext context) {
    final today = stats.isNotEmpty ? stats.last : DailyStats.empty('');
    final showViewIdHint = countingEnabled &&
        today.scrollMillis >= _highUsageThresholdMillis &&
        today.reels == 0 &&
        today.posts == 0;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.border, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Usage Stats',
            style: TextStyle(
              color: AppTheme.textPrimary,
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 12),
          if (errorMessage != null) ...[
            _ErrorBanner(
              message: errorMessage!,
              onRetry: onRetry,
            ),
          ] else ...[
            const Text(
              'Today',
              style: TextStyle(
                color: AppTheme.textSecondary,
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 8),
            _TodayMetrics(
              today: today,
              countingEnabled: countingEnabled,
            ),
            if (showViewIdHint) ...[
              const SizedBox(height: 10),
              const Text(
                'No reels or posts counted during this session. An Instagram update may have changed view IDs.',
                style: TextStyle(
                  color: AppTheme.textSecondary,
                  fontSize: 12,
                ),
              ),
            ],
            if (!countingEnabled) ...[
              const SizedBox(height: 14),
              _EnableCountingBox(onEnableCounting: onEnableCounting),
            ],
            const SizedBox(height: 16),
            const Text(
              'Last 7 Days',
              style: TextStyle(
                color: AppTheme.textSecondary,
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 8),
            _RecentDaysList(stats: stats),
          ],
        ],
      ),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _ErrorBanner({
    required this.message,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            message,
            style: const TextStyle(
              color: AppTheme.accent,
              fontSize: 13,
            ),
          ),
        ),
        const SizedBox(width: 12),
        OutlinedButton(
          onPressed: onRetry,
          style: OutlinedButton.styleFrom(
            side: const BorderSide(color: AppTheme.border),
            foregroundColor: AppTheme.textPrimary,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
          ),
          child: const Text('Retry'),
        ),
      ],
    );
  }
}

class _TodayMetrics extends StatelessWidget {
  final DailyStats today;
  final bool countingEnabled;

  const _TodayMetrics({
    required this.today,
    required this.countingEnabled,
  });

  @override
  Widget build(BuildContext context) {
    final reelsValue = countingEnabled ? '${today.reels}' : 'Not enabled';
    final postsValue = countingEnabled ? '${today.posts}' : 'Not enabled';

    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _MetricTile(label: 'Opens', value: '${today.opens}'),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _MetricTile(
                label: 'Scroll time',
                value: '${today.scrollMinutes} min',
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _MetricTile(
                label: 'Tasks done',
                value: '${today.tasksDone}',
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: _MetricTile(
                label: 'Reels (approx)',
                value: reelsValue,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _MetricTile(
                label: 'Posts (approx)',
                value: postsValue,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _MetricTile extends StatelessWidget {
  final String label;
  final String value;

  const _MetricTile({
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: AppTheme.background,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppTheme.border, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: AppTheme.textSecondary,
              fontSize: 11,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: const TextStyle(
              color: AppTheme.textPrimary,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _EnableCountingBox extends StatelessWidget {
  final VoidCallback onEnableCounting;

  const _EnableCountingBox({required this.onEnableCounting});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.background,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppTheme.border, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Enable reel and post counting',
            style: TextStyle(
              color: AppTheme.textPrimary,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Optional accessibility service counts reels and posts only. On Android 13+ sideloaded builds, open App info -> three dots -> Allow restricted settings first.',
            style: TextStyle(
              color: AppTheme.textSecondary,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 10),
          OutlinedButton(
            onPressed: onEnableCounting,
            style: OutlinedButton.styleFrom(
              side: const BorderSide(color: AppTheme.border),
              foregroundColor: AppTheme.textPrimary,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            child: const Text('Open Accessibility Settings'),
          ),
        ],
      ),
    );
  }
}

class _RecentDaysList extends StatelessWidget {
  final List<DailyStats> stats;

  const _RecentDaysList({required this.stats});

  @override
  Widget build(BuildContext context) {
    if (stats.isEmpty) {
      return const Text(
        'No stats recorded yet.',
        style: TextStyle(
          color: AppTheme.textSecondary,
          fontSize: 13,
        ),
      );
    }

    final rows = stats.reversed.toList();
    return Column(
      children: [
        for (var i = 0; i < rows.length; i++) ...[
          if (i > 0) const Divider(color: AppTheme.border, height: 12),
          Row(
            children: [
              Expanded(
                flex: 3,
                child: Text(
                  rows[i].dayKey.isEmpty ? '-' : rows[i].dayKey,
                  style: const TextStyle(
                    color: AppTheme.textPrimary,
                    fontSize: 13,
                  ),
                ),
              ),
              Expanded(
                flex: 2,
                child: Text(
                  '${rows[i].opens} opens',
                  style: const TextStyle(
                    color: AppTheme.textSecondary,
                    fontSize: 12,
                  ),
                ),
              ),
              Expanded(
                flex: 2,
                child: Text(
                  '${rows[i].scrollMinutes} min',
                  style: const TextStyle(
                    color: AppTheme.textSecondary,
                    fontSize: 12,
                  ),
                ),
              ),
              Expanded(
                flex: 2,
                child: Text(
                  '${rows[i].tasksDone} tasks',
                  textAlign: TextAlign.right,
                  style: const TextStyle(
                    color: AppTheme.textSecondary,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}
