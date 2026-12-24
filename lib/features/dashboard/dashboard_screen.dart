import 'dart:async';
import 'package:flutter/material.dart';
import '../../core/channels/limits_channel.dart';
import '../../core/channels/monitor_channel.dart';
import '../../core/channels/project_channel.dart';
import '../../core/channels/stats_channel.dart';
import '../../core/channels/todo_channel.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_chip.dart';
import '../../core/widgets/goal_ring.dart';
import '../../core/widgets/list_row.dart';
import '../../core/widgets/section_header.dart';
import '../../core/widgets/status_pill.dart';
import '../../core/widgets/usage_bar_chart.dart';
import '../../models/daily_stats.dart';
import '../../models/dashboard_state.dart';
import '../../models/insights.dart';
import '../../models/project.dart';
import '../../models/todo_item.dart';

class DashboardScreen extends StatefulWidget {
  final VoidCallback? onOpenTasks;
  final VoidCallback? onAddTask;
  final VoidCallback? onOpenLimits;
  final VoidCallback? onOpenProjects;
  final ValueNotifier<int>? projectsRefreshTrigger;

  const DashboardScreen({
    super.key,
    this.onOpenTasks,
    this.onAddTask,
    this.onOpenLimits,
    this.onOpenProjects,
    this.projectsRefreshTrigger,
  });

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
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
  List<TodoItem> _openTasks = const [];
  bool _pauseEnabled = true;
  bool _loading = true;
  bool _hasLoadError = false;
  Project? _activeProject;
  bool _projectsLoaded = false;
  bool _projectsError = false;
  Timer? _pollTimer;

  @override
  void initState() {
    super.initState();
    _startPolling();
    widget.projectsRefreshTrigger?.addListener(_loadProjects);
    _loadProjects();
  }

  @override
  void didUpdateWidget(covariant DashboardScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.projectsRefreshTrigger != widget.projectsRefreshTrigger) {
      oldWidget.projectsRefreshTrigger?.removeListener(_loadProjects);
      widget.projectsRefreshTrigger?.addListener(_loadProjects);
    }
  }

  Future<void> _loadProjects() async {
    try {
      final projectList = await ProjectChannel.instance.getProjects();
      if (!mounted) return;
      setState(() {
        _activeProject = projectList.activeProject;
        _projectsLoaded = true;
        _projectsError = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _activeProject = null;
        _projectsLoaded = true;
        _projectsError = true;
      });
    }
  }

  Future<void> _refreshAll() async {
    await Future.wait([
      _fetchAll(),
      _loadProjects(),
    ]);
  }

  void _startPolling() {
    _fetchAll();
    _pollTimer = Timer.periodic(_pollInterval, (_) => _fetchAll());
  }

  Future<void> _fetchAll() async {
    try {
      final results = await Future.wait<Object?>([
        MonitorChannel.instance.getDashboardState(),
        StatsChannel.instance.getDailyStats(days: 7),
        LimitsChannel.instance.getInsights(),
        StatsChannel.instance.getPauseEnabled(),
        TodoChannel.instance.getTodos(),
      ]);
      if (!mounted) return;
      final todos = results[4] as List<TodoItem>;
      setState(() {
        _state = results[0] as DashboardState;
        _stats = results[1] as List<DailyStats>;
        _insights = results[2] as InsightsData;
        _pauseEnabled = results[3] as bool;
        _openTasks = todos.where((t) => !t.done).take(3).toList();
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

  Future<void> _completeTask(TodoItem todo) async {
    try {
      await TodoChannel.instance.setTodoDone(id: todo.id, done: true);
      if (!mounted) return;
      await _fetchAll();
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 5),
          content: const Text('Task completed'),
          action: SnackBarAction(
            label: 'Undo',
            onPressed: () async {
              try {
                await TodoChannel.instance.setTodoDone(id: todo.id, done: false);
                if (mounted) await _fetchAll();
              } catch (_) {
                if (!mounted) return;
                ScaffoldMessenger.of(context)
                  ..hideCurrentSnackBar()
                  ..showSnackBar(
                    const SnackBar(
                      duration: Duration(seconds: 5),
                      content: Text("Couldn't save the task. Please try again."),
                    ),
                  );
              }
            },
          ),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            duration: Duration(seconds: 5),
            content: Text("Couldn't save the task. Please try again."),
          ),
        );
    }
  }

  void _showHelpSheet() {
    showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppTheme.space20,
              AppTheme.space12,
              AppTheme.space20,
              AppTheme.space24,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppTheme.mutedFill,
                      borderRadius: BorderRadius.circular(AppTheme.radiusChip),
                    ),
                  ),
                ),
                const SizedBox(height: AppTheme.space20),
                Text('How Feedlock works', style: AppTheme.title),
                const SizedBox(height: AppTheme.space16),
                Text(
                  'Feedlock tracks how long you spend on Instagram.',
                  style: AppTheme.body,
                ),
                const SizedBox(height: AppTheme.space8),
                Text(
                  'After a long session it starts a cooldown and blocks Instagram for a while.',
                  style: AppTheme.body,
                ),
                const SizedBox(height: AppTheme.space8),
                Text(
                  'While it is blocked you can work on your tasks instead.',
                  style: AppTheme.body,
                ),
                const SizedBox(height: AppTheme.space8),
                Text(
                  'Everything stays on this phone.',
                  style: AppTheme.body,
                ),
                const SizedBox(height: AppTheme.space24),
                ElevatedButton(
                  onPressed: () => Navigator.pop(sheetContext),
                  child: const Text('Got it'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  void dispose() {
    widget.projectsRefreshTrigger?.removeListener(_loadProjects);
    _pollTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
        backgroundColor: AppTheme.background,
        body: Center(
          child: CircularProgressIndicator(color: AppTheme.textSecondary),
        ),
      );
    }

    if (_hasLoadError) {
      return Scaffold(
        backgroundColor: AppTheme.background,
        body: SafeArea(
          child: RefreshIndicator(
            onRefresh: _refreshAll,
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
                const SizedBox(height: AppTheme.dashboardGap),
                Text(
                  "Couldn't load your usage. Pull down to try again.",
                  style: AppTheme.body.copyWith(color: AppTheme.textSecondary),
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
          onRefresh: _refreshAll,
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
                const SizedBox(height: AppTheme.dashboardGap),
                _buildHero(todayOpens),
                const SizedBox(height: AppTheme.dashboardGap),
                _buildDailyGoalBlock(),
                const SizedBox(height: AppTheme.dashboardGap),
                UsageBarChart(days: dayUsages),
                const SizedBox(height: AppTheme.dashboardGap),
                _buildLast7Days(),
                const SizedBox(height: AppTheme.dashboardGap),
                _buildTasksSection(),
                const SizedBox(height: AppTheme.dashboardGap),
                _buildProjectsRow(),
                const SizedBox(height: AppTheme.dashboardGap),
                _buildPauseRow(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 44),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Text('Feedlock', style: AppTheme.title),
            ),
          ),
          StatusPill(
            label: _state.isMonitoring ? 'Monitoring on' : 'Monitoring off',
            icon: Icons.verified_user_outlined,
            iconColor: _state.isMonitoring
                ? AppTheme.success
                : AppTheme.textSecondary,
          ),
          IconButton(
            onPressed: _showHelpSheet,
            tooltip: 'Help',
            constraints: const BoxConstraints(
              minWidth: AppTheme.touchTargetMin,
              minHeight: AppTheme.touchTargetMin,
            ),
            icon: const Icon(
              Icons.help_outline,
              size: 22,
              color: AppTheme.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHero(int todayOpens) {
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

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(
              Icons.schedule,
              size: 16,
              color: AppTheme.textSecondary,
            ),
            const SizedBox(width: AppTheme.space4),
            Flexible(
              child: Text(
                'Time on Instagram today',
                style: AppTheme.caption,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppTheme.space8),
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text(valueText, style: AppTheme.hero),
            const SizedBox(width: AppTheme.space4),
            Text(unitText, style: AppTheme.unit),
          ],
        ),
        const SizedBox(height: AppTheme.space4),
        Text(
          opensText,
          style: AppTheme.body.copyWith(color: AppTheme.textSecondary),
        ),
        const SizedBox(height: AppTheme.space12),
        _buildStatusLine(),
      ],
    );
  }

  Widget _buildStatusLine() {
    if (_state.isCooldownActive) {
      final text =
          'Cooldown active · ${formatCountdown(_state.cooldownRemaining)} left';
      return Semantics(
        label: text,
        child: Row(
          children: [
            const Icon(
              Icons.lock_outline,
              size: 16,
              color: AppTheme.dangerText,
            ),
            const SizedBox(width: AppTheme.space8),
            Flexible(
              child: Text(
                text,
                style: AppTheme.body.copyWith(color: AppTheme.dangerText),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      );
    }

    if (_state.isMonitoring) {
      const text = 'Instagram is available';
      return Semantics(
        label: text,
        child: Row(
          children: [
            const Icon(
              Icons.check_circle_outline,
              size: 16,
              color: AppTheme.success,
            ),
            const SizedBox(width: AppTheme.space8),
            Flexible(
              child: Text(
                text,
                style: AppTheme.body,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      );
    }

    return Semantics(
      label: 'Monitoring is off',
      child: Text(
        'Monitoring is off',
        style: AppTheme.body.copyWith(color: AppTheme.textSecondary),
      ),
    );
  }

  Widget _buildDailyGoalBlock() {
    final goal = _insights.goalMinutes;
    final hasValidGoal = goal > 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(
          title: 'Daily goal',
          trailing: _InlineLink(
            label: 'Edit',
            onTap: widget.onOpenLimits,
          ),
        ),
        const SizedBox(height: AppTheme.space12),
        if (!hasValidGoal)
          ListRow(
            minHeight: AppTheme.touchTargetMin,
            isLast: true,
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'No daily goal set.',
                    style: AppTheme.body.copyWith(color: AppTheme.textSecondary),
                  ),
                ),
                TextButton(
                  onPressed: widget.onOpenLimits,
                  child: const Text('Set goal'),
                ),
              ],
            ),
          )
        else ...[
          _buildGoalRingRow(),
          const SizedBox(height: AppTheme.space16),
          ListRow(
            minHeight: 40,
            child: Row(
              children: [
                Expanded(child: Text('Streak', style: AppTheme.body)),
                Text(
                  _insights.streakDays == 1
                      ? '1 day'
                      : '${_insights.streakDays} days',
                  style: AppTheme.body.copyWith(color: AppTheme.textSecondary),
                ),
              ],
            ),
          ),
          ListRow(
            minHeight: 40,
            isLast: true,
            child: Row(
              children: [
                Expanded(child: Text('Time saved', style: AppTheme.body)),
                Text(
                  _formatTimeSaved(_insights.timeSavedMinutes),
                  style: AppTheme.body.copyWith(color: AppTheme.textSecondary),
                ),
              ],
            ),
          ),
        ],
      ],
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
          child: Text('$percent%', style: AppTheme.item),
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

  Widget _buildLast7Days() {
    final rows = _stats.reversed.toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionHeader(title: 'Last 7 days'),
        const SizedBox(height: AppTheme.space8),
        for (var i = 0; i < rows.length; i++)
          ListRow(
            minHeight: 40,
            isLast: i == rows.length - 1,
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    i == 0 ? 'Today' : _formatDayLabel(rows[i].dayKey),
                    style: AppTheme.body,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Text(
                  _formatDayUsage(rows[i]),
                  style: AppTheme.caption,
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildTasksSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(
          title: 'Tasks',
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _InlineLink(
                label: 'See all',
                onTap: widget.onOpenTasks,
              ),
              IconButton(
                onPressed: widget.onAddTask,
                tooltip: 'Add task',
                constraints: const BoxConstraints(
                  minWidth: AppTheme.touchTargetMin,
                  minHeight: AppTheme.touchTargetMin,
                ),
                icon: const Icon(
                  Icons.add,
                  size: 22,
                  color: AppTheme.textPrimary,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppTheme.space8),
        if (_openTasks.isEmpty)
          ListRow(
            minHeight: 56,
            isLast: true,
            child: Text(
              'No tasks yet. Tap + to add one.',
              style: AppTheme.body.copyWith(color: AppTheme.textSecondary),
            ),
          )
        else
          for (var i = 0; i < _openTasks.length; i++)
            ListRow(
              minHeight: 56,
              isLast: i == _openTasks.length - 1,
              onTap: widget.onOpenTasks,
              child: _TaskRowContent(
                todo: _openTasks[i],
                dueText: _openTasks[i].dueAt != null
                    ? _formatDue(_openTasks[i].dueAt!)
                    : null,
                onComplete: () => _completeTask(_openTasks[i]),
              ),
            ),
      ],
    );
  }

  Widget _buildProjectsRow() {
    final active = _activeProject;
    final String? progressText =
        active != null && active.totalCount > 0 ? active.progressLabel : null;
    final nextStep = active?.nextStep;

    final String subtitle;
    if (active == null) {
      subtitle = _projectsError
          ? "Couldn't load projects"
          : (_projectsLoaded ? 'No active project' : 'Open projects');
    } else if (progressText != null) {
      subtitle = '${active.title} · $progressText';
    } else {
      subtitle = active.title;
    }

    return ListRow(
      minHeight: 56,
      isLast: true,
      onTap: widget.onOpenProjects,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppTheme.space12),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Projects',
                    style: AppTheme.item,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: AppTheme.space4),
                  Text(
                    subtitle,
                    style: AppTheme.caption.copyWith(
                      color: active == null && _projectsError
                          ? AppTheme.dangerText
                          : AppTheme.textSecondary,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (active != null && nextStep != null) ...[
                    const SizedBox(height: AppTheme.space4),
                    Text(
                      'Next: ${nextStep.text}',
                      style: AppTheme.caption,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: AppTheme.space8),
            const Icon(
              Icons.chevron_right,
              size: 20,
              color: AppTheme.textSecondary,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPauseRow() {
    return ListRow(
      minHeight: 56,
      isLast: true,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Pause screen', style: AppTheme.item),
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

  static String _formatDue(DateTime dt) {
    final month = _months[dt.month - 1];
    final hour12 = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
    final min = dt.minute.toString().padLeft(2, '0');
    final amPm = dt.hour >= 12 ? 'PM' : 'AM';
    return '${dt.day} $month, $hour12:$min $amPm';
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
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppTheme.radiusBar),
      child: ConstrainedBox(
        constraints: const BoxConstraints(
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
    );
  }
}

class _TaskRowContent extends StatelessWidget {
  final TodoItem todo;
  final String? dueText;
  final VoidCallback onComplete;

  const _TaskRowContent({
    required this.todo,
    required this.dueText,
    required this.onComplete,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Semantics(
          button: true,
          label: 'Complete ${todo.title}',
          child: InkWell(
            onTap: onComplete,
            customBorder: const CircleBorder(),
            child: SizedBox(
              width: AppTheme.touchTargetMin,
              height: AppTheme.touchTargetMin,
              child: Center(
                child: Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: AppTheme.textSecondary,
                      width: 2,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: AppTheme.space4),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                todo.title,
                style: AppTheme.item,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              if (dueText != null)
                Text(
                  dueText!,
                  style: AppTheme.caption,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
            ],
          ),
        ),
        const SizedBox(width: AppTheme.space8),
        _priorityChip(todo.priority),
      ],
    );
  }

  static Widget _priorityChip(TodoPriority priority) {
    switch (priority) {
      case TodoPriority.high:
        return AppChip(label: priority.label, color: AppTheme.dangerText);
      case TodoPriority.medium:
        return AppChip(label: priority.label, color: AppTheme.warning);
      case TodoPriority.low:
        return AppChip(
          label: priority.label,
          color: AppTheme.textSecondary,
          borderColor: AppTheme.mutedFill,
        );
    }
  }
}
