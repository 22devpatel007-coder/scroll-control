import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:feedlock/core/channels/limits_channel.dart';
import 'package:feedlock/core/channels/monitor_channel.dart';
import 'package:feedlock/core/channels/stats_channel.dart';
import 'package:feedlock/core/channels/todo_channel.dart';
import 'package:feedlock/core/theme/app_theme.dart';
import 'package:feedlock/core/widgets/usage_bar_chart.dart';
import 'package:feedlock/features/dashboard/dashboard_screen.dart';
import 'package:feedlock/features/limits/limits_screen.dart';
import 'package:feedlock/features/todo/todo_edit_sheet.dart';
import 'package:feedlock/features/usage/usage_screen.dart';
import 'package:feedlock/models/todo_item.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('com.devpatel.feedlock/monitor');

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  group('Null channel responses throw', () {
    test('LimitsChannel throws on null responses', () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (_) async => null);

      await expectLater(
        LimitsChannel.instance.getLimitSettings(),
        throwsA(isA<LimitsChannelException>()),
      );
      await expectLater(
        LimitsChannel.instance.getInsights(),
        throwsA(isA<LimitsChannelException>()),
      );
    });

    test('MonitorChannel throws on null and non-Map responses', () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (_) async => null);

      await expectLater(
        MonitorChannel.instance.getDashboardState(),
        throwsA(isA<MonitorChannelException>()),
      );

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (_) async => 'bad');

      await expectLater(
        MonitorChannel.instance.getDashboardState(),
        throwsA(isA<MonitorChannelException>()),
      );
    });

    test('StatsChannel getPauseEnabled and getDailyStats throw on null response',
        () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (_) async => null);

      await expectLater(
        StatsChannel.instance.getPauseEnabled(),
        throwsA(isA<StatsChannelException>()),
      );
      await expectLater(
        StatsChannel.instance.getDailyStats(),
        throwsA(isA<StatsChannelException>()),
      );
    });

    test('StatsChannel getDailyStats returns empty list for valid []', () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'getDailyStats') return <Object?>[];
        return null;
      });

      expect(await StatsChannel.instance.getDailyStats(), isEmpty);
    });

    test('TodoChannel getTodos, deleteTodo, clearDoneTodos throw on null response',
        () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (_) async => null);

      await expectLater(
        TodoChannel.instance.getTodos(),
        throwsA(isA<TodoChannelException>()),
      );
      await expectLater(
        TodoChannel.instance.deleteTodo('1'),
        throwsA(isA<TodoChannelException>()),
      );
      await expectLater(
        TodoChannel.instance.clearDoneTodos(),
        throwsA(isA<TodoChannelException>()),
      );
    });

    test('TodoChannel mutations throw TodoChannelException on null response',
        () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (_) async => null);

      await expectLater(
        TodoChannel.instance.addTodo(
          title: 'Task',
          priority: TodoPriority.medium,
        ),
        throwsA(isA<TodoChannelException>()),
      );
      await expectLater(
        TodoChannel.instance.updateTodo(
          id: '1',
          title: 'Task',
          priority: TodoPriority.medium,
        ),
        throwsA(isA<TodoChannelException>()),
      );
      await expectLater(
        TodoChannel.instance.setTodoDone(id: '1', done: true),
        throwsA(isA<TodoChannelException>()),
      );
    });
  });

  group('Callers handle channel errors and valid empty data', () {
    testWidgets('LimitsScreen shows error state when getLimitSettings returns null',
        (tester) async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (_) async => null);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.theme,
          home: const LimitsScreen(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text("Couldn't load your goal."), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
    });

    testWidgets(
        'DashboardScreen shows error state when getDashboardState returns null',
        (tester) async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (_) async => null);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.theme,
          home: const DashboardScreen(),
        ),
      );
      await tester.pump();
      await tester.pump();

      expect(
        find.text("Couldn't load your usage. Pull down to try again."),
        findsOneWidget,
      );
    });

    testWidgets(
        'UsageScreen shows error state when getDailyStats returns null',
        (tester) async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
        switch (call.method) {
          case 'getDashboardState':
            return {
              'isMonitoring': false,
              'todayUsageMillis': 0,
              'currentSessionMillis': 0,
              'isCooldownActive': false,
              'cooldownRemainingMillis': 0,
              'lastSessionDurationMillis': 0,
            };
          case 'getDailyStats':
            return null;
          case 'getInsights':
            return {
              'todayMinutes': 0,
              'goalMinutes': 60,
              'streakDays': 1,
              'timeSavedMinutes': null,
            };
          case 'getPauseEnabled':
            return true;
          default:
            return null;
        }
      });

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.theme,
          home: const UsageScreen(),
        ),
      );
      await tester.pump();
      await tester.pump();

      expect(
        find.text("Couldn't load your usage. Pull down to try again."),
        findsOneWidget,
      );
    });

    testWidgets(
        'UsageScreen renders valid empty responses and skips unparseable dayKey',
        (tester) async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
        switch (call.method) {
          case 'getDashboardState':
            return {
              'isMonitoring': false,
              'todayUsageMillis': 0,
              'currentSessionMillis': 0,
              'isCooldownActive': false,
              'cooldownRemainingMillis': 0,
              'lastSessionDurationMillis': 0,
            };
          case 'getDailyStats':
            return [
              {
                'dayKey': 'invalid-key',
                'opens': 1,
                'scrollMillis': 60000,
                'tasksDone': 0,
              },
              {
                'dayKey': '2026-12-07',
                'opens': 0,
                'scrollMillis': 0,
                'tasksDone': 0,
              },
            ];
          case 'getInsights':
            return {
              'todayMinutes': 0,
              'goalMinutes': 60,
              'streakDays': 1,
              'timeSavedMinutes': null,
            };
          case 'getPauseEnabled':
            return true;
          default:
            return null;
        }
      });

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.theme,
          home: const UsageScreen(),
        ),
      );
      await tester.pump();
      await tester.pump();

      expect(find.text('Not opened today'), findsOneWidget);

      final chart = tester.widget<UsageBarChart>(find.byType(UsageBarChart));
      expect(chart.days.length, 1);
      expect(chart.days.single.date, DateTime(2026, 12, 7));
    });

    testWidgets('DashboardScreen renders valid empty responses', (tester) async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
        switch (call.method) {
          case 'getDashboardState':
            return {
              'isMonitoring': false,
              'todayUsageMillis': 0,
              'currentSessionMillis': 0,
              'isCooldownActive': false,
              'cooldownRemainingMillis': 0,
              'lastSessionDurationMillis': 0,
            };
          case 'getInsights':
            return {
              'todayMinutes': 0,
              'goalMinutes': 60,
              'streakDays': 1,
              'timeSavedMinutes': null,
            };
          case 'getTodos':
            return <Map<String, Object?>>[];
          case 'getProjects':
            return {
              'activeId': null,
              'projects': <Map<String, Object?>>[],
            };
          default:
            return null;
        }
      });

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.theme,
          home: const DashboardScreen(),
        ),
      );
      await tester.pump();
      await tester.pump();

      expect(find.text('No tasks yet. Tap + to add one.'), findsOneWidget);
      expect(find.text('Choose a project'), findsOneWidget);
    });

    testWidgets('TodoEditSheet shows error message when addTodo returns null',
        (tester) async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (_) async => null);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.theme,
          home: const Scaffold(
            body: TodoEditSheet(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField).first, 'Read book');
      await tester.pump();
      await tester.tap(find.widgetWithText(ElevatedButton, 'Add task'));
      await tester.pumpAndSettle();

      expect(
        find.text("Couldn't save the task. Please try again."),
        findsOneWidget,
      );
    });
  });
}
