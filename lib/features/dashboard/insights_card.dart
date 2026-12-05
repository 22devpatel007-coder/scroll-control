import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../models/insights.dart';

class InsightsCard extends StatelessWidget {
  final InsightsData insights;
  final String? errorMessage;
  final VoidCallback onRetry;

  const InsightsCard({
    super.key,
    required this.insights,
    required this.errorMessage,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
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
            'Daily insights',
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
            _GoalProgressRow(insights: insights),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: _MetricTile(
                    label: 'Streak',
                    value: _formatStreak(insights.streakDays),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _MetricTile(
                    label: 'Time saved this week',
                    value: _formatTimeSaved(insights.timeSavedMinutes),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _MetricTile(
                    label: 'Reels',
                    value: _formatSurfaceUsage(
                      'Reels',
                      insights.reelsUsed,
                      insights.reelsLimit,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _MetricTile(
                    label: 'Posts',
                    value: _formatSurfaceUsage(
                      'Posts',
                      insights.postsUsed,
                      insights.postsLimit,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  static String _formatStreak(int streakDays) {
    if (streakDays > 30) return '30+ days';
    return '${streakDays}d';
  }

  static String _formatTimeSaved(int? timeSavedMinutes) {
    if (timeSavedMinutes == null) return 'Collecting data';
    return '$timeSavedMinutes min';
  }

  static String _formatSurfaceUsage(String label, int used, int limit) {
    if (limit < 0) return 'Off';
    if (limit == 0) return 'Freeze';
    return '$label: $used / $limit';
  }
}

class _GoalProgressRow extends StatelessWidget {
  final InsightsData insights;

  const _GoalProgressRow({required this.insights});

  @override
  Widget build(BuildContext context) {
    final goal = insights.goalMinutes;
    final progress =
        goal > 0 ? (insights.todayMinutes / goal).clamp(0.0, 1.0) : 0.0;
    final overGoal = goal > 0 && insights.todayMinutes > goal;

    return Row(
      children: [
        SizedBox(
          width: 64,
          height: 64,
          child: Stack(
            alignment: Alignment.center,
            children: [
              SizedBox(
                width: 64,
                height: 64,
                child: CircularProgressIndicator(
                  value: progress,
                  strokeWidth: 6,
                  backgroundColor: AppTheme.border,
                  valueColor: AlwaysStoppedAnimation<Color>(
                    overGoal ? AppTheme.accent : AppTheme.textPrimary,
                  ),
                ),
              ),
              Text(
                goal > 0 ? '${(progress * 100).round()}%' : '0%',
                style: const TextStyle(
                  color: AppTheme.textPrimary,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Daily scroll goal',
                style: TextStyle(
                  color: AppTheme.textSecondary,
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${insights.todayMinutes} / ${insights.goalMinutes} min',
                style: TextStyle(
                  color: overGoal ? AppTheme.accent : AppTheme.textPrimary,
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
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
              fontSize: 12,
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
