import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:feedlock/core/theme/app_theme.dart';
import 'package:feedlock/features/todo/todo_edit_sheet.dart';
import 'package:feedlock/features/todo/todo_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('com.devpatel.feedlock/monitor');

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  List<Map<String, Object?>> sampleTodos() => [
        {
          'id': 't1',
          'title': 'Read chapter 4',
          'priority': 0,
          'dueAtMillis': null,
          'done': false,
          'createdAt': 1700000000000,
          'description': '',
        },
      ];

  testWidgets('Undo restores task completion state', (tester) async {
    final calls = <Map<String, Object?>>[];
    var todos = sampleTodos();

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'isNotificationEnabled') return true;
      if (call.method == 'getLaunchTodoId') return null;
      if (call.method == 'getTodos') return todos;
      if (call.method == 'setTodoDone') {
        final args = Map<String, Object?>.from(call.arguments as Map);
        calls.add(args);
        final done = args['done'] as bool;
        todos = [
          {...todos.first, 'done': done},
        ];
        return todos.first;
      }
      return null;
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.theme,
        home: const TodoScreen(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.bySemanticsLabel('Complete Read chapter 4'));
    await tester.pumpAndSettle();

    expect(find.text('Task completed'), findsOneWidget);
    expect(calls.length, 1);
    expect(calls.first['done'], isTrue);

    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();

    expect(calls.length, 2);
    expect(calls.last['done'], isFalse);
  });

  testWidgets('Delete asks confirmation before deleting', (tester) async {
    var deleted = false;
    final todos = sampleTodos();

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'isNotificationEnabled') return true;
      if (call.method == 'getLaunchTodoId') return null;
      if (call.method == 'getTodos') return todos;
      if (call.method == 'deleteTodo') {
        deleted = true;
        return true;
      }
      return null;
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.theme,
        home: const TodoScreen(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Delete task'));
    await tester.pumpAndSettle();

    expect(find.text('Delete this task?'), findsOneWidget);
    expect(find.text("This can't be undone."), findsOneWidget);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(deleted, isFalse);

    await tester.tap(find.byTooltip('Delete task'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(deleted, isTrue);
  });

  testWidgets('Reminders banner is hidden when notifications are enabled',
      (tester) async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'isNotificationEnabled') return true;
      if (call.method == 'getLaunchTodoId') return null;
      if (call.method == 'getTodos') return <Map<String, Object?>>[];
      return null;
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.theme,
        home: const TodoScreen(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Reminders are off'), findsNothing);
  });

  testWidgets('Reminders banner is shown when notifications are disabled',
      (tester) async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'isNotificationEnabled') return false;
      if (call.method == 'getLaunchTodoId') return null;
      if (call.method == 'getTodos') return <Map<String, Object?>>[];
      return null;
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.theme,
        home: const TodoScreen(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Reminders are off'), findsOneWidget);
    expect(find.text('Turn on notifications'), findsOneWidget);
  });

  testWidgets('Edit sheet Save is disabled when trimmed title is empty',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.theme,
        home: const Scaffold(
          body: TodoEditSheet(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final saveBtn = find.widgetWithText(ElevatedButton, 'Add task');
    expect(tester.widget<ElevatedButton>(saveBtn).onPressed, isNull);

    await tester.enterText(find.byType(TextField).first, '   ');
    await tester.pump();
    expect(tester.widget<ElevatedButton>(saveBtn).onPressed, isNull);

    await tester.enterText(find.byType(TextField).first, 'Buy milk');
    await tester.pump();
    expect(tester.widget<ElevatedButton>(saveBtn).onPressed, isNotNull);
  });

  testWidgets('TodoScreen shows error state and Retry when getTodos returns null',
      (tester) async {
    var shouldFail = true;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'isNotificationEnabled') return true;
      if (call.method == 'getLaunchTodoId') return null;
      if (call.method == 'getTodos') {
        if (shouldFail) return null;
        return <Map<String, Object?>>[];
      }
      return null;
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.theme,
        home: const TodoScreen(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text("Couldn't load your tasks."), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
    expect(find.text('No tasks yet.'), findsNothing);

    shouldFail = false;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(find.text("Couldn't load your tasks."), findsNothing);
    expect(find.text('No tasks yet.'), findsOneWidget);
  });

  testWidgets('TodoScreen shows No tasks yet. for valid empty list',
      (tester) async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'isNotificationEnabled') return true;
      if (call.method == 'getLaunchTodoId') return null;
      if (call.method == 'getTodos') return <Map<String, Object?>>[];
      return null;
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.theme,
        home: const TodoScreen(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('No tasks yet.'), findsOneWidget);
    expect(find.text("Couldn't load your tasks."), findsNothing);
  });

  testWidgets('TodoScreen polling continues after an error and recovers',
      (tester) async {
    var getTodosCalls = 0;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'isNotificationEnabled') return true;
      if (call.method == 'getLaunchTodoId') return null;
      if (call.method == 'getTodos') {
        getTodosCalls++;
        // Call 1 (initial): empty list; Call 2 & 3 (polls): null error; Call 4: recovered task.
        if (getTodosCalls == 1) return <Map<String, Object?>>[];
        if (getTodosCalls == 2 || getTodosCalls == 3) return null;
        return sampleTodos();
      }
      return null;
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.theme,
        home: const TodoScreen(),
      ),
    );
    await tester.pumpAndSettle();
    expect(getTodosCalls, 1);

    // First failing poll
    await tester.pump(const Duration(seconds: 2));
    await tester.pump();
    expect(getTodosCalls, 2);
    expect(
      find.text("Couldn't load your tasks. Please try again."),
      findsOneWidget,
    );

    // Second failing poll keeps timer running
    await tester.pump(const Duration(seconds: 2));
    await tester.pump();
    expect(getTodosCalls, 3);

    // Third poll succeeds and renders recovered task
    await tester.pump(const Duration(seconds: 2));
    await tester.pump();
    expect(getTodosCalls, 4);
    expect(find.text('Read chapter 4'), findsOneWidget);
  });
}
