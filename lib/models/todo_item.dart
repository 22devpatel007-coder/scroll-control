enum TodoPriority {
  high,
  medium,
  low;

  int toInt() {
    switch (this) {
      case TodoPriority.high:
        return 0;
      case TodoPriority.medium:
        return 1;
      case TodoPriority.low:
        return 2;
    }
  }

  static TodoPriority fromInt(int value) {
    switch (value) {
      case 0:
        return TodoPriority.high;
      case 1:
        return TodoPriority.medium;
      case 2:
        return TodoPriority.low;
      default:
        return TodoPriority.medium;
    }
  }

  String get label {
    switch (this) {
      case TodoPriority.high:
        return 'High';
      case TodoPriority.medium:
        return 'Medium';
      case TodoPriority.low:
        return 'Low';
    }
  }
}

class TodoItem {
  final String id;
  final String title;
  final TodoPriority priority;
  final DateTime? dueAt;
  final bool done;
  final DateTime createdAt;
  final String description;

  const TodoItem({
    required this.id,
    required this.title,
    required this.priority,
    this.dueAt,
    required this.done,
    required this.createdAt,
    this.description = '',
  });

  factory TodoItem.fromMap(Map<dynamic, dynamic> map) {
    final dueAtMillis = map['dueAtMillis'];
    final createdAtMillis = map['createdAt'] as int? ?? 0;

    return TodoItem(
      id: map['id'] as String? ?? '',
      title: map['title'] as String? ?? '',
      priority: TodoPriority.fromInt(map['priority'] as int? ?? 1),
      dueAt: dueAtMillis != null
          ? DateTime.fromMillisecondsSinceEpoch(dueAtMillis as int)
          : null,
      done: map['done'] as bool? ?? false,
      createdAt: DateTime.fromMillisecondsSinceEpoch(createdAtMillis),
      description: map['description'] as String? ?? '',
    );
  }

  static Map<String, dynamic> toAddMap({
    required String title,
    required TodoPriority priority,
    DateTime? dueAt,
    String? description,
  }) {
    final map = <String, dynamic>{
      'title': title,
      'priority': priority.toInt(),
      'dueAtMillis': dueAt?.millisecondsSinceEpoch,
    };
    if (description != null) {
      map['description'] = description;
    }
    return map;
  }

  static Map<String, dynamic> toUpdateMap({
    required String id,
    required String title,
    required TodoPriority priority,
    DateTime? dueAt,
    String? description,
    bool hasDescription = false,
  }) {
    final map = <String, dynamic>{
      'id': id,
      'title': title,
      'priority': priority.toInt(),
      'dueAtMillis': dueAt?.millisecondsSinceEpoch,
    };
    if (hasDescription || description != null) {
      map['description'] = description ?? '';
    }
    return map;
  }

  TodoItem copyWith({
    String? id,
    String? title,
    TodoPriority? priority,
    DateTime? dueAt,
    bool? done,
    DateTime? createdAt,
    String? description,
  }) {
    return TodoItem(
      id: id ?? this.id,
      title: title ?? this.title,
      priority: priority ?? this.priority,
      dueAt: dueAt ?? this.dueAt,
      done: done ?? this.done,
      createdAt: createdAt ?? this.createdAt,
      description: description ?? this.description,
    );
  }
}
