import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:feedlock/core/theme/app_theme.dart';
import 'package:feedlock/core/widgets/usage_bar_chart.dart';
import 'package:feedlock/features/home/home_shell.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('com.devpatel.feedlock/monitor');

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  void mockHomeShellHandlers({
    String? launchTodoId,
    int Function()? onGetProjectsCount,
    List<Map<String, Object?>>? todos,
  }) {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      switch (call.method) {
        case 'getLaunchTodoId':
          return launchTodoId;
        case 'getDashboardState':
          return {
            'isMonitoring': true,
            'todayUsageMillis': 15 * 60000,
            'currentSessionMillis': 0,
            'isCooldownActive': false,
            'cooldownRemainingMillis': 0,
            'lastSessionDurationMillis': 5 * 60000,
          };
        case 'getDailyStats':
          return [
            {
              'dayKey': '2026-12-24',
              'opens': 2,
              'scrollMillis': 15 * 60000,
              'reels': 0,
              'posts': 0,
              'tasksDone': 1,
            },
          ];
        case 'getInsights':
          return {
            'todayMinutes': 15,
            'goalMinutes': 60,
            'streakDays': 3,
            'timeSavedMinutes': 20,
          };
        case 'getPauseEnabled':
          return true;
        case 'getTodos':
          return todos ?? <Map<String, Object?>>[];
        case 'isNotificationEnabled':
          return true;
        case 'getProjects':
          onGetProjectsCount?.call();
          return {
            'activeId': 'p1',
            'projects': [
              {
                'id': 'p1',
                'title': 'Build Feedlock',
                'understanding': 'Keep scrolling intentional.',
                'status': 1,
                'createdAt': 1700000002000,
                'steps': [
                  {
                    'id': 's1',
                    'text': 'Write tests',
                    'done': false,
                    'taskPending': false,
                  },
                ],
              },
            ],
          };
        default:
          return null;
      }
    });
  }

  testWidgets('bottom navigation has 3 tabs: Home, Projects, Tasks',
      (tester) async {
    mockHomeShellHandlers();

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.theme,
        home: const HomeShell(),
      ),
    );
    await tester.pumpAndSettle();

    final navBar = tester.widget<NavigationBar>(find.byType(NavigationBar));
    expect(navBar.selectedIndex, 0);
    expect(navBar.destinations.length, 3);

    final labels = navBar.destinations
        .map((d) => (d as NavigationDestination).label)
        .toList();
    expect(labels, ['Home', 'Projects', 'Tasks']);
  });

  testWidgets('switching tabs works and refreshes Home and Projects',
      (tester) async {
    var getProjectsCalls = 0;
    mockHomeShellHandlers(
      onGetProjectsCount: () => ++getProjectsCalls,
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.theme,
        home: const HomeShell(),
      ),
    );
    await tester.pumpAndSettle();

    expect(getProjectsCalls, 1);

    // Switch to Projects tab (index 1).
    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('Projects'),
      ),
    );
    await tester.pumpAndSettle();
    final afterProjectsFirst = getProjectsCalls;
    expect(afterProjectsFirst, greaterThan(1));
    expect(
      tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
      1,
    );
    expect(find.byTooltip('Back'), findsNothing);
    expect(find.text('Build Feedlock'), findsOneWidget);

    // Switch to Tasks tab (index 2).
    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('Tasks'),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
      2,
    );

    // Switch back to Projects tab; projects should reload.
    final beforeProjectsReturn = getProjectsCalls;
    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('Projects'),
      ),
    );
    await tester.pumpAndSettle();
    expect(getProjectsCalls, greaterThan(beforeProjectsReturn));

    // Switch back to Home tab; Home should reload projects.
    final beforeHomeReturn = getProjectsCalls;
    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('Home'),
      ),
    );
    await tester.pumpAndSettle();
    expect(getProjectsCalls, greaterThan(beforeHomeReturn));
    expect(
      tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
      0,
    );
  });

  testWidgets('notification task launch switches to Tasks tab (index 2)',
      (tester) async {
    mockHomeShellHandlers(
      launchTodoId: 't1',
      todos: [
        {
          'id': 't1',
          'title': 'Finish report',
          'priority': 0,
          'done': false,
          'createdAt': 1700000000000,
          'description': '',
        },
      ],
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.theme,
        home: const HomeShell(),
      ),
    );
    await tester.pumpAndSettle();

    final navBar = tester.widget<NavigationBar>(find.byType(NavigationBar));
    expect(navBar.selectedIndex, 2);
    expect(find.text('Finish report'), findsWidgets);
  });

  testWidgets(
      'tapping Usage card on Home pushes UsageScreen and Back returns to Home',
      (tester) async {
    mockHomeShellHandlers();

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.theme,
        home: const HomeShell(),
      ),
    );
    await tester.pumpAndSettle();

    // Tap the Usage card on Home.
    await tester.tap(find.text('Time on Instagram today'));
    await tester.pumpAndSettle();

    expect(find.byTooltip('Back'), findsOneWidget);
    expect(find.text('Usage'), findsOneWidget);
    expect(find.text('Streak'), findsOneWidget);
    expect(find.text('Time saved'), findsOneWidget);
    expect(find.byType(UsageBarChart), findsOneWidget);
    expect(find.text('Last 7 days'), findsOneWidget);
    expect(find.text('Pause screen'), findsOneWidget);
    expect(find.byType(Switch), findsOneWidget);

    // Return to Home using the back button.
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();

    expect(find.text('Feedlock'), findsOneWidget);
    expect(find.text('Usage'), findsNothing);
  });
}
