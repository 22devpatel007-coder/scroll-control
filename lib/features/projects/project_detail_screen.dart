import 'package:flutter/material.dart';
import '../../core/channels/project_channel.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/app_chip.dart';
import '../../models/project.dart';
import 'project_edit_sheet.dart';

class ProjectDetailScreen extends StatefulWidget {
  final String projectId;
  final VoidCallback? onOpenTasks;

  const ProjectDetailScreen({
    super.key,
    required this.projectId,
    this.onOpenTasks,
  });

  @override
  State<ProjectDetailScreen> createState() => _ProjectDetailScreenState();
}

class _ProjectDetailScreenState extends State<ProjectDetailScreen> {
  Project? _project;
  bool _isActive = false;
  bool _loading = true;
  String? _loadError;
  bool _busy = false;
  bool _addingToTasks = false;

  @override
  void initState() {
    super.initState();
    _loadProject();
  }

  @override
  void didUpdateWidget(covariant ProjectDetailScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.projectId != widget.projectId) {
      _project = null;
      _isActive = false;
      _loadProject(showSpinner: true);
    }
  }

  Future<void> _loadProject({
    bool showSpinner = false,
    bool popIfMissing = false,
  }) async {
    if (showSpinner && mounted) {
      setState(() {
        _loading = true;
        _loadError = null;
      });
    }
    try {
      final result = await ProjectChannel.instance.getProjects();
      if (!mounted) return;

      Project? match;
      for (final project in result.projects) {
        if (project.id == widget.projectId) {
          match = project;
          break;
        }
      }

      if (match == null && popIfMissing) {
        Navigator.of(context).pop(true);
        return;
      }

      setState(() {
        _project = match;
        _isActive = match != null && result.activeId == match.id;
        _loading = false;
        _loadError = null;
      });
    } catch (e) {
      if (!mounted) return;
      final message = ProjectChannel.mapError(e);
      setState(() {
        _loading = false;
        if (_project == null) {
          _loadError = message;
        } else {
          _loadError = null;
        }
      });
      if (_project != null) {
        _showErrorSnackBar(message);
      }
    }
  }

  Future<void> _openEditSheet(Project project) async {
    if (_busy) return;
    final changed = await ProjectEditSheet.show(context, project);
    if (changed == true && mounted) {
      await _loadProject(popIfMissing: true);
    }
  }

  Future<void> _setActive(Project project) async {
    if (_busy || _isActive || project.status == ProjectStatus.done) return;
    setState(() => _busy = true);
    try {
      await ProjectChannel.instance.setActiveProject(project.id);
      if (!mounted) return;
      await _loadProject();
    } catch (e) {
      _showErrorSnackBar(ProjectChannel.mapError(e));
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _setStepDone(
    Project project,
    ProjectStep step,
    bool done,
  ) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await ProjectChannel.instance.setStepDone(
        projectId: project.id,
        stepId: step.id,
        done: done,
      );
      if (!mounted) return;
      await _loadProject();
    } catch (e) {
      _showErrorSnackBar(ProjectChannel.mapError(e));
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _addNextStepToTasks(Project project) async {
    if (_busy || _addingToTasks) return;
    final nextStep = project.nextStep;
    if (!_isActive || nextStep == null || nextStep.taskPending) return;

    setState(() {
      _busy = true;
      _addingToTasks = true;
    });
    try {
      final added = await ProjectChannel.instance.addNextStepToTasks(project.id);
      if (!mounted) return;
      await _loadProject();
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            duration: const Duration(seconds: 5),
            content: Text(
              added ? 'Added to Tasks' : 'Already added to Tasks.',
            ),
            action: added && widget.onOpenTasks != null
                ? SnackBarAction(
                    label: 'Tasks',
                    onPressed: widget.onOpenTasks!,
                  )
                : null,
          ),
        );
    } catch (e) {
      _showErrorSnackBar(ProjectChannel.mapError(e));
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _addingToTasks = false;
        });
      }
    }
  }

  Future<void> _confirmDelete(Project project) async {
    if (_busy) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Delete this project?', style: AppTheme.title),
        content: Text("This can't be undone.", style: AppTheme.body),
        actions: [
          OutlinedButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: TextButton.styleFrom(
              foregroundColor: AppTheme.dangerText,
              minimumSize: const Size(0, AppTheme.touchTargetMin),
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _busy = true);
    try {
      await ProjectChannel.instance.deleteProject(project.id);
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      _showErrorSnackBar(ProjectChannel.mapError(e));
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  void _showErrorSnackBar(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 5),
          content: Text(
            message,
            style: AppTheme.body.copyWith(
              fontSize: 14,
              height: 20 / 14,
              color: AppTheme.dangerText,
            ),
          ),
        ),
      );
  }

  Widget _statusChip(ProjectStatus status) {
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

  @override
  Widget build(BuildContext context) {
    final project = _project;

    return Scaffold(
      backgroundColor: AppTheme.background,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppTheme.screenPaddingH,
                AppTheme.screenPaddingTop,
                AppTheme.screenPaddingH,
                AppTheme.space16,
              ),
              child: _buildHeader(project),
            ),
            Expanded(
              child: _buildBody(project),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(Project? project) {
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
              child: Text(
                'Project',
                style: AppTheme.title,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
          if (project != null) ...[
            IconButton(
              onPressed: _busy ? null : () => _openEditSheet(project),
              tooltip: 'Edit project',
              constraints: const BoxConstraints(
                minWidth: AppTheme.touchTargetMin,
                minHeight: AppTheme.touchTargetMin,
              ),
              icon: const Icon(
                Icons.edit_outlined,
                color: AppTheme.textPrimary,
              ),
            ),
            IconButton(
              onPressed: _busy ? null : () => _confirmDelete(project),
              tooltip: 'Delete project',
              constraints: const BoxConstraints(
                minWidth: AppTheme.touchTargetMin,
                minHeight: AppTheme.touchTargetMin,
              ),
              icon: const Icon(
                Icons.delete_outline,
                color: AppTheme.dangerText,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildBody(Project? project) {
    if (_loading) {
      return const Center(
        child: CircularProgressIndicator(
          color: AppTheme.textSecondary,
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () => _loadProject(),
      color: AppTheme.textPrimary,
      backgroundColor: AppTheme.surface,
      child: _loadError != null
          ? _buildErrorState()
          : project == null
              ? _buildNotFoundState()
              : _buildDetailContent(project),
    );
  }

  Widget _buildErrorState() {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(
        AppTheme.screenPaddingH,
        AppTheme.space8,
        AppTheme.screenPaddingH,
        AppTheme.space24,
      ),
      children: [
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                _loadError!,
                style: AppTheme.body.copyWith(color: AppTheme.dangerText),
              ),
              const SizedBox(height: AppTheme.space12),
              OutlinedButton(
                onPressed: () => _loadProject(showSpinner: true),
                style: OutlinedButton.styleFrom(
                  minimumSize:
                      const Size(double.infinity, AppTheme.touchTargetMin),
                ),
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildNotFoundState() {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(
        AppTheme.screenPaddingH,
        AppTheme.space8,
        AppTheme.screenPaddingH,
        AppTheme.space24,
      ),
      children: [
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Project not found.',
                style: AppTheme.body.copyWith(color: AppTheme.textSecondary),
              ),
              const SizedBox(height: AppTheme.space16),
              OutlinedButton(
                onPressed: () => Navigator.pop(context),
                style: OutlinedButton.styleFrom(
                  minimumSize:
                      const Size(double.infinity, AppTheme.touchTargetMin),
                ),
                child: const Text('Back'),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildDetailContent(Project project) {
    final nextStep = project.nextStep;
    final hasSteps = project.steps.isNotEmpty;
    final isDone = project.status == ProjectStatus.done;
    final canSetActive = !_isActive && !isDone;
    final progressFill = isDone ? AppTheme.success : AppTheme.textPrimary;
    final understanding = project.understanding.trim();

    return SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(
        AppTheme.screenPaddingH,
        AppTheme.space8,
        AppTheme.screenPaddingH,
        AppTheme.space28,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  project.title,
                  style: AppTheme.title,
                ),
                const SizedBox(height: AppTheme.space12),
                Wrap(
                  spacing: AppTheme.space8,
                  runSpacing: AppTheme.space4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    _statusChip(project.status),
                    if (_isActive)
                      const AppChip(
                        label: 'Active',
                        color: AppTheme.textPrimary,
                        borderColor: AppTheme.border,
                      ),
                  ],
                ),
                const SizedBox(height: AppTheme.space16),
                if (hasSteps) ...[
                  Text(
                    '${project.doneCount} of ${project.totalCount} done',
                    style: AppTheme.caption,
                  ),
                  const SizedBox(height: AppTheme.space8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(AppTheme.radiusBar),
                    child: LinearProgressIndicator(
                      value: project.progress.clamp(0.0, 1.0),
                      minHeight: 4,
                      backgroundColor: AppTheme.divider,
                      color: progressFill,
                    ),
                  ),
                ] else
                  Text(
                    'No steps yet',
                    style: AppTheme.caption,
                  ),
                if (canSetActive) ...[
                  const SizedBox(height: AppTheme.space16),
                  OutlinedButton(
                    onPressed: _busy ? null : () => _setActive(project),
                    style: OutlinedButton.styleFrom(
                      minimumSize:
                          const Size(double.infinity, AppTheme.touchTargetMin),
                    ),
                    child: const Text('Set active'),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: AppTheme.space12),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('What I understood', style: AppTheme.section),
                const SizedBox(height: AppTheme.space8),
                Text(
                  understanding.isNotEmpty
                      ? project.understanding
                      : 'No notes added yet.',
                  style: AppTheme.body.copyWith(
                    color: understanding.isNotEmpty
                        ? AppTheme.textPrimary
                        : AppTheme.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          if (nextStep != null) ...[
            const SizedBox(height: AppTheme.space12),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Next step', style: AppTheme.section),
                  const SizedBox(height: AppTheme.space8),
                  Text(nextStep.text, style: AppTheme.body),
                  const SizedBox(height: AppTheme.space16),
                  ElevatedButton(
                    onPressed: _busy
                        ? null
                        : () => _setStepDone(project, nextStep, true),
                    child: const Text('Mark next step done'),
                  ),
                  if (_isActive) ...[
                    const SizedBox(height: AppTheme.space12),
                    OutlinedButton(
                      onPressed: (_busy || nextStep.taskPending)
                          ? null
                          : () => _addNextStepToTasks(project),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(
                          double.infinity,
                          AppTheme.touchTargetMin,
                        ),
                        foregroundColor: nextStep.taskPending
                            ? AppTheme.textSecondary
                            : AppTheme.textPrimary,
                        disabledForegroundColor: AppTheme.textSecondary,
                        side: BorderSide(
                          color: nextStep.taskPending
                              ? AppTheme.divider
                              : AppTheme.border,
                          width: AppTheme.borderWidth,
                        ),
                      ),
                      child: Text(
                        nextStep.taskPending
                            ? 'Added to Tasks'
                            : _addingToTasks
                                ? 'Adding...'
                                : 'Add next step to Tasks',
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
          const SizedBox(height: AppTheme.space12),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text('Steps', style: AppTheme.section),
                    ),
                    if (hasSteps)
                      Text(
                        '${project.doneCount} of ${project.totalCount} done',
                        style: AppTheme.caption,
                      ),
                  ],
                ),
                if (!hasSteps) ...[
                  const SizedBox(height: AppTheme.space8),
                  Text(
                    'No steps yet. Tap Edit to add steps.',
                    style: AppTheme.body.copyWith(
                      color: AppTheme.textSecondary,
                    ),
                  ),
                ] else ...[
                  const SizedBox(height: AppTheme.space8),
                  for (var i = 0; i < project.steps.length; i++) ...[
                    if (i > 0)
                      const Divider(
                        height: AppTheme.borderWidth,
                        thickness: AppTheme.borderWidth,
                        color: AppTheme.divider,
                      ),
                    _DetailStepRow(
                      step: project.steps[i],
                      busy: _busy,
                      onToggle: () => _setStepDone(
                        project,
                        project.steps[i],
                        !project.steps[i].done,
                      ),
                    ),
                  ],
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailStepRow extends StatelessWidget {
  final ProjectStep step;
  final bool busy;
  final VoidCallback onToggle;

  const _DetailStepRow({
    required this.step,
    required this.busy,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: step.done ? 'Mark ${step.text} not done' : 'Complete ${step.text}',
      child: InkWell(
        onTap: busy ? null : onToggle,
        borderRadius: BorderRadius.circular(AppTheme.radiusInput),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: AppTheme.touchTargetMin),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: AppTheme.space4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                SizedBox(
                  width: AppTheme.touchTargetMin,
                  height: AppTheme.touchTargetMin,
                  child: Center(
                    child: Container(
                      width: 24,
                      height: 24,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: step.done
                              ? AppTheme.success
                              : AppTheme.textSecondary,
                          width: 2,
                        ),
                      ),
                      child: step.done
                          ? const Icon(
                              Icons.check,
                              size: 14,
                              color: AppTheme.success,
                            )
                          : null,
                    ),
                  ),
                ),
                const SizedBox(width: AppTheme.space4),
                Expanded(
                  child: Text(
                    step.text,
                    style: AppTheme.body.copyWith(
                      color: step.done
                          ? AppTheme.textSecondary
                          : AppTheme.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
