import 'package:flutter/services.dart';
import '../../models/todo_item.dart';

class TodoChannel {
  TodoChannel._();
  static final TodoChannel instance = TodoChannel._();

  static const MethodChannel _channel =
      MethodChannel('com.devpatel.feedlock/monitor');

  Future<List<TodoItem>> getTodos() async {
    final result = await _channel.invokeMethod<List<dynamic>>('getTodos');
    if (result == null) return [];
    return result
        .whereType<Map<dynamic, dynamic>>()
        .map((m) => TodoItem.fromMap(m))
        .toList();
  }

  Future<TodoItem> addTodo({
    required String title,
    required TodoPriority priority,
    DateTime? dueAt,
    String? description,
  }) async {
    final args = TodoItem.toAddMap(
      title: title,
      priority: priority,
      dueAt: dueAt,
      description: description,
    );
    final result =
        await _channel.invokeMethod<Map<dynamic, dynamic>>('addTodo', args);
    return TodoItem.fromMap(result ?? {});
  }

  Future<TodoItem> updateTodo({
    required String id,
    required String title,
    required TodoPriority priority,
    DateTime? dueAt,
    String? description,
    bool hasDescription = false,
  }) async {
    final args = TodoItem.toUpdateMap(
      id: id,
      title: title,
      priority: priority,
      dueAt: dueAt,
      description: description,
      hasDescription: hasDescription,
    );
    final result =
        await _channel.invokeMethod<Map<dynamic, dynamic>>('updateTodo', args);
    return TodoItem.fromMap(result ?? {});
  }

  Future<bool> deleteTodo(String id) async {
    final result =
        await _channel.invokeMethod<bool>('deleteTodo', {'id': id});
    return result ?? true;
  }

  Future<TodoItem> setTodoDone({
    required String id,
    required bool done,
  }) async {
    final result = await _channel.invokeMethod<Map<dynamic, dynamic>>(
      'setTodoDone',
      {'id': id, 'done': done},
    );
    return TodoItem.fromMap(result ?? {});
  }

  Future<int> clearDoneTodos() async {
    final result = await _channel.invokeMethod<int>('clearDoneTodos');
    return result ?? 0;
  }

  Future<String?> getLaunchTodoId() async {
    return await _channel.invokeMethod<String>('getLaunchTodoId');
  }

  static String mapError(dynamic error) {
    if (error is PlatformException) {
      switch (error.code) {
        case 'INVALID_TITLE':
          return 'Title must be 1 to 100 characters.';
        case 'INVALID_DESC':
          return 'Description must be 500 characters or less.';
        case 'INVALID_PRIORITY':
          return 'Invalid priority selected.';
        case 'INVALID_DUE':
          return 'Due date must be in the future.';
        case 'NOT_FOUND':
          return 'Task not found.';
        case 'LIMIT_REACHED':
          return 'Task limit of 200 reached.';
        default:
          return error.message ?? 'An error occurred. Please try again.';
      }
    }
    return error?.toString() ?? 'An unexpected error occurred.';
  }
}
