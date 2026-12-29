import 'dart:async';
import 'package:flutter/material.dart';
import '../../core/channels/limits_channel.dart';
import '../../core/channels/monitor_channel.dart';
import '../../core/channels/project_channel.dart';
import '../../core/channels/todo_channel.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/app_chip.dart';
import '../../core/widgets/feedlock_logo.dart';
import '../../core/widgets/goal_ring.dart';
import '../../core/widgets/status_pill.dart';
import '../../models/dashboard_state.dart';
import '../../models/insights.dart';
import '../../models/project.dart';
import '../../models/todo_item.dart';

class DashboardScreen extends StatefulWidget {
  final VoidCallback? onOpenUsage;
  final VoidCallback? onOpenTasks;
  final VoidCallback? onAddTask;
  final VoidCallback? onOpenProjectsTab;
  final ValueChanged<String>? onOpenProjectDetail;
  final ValueNotifier<int>? projectsRefreshTrigger;

  const DashboardScreen({
    super.key,
    this.onOpenUsage,
    this.onOpenTasks,
    this.onAddTask,
    this.onOpenProjectsTab,
    this.onOpenProjectDetail,
    this.projectsRefreshTrigger,
  });

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  static const _pollInterval = Duration(seconds: 1);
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
  InsightsData _insights = InsightsData.empty();
  List<TodoItem> _openTasks = const [];
  bool _loading = true;
  bool _hasLoadError = false;
  ProjectList _projectList = ProjectList.empty;
  bool _projectsLoaded = false;
  bool _projectsError = false;
  Timer? _pollTimer;

  @override
  void initState() {
    super.initState();
    _startPolling();
    widget.projectsRefreshTrigger?.addListener(_refreshAll);
    _loadProjects();
  }

  @override
  void didUpdateWidget(covariant DashboardScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.projectsRefreshTrigger != widget.projectsRefreshTrigger) {
      oldWidget.projectsRefreshTrigger?.removeListener(_refreshAll);
      widget.projectsRefreshTrigger?.addListener(_refreshAll);
    }
  }

  Future<void> _loadProjects() async {
    try {
      final projectList = await ProjectChannel.instance.getProjects();
      if (!mounted) return;
      setState(() {
        _projectList = projectList;
        _projectsLoaded = true;
        _projectsError = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _projectList = ProjectList.empty;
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
        LimitsChannel.instance.getInsights(),
        TodoChannel.instance.getTodos(),
      ]);
      if (!mounted) return;
      final todos = results[2] as List<TodoItem>;
      setState(() {
        _state = results[0] as DashboardState;
        _insights = results[1] as InsightsData;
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
    widget.projectsRefreshTrigger?.removeListener(_refreshAll);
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
                const SizedBox(height: AppTheme.space16),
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
                      TextButton(
                        onPressed: _refreshAll,
                        style: TextButton.styleFrom(
                          minimumSize: const Size(0, AppTheme.touchTargetMin),
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppTheme.space12,
                          ),
                        ),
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
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildHeader(),
                const SizedBox(height: AppTheme.space16),
                if (_state.isCooldownActive) ...[
                  _buildCooldownCard(),
                  const SizedBox(height: AppTheme.space12),
                ],
                _buildUsageCard(),
                const SizedBox(height: AppTheme.space12),
                _buildActiveProjectCard(),
                const SizedBox(height: AppTheme.space12),
                _buildTasksCard(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    final pill = StatusPill(
      label: _state.isMonitoring ? 'Monitoring on' : 'Monitoring off',
      icon: Icons.verified_user_outlined,
      iconColor:
          _state.isMonitoring ? AppTheme.success : AppTheme.textSecondary,
    );
    final helpButton = IconButton(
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
    );

    final scale = MediaQuery.textScalerOf(context).scale(1.0);
    if (scale > 1.15) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Semantics(
                  header: true,
                  child: Row(
                    children: [
                      const FeedlockLogo(size: 22),
                      const SizedBox(width: AppTheme.space8),
                      Flexible(
                        child: Text(
                          'Feedlock',
                          style: AppTheme.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              helpButton,
            ],
          ),
          const SizedBox(height: AppTheme.space4),
          pill,
        ],
      );
    }

    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: AppTheme.touchTargetMin),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Row(
                children: [
                  const FeedlockLogo(size: 22),
                  const SizedBox(width: AppTheme.space8),
                  Flexible(
                    child: Text(
                      'Feedlock',
                      style: AppTheme.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: AppTheme.space8),
          pill,
          helpButton,
        ],
      ),
    );
  }

  Widget _buildCooldownCard() {
    final remaining = formatCountdown(_state.cooldownRemaining);
    return Semantics(
      label: 'Cooldown active, $remaining left',
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.lock_outline,
                  size: 18,
                  color: AppTheme.dangerText,
                ),
                const SizedBox(width: AppTheme.space8),
                Flexible(
                  child: Text(
                    'Cooldown active',
                    style: AppTheme.section.copyWith(
                      color: AppTheme.dangerText,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppTheme.space8),
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.end,
              spacing: AppTheme.space8,
              runSpacing: AppTheme.space4,
              children: [
                Text(
                  remaining,
                  style: AppTheme.countdown.copyWith(
                    fontSize: 36,
                    height: 42 / 36,
                    color: AppTheme.textPrimary,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(
                    'left',
                    style: AppTheme.unit,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildUsageCard() {
    final goal = _insights.goalMinutes;
    final hasValidGoal = goal > 0;
    final today =
        hasValidGoal ? _insights.todayMinutes : _state.todayUsage.inMinutes;
    final progress = hasValidGoal ? today / goal : 0.0;
    final over = hasValidGoal && today > goal;
    final percent = (progress.clamp(0.0, 1.0) * 100).floor();

    final String valueText;
    final String unitText;
    if (today < 60) {
      valueText = '$today';
      unitText = 'min';
    } else {
      final hours = today ~/ 60;
      final mins = (today % 60).toString().padLeft(2, '0');
      valueText = '$hours:$mins';
      unitText = 'h';
    }

    return AppCard(
      onTap: widget.onOpenUsage,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          GoalRing(
            progress: progress,
            over: over,
            semanticsLabel: hasValidGoal
                ? 'Daily goal, $today of $goal minutes'
                : 'No daily goal set',
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppTheme.space8),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  hasValidGoal ? '$percent%' : '--',
                  style: hasValidGoal
                      ? AppTheme.item
                      : AppTheme.item.copyWith(color: AppTheme.textSecondary),
                ),
              ),
            ),
          ),
          const SizedBox(width: AppTheme.space16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Time on Instagram today',
                  style: AppTheme.caption,
                ),
                const SizedBox(height: AppTheme.space4),
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.end,
                  spacing: AppTheme.space4,
                  runSpacing: 2,
                  children: [
                    Text(valueText, style: AppTheme.value),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Text(unitText, style: AppTheme.unit),
                    ),
                  ],
                ),
                const SizedBox(height: AppTheme.space4),
                Text(
                  hasValidGoal ? '$today of $goal min' : 'No daily goal set.',
                  style: AppTheme.body.copyWith(color: AppTheme.textSecondary),
                ),
                if (over) ...[
                  const SizedBox(height: AppTheme.space4),
                  Text(
                    'Over goal by ${today - goal} min',
                    style: AppTheme.caption.copyWith(
                      color: AppTheme.dangerText,
                    ),
                  ),
                ],
                const SizedBox(height: AppTheme.space8),
                _buildStatusLine(),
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
    );
  }

  Widget _buildStatusLine() {
    if (_state.isCooldownActive) {
      return Semantics(
        label: 'Cooldown active',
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
                'Cooldown active',
                style: AppTheme.caption.copyWith(color: AppTheme.dangerText),
              ),
            ),
          ],
        ),
      );
    }

    if (_state.isMonitoring) {
      return Semantics(
        label: 'Instagram is available',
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
                'Instagram is available',
                style: AppTheme.caption.copyWith(color: AppTheme.textPrimary),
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
        style: AppTheme.caption,
      ),
    );
  }

  Widget _projectStatusChip(ProjectStatus status) {
    switch (status) {
      case ProjectStatus.done:
        return AppChip(label: status.label, color: AppTheme.success);
      case ProjectStatus.building:
        return AppChip(
          label: status.label,
          color: AppTheme.textPrimary,
          borderColor: AppTheme.textPrimary,
        );
      case ProjectStatus.idea:
        return AppChip(
          label: status.label,
          color: AppTheme.textSecondary,
          borderColor: AppTheme.mutedFill,
        );
    }
  }

  Widget _buildActiveProjectCard() {
    final project = _projectList.dashboardProject;

    if (project == null && _projectsError) {
      return AppCard(
        onTap: widget.onOpenProjectsTab,
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Projects', style: AppTheme.caption),
                  const SizedBox(height: AppTheme.space4),
                  Text(
                    "Couldn't load projects",
                    style: AppTheme.body.copyWith(color: AppTheme.dangerText),
                  ),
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
      );
    }

    if (project != null) {
      final isPinned = _projectList.isPinnedActive(project);
      final isDone = project.status == ProjectStatus.done;
      final nextStep = project.nextStep;
      final hasSteps = project.totalCount > 0;
      final allDone = hasSteps && project.doneCount == project.totalCount;

      final String stepText;
      final Color stepColor;
      if (nextStep != null) {
        stepText = nextStep.text;
        stepColor = AppTheme.textPrimary;
      } else if (isDone) {
        stepText = 'Completed';
        stepColor = AppTheme.success;
      } else if (allDone) {
        stepText = 'All steps done';
        stepColor = AppTheme.success;
      } else {
        stepText = 'No steps yet';
        stepColor = AppTheme.textSecondary;
      }

      final VoidCallback? onTap = isDone
          ? widget.onOpenProjectsTab
          : (widget.onOpenProjectDetail != null
              ? () => widget.onOpenProjectDetail!(project.id)
              : null);

      return AppCard(
        onTap: onTap,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: AppTheme.space8,
                    runSpacing: AppTheme.space4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        'Projects',
                        style: AppTheme.caption,
                      ),
                      if (isPinned)
                        const AppChip(
                          label: 'Active',
                          color: AppTheme.textPrimary,
                          borderColor: AppTheme.border,
                        )
                      else
                        _projectStatusChip(project.status),
                    ],
                  ),
                  const SizedBox(height: AppTheme.space4),
                  Text(
                    project.title,
                    style: AppTheme.item.copyWith(
                      color: AppTheme.textSecondary,
                    ),
                  ),
                  const SizedBox(height: AppTheme.space4),
                  Text(
                    stepText,
                    style: AppTheme.title.copyWith(
                      color: stepColor,
                    ),
                  ),
                  if (hasSteps) ...[
                    const SizedBox(height: AppTheme.space12),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(AppTheme.radiusBar),
                      child: LinearProgressIndicator(
                        value: project.progress.clamp(0.0, 1.0),
                        minHeight: 6,
                        backgroundColor: AppTheme.raised,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          (isDone || allDone)
                              ? AppTheme.success
                              : AppTheme.textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(height: AppTheme.space8),
                    Text(
                      '${project.doneCount} of ${project.totalCount} done',
                      style: AppTheme.caption,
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
      );
    }

    return AppCard(
      onTap: widget.onOpenProjectsTab,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Projects', style: AppTheme.caption),
                const SizedBox(height: AppTheme.space4),
                Text(
                  _projectsLoaded ? 'Choose a project' : 'Loading projects...',
                  style: AppTheme.title.copyWith(
                    color: _projectsLoaded
                        ? AppTheme.textPrimary
                        : AppTheme.textSecondary,
                  ),
                ),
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
    );
  }

  Widget _buildTasksCard() {
    return AppCard(
      padding: const EdgeInsets.fromLTRB(
        AppTheme.space16,
        AppTheme.space8,
        AppTheme.space8,
        AppTheme.space12,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text('Tasks', style: AppTheme.section),
                ),
              ),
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
          if (_openTasks.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                0,
                AppTheme.space8,
                AppTheme.space8,
                AppTheme.space8,
              ),
              child: Text(
                'No tasks yet. Tap + to add one.',
                style: AppTheme.body.copyWith(color: AppTheme.textSecondary),
              ),
            )
          else
            for (var i = 0; i < _openTasks.length; i++) ...[
              if (i > 0)
                const Padding(
                  padding: EdgeInsets.only(right: AppTheme.space8),
                  child: Divider(
                    color: AppTheme.divider,
                    height: AppTheme.borderWidth,
                    thickness: AppTheme.borderWidth,
                  ),
                ),
              InkWell(
                onTap: widget.onOpenTasks,
                borderRadius: BorderRadius.circular(AppTheme.radiusBar),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    minHeight: AppTheme.touchTargetMin,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(
                      0,
                      AppTheme.space4,
                      AppTheme.space8,
                      AppTheme.space4,
                    ),
                    child: _TaskRowContent(
                      todo: _openTasks[i],
                      dueText: _openTasks[i].dueAt != null
                          ? _formatDue(_openTasks[i].dueAt!)
                          : null,
                      onComplete: () => _completeTask(_openTasks[i]),
                    ),
                  ),
                ),
              ),
            ],
        ],
      ),
    );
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
                maxLines: 2,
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
