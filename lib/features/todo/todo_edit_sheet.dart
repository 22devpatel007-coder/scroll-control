import 'package:flutter/material.dart';
import '../../core/channels/todo_channel.dart';
import '../../core/theme/app_theme.dart';
import '../../models/todo_item.dart';

class TodoEditSheet extends StatefulWidget {
  final TodoItem? initialTodo;

  const TodoEditSheet({super.key, this.initialTodo});

  static Future<bool?> show(BuildContext context, [TodoItem? todo]) {
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppTheme.radiusSheet),
        ),
      ),
      builder: (_) => TodoEditSheet(initialTodo: todo),
    );
  }

  @override
  State<TodoEditSheet> createState() => _TodoEditSheetState();
}

class _TodoEditSheetState extends State<TodoEditSheet> {
  late final TextEditingController _titleController;
  late final TextEditingController _descController;
  late TodoPriority _priority;
  DateTime? _dueAt;
  bool _saving = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    final todo = widget.initialTodo;
    _titleController = TextEditingController(text: todo?.title ?? '');
    _descController = TextEditingController(text: todo?.description ?? '');
    _priority = todo?.priority ?? TodoPriority.medium;
    _dueAt = todo?.dueAt;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descController.dispose();
    super.dispose();
  }

  bool get _isTitleValid {
    final text = _titleController.text.trim();
    return text.isNotEmpty && text.length <= 100;
  }

  bool get _isDueValid {
    if (_dueAt == null) return true;
    if (widget.initialTodo != null && _dueAt == widget.initialTodo!.dueAt) {
      return true;
    }
    return _dueAt!.isAfter(DateTime.now());
  }

  bool get _canSave => _isTitleValid && _isDueValid && !_saving;

  Future<void> _pickDueDateTime() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final initialDate =
        _dueAt != null && _dueAt!.isAfter(today) ? _dueAt! : today;

    final pickedDate = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: today,
      lastDate: DateTime(now.year + 5),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.dark(
              primary: AppTheme.textPrimary,
              onPrimary: AppTheme.textOnLight,
              surface: AppTheme.surface,
              onSurface: AppTheme.textPrimary,
            ),
          ),
          child: child!,
        );
      },
    );

    if (pickedDate == null || !mounted) return;

    final initialTime = _dueAt != null
        ? TimeOfDay(hour: _dueAt!.hour, minute: _dueAt!.minute)
        : TimeOfDay.now();

    final pickedTime = await showTimePicker(
      context: context,
      initialTime: initialTime,
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.dark(
              primary: AppTheme.textPrimary,
              onPrimary: AppTheme.textOnLight,
              surface: AppTheme.surface,
              onSurface: AppTheme.textPrimary,
            ),
          ),
          child: child!,
        );
      },
    );

    if (pickedTime == null || !mounted) return;

    final combined = DateTime(
      pickedDate.year,
      pickedDate.month,
      pickedDate.day,
      pickedTime.hour,
      pickedTime.minute,
    );

    if (combined.isBefore(DateTime.now())) {
      setState(() {
        _errorMessage = 'Due date and time must be in the future.';
      });
      return;
    }

    setState(() {
      _dueAt = combined;
      _errorMessage = null;
    });
  }

  void _clearDueDateTime() {
    setState(() {
      _dueAt = null;
      _errorMessage = null;
    });
  }

  String _formatDue(DateTime dt) {
    const months = [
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
    final month = months[dt.month - 1];
    final day = dt.day;
    final hour = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
    final minute = dt.minute.toString().padLeft(2, '0');
    final period = dt.hour >= 12 ? 'PM' : 'AM';
    return '$day $month, $hour:$minute $period';
  }

  Future<void> _save() async {
    if (!_canSave) return;

    setState(() {
      _saving = true;
      _errorMessage = null;
    });

    try {
      final title = _titleController.text.trim();
      final description = _descController.text.trim();
      if (widget.initialTodo == null) {
        await TodoChannel.instance.addTodo(
          title: title,
          priority: _priority,
          dueAt: _dueAt,
          description: description,
        );
      } else {
        await TodoChannel.instance.updateTodo(
          id: widget.initialTodo!.id,
          title: title,
          priority: _priority,
          dueAt: _dueAt,
          description: description,
          hasDescription: true,
        );
      }
      if (mounted) {
        Navigator.of(context).pop(true);
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _errorMessage = "Couldn't save the task. Please try again.";
          _saving = false;
        });
      }
    }
  }

  Future<void> _confirmDelete() async {
    final todo = widget.initialTodo;
    if (todo == null || _saving) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Delete this task?', style: AppTheme.title),
        content: Text("This can't be undone.", style: AppTheme.body),
        actions: [
          OutlinedButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: TextButton.styleFrom(foregroundColor: AppTheme.dangerText),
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
      await TodoChannel.instance.deleteTodo(todo.id);
      if (mounted) {
        Navigator.of(context).pop(true);
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _errorMessage = "Couldn't save the task. Please try again.";
          _saving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final isEditing = widget.initialTodo != null;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppTheme.space20,
        AppTheme.space12,
        AppTheme.space20,
        AppTheme.space24 + bottomInset,
      ),
      child: SingleChildScrollView(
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
            Text(
              isEditing ? 'Edit task' : 'New task',
              style: AppTheme.title,
            ),
            const SizedBox(height: AppTheme.space16),
            TextField(
              controller: _titleController,
              maxLength: 100,
              autofocus: !isEditing,
              onChanged: (_) => setState(() {}),
              style: AppTheme.body,
              decoration: InputDecoration(
                labelText: 'Title',
                counterStyle: AppTheme.caption,
              ),
            ),
            const SizedBox(height: AppTheme.space12),
            TextField(
              controller: _descController,
              maxLength: 500,
              minLines: 2,
              maxLines: 4,
              style: AppTheme.body,
              decoration: InputDecoration(
                labelText: 'Description (optional)',
                counterStyle: AppTheme.caption,
              ),
            ),
            const SizedBox(height: AppTheme.space12),
            Text('Priority', style: AppTheme.caption),
            const SizedBox(height: AppTheme.space8),
            SegmentedButton<TodoPriority>(
              segments: const [
                ButtonSegment(
                  value: TodoPriority.high,
                  label: Text('High'),
                ),
                ButtonSegment(
                  value: TodoPriority.medium,
                  label: Text('Medium'),
                ),
                ButtonSegment(
                  value: TodoPriority.low,
                  label: Text('Low'),
                ),
              ],
              selected: {_priority},
              onSelectionChanged: (selected) {
                setState(() => _priority = selected.first);
              },
              style: ButtonStyle(
                backgroundColor: WidgetStateProperty.resolveWith((states) {
                  if (states.contains(WidgetState.selected)) {
                    return AppTheme.textPrimary;
                  }
                  return AppTheme.raised;
                }),
                foregroundColor: WidgetStateProperty.resolveWith((states) {
                  if (states.contains(WidgetState.selected)) {
                    return AppTheme.textOnLight;
                  }
                  return AppTheme.textPrimary;
                }),
                side: const WidgetStatePropertyAll(
                  BorderSide(color: AppTheme.border, width: AppTheme.borderWidth),
                ),
              ),
            ),
            const SizedBox(height: AppTheme.space16),
            Text('Due date & time', style: AppTheme.caption),
            const SizedBox(height: AppTheme.space8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _saving ? null : _pickDueDateTime,
                    icon: const Icon(Icons.schedule, size: 18),
                    label: Text(
                      _dueAt == null ? 'Set time' : _formatDue(_dueAt!),
                      style: AppTheme.body.copyWith(
                        color: _dueAt == null
                            ? AppTheme.textSecondary
                            : AppTheme.textPrimary,
                      ),
                    ),
                  ),
                ),
                if (_dueAt != null) ...[
                  const SizedBox(width: AppTheme.space8),
                  IconButton(
                    onPressed: _saving ? null : _clearDueDateTime,
                    constraints: const BoxConstraints(
                      minWidth: AppTheme.touchTargetMin,
                      minHeight: AppTheme.touchTargetMin,
                    ),
                    icon: const Icon(
                      Icons.clear,
                      color: AppTheme.textSecondary,
                    ),
                    tooltip: 'Clear due time',
                  ),
                ],
              ],
            ),
            if (_errorMessage != null) ...[
              const SizedBox(height: AppTheme.space12),
              Text(
                _errorMessage!,
                style: AppTheme.caption.copyWith(color: AppTheme.dangerText),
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
                        color: AppTheme.textOnLight,
                      ),
                    )
                  : Text(isEditing ? 'Save changes' : 'Add task'),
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
                  minimumSize: const Size(double.infinity, AppTheme.touchTargetMin),
                ),
                child: const Text('Delete'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
