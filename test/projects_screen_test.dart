import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:feedlock/core/theme/app_theme.dart';
import 'package:feedlock/features/dashboard/dashboard_screen.dart';
import 'package:feedlock/features/projects/projects_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('com.devpatel.feedlock/monitor');

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  Map<String, Object?> emptyProjectsPayload() => {
        'activeId': null,
        'projects': <Map<String, Object?>>[],
      };

  Map<String, Object?> sampleProjectsPayload({bool taskPending = false}) => {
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
                'text': 'Draft plan',
                'done': true,
                'taskPending': false,
              },
              {
                'id': 's2',
                'text': 'Write tests',
                'done': false,
                'taskPending': taskPending,
              },
            ],
          },
          {
            'id': 'p2',
            'title': 'Reading list',
            'understanding': '',
            'status': 0,
            'createdAt': 1700000001000,
            'steps': <Map<String, Object?>>[],
          },
        ],
      };

  void mockDashboardHandlers({
    required Future<Object?> Function() onGetProjects,
  }) {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      switch (call.method) {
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
          return <Map<String, Object?>>[];
        case 'getProjects':
          return onGetProjects();
        default:
          return null;
      }
    });
  }

  testWidgets('ProjectsScreen shows empty state and Add project button',
      (tester) async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'getProjects') return emptyProjectsPayload();
      return null;
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.theme,
        home: const ProjectsScreen(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Add project'), findsOneWidget);
    expect(find.text('Retry'), findsNothing);
    expect(
      find.text('Track what you are building, one step at a time.'),
      findsOneWidget,
    );
  });

  testWidgets(
      'ProjectsScreen list state shows title, status, progress, next step and active indicator',
      (tester) async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'getProjects') return sampleProjectsPayload();
      return null;
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.theme,
        home: const ProjectsScreen(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Build Feedlock'), findsOneWidget);
    expect(find.text('Building'), findsOneWidget);
    expect(find.text('1 of 2'), findsOneWidget);
    expect(find.text('Next: Write tests'), findsOneWidget);
    expect(find.text('Active'), findsOneWidget);
    expect(find.text('Reading list'), findsOneWidget);
  });

  testWidgets('ProjectsScreen shows plain error with Retry and recovers',
      (tester) async {
    var shouldFail = true;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'getProjects') {
        if (shouldFail) {
          throw PlatformException(code: 'STORAGE', message: 'internal detail');
        }
        return emptyProjectsPayload();
      }
      return null;
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.theme,
        home: const ProjectsScreen(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Retry'), findsOneWidget);
    expect(find.textContaining("Couldn't"), findsOneWidget);
    expect(find.textContaining('internal detail'), findsNothing);

    shouldFail = false;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(find.text('Retry'), findsNothing);
    expect(find.text('Add project'), findsOneWidget);
  });

  testWidgets(
      'ProjectsScreen shows Add next step to Tasks when active and not pending',
      (tester) async {
    String? addedProjectId;
    var pending = false;

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'getProjects') {
        return sampleProjectsPayload(taskPending: pending);
      }
      if (call.method == 'addNextStepToTasks') {
        final args = Map<Object?, Object?>.from(call.arguments as Map);
        addedProjectId = args['projectId'] as String?;
        pending = true;
        return {'added': true};
      }
      return null;
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.theme,
        home: const ProjectsScreen(),
      ),
    );
    await tester.pumpAndSettle();

    final addBtnText = find.text('Add next step to Tasks');
    expect(addBtnText, findsOneWidget);

    await tester.tap(addBtnText);
    await tester.pumpAndSettle();

    expect(addedProjectId, 'p1');
    final addedButtonFinder = find.ancestor(
      of: find.text('Added to Tasks'),
      matching: find.byWidgetPredicate((widget) => widget is ButtonStyleButton),
    );
    expect(addedButtonFinder, findsOneWidget);
    expect(tester.widget<ButtonStyleButton>(addedButtonFinder).onPressed, isNull);
  });

  testWidgets(
      'ProjectsScreen shows disabled Added to Tasks button when taskPending is true',
      (tester) async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'getProjects') {
        return sampleProjectsPayload(taskPending: true);
      }
      return null;
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.theme,
        home: const ProjectsScreen(),
      ),
    );
    await tester.pumpAndSettle();

    final addedText = find.text('Added to Tasks');
    expect(addedText, findsOneWidget);
    expect(find.text('Add next step to Tasks'), findsNothing);

    final buttonFinder = find.ancestor(
      of: addedText,
      matching: find.byWidgetPredicate((widget) => widget is ButtonStyleButton),
    );
    expect(buttonFinder, findsOneWidget);
    final button = tester.widget<ButtonStyleButton>(buttonFinder);
    expect(button.onPressed, isNull);
  });

  testWidgets(
      'DashboardScreen displays active project, skips 1s poll, and refreshes on trigger',
      (tester) async {
    var getProjectsCalls = 0;
    final refreshTrigger = ValueNotifier<int>(0);
    addTearDown(refreshTrigger.dispose);

    mockDashboardHandlers(
      onGetProjects: () async {
        getProjectsCalls++;
        if (getProjectsCalls == 1) {
          return {
            'activeId': 'p1',
            'projects': [
              {
                'id': 'p1',
                'title': 'Launch MVP',
                'understanding': '',
                'status': 1,
                'createdAt': 1700000000000,
                'steps': [
                  {'id': 's1', 'text': 'Step 1', 'done': true, 'taskPending': false},
                  {'id': 's2', 'text': 'Step 2', 'done': true, 'taskPending': false},
                  {'id': 's3', 'text': 'Ship beta', 'done': false, 'taskPending': false},
                  {'id': 's4', 'text': 'Step 4', 'done': false, 'taskPending': false},
                  {'id': 's5', 'text': 'Step 5', 'done': false, 'taskPending': false},
                ],
              },
            ],
          };
        }
        return emptyProjectsPayload();
      },
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.theme,
        home: DashboardScreen(
          projectsRefreshTrigger: refreshTrigger,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(getProjectsCalls, 1);
    expect(find.text('Projects'), findsOneWidget);
    expect(find.text('Launch MVP · 2 of 5'), findsOneWidget);
    expect(find.text('Next: Ship beta'), findsOneWidget);

    // Advance past two 1-second poll ticks; projects must NOT be reloaded.
    await tester.pump(const Duration(seconds: 2));
    await tester.pump();
    expect(getProjectsCalls, 1);

    // Incrementing the refresh trigger reloads projects.
    refreshTrigger.value++;
    await tester.pumpAndSettle();
    expect(getProjectsCalls, 2);
    expect(find.text('No active project'), findsOneWidget);
  });

  testWidgets(
      'DashboardScreen stays healthy when getProjects throws STORAGE PlatformException',
      (tester) async {
    mockDashboardHandlers(
      onGetProjects: () async {
        throw PlatformException(code: 'STORAGE', message: 'corrupt json');
      },
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.theme,
        home: const DashboardScreen(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Feedlock'), findsOneWidget);
    expect(find.text('Time on Instagram today'), findsOneWidget);
    expect(find.text('Tasks'), findsOneWidget);
    expect(find.text('Pause screen'), findsOneWidget);
    expect(find.text("Couldn't load your usage. Pull down to try again."),
        findsNothing);
    expect(find.text('Projects'), findsOneWidget);
    expect(find.text("Couldn't load projects"), findsOneWidget);
  });
}
