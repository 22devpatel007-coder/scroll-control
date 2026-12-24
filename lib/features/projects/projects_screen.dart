import 'package:flutter/material.dart';
import '../../core/channels/project_channel.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_chip.dart';
import '../../core/widgets/list_row.dart';
import '../../models/project.dart';
import 'project_edit_sheet.dart';

class ProjectsScreen extends StatefulWidget {
  const ProjectsScreen({super.key});

  @override
  State<ProjectsScreen> createState() => _ProjectsScreenState();
}

class _ProjectsScreenState extends State<ProjectsScreen> {
  ProjectList _data = ProjectList.empty;
  bool _loading = true;
  String? _loadError;
  bool _busy = false;
  bool _addingToTasks = false;

  @override
  void initState() {
    super.initState();
    _loadProjects();
  }

  Future<void> _loadProjects({bool showSpinner = false}) async {
    if (showSpinner && mounted) {
      setState(() {
        _loading = true;
        _loadError = null;
      });
    }
    try {
      final result = await ProjectChannel.instance.getProjects();
      if (!mounted) return;
      setState(() {
        _data = result;
        _loading = false;
        _loadError = null;
      });
    } catch (e) {
      if (!mounted) return;
      final message = ProjectChannel.mapError(e);
      setState(() {
        _loading = false;
        if (_data.projects.isEmpty) {
          _loadError = message;
        } else {
          _loadError = null;
        }
      });
      if (_data.projects.isNotEmpty) {
        _showErrorSnackBar(message);
      }
    }
  }

  Future<void> _openEditSheet([Project? project]) async {
    if (_busy) return;
    final changed = await ProjectEditSheet.show(context, project);
    if (changed == true && mounted) {
      await _loadProjects();
    }
  }

  Future<void> _setActiveProject(Project project) async {
    if (_busy || project.status == ProjectStatus.done) return;
    setState(() => _busy = true);
    try {
      await ProjectChannel.instance.setActiveProject(project.id);
      if (!mounted) return;
      await _loadProjects();
    } catch (e) {
      _showErrorSnackBar(ProjectChannel.mapError(e));
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _toggleStepDone(Project project, ProjectStep step) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await ProjectChannel.instance.setStepDone(
        projectId: project.id,
        stepId: step.id,
        done: !step.done,
      );
      if (!mounted) return;
      await _loadProjects();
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
    if (nextStep == null || nextStep.taskPending) return;

    setState(() {
      _busy = true;
      _addingToTasks = true;
    });
    try {
      final added = await ProjectChannel.instance.addNextStepToTasks(project.id);
      if (!mounted) return;
      await _loadProjects();
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            duration: const Duration(seconds: 5),
            content: Text(
              added ? 'Added to Tasks' : 'Already added to Tasks.',
            ),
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
      await _loadProjects();
    } catch (e) {
      _showErrorSnackBar(ProjectChannel.mapError(e));
    } finally {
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

  @override
  Widget build(BuildContext context) {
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
              child: _buildHeader(),
            ),
            Expanded(
              child: _buildBody(),
            ),
          ],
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
              child: Text(
                'Projects',
                style: AppTheme.title,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
          IconButton(
            onPressed: _busy ? null : () => _openEditSheet(),
            tooltip: 'Add project',
            constraints: const BoxConstraints(
              minWidth: AppTheme.touchTargetMin,
              minHeight: AppTheme.touchTargetMin,
            ),
            icon: const Icon(
              Icons.add,
              color: AppTheme.textPrimary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const Center(
        child: CircularProgressIndicator(color: AppTheme.textSecondary),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadProjects,
      color: AppTheme.textPrimary,
      backgroundColor: AppTheme.surface,
      child: _loadError != null
          ? _buildErrorState()
          : _data.projects.isEmpty
              ? _buildEmptyState()
              : _buildProjectList(),
    );
  }

  Widget _buildErrorState() {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(
        AppTheme.screenPaddingH,
        AppTheme.space12,
        AppTheme.screenPaddingH,
        AppTheme.space24,
      ),
      children: [
        Text(
          _loadError!,
          style: AppTheme.body.copyWith(color: AppTheme.dangerText),
        ),
        const SizedBox(height: AppTheme.space12),
        OutlinedButton(
          onPressed: () => _loadProjects(showSpinner: true),
          child: const Text('Retry'),
        ),
      ],
    );
  }

  Widget _buildEmptyState() {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(
        AppTheme.screenPaddingH,
        AppTheme.dashboardGap,
        AppTheme.screenPaddingH,
        AppTheme.space24,
      ),
      children: [
        Text(
          'Track what you are building, one step at a time.',
          style: AppTheme.body.copyWith(color: AppTheme.textSecondary),
        ),
        const SizedBox(height: AppTheme.space20),
        ElevatedButton.icon(
          onPressed: _busy ? null : () => _openEditSheet(),
          icon: const Icon(Icons.add, size: 20),
          label: const Text('Add project'),
        ),
      ],
    );
  }

  Widget _buildProjectList() {
    final projects = _data.projects;
    return ListView.builder(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(
        AppTheme.screenPaddingH,
        AppTheme.space8,
        AppTheme.screenPaddingH,
        AppTheme.space28,
      ),
      itemCount: projects.length,
      itemBuilder: (context, index) {
        final project = projects[index];
        final isActive = project.id == _data.activeId;
        final isLast = index == projects.length - 1;
        return _ProjectRow(
          project: project,
          isActive: isActive,
          isLast: isLast,
          busy: _busy,
          addingToTasks: _addingToTasks && isActive,
          onEdit: () => _openEditSheet(project),
          onDelete: () => _confirmDelete(project),
          onSetActive: () => _setActiveProject(project),
          onToggleStep: (step) => _toggleStepDone(project, step),
          onAddNextStepToTasks: () => _addNextStepToTasks(project),
        );
      },
    );
  }
}

class _ProjectRow extends StatelessWidget {
  final Project project;
  final bool isActive;
  final bool isLast;
  final bool busy;
  final bool addingToTasks;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback onSetActive;
  final ValueChanged<ProjectStep> onToggleStep;
  final VoidCallback onAddNextStepToTasks;

  const _ProjectRow({
    required this.project,
    required this.isActive,
    required this.isLast,
    required this.busy,
    required this.addingToTasks,
    required this.onEdit,
    required this.onDelete,
    required this.onSetActive,
    required this.onToggleStep,
    required this.onAddNextStepToTasks,
  });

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
    final nextStep = project.nextStep;
    final hasSteps = project.steps.isNotEmpty;
    final isDone = project.status == ProjectStatus.done;
    final canSetActive = !isActive && !isDone;
    final progressFill = isDone ? AppTheme.success : AppTheme.textPrimary;

    return ListRow(
      isLast: isLast,
      minHeight: 56,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppTheme.space16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            InkWell(
              onTap: busy ? null : onEdit,
              borderRadius: BorderRadius.circular(AppTheme.radiusInput),
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  minHeight: AppTheme.touchTargetMin,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            project.title,
                            style: AppTheme.item,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: AppTheme.space8),
                        const Padding(
                          padding: EdgeInsets.only(top: 2),
                          child: Icon(
                            Icons.chevron_right,
                            size: 20,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppTheme.space8),
                    Wrap(
                      spacing: AppTheme.space8,
                      runSpacing: AppTheme.space4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        _statusChip(project.status),
                        if (isActive)
                          const AppChip(
                            label: 'Active',
                            color: AppTheme.textPrimary,
                            borderColor: AppTheme.border,
                          ),
                      ],
                    ),
                    if (hasSteps) ...[
                      const SizedBox(height: AppTheme.space12),
                      Row(
                        children: [
                          Text(
                            project.progressLabel,
                            style: AppTheme.caption,
                          ),
                          const SizedBox(width: AppTheme.space12),
                          Expanded(
                            child: ClipRRect(
                              borderRadius:
                                  BorderRadius.circular(AppTheme.radiusBar),
                              child: LinearProgressIndicator(
                                value: project.progress.clamp(0.0, 1.0),
                                minHeight: 4,
                                backgroundColor: AppTheme.divider,
                                color: progressFill,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                    if (nextStep != null) ...[
                      const SizedBox(height: AppTheme.space8),
                      Text(
                        'Next: ${nextStep.text}',
                        style: AppTheme.caption,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ],
                ),
              ),
            ),
            if (isActive && hasSteps) ...[
              const SizedBox(height: AppTheme.space12),
              for (final step in project.steps)
                _ActiveStepRow(
                  step: step,
                  busy: busy,
                  onToggle: () => onToggleStep(step),
                ),
            ],
            if (isActive && nextStep != null) ...[
              const SizedBox(height: AppTheme.space12),
              ElevatedButton(
                onPressed: (busy || nextStep.taskPending)
                    ? null
                    : onAddNextStepToTasks,
                child: Text(
                  nextStep.taskPending
                      ? 'Added to Tasks'
                      : addingToTasks
                          ? 'Adding...'
                          : 'Add next step to Tasks',
                ),
              ),
            ],
            const SizedBox(height: AppTheme.space8),
            Wrap(
              spacing: AppTheme.space8,
              runSpacing: AppTheme.space4,
              crossAxisAlignment: WrapCrossAlignment.center,
              alignment: WrapAlignment.spaceBetween,
              children: [
                if (canSetActive)
                  OutlinedButton(
                    onPressed: busy ? null : onSetActive,
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, AppTheme.touchTargetMin),
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppTheme.space14,
                      ),
                      textStyle: AppTheme.link,
                    ),
                    child: const Text('Set active'),
                  )
                else
                  const SizedBox.shrink(),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      onPressed: busy ? null : onEdit,
                      tooltip: 'Edit project',
                      constraints: const BoxConstraints(
                        minWidth: AppTheme.touchTargetMin,
                        minHeight: AppTheme.touchTargetMin,
                      ),
                      icon: const Icon(
                        Icons.edit_outlined,
                        color: AppTheme.textSecondary,
                        size: 20,
                      ),
                    ),
                    IconButton(
                      onPressed: busy ? null : onDelete,
                      tooltip: 'Delete project',
                      constraints: const BoxConstraints(
                        minWidth: AppTheme.touchTargetMin,
                        minHeight: AppTheme.touchTargetMin,
                      ),
                      icon: const Icon(
                        Icons.delete_outline,
                        color: AppTheme.dangerText,
                        size: 20,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ActiveStepRow extends StatelessWidget {
  final ProjectStep step;
  final bool busy;
  final VoidCallback onToggle;

  const _ActiveStepRow({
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
          child: Row(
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
    );
  }
}
