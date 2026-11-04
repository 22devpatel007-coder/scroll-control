import 'dart:async';
import 'package:flutter/material.dart';
import '../../core/channels/todo_channel.dart';
import '../../core/theme/app_theme.dart';
import '../../models/todo_item.dart';
import 'todo_edit_sheet.dart';

class TodoScreen extends StatefulWidget {
  final ValueNotifier<String?>? launchIdNotifier;

  const TodoScreen({super.key, this.launchIdNotifier});

  @override
  State<TodoScreen> createState() => _TodoScreenState();
}

class _TodoScreenState extends State<TodoScreen> with WidgetsBindingObserver {
  List<TodoItem> _todos = [];
  bool _loading = true;
  Timer? _pollingTimer;
  bool _isSheetOrDialogOpen = false;
  String? _pendingOpenId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.launchIdNotifier?.addListener(_onLaunchIdChanged);
    _checkInitialLaunchId();
    _loadTodos();
    _startPolling();
  }

  @override
  void dispose() {
    _stopPolling();
    widget.launchIdNotifier?.removeListener(_onLaunchIdChanged);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _loadTodos();
      _startPolling();
      if (widget.launchIdNotifier == null) {
        TodoChannel.instance.getLaunchTodoId().then((id) {
          if (id != null && mounted) {
            _onReceivedLaunchId(id);
          }
        });
      }
    } else if (state == AppLifecycleState.paused) {
      _stopPolling();
    }
  }

  void _checkInitialLaunchId() {
    final id = widget.launchIdNotifier?.value;
    if (id != null) {
      widget.launchIdNotifier?.value = null;
      _pendingOpenId = id;
    } else if (widget.launchIdNotifier == null) {
      TodoChannel.instance.getLaunchTodoId().then((id) {
        if (id != null && mounted) {
          _onReceivedLaunchId(id);
        }
      });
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
      if (_hasListChanged(_todos, latest)) {
        setState(() {
          _todos = latest;
        });
      }
    } catch (_) {
      // Ignore background poll errors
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
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      _showError(e);
    }
  }

  Future<void> _toggleDone(TodoItem todo, bool done) async {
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
    } catch (e) {
      _showError(e);
    }
  }

  Future<void> _deleteTodo(String id) async {
    final originalTodos = List<TodoItem>.from(_todos);
    setState(() {
      _todos.removeWhere((t) => t.id == id);
    });

    try {
      await TodoChannel.instance.deleteTodo(id);
    } catch (e) {
      if (mounted) {
        setState(() => _todos = originalTodos);
        _showError(e);
      }
    }
  }

  Future<void> _confirmDelete(TodoItem todo) async {
    _isSheetOrDialogOpen = true;
    try {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: AppTheme.surface,
          title: const Text(
            'Delete this task?',
            style: TextStyle(color: AppTheme.textPrimary),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel',
                  style: TextStyle(color: AppTheme.textSecondary)),
            ),
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child:
                  const Text('Delete', style: TextStyle(color: AppTheme.accent)),
            ),
          ],
        ),
      );
      if (confirmed == true && mounted) {
        _deleteTodo(todo.id);
      }
    } finally {
      _isSheetOrDialogOpen = false;
    }
  }

  Future<void> _confirmClearDone() async {
    _isSheetOrDialogOpen = true;
    try {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: AppTheme.surface,
          title: const Text(
            'Clear completed tasks?',
            style: TextStyle(color: AppTheme.textPrimary),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel',
                  style: TextStyle(color: AppTheme.textSecondary)),
            ),
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child:
                  const Text('Clear', style: TextStyle(color: AppTheme.accent)),
            ),
          ],
        ),
      );
      if (confirmed == true && mounted) {
        try {
          await TodoChannel.instance.clearDoneTodos();
          _loadTodos();
        } catch (e) {
          _showError(e);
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

  void _showError(dynamic error) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(TodoChannel.mapError(error)),
        backgroundColor: AppTheme.surface,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  String _formatDue(DateTime dt) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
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
    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        backgroundColor: AppTheme.background,
        elevation: 0,
        title: const Text(
          'Focus Tasks',
          style: TextStyle(
            color: AppTheme.textPrimary,
            fontWeight: FontWeight.bold,
          ),
        ),
        actions: [
          if (_todos.any((t) => t.done))
            IconButton(
              icon: const Icon(Icons.delete_sweep,
                  color: AppTheme.textSecondary),
              tooltip: 'Clear completed',
              onPressed: _confirmClearDone,
            ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _openEditSheet(),
        backgroundColor: AppTheme.accent,
        foregroundColor: AppTheme.textPrimary,
        child: const Icon(Icons.add),
      ),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(color: AppTheme.accent),
            )
          : _todos.isEmpty
              ? const Center(
                  child: Text(
                    'No tasks yet',
                    style: TextStyle(
                      color: AppTheme.textSecondary,
                      fontSize: 16,
                    ),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 80),
                  itemCount: _todos.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final todo = _todos[index];
                    final isOverdue = !todo.done &&
                        todo.dueAt != null &&
                        todo.dueAt!.isBefore(DateTime.now());

                    return Dismissible(
                      key: Key(todo.id),
                      direction: DismissDirection.endToStart,
                      background: Container(
                        alignment: Alignment.centerRight,
                        padding: const EdgeInsets.only(right: 20),
                        decoration: BoxDecoration(
                          color: AppTheme.accent,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.delete_outline,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      onDismissed: (_) => _deleteTodo(todo.id),
                      child: Card(
                        child: InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () => _openEditSheet(todo),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 12,
                            ),
                            child: Row(
                              children: [
                                Checkbox(
                                  value: todo.done,
                                  activeColor: AppTheme.accent,
                                  checkColor: AppTheme.textPrimary,
                                  onChanged: (val) {
                                    if (val != null) {
                                      _toggleDone(todo, val);
                                    }
                                  },
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        todo.title,
                                        style: TextStyle(
                                          color: todo.done
                                              ? AppTheme.textSecondary
                                              : AppTheme.textPrimary,
                                          fontSize: 16,
                                          decoration: todo.done
                                              ? TextDecoration.lineThrough
                                              : null,
                                        ),
                                      ),
                                      if (todo.description.trim().isNotEmpty) ...[
                                        const SizedBox(height: 2),
                                        Text(
                                          todo.description.trim(),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            color: AppTheme.textSecondary,
                                            fontSize: 13,
                                          ),
                                        ),
                                      ],
                                      if (todo.dueAt != null) ...[
                                        const SizedBox(height: 4),
                                        Text(
                                          _formatDue(todo.dueAt!),
                                          style: TextStyle(
                                            color: isOverdue
                                                ? AppTheme.accent
                                                : AppTheme.textSecondary,
                                            fontSize: 12,
                                            fontWeight: isOverdue
                                                ? FontWeight.w600
                                                : FontWeight.normal,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                _PriorityChip(priority: todo.priority),
                                IconButton(
                                  icon: const Icon(
                                    Icons.delete_outline,
                                    color: AppTheme.textSecondary,
                                    size: 20,
                                  ),
                                  tooltip: 'Delete task',
                                  onPressed: () => _confirmDelete(todo),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
    );
  }
}

class _PriorityChip extends StatelessWidget {
  final TodoPriority priority;

  const _PriorityChip({required this.priority});

  @override
  Widget build(BuildContext context) {
    Color backgroundColor;
    Color textColor;
    Border? border;

    switch (priority) {
      case TodoPriority.high:
        backgroundColor = AppTheme.accent;
        textColor = AppTheme.textPrimary;
        border = null;
        break;
      case TodoPriority.medium:
        backgroundColor = Colors.transparent;
        textColor = AppTheme.accent;
        border = Border.all(color: AppTheme.accent, width: 1);
        break;
      case TodoPriority.low:
        backgroundColor = Colors.transparent;
        textColor = AppTheme.textSecondary;
        border = Border.all(color: AppTheme.textSecondary, width: 1);
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(6),
        border: border,
      ),
      child: Text(
        priority.label,
        style: TextStyle(
          color: textColor,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
