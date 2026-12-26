import 'dart:async';
import 'package:flutter/material.dart';
import '../../core/channels/limits_channel.dart';
import '../../core/channels/monitor_channel.dart';
import '../../core/channels/stats_channel.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/goal_ring.dart';
import '../../core/widgets/usage_bar_chart.dart';
import '../../models/daily_stats.dart';
import '../../models/dashboard_state.dart';
import '../../models/insights.dart';
import '../limits/limits_screen.dart';
import '../share/share_screen.dart';

class UsageScreen extends StatefulWidget {
  final VoidCallback? onOpenLimits;

  const UsageScreen({
    super.key,
    this.onOpenLimits,
  });

  @override
  State<UsageScreen> createState() => _UsageScreenState();
}

class _UsageScreenState extends State<UsageScreen> {
  static const _pollInterval = Duration(seconds: 1);
  static const List<String> _weekdays = [
    'Mon',
    'Tue',
    'Wed',
    'Thu',
    'Fri',
    'Sat',
    'Sun',
  ];
  static const List<String> _months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  DashboardState _state = DashboardState.empty;
  List<DailyStats> _stats = const [];
  InsightsData _insights = InsightsData.empty();
  bool _pauseEnabled = true;
  bool _loading = true;
  bool _hasLoadError = false;
  Timer? _pollTimer;

  @override
  void initState() {
    super.initState();
    _startPolling();
  }

  void _startPolling() {
    _fetchAll();
    _pollTimer = Timer.periodic(_pollInterval, (_) => _fetchAll());
  }

  Future<void> _retry() async {
    setState(() {
      _loading = true;
      _hasLoadError = false;
    });
    await _fetchAll();
  }

  Future<void> _fetchAll() async {
    try {
      final results = await Future.wait<Object?>([
        MonitorChannel.instance.getDashboardState(),
        StatsChannel.instance.getDailyStats(days: 7),
        LimitsChannel.instance.getInsights(),
        StatsChannel.instance.getPauseEnabled(),
      ]);
      if (!mounted) return;
      setState(() {
        _state = results[0] as DashboardState;
        _stats = results[1] as List<DailyStats>;
        _insights = results[2] as InsightsData;
        _pauseEnabled = results[3] as bool;
        _loading = false;
        _hasLoadError = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _hasLoadError = true;
      });
    }
  }

  Future<void> _openLimits() async {
    if (widget.onOpenLimits != null) {
      widget.onOpenLimits!();
      return;
    }
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const LimitsScreen()),
    );
    if (mounted) await _fetchAll();
  }

  Future<void> _togglePause(bool enabled) async {
    final previous = _pauseEnabled;
    setState(() => _pauseEnabled = enabled);
    try {
      await StatsChannel.instance.setPauseEnabled(enabled);
    } catch (_) {
      if (!mounted) return;
      setState(() => _pauseEnabled = previous);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            duration: Duration(seconds: 5),
            content: Text("Couldn't update pause setting. Please try again."),
          ),
        );
    }
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return Scaffold(
        backgroundColor: AppTheme.background,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppTheme.screenPaddingH,
              AppTheme.screenPaddingTop,
              AppTheme.screenPaddingH,
              AppTheme.space24,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildHeader(),
                const Expanded(
                  child: Center(
                    child: CircularProgressIndicator(
                      color: AppTheme.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (_hasLoadError) {
      return Scaffold(
        backgroundColor: AppTheme.background,
        body: SafeArea(
          child: RefreshIndicator(
            onRefresh: _fetchAll,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(
                AppTheme.screenPaddingH,
                AppTheme.screenPaddingTop,
                AppTheme.screenPaddingH,
                AppTheme.space24,
              ),
              children: [
                _buildHeader(),
                const SizedBox(height: AppTheme.space12),
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        "Couldn't load your usage. Pull down to try again.",
                        style: AppTheme.body.copyWith(
                          color: AppTheme.textSecondary,
                        ),
                      ),
                      const SizedBox(height: AppTheme.space12),
                      OutlinedButton(
                        onPressed: _retry,
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final todayOpens = _stats.isNotEmpty ? _stats.last.opens : 0;
    final dayUsages = _buildDayUsages(_stats);

    return Scaffold(
      backgroundColor: AppTheme.background,
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _fetchAll,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(
              AppTheme.screenPaddingH,
              AppTheme.screenPaddingTop,
              AppTheme.screenPaddingH,
              AppTheme.space24,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildHeader(),
                const SizedBox(height: AppTheme.space12),
                _buildTodayCard(todayOpens),
                const SizedBox(height: AppTheme.space12),
                _buildStatsRow(),
                const SizedBox(height: AppTheme.space12),
                _buildChartCard(dayUsages),
                const SizedBox(height: AppTheme.space12),
                _buildLast7DaysCard(),
                const SizedBox(height: AppTheme.space12),
                _buildPauseCard(),
                const SizedBox(height: AppTheme.space12),
                OutlinedButton(
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const ShareScreen(),
                      ),
                    );
                  },
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(double.infinity, AppTheme.buttonHeight),
                  ),
                  child: const Text('Share progress'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: AppTheme.touchTargetMin),
      child: Row(
        children: [
          IconButton(
            onPressed: () => Navigator.pop(context),
            tooltip: 'Back',
            constraints: const BoxConstraints(
              minWidth: AppTheme.touchTargetMin,
              minHeight: AppTheme.touchTargetMin,
            ),
            icon: const Icon(
              Icons.arrow_back,
              color: AppTheme.textPrimary,
            ),
          ),
          const SizedBox(width: AppTheme.space4),
          Expanded(
            child: Semantics(
              header: true,
              child: Text('Usage', style: AppTheme.title),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTodayCard(int todayOpens) {
    final totalMinutes = _state.todayUsage.inMinutes;
    final String valueText;
    final String unitText;
    if (totalMinutes < 60) {
      valueText = '$totalMinutes';
      unitText = 'min';
    } else {
      final hours = totalMinutes ~/ 60;
      final mins = (totalMinutes % 60).toString().padLeft(2, '0');
      valueText = '$hours:$mins';
      unitText = 'h';
    }

    final String opensText;
    if (todayOpens == 0) {
      opensText = 'Not opened today';
    } else if (todayOpens == 1) {
      opensText = 'Opened 1 time';
    } else {
      opensText = 'Opened $todayOpens times';
    }

    final goal = _insights.goalMinutes;
    final hasValidGoal = goal > 0;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Time on Instagram today',
                  style: AppTheme.caption,
                ),
              ),
              const SizedBox(width: AppTheme.space8),
              _InlineLink(
                label: 'Edit',
                onTap: _openLimits,
              ),
            ],
          ),
          const SizedBox(height: AppTheme.space4),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: AppTheme.space12,
            runSpacing: AppTheme.space4,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(valueText, style: AppTheme.value),
                  const SizedBox(width: AppTheme.space4),
                  Text(unitText, style: AppTheme.unit),
                ],
              ),
              Text(
                opensText,
                style: AppTheme.body.copyWith(color: AppTheme.textSecondary),
              ),
            ],
          ),
          const SizedBox(height: AppTheme.space16),
          const Divider(),
          const SizedBox(height: AppTheme.space16),
          if (!hasValidGoal)
            Row(
              children: [
                Expanded(
                  child: Text(
                    'No daily goal set.',
                    style: AppTheme.body.copyWith(
                      color: AppTheme.textSecondary,
                    ),
                  ),
                ),
                const SizedBox(width: AppTheme.space8),
                TextButton(
                  onPressed: _openLimits,
                  style: TextButton.styleFrom(
                    minimumSize: const Size(
                      AppTheme.touchTargetMin,
                      AppTheme.touchTargetMin,
                    ),
                  ),
                  child: const Text('Set goal'),
                ),
              ],
            )
          else
            _buildGoalRingRow(),
        ],
      ),
    );
  }

  Widget _buildGoalRingRow() {
    final goal = _insights.goalMinutes;
    final today = _insights.todayMinutes;
    final progress = goal > 0 ? today / goal : 0.0;
    final over = goal > 0 && today > goal;
    final percent = (progress.clamp(0.0, 1.0) * 100).floor();

    return Row(
      children: [
        GoalRing(
          progress: progress,
          over: over,
          semanticsLabel: 'Daily goal, $today of $goal minutes',
          child: Padding(
            padding: const EdgeInsets.all(AppTheme.space4),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text('$percent%', style: AppTheme.item),
            ),
          ),
        ),
        const SizedBox(width: AppTheme.space16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('$today of $goal min', style: AppTheme.item),
              const SizedBox(height: AppTheme.space4),
              Text('Scroll time today', style: AppTheme.caption),
              if (over) ...[
                const SizedBox(height: AppTheme.space4),
                Text(
                  'Over goal by ${today - goal} min',
                  style: AppTheme.caption.copyWith(color: AppTheme.dangerText),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildStatsRow() {
    final streakText = _insights.streakDays == 1
        ? '1 day'
        : '${_insights.streakDays} days';
    final savedText = _formatTimeSaved(_insights.timeSavedMinutes);

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: _StatCard(
              label: 'Streak',
              value: streakText,
            ),
          ),
          const SizedBox(width: AppTheme.space12),
          Expanded(
            child: _StatCard(
              label: 'Time saved',
              value: savedText,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildChartCard(List<DayUsage> dayUsages) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('7-day trend', style: AppTheme.section),
          const SizedBox(height: AppTheme.space16),
          if (dayUsages.isEmpty)
            Text(
              'No data yet',
              style: AppTheme.body.copyWith(color: AppTheme.textSecondary),
            )
          else
            UsageBarChart(days: dayUsages),
        ],
      ),
    );
  }

  Widget _buildLast7DaysCard() {
    final rows = _stats.reversed.toList();
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Last 7 days', style: AppTheme.section),
          const SizedBox(height: AppTheme.space8),
          if (rows.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppTheme.space8),
              child: Text(
                'No data yet',
                style: AppTheme.body.copyWith(color: AppTheme.textSecondary),
              ),
            )
          else
            for (var i = 0; i < rows.length; i++) ...[
              _HistoryRow(
                dayLabel: i == 0 ? 'Today' : _formatDayLabel(rows[i].dayKey),
                usageText: _formatDayUsage(rows[i]),
              ),
              if (i < rows.length - 1) const Divider(),
            ],
        ],
      ),
    );
  }

  Widget _buildPauseCard() {
    return AppCard(
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Pause screen', style: AppTheme.item),
                const SizedBox(height: AppTheme.space4),
                Text(
                  'Show a 10s pause with top task when opening Instagram',
                  style: AppTheme.caption,
                ),
              ],
            ),
          ),
          const SizedBox(width: AppTheme.space12),
          Switch(
            value: _pauseEnabled,
            onChanged: _togglePause,
          ),
        ],
      ),
    );
  }

  static String _formatTimeSaved(int? minutes) {
    if (minutes == null) return 'Collecting data';
    if (minutes < 60) return '$minutes min';
    return '${minutes ~/ 60} h ${minutes % 60} min';
  }

  static String _formatDayUsage(DailyStats stat) {
    if (stat.opens == 0) return 'Not opened';
    final opensLabel = stat.opens == 1 ? '1 time' : '${stat.opens} times';
    return '$opensLabel · ${stat.scrollMinutes} min';
  }

  static String _formatDayLabel(String dayKey) {
    final date = _parseDayKey(dayKey);
    if (date == null) return dayKey.isEmpty ? '-' : dayKey;
    final weekday = _weekdays[date.weekday - 1];
    final month = _months[date.month - 1];
    return '$weekday, ${date.day} $month';
  }

  static List<DayUsage> _buildDayUsages(List<DailyStats> stats) {
    final result = <DayUsage>[];
    for (final s in stats) {
      final date = _parseDayKey(s.dayKey);
      if (date == null) continue;
      result.add(
        DayUsage(
          date: date,
          minutes: s.scrollMinutes,
          opens: s.opens,
        ),
      );
    }
    return result;
  }

  static DateTime? _parseDayKey(String dayKey) {
    final parts = dayKey.split('-');
    if (parts.length != 3) return null;
    final y = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    final d = int.tryParse(parts[2]);
    if (y == null || m == null || d == null) return null;
    return DateTime(y, m, d);
  }
}

class _StatCard extends StatelessWidget {
  final String label;
  final String value;

  const _StatCard({
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: AppTheme.caption),
          const SizedBox(height: AppTheme.space8),
          Text(value, style: AppTheme.item),
        ],
      ),
    );
  }
}

class _HistoryRow extends StatelessWidget {
  final String dayLabel;
  final String usageText;

  const _HistoryRow({
    required this.dayLabel,
    required this.usageText,
  });

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 40),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppTheme.space8),
        child: Row(
          children: [
            Expanded(
              child: Text(dayLabel, style: AppTheme.body),
            ),
            const SizedBox(width: AppTheme.space12),
            Flexible(
              child: Text(
                usageText,
                style: AppTheme.caption,
                textAlign: TextAlign.end,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InlineLink extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;

  const _InlineLink({
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppTheme.radiusBar),
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minWidth: AppTheme.touchTargetMin,
            minHeight: AppTheme.touchTargetMin,
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppTheme.space4),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(label, style: AppTheme.link),
                const Icon(
                  Icons.chevron_right,
                  size: 18,
                  color: AppTheme.textPrimary,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
