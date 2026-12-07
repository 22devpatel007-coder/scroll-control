import 'dart:async';
import 'package:flutter/material.dart';
import '../../core/channels/permission_channel.dart';
import '../../core/channels/todo_channel.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_chip.dart';
import '../../core/widgets/list_row.dart';
import '../../core/widgets/section_header.dart';
import '../../models/todo_item.dart';
import 'todo_edit_sheet.dart';

class TodoScreen extends StatefulWidget {
  final ValueNotifier<String?>? launchIdNotifier;
  final ValueNotifier<int>? addTaskTrigger;

  const TodoScreen({
    super.key,
    this.launchIdNotifier,
    this.addTaskTrigger,
  });

  @override
  State<TodoScreen> createState() => _TodoScreenState();
}

class _TodoScreenState extends State<TodoScreen> with WidgetsBindingObserver {
  List<TodoItem> _todos = [];
  bool _loading = true;
  bool _loadError = false;
  bool _pollErrorShown = false;
  bool _notificationsEnabled = true;
  Timer? _pollingTimer;
  bool _isSheetOrDialogOpen = false;
  String? _pendingOpenId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.launchIdNotifier?.addListener(_onLaunchIdChanged);
    widget.addTaskTrigger?.addListener(_onAddTaskTriggered);
    _checkInitialLaunchId();
    _checkNotifications();
    _loadTodos();
    _startPolling();
  }

  @override
  void dispose() {
    _stopPolling();
    widget.launchIdNotifier?.removeListener(_onLaunchIdChanged);
    widget.addTaskTrigger?.removeListener(_onAddTaskTriggered);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _checkNotifications();
      _loadTodos();
      _startPolling();
      if (widget.launchIdNotifier == null) {
        _fetchLaunchTodoId();
      }
    } else if (state == AppLifecycleState.paused) {
      _stopPolling();
    }
  }

  Future<void> _checkNotifications() async {
    try {
      final enabled = await PermissionChannel.isNotificationEnabled();
      if (mounted) {
        setState(() => _notificationsEnabled = enabled);
      }
    } catch (_) {
      _showPlainError("Couldn't check notification settings. Please try again.");
    }
  }

  void _onAddTaskTriggered() {
    if (!mounted || _isSheetOrDialogOpen) return;
    _openEditSheet();
  }

  void _checkInitialLaunchId() {
    final id = widget.launchIdNotifier?.value;
    if (id != null) {
      widget.launchIdNotifier?.value = null;
      _pendingOpenId = id;
    } else if (widget.launchIdNotifier == null) {
      _fetchLaunchTodoId();
    }
  }

  Future<void> _fetchLaunchTodoId() async {
    try {
      final id = await TodoChannel.instance.getLaunchTodoId();
      if (id != null && mounted) {
        _onReceivedLaunchId(id);
      }
    } catch (_) {
      _showPlainError("Couldn't load your tasks. Please try again.");
    }
  }

  void _onLaunchIdChanged() {
    final id = widget.launchIdNotifier?.value;
    if (id != null) {
      widget.launchIdNotifier?.value = null;
      _onReceivedLaunchId(id);
    }
  }

  void _onReceivedLaunchId(String id) {
    if (_loading) {
      _pendingOpenId = id;
    } else {
      _openSheetForId(id);
    }
  }

  void _openSheetForId(String id) {
    final match = _todos.where((t) => t.id == id).firstOrNull;
    if (match != null) {
      _openEditSheet(match);
    }
  }

  void _startPolling() {
    _pollingTimer?.cancel();
    _pollingTimer =
        Timer.periodic(const Duration(seconds: 2), (_) => _pollTodos());
  }

  void _stopPolling() {
    _pollingTimer?.cancel();
    _pollingTimer = null;
  }

  Future<void> _pollTodos() async {
    if (_isSheetOrDialogOpen || !mounted) return;
    try {
      final latest = await TodoChannel.instance.getTodos();
      if (!mounted || _isSheetOrDialogOpen) return;
      _pollErrorShown = false;
      if (_loadError || _hasListChanged(_todos, latest)) {
        setState(() {
          _todos = latest;
          _loadError = false;
        });
      }
    } catch (_) {
      if (!_pollErrorShown) {
        _pollErrorShown = true;
        _showPlainError("Couldn't load your tasks. Please try again.");
      }
    }
  }

  bool _hasListChanged(List<TodoItem> oldList, List<TodoItem> newList) {
    if (oldList.length != newList.length) return true;
    for (int i = 0; i < oldList.length; i++) {
      final a = oldList[i];
      final b = newList[i];
      if (a.id != b.id ||
          a.title != b.title ||
          a.description != b.description ||
          a.priority != b.priority ||
          a.dueAt != b.dueAt ||
          a.done != b.done) {
        return true;
      }
    }
    return false;
  }

  Future<void> _loadTodos() async {
    try {
      final todos = await TodoChannel.instance.getTodos();
      if (!mounted) return;
      setState(() {
        _todos = todos;
        _loading = false;
        _loadError = false;
        _pollErrorShown = false;
      });
      if (_pendingOpenId != null) {
        final id = _pendingOpenId!;
        _pendingOpenId = null;
        final match = todos.where((t) => t.id == id).firstOrNull;
        if (match != null) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _openEditSheet(match);
          });
        }
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadError = _todos.isEmpty;
      });
      _showPlainError("Couldn't load your tasks. Please try again.");
    }
  }

  void _retryLoad() {
    setState(() {
      _loading = true;
      _loadError = false;
    });
    _loadTodos();
    _startPolling();
  }

  Future<void> _toggleDone(TodoItem todo, bool done, {bool allowUndo = true}) async {
    try {
      final updated =
          await TodoChannel.instance.setTodoDone(id: todo.id, done: done);
      if (!mounted) return;
      setState(() {
        final index = _todos.indexWhere((t) => t.id == todo.id);
        if (index != -1) {
          _todos[index] = updated;
        }
      });
      _loadTodos();

      if (done && allowUndo) {
        final messenger = ScaffoldMessenger.of(context);
        messenger.hideCurrentSnackBar();
        messenger.showSnackBar(
          SnackBar(
            duration: const Duration(seconds: 5),
            margin: const EdgeInsets.fromLTRB(
              AppTheme.screenPaddingH,
              0,
              AppTheme.screenPaddingH,
              AppTheme.buttonHeight + AppTheme.space16 + AppTheme.space12,
            ),
            content: const Text('Task completed'),
            action: SnackBarAction(
              label: 'Undo',
              onPressed: () {
                _toggleDone(todo, false, allowUndo: false);
              },
            ),
          ),
        );
      }
    } catch (_) {
      _showPlainError("Couldn't save the task. Please try again.");
    }
  }

  Future<void> _deleteTodo(String id) async {
    final originalTodos = List<TodoItem>.from(_todos);
    setState(() {
      _todos.removeWhere((t) => t.id == id);
    });

    try {
      await TodoChannel.instance.deleteTodo(id);
    } catch (_) {
      if (mounted) {
        setState(() => _todos = originalTodos);
        _showPlainError("Couldn't save the task. Please try again.");
      }
    }
  }

  Future<bool> _showDeleteDialog() async {
    _isSheetOrDialogOpen = true;
    try {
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
      return confirmed == true;
    } finally {
      _isSheetOrDialogOpen = false;
    }
  }

  Future<void> _confirmDelete(TodoItem todo) async {
    final confirmed = await _showDeleteDialog();
    if (confirmed && mounted) {
      await _deleteTodo(todo.id);
    }
  }

  Future<void> _confirmClearDone() async {
    _isSheetOrDialogOpen = true;
    try {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text('Clear completed tasks?', style: AppTheme.title),
          content: Text("This can't be undone.", style: AppTheme.body),
          actions: [
            OutlinedButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              style: TextButton.styleFrom(foregroundColor: AppTheme.dangerText),
              child: const Text('Clear'),
            ),
          ],
        ),
      );
      if (confirmed == true && mounted) {
        try {
          await TodoChannel.instance.clearDoneTodos();
          _loadTodos();
        } catch (_) {
          _showPlainError("Couldn't save the task. Please try again.");
        }
      }
    } finally {
      _isSheetOrDialogOpen = false;
    }
  }

  Future<void> _openEditSheet([TodoItem? todo]) async {
    _isSheetOrDialogOpen = true;
    try {
      final updated = await TodoEditSheet.show(context, todo);
      if (updated == true) {
        _loadTodos();
      }
    } finally {
      _isSheetOrDialogOpen = false;
    }
  }

  void _showPlainError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 5),
          margin: const EdgeInsets.fromLTRB(
            AppTheme.screenPaddingH,
            0,
            AppTheme.screenPaddingH,
            AppTheme.buttonHeight + AppTheme.space16 + AppTheme.space12,
          ),
          content: Text(message),
        ),
      );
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

  @override
  Widget build(BuildContext context) {
    final openCount = _todos.where((t) => !t.done).length;
    final sectionTitle = openCount == 0 ? 'Nothing to do' : '$openCount to do';

    return Scaffold(
      backgroundColor: AppTheme.background,
      body: SafeArea(
        child: Stack(
          children: [
            _loading
                ? const Center(
                    child: CircularProgressIndicator(
                      color: AppTheme.textSecondary,
                    ),
                  )
                : ListView(
                    padding: const EdgeInsets.fromLTRB(
                      AppTheme.screenPaddingH,
                      AppTheme.screenPaddingTop,
                      AppTheme.screenPaddingH,
                      AppTheme.buttonHeight + AppTheme.space24 * 2,
                    ),
                    children: [
                      _buildHeader(),
                      if (!_notificationsEnabled) ...[
                        const SizedBox(height: AppTheme.space20),
                        _RemindersBanner(
                          onTurnOn: () async {
                            try {
                              await PermissionChannel.openNotificationSettings();
                              await _checkNotifications();
                            } catch (_) {
                              _showPlainError(
                                "Couldn't open notification settings. Please try again.",
                              );
                            }
                          },
                        ),
                      ],
                      const SizedBox(height: AppTheme.space24),
                      if (_loadError) ...[
                        Text(
                          "Couldn't load your tasks.",
                          style: AppTheme.body.copyWith(
                            color: AppTheme.dangerText,
                          ),
                        ),
                        const SizedBox(height: AppTheme.space12),
                        OutlinedButton(
                          onPressed: _retryLoad,
                          child: const Text('Retry'),
                        ),
                      ] else if (_todos.isEmpty)
                        Text(
                          'No tasks yet.',
                          style: AppTheme.body.copyWith(
                            color: AppTheme.textSecondary,
                          ),
                        )
                      else ...[
                        SectionHeader(title: sectionTitle),
                        const SizedBox(height: AppTheme.space8),
                        for (var i = 0; i < _todos.length; i++)
                          _buildTaskItem(_todos[i], i == _todos.length - 1),
                      ],
                    ],
                  ),
            Positioned(
              left: AppTheme.screenPaddingH,
              right: AppTheme.screenPaddingH,
              bottom: AppTheme.space16,
              child: ElevatedButton.icon(
                onPressed: () => _openEditSheet(),
                icon: const Icon(Icons.add, size: 20),
                label: const Text('Add task'),
              ),
            ),
          ],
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
              child: Text('Tasks', style: AppTheme.title),
            ),
          ),
          if (_todos.any((t) => t.done))
            IconButton(
              icon: const Icon(
                Icons.delete_sweep_outlined,
                color: AppTheme.textSecondary,
              ),
              tooltip: 'Clear completed',
              constraints: const BoxConstraints(
                minWidth: AppTheme.touchTargetMin,
                minHeight: AppTheme.touchTargetMin,
              ),
              onPressed: _confirmClearDone,
            ),
        ],
      ),
    );
  }

  Widget _buildTaskItem(TodoItem todo, bool isLast) {
    final isOverdue = !todo.done &&
        todo.dueAt != null &&
        todo.dueAt!.isBefore(DateTime.now());

    return Dismissible(
      key: Key(todo.id),
      direction: DismissDirection.endToStart,
      confirmDismiss: (_) => _showDeleteDialog(),
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: AppTheme.space20),
        color: AppTheme.dangerFill,
        child: const Icon(
          Icons.delete_outline,
          color: AppTheme.textPrimary,
        ),
      ),
      onDismissed: (_) => _deleteTodo(todo.id),
      child: ListRow(
        minHeight: 56,
        isLast: isLast,
        onTap: () => _openEditSheet(todo),
        child: Row(
          children: [
            Semantics(
              button: true,
              label: todo.done
                  ? 'Mark ${todo.title} not done'
                  : 'Complete ${todo.title}',
              child: InkWell(
                onTap: () => _toggleDone(todo, !todo.done),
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
                          color: todo.done
                              ? AppTheme.success
                              : AppTheme.textSecondary,
                          width: 2,
                        ),
                      ),
                      child: todo.done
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
            const SizedBox(width: AppTheme.space4),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    todo.title,
                    style: AppTheme.item.copyWith(
                      color: todo.done
                          ? AppTheme.textSecondary
                          : AppTheme.textPrimary,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (todo.done)
                    Text('Done', style: AppTheme.caption)
                  else if (todo.dueAt != null)
                    Text(
                      _formatDue(todo.dueAt!),
                      style: AppTheme.caption.copyWith(
                        color: isOverdue
                            ? AppTheme.dangerText
                            : AppTheme.textSecondary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                ],
              ),
            ),
            const SizedBox(width: AppTheme.space8),
            _priorityChip(todo.priority),
            IconButton(
              icon: const Icon(
                Icons.delete_outline,
                color: AppTheme.textSecondary,
                size: 20,
              ),
              tooltip: 'Delete task',
              constraints: const BoxConstraints(
                minWidth: AppTheme.touchTargetMin,
                minHeight: AppTheme.touchTargetMin,
              ),
              onPressed: () => _confirmDelete(todo),
            ),
          ],
        ),
      ),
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

class _RemindersBanner extends StatelessWidget {
  final VoidCallback onTurnOn;

  const _RemindersBanner({required this.onTurnOn});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppTheme.space16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppTheme.radiusBanner),
        border: Border.all(
          color: AppTheme.border,
          width: AppTheme.borderWidth,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.notifications_off_outlined,
                size: 22,
                color: AppTheme.warning,
              ),
              const SizedBox(width: AppTheme.space8),
              Expanded(
                child: Text('Reminders are off', style: AppTheme.item),
              ),
            ],
          ),
          const SizedBox(height: AppTheme.space8),
          Text(
            'Turn on notifications so Feedlock can remind you before a task is due.',
            style: AppTheme.caption,
          ),
          const SizedBox(height: AppTheme.space12),
          OutlinedButton(
            onPressed: onTurnOn,
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(
                double.infinity,
                AppTheme.bannerButtonHeight,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppTheme.radiusBanner),
              ),
            ),
            child: const Text('Turn on notifications'),
          ),
        ],
      ),
    );
  }
}
