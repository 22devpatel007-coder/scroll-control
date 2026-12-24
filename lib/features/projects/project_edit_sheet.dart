import 'package:flutter/material.dart';
import '../../core/channels/project_channel.dart';
import '../../core/theme/app_theme.dart';
import '../../models/project.dart';

class ProjectEditSheet extends StatefulWidget {
  final Project? initialProject;

  const ProjectEditSheet({super.key, this.initialProject});

  static Future<bool?> show(BuildContext context, [Project? project]) {
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppTheme.radiusSheet),
        ),
      ),
      builder: (_) => ProjectEditSheet(initialProject: project),
    );
  }

  @override
  State<ProjectEditSheet> createState() => _ProjectEditSheetState();
}

class _EditableStep {
  final String id;
  final TextEditingController controller;
  bool done;
  final bool taskPending;

  _EditableStep({
    required this.id,
    required String text,
    this.done = false,
    this.taskPending = false,
  }) : controller = TextEditingController(text: text);
}

class _ProjectEditSheetState extends State<ProjectEditSheet> {
  static const int _maxTitleLength = 100;
  static const int _maxUnderstandingLength = 2000;
  static const int _maxSteps = 20;
  static const int _maxStepLength = 100;

  late final TextEditingController _titleController;
  late final TextEditingController _understandingController;
  late final TextEditingController _newStepController;
  late ProjectStatus _status;
  late final List<_EditableStep> _steps;
  final List<TextEditingController> _removedStepControllers = [];

  bool _saving = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    final project = widget.initialProject;
    _titleController = TextEditingController(text: project?.title ?? '');
    _understandingController =
        TextEditingController(text: project?.understanding ?? '');
    _newStepController = TextEditingController();
    _status = project?.status ?? ProjectStatus.idea;
    _steps = (project?.steps ?? const [])
        .map(
          (step) => _EditableStep(
            id: step.id,
            text: step.text,
            done: step.done,
            taskPending: step.taskPending,
          ),
        )
        .toList();
  }

  @override
  void dispose() {
    _titleController.dispose();
    _understandingController.dispose();
    _newStepController.dispose();
    for (final step in _steps) {
      step.controller.dispose();
    }
    for (final controller in _removedStepControllers) {
      controller.dispose();
    }
    super.dispose();
  }

  bool get _isTitleValid {
    final trimmed = _titleController.text.trim();
    return trimmed.isNotEmpty && trimmed.length <= _maxTitleLength;
  }

  bool get _isUnderstandingValid {
    return _understandingController.text.length <= _maxUnderstandingLength;
  }

  bool get _hasEmptyStep {
    return _steps.any((s) => s.controller.text.trim().isEmpty);
  }

  bool get _hasOversizedStep {
    return _steps.any((s) => s.controller.text.trim().length > _maxStepLength);
  }

  bool get _areStepsValid {
    return _steps.length <= _maxSteps && !_hasEmptyStep && !_hasOversizedStep;
  }

  bool get _canAddStep {
    final trimmed = _newStepController.text.trim();
    return !_saving &&
        _steps.length < _maxSteps &&
        trimmed.isNotEmpty &&
        trimmed.length <= _maxStepLength;
  }

  bool get _canSave =>
      !_saving && _isTitleValid && _isUnderstandingValid && _areStepsValid;

  void _addStep() {
    final trimmed = _newStepController.text.trim();
    if (!_canAddStep) return;
    setState(() {
      _steps.add(_EditableStep(id: '', text: trimmed));
      _newStepController.clear();
      _errorMessage = null;
    });
  }

  void _removeStep(int index) {
    if (_saving || index < 0 || index >= _steps.length) return;
    setState(() {
      final removed = _steps.removeAt(index);
      _removedStepControllers.add(removed.controller);
      _errorMessage = null;
    });
  }

  void _toggleStepDone(int index) {
    if (_saving || index < 0 || index >= _steps.length) return;
    setState(() {
      _steps[index].done = !_steps[index].done;
    });
  }

  Future<void> _save() async {
    if (!_canSave) return;

    setState(() {
      _saving = true;
      _errorMessage = null;
    });

    try {
      final steps = _steps
          .map(
            (s) => ProjectStep(
              id: s.id,
              text: s.controller.text.trim(),
              done: s.done,
              taskPending: s.taskPending,
            ),
          )
          .toList();

      await ProjectChannel.instance.saveProject(
        id: widget.initialProject?.id,
        title: _titleController.text.trim(),
        understanding: _understandingController.text.trim(),
        status: _status,
        steps: steps,
      );

      if (mounted) {
        Navigator.of(context).pop(true);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = ProjectChannel.mapError(e);
          _saving = false;
        });
      }
    }
  }

  Future<void> _confirmDelete() async {
    final project = widget.initialProject;
    if (project == null || _saving) return;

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

    setState(() {
      _saving = true;
      _errorMessage = null;
    });

    try {
      await ProjectChannel.instance.deleteProject(project.id);
      if (mounted) {
        Navigator.of(context).pop(true);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = ProjectChannel.mapError(e);
          _saving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.initialProject != null;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          AppTheme.screenPaddingH,
          AppTheme.space12,
          AppTheme.screenPaddingH,
          AppTheme.space24,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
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
            Semantics(
              header: true,
              child: Text(
                isEditing ? 'Edit project' : 'New project',
                style: AppTheme.title,
              ),
            ),
            const SizedBox(height: AppTheme.space16),
            TextField(
              controller: _titleController,
              enabled: !_saving,
              maxLength: _maxTitleLength,
              autofocus: !isEditing,
              textInputAction: TextInputAction.next,
              onChanged: (_) => setState(() => _errorMessage = null),
              style: AppTheme.body,
              decoration: InputDecoration(
                labelText: 'Title',
                counterStyle: AppTheme.caption,
              ),
            ),
            const SizedBox(height: AppTheme.space12),
            TextField(
              controller: _understandingController,
              enabled: !_saving,
              maxLength: _maxUnderstandingLength,
              minLines: 2,
              maxLines: 5,
              onChanged: (_) => setState(() => _errorMessage = null),
              style: AppTheme.body,
              decoration: InputDecoration(
                labelText: 'What I understood',
                alignLabelWithHint: true,
                counterStyle: AppTheme.caption,
              ),
            ),
            const SizedBox(height: AppTheme.space12),
            Text('Status', style: AppTheme.caption),
            const SizedBox(height: AppTheme.space8),
            Wrap(
              spacing: AppTheme.space8,
              runSpacing: AppTheme.space8,
              children: [
                for (final status in ProjectStatus.values)
                  _StatusOptionButton(
                    status: status,
                    selected: _status == status,
                    enabled: !_saving,
                    onTap: () => setState(() => _status = status),
                  ),
              ],
            ),
            const SizedBox(height: AppTheme.space20),
            Row(
              children: [
                Expanded(
                  child: Text('Steps', style: AppTheme.section),
                ),
                Text(
                  '${_steps.length} / $_maxSteps',
                  style: AppTheme.caption,
                ),
              ],
            ),
            const SizedBox(height: AppTheme.space8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: TextField(
                    controller: _newStepController,
                    enabled: !_saving && _steps.length < _maxSteps,
                    maxLength: _maxStepLength,
                    textInputAction: TextInputAction.done,
                    onChanged: (_) => setState(() {}),
                    onSubmitted: (_) => _addStep(),
                    style: AppTheme.body,
                    decoration: InputDecoration(
                      hintText: _steps.length >= _maxSteps
                          ? 'Step limit reached'
                          : 'Add a step',
                      counterText: '',
                    ),
                  ),
                ),
                const SizedBox(width: AppTheme.space8),
                OutlinedButton(
                  onPressed: _canAddStep ? _addStep : null,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, AppTheme.buttonHeight),
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppTheme.space16,
                    ),
                  ),
                  child: const Text('Add'),
                ),
              ],
            ),
            if (_steps.isNotEmpty) ...[
              const SizedBox(height: AppTheme.space12),
              const Divider(
                height: AppTheme.borderWidth,
                thickness: AppTheme.borderWidth,
                color: AppTheme.divider,
              ),
              for (var i = 0; i < _steps.length; i++) ...[
                _buildStepEditorRow(i),
                const Divider(
                  height: AppTheme.borderWidth,
                  thickness: AppTheme.borderWidth,
                  color: AppTheme.divider,
                ),
              ],
            ],
            if (_hasEmptyStep) ...[
              const SizedBox(height: AppTheme.space8),
              Text(
                'Steps cannot be empty.',
                style: AppTheme.caption.copyWith(color: AppTheme.dangerText),
              ),
            ],
            if (_errorMessage != null) ...[
              const SizedBox(height: AppTheme.space12),
              Container(
                padding: const EdgeInsets.all(AppTheme.space12),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(AppTheme.radiusBanner),
                  border: Border.all(
                    color: AppTheme.dangerText,
                    width: AppTheme.borderWidth,
                  ),
                ),
                child: Text(
                  _errorMessage!,
                  style: AppTheme.caption.copyWith(color: AppTheme.dangerText),
                ),
              ),
            ],
            const SizedBox(height: AppTheme.space24),
            ElevatedButton(
              onPressed: _canSave ? _save : null,
              child: _saving
                  ? const SizedBox(
                      height: 18,
                      width: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppTheme.textSecondary,
                      ),
                    )
                  : Text(isEditing ? 'Save project' : 'Add project'),
            ),
            const SizedBox(height: AppTheme.space12),
            OutlinedButton(
              onPressed: _saving ? null : () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            if (isEditing) ...[
              const SizedBox(height: AppTheme.space8),
              TextButton(
                onPressed: _saving ? null : _confirmDelete,
                style: TextButton.styleFrom(
                  foregroundColor: AppTheme.dangerText,
                  minimumSize: const Size(
                    double.infinity,
                    AppTheme.touchTargetMin,
                  ),
                ),
                child: const Text('Delete'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildStepEditorRow(int index) {
    final step = _steps[index];
    final isEmpty = step.controller.text.trim().isEmpty;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppTheme.space8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Semantics(
            button: true,
            label: step.done ? 'Mark step not done' : 'Mark step done',
            child: InkWell(
              onTap: _saving ? null : () => _toggleStepDone(index),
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
            ),
          ),
          Expanded(
            child: TextField(
              controller: step.controller,
              enabled: !_saving,
              maxLength: _maxStepLength,
              maxLines: null,
              onChanged: (_) => setState(() => _errorMessage = null),
              style: AppTheme.body.copyWith(
                color: step.done
                    ? AppTheme.textSecondary
                    : AppTheme.textPrimary,
              ),
              decoration: InputDecoration(
                isDense: true,
                counterText: '',
                hintText: 'Step text',
                errorText: isEmpty ? '' : null,
                errorStyle: const TextStyle(fontSize: 0, height: 0),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: AppTheme.space12,
                  vertical: AppTheme.space12,
                ),
              ),
            ),
          ),
          IconButton(
            onPressed: _saving ? null : () => _removeStep(index),
            tooltip: 'Delete step',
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
    );
  }
}

class _StatusOptionButton extends StatelessWidget {
  final ProjectStatus status;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  const _StatusOptionButton({
    required this.status,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDone = status == ProjectStatus.done;
    final Color borderColor;
    final Color textColor;
    final Color fillColor;

    if (selected) {
      if (isDone) {
        borderColor = AppTheme.success;
        textColor = AppTheme.success;
        fillColor = AppTheme.surface;
      } else {
        borderColor = AppTheme.textPrimary;
        textColor = AppTheme.textOnLight;
        fillColor = AppTheme.textPrimary;
      }
    } else {
      borderColor = AppTheme.border;
      textColor = isDone ? AppTheme.success : AppTheme.textPrimary;
      fillColor = AppTheme.raised;
    }

    return Semantics(
      button: true,
      selected: selected,
      label: 'Status ${status.label}',
      child: Material(
        color: fillColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppTheme.radiusInput),
          side: BorderSide(
            color: borderColor,
            width: AppTheme.borderWidth,
          ),
        ),
        child: InkWell(
          onTap: enabled ? onTap : null,
          borderRadius: BorderRadius.circular(AppTheme.radiusInput),
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: AppTheme.touchTargetMin,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppTheme.space16,
                vertical: AppTheme.space8,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (selected) ...[
                    Icon(
                      Icons.check,
                      size: 16,
                      color: textColor,
                    ),
                    const SizedBox(width: AppTheme.space4),
                  ],
                  Text(
                    status.label,
                    style: AppTheme.link.copyWith(color: textColor),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
