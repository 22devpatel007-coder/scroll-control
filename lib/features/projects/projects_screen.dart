import 'package:flutter/material.dart';
import '../../core/channels/project_channel.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/app_chip.dart';
import '../../models/project.dart';
import '../ideas/idea_settings_screen.dart';
import 'project_detail_screen.dart';
import 'project_edit_sheet.dart';

class ProjectsScreen extends StatefulWidget {
  final bool showBackButton;
  final ValueChanged<String>? onOpenProjectDetail;
  final ValueNotifier<int>? refreshTrigger;

  const ProjectsScreen({
    super.key,
    this.showBackButton = false,
    this.onOpenProjectDetail,
    this.refreshTrigger,
  });

  @override
  State<ProjectsScreen> createState() => _ProjectsScreenState();
}

class _ProjectsScreenState extends State<ProjectsScreen> {
  ProjectList _data = ProjectList.empty;
  bool _loading = true;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    widget.refreshTrigger?.addListener(_onRefreshTrigger);
    _loadProjects();
  }

  @override
  void didUpdateWidget(covariant ProjectsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshTrigger != widget.refreshTrigger) {
      oldWidget.refreshTrigger?.removeListener(_onRefreshTrigger);
      widget.refreshTrigger?.addListener(_onRefreshTrigger);
    }
  }

  @override
  void dispose() {
    widget.refreshTrigger?.removeListener(_onRefreshTrigger);
    super.dispose();
  }

  void _onRefreshTrigger() {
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

  Future<void> _openEditSheet() async {
    final changed = await ProjectEditSheet.show(context);
    if (changed == true && mounted) {
      await _loadProjects();
    }
  }

  Future<void> _openProjectDetail(Project project) async {
    if (widget.onOpenProjectDetail != null) {
      widget.onOpenProjectDetail!(project.id);
      return;
    }
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ProjectDetailScreen(projectId: project.id),
      ),
    );
    if (mounted) {
      await _loadProjects();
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
          if (widget.showBackButton) ...[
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
          ],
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
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const IdeaSettingsScreen()),
            ),
            tooltip: 'Idea settings',
            constraints: const BoxConstraints(
              minWidth: AppTheme.touchTargetMin,
              minHeight: AppTheme.touchTargetMin,
            ),
            icon: const Icon(
              Icons.settings_outlined,
              color: AppTheme.textPrimary,
            ),
          ),
          IconButton(
            onPressed: _openEditSheet,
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
                onPressed: () => _loadProjects(showSpinner: true),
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

  Widget _buildEmptyState() {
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
                'Track what you are building, one step at a time.',
                style: AppTheme.body.copyWith(color: AppTheme.textSecondary),
              ),
              const SizedBox(height: AppTheme.space20),
              ElevatedButton.icon(
                onPressed: _openEditSheet,
                icon: const Icon(Icons.add, size: 20),
                label: const Text('Add project'),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildProjectList() {
    final projects = _data.projects;
    return ListView.separated(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(
        AppTheme.screenPaddingH,
        AppTheme.space8,
        AppTheme.screenPaddingH,
        AppTheme.space28,
      ),
      itemCount: projects.length + 1,
      separatorBuilder: (_, _) => const SizedBox(height: AppTheme.space12),
      itemBuilder: (context, index) {
        if (index == projects.length) {
          return Padding(
            padding: const EdgeInsets.only(top: AppTheme.space4),
            child: ElevatedButton.icon(
              onPressed: _openEditSheet,
              icon: const Icon(Icons.add, size: 20),
              label: const Text('Add project'),
            ),
          );
        }

        final project = projects[index];
        final isActive = project.id == _data.activeId;
        return _ProjectSummaryCard(
          project: project,
          isActive: isActive,
          onTap: () => _openProjectDetail(project),
        );
      },
    );
  }
}

class _ProjectSummaryCard extends StatelessWidget {
  final Project project;
  final bool isActive;
  final VoidCallback onTap;

  const _ProjectSummaryCard({
    required this.project,
    required this.isActive,
    required this.onTap,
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
    final progressFill = isDone ? AppTheme.success : AppTheme.textPrimary;

    return AppCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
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
                padding: EdgeInsets.only(top: 1),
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
          ],
          if (nextStep != null) ...[
            const SizedBox(height: AppTheme.space12),
            Text(
              'Next: ${nextStep.text}',
              style: AppTheme.caption,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ],
      ),
    );
  }
}
