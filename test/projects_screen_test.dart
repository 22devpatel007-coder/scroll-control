import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:feedlock/core/theme/app_theme.dart';
import 'package:feedlock/core/widgets/usage_bar_chart.dart';
import 'package:feedlock/features/dashboard/dashboard_screen.dart';
import 'package:feedlock/features/projects/project_detail_screen.dart';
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

  Map<String, Object?> sampleProjectsPayload({
    String? activeId = 'p1',
    bool step2Done = false,
    bool taskPending = false,
  }) =>
      {
        'activeId': activeId,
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
                'done': step2Done,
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
    bool isCooldownActive = false,
    int cooldownRemainingMillis = 0,
  }) {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      switch (call.method) {
        case 'getDashboardState':
          return {
            'isMonitoring': true,
            'todayUsageMillis': 15 * 60000,
            'currentSessionMillis': 0,
            'isCooldownActive': isCooldownActive,
            'cooldownRemainingMillis': cooldownRemainingMillis,
            'lastSessionDurationMillis': 5 * 60000,
          };
        case 'getInsights':
          return {
            'todayMinutes': 15,
            'goalMinutes': 60,
            'streakDays': 3,
            'timeSavedMinutes': 20,
          };
        case 'getTodos':
          return <Map<String, Object?>>[];
        case 'getProjects':
          return onGetProjects();
        default:
          return null;
      }
    });
  }

  group('ProjectsScreen', () {
    testWidgets('shows empty state and Add project button', (tester) async {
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
        'list cards show title, status, progress, next step, Active indicator and no back button as tab',
        (tester) async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'getProjects') return sampleProjectsPayload();
        return null;
      });

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.theme,
          home: const ProjectsScreen(showBackButton: false),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byTooltip('Back'), findsNothing);
      expect(find.text('Build Feedlock'), findsOneWidget);
      expect(find.text('Building'), findsOneWidget);
      expect(find.text('1 of 2 done'), findsOneWidget);
      expect(find.text('Next: Write tests'), findsOneWidget);
      expect(find.text('Active'), findsOneWidget);
      expect(find.text('Reading list'), findsOneWidget);
      expect(find.text('Add next step to Tasks'), findsNothing);
      expect(find.text('Added to Tasks'), findsNothing);
    });

    testWidgets('shows plain error with Retry and recovers', (tester) async {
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

    testWidgets('refreshTrigger reloads projects', (tester) async {
      var calls = 0;
      final refreshTrigger = ValueNotifier<int>(0);
      addTearDown(refreshTrigger.dispose);

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'getProjects') {
          calls++;
          if (calls == 1) return sampleProjectsPayload();
          return emptyProjectsPayload();
        }
        return null;
      });

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.theme,
          home: ProjectsScreen(refreshTrigger: refreshTrigger),
        ),
      );
      await tester.pumpAndSettle();

      expect(calls, 1);
      expect(find.text('Build Feedlock'), findsOneWidget);

      refreshTrigger.value++;
      await tester.pumpAndSettle();

      expect(calls, 2);
      expect(
        find.text('Track what you are building, one step at a time.'),
        findsOneWidget,
      );
    });

    testWidgets('tapping a card invokes onOpenProjectDetail with project ID',
        (tester) async {
      String? openedId;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'getProjects') return sampleProjectsPayload();
        return null;
      });

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.theme,
          home: ProjectsScreen(
            onOpenProjectDetail: (id) => openedId = id,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Build Feedlock'));
      await tester.pumpAndSettle();

      expect(openedId, 'p1');
    });
  });

  group('ProjectDetailScreen', () {
    testWidgets(
        'shows title, status, What I understood, progress and toggles step via setProjectStepDone',
        (tester) async {
      var step2Done = false;
      Map<Object?, Object?>? lastStepArgs;

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'getProjects') {
          return sampleProjectsPayload(step2Done: step2Done);
        }
        if (call.method == 'setProjectStepDone') {
          lastStepArgs = Map<Object?, Object?>.from(call.arguments as Map);
          step2Done = lastStepArgs!['done'] == true;
          final projects =
              sampleProjectsPayload(step2Done: step2Done)['projects'] as List;
          return projects.first;
        }
        return null;
      });

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.theme,
          home: const ProjectDetailScreen(projectId: 'p1'),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Build Feedlock'), findsOneWidget);
      expect(find.text('Building'), findsOneWidget);
      expect(find.text('What I understood'), findsOneWidget);
      expect(find.text('Keep scrolling intentional.'), findsOneWidget);
      expect(find.text('1 of 2 done'), findsWidgets);

      final stepFinder = find.bySemanticsLabel(RegExp('Complete Write tests'));
      await tester.ensureVisible(stepFinder);
      await tester.pumpAndSettle();
      await tester.tap(stepFinder);
      await tester.pumpAndSettle();

      expect(lastStepArgs, {
        'projectId': 'p1',
        'stepId': 's2',
        'done': true,
      });
      expect(find.text('2 of 2 done'), findsWidgets);
    });

    testWidgets('Mark next step done calls setProjectStepDone', (tester) async {
      var step2Done = false;
      Map<Object?, Object?>? lastStepArgs;

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'getProjects') {
          return sampleProjectsPayload(step2Done: step2Done);
        }
        if (call.method == 'setProjectStepDone') {
          lastStepArgs = Map<Object?, Object?>.from(call.arguments as Map);
          step2Done = lastStepArgs!['done'] == true;
          final projects =
              sampleProjectsPayload(step2Done: step2Done)['projects'] as List;
          return projects.first;
        }
        return null;
      });

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.theme,
          home: const ProjectDetailScreen(projectId: 'p1'),
        ),
      );
      await tester.pumpAndSettle();

      final buttonFinder = find.text('Mark next step done');
      await tester.ensureVisible(buttonFinder);
      await tester.pumpAndSettle();
      await tester.tap(buttonFinder);
      await tester.pumpAndSettle();

      expect(lastStepArgs, {
        'projectId': 'p1',
        'stepId': 's2',
        'done': true,
      });
      expect(find.text('2 of 2 done'), findsWidgets);
    });

    testWidgets(
        'shows Add next step to Tasks when active and not pending and calls addNextStepToTasks',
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
          home: const ProjectDetailScreen(projectId: 'p1'),
        ),
      );
      await tester.pumpAndSettle();

      final addBtnText = find.text('Add next step to Tasks');
      await tester.ensureVisible(addBtnText);
      await tester.pumpAndSettle();
      expect(addBtnText, findsOneWidget);

      await tester.tap(addBtnText);
      await tester.pumpAndSettle();

      expect(addedProjectId, 'p1');
      final addedButtonFinder = find.ancestor(
        of: find.text('Added to Tasks'),
        matching: find.byWidgetPredicate((widget) => widget is ButtonStyleButton),
      );
      expect(addedButtonFinder, findsOneWidget);
      expect(
        tester.widget<ButtonStyleButton>(addedButtonFinder).onPressed,
        isNull,
      );
    });

    testWidgets('shows disabled Added to Tasks button when taskPending is true',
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
          home: const ProjectDetailScreen(projectId: 'p1'),
        ),
      );
      await tester.pumpAndSettle();

      final addedText = find.text('Added to Tasks');
      await tester.ensureVisible(addedText);
      await tester.pumpAndSettle();
      expect(addedText, findsOneWidget);
      expect(find.text('Add next step to Tasks'), findsNothing);

      final buttonFinder = find.ancestor(
        of: addedText,
        matching: find.byWidgetPredicate((widget) => widget is ButtonStyleButton),
      );
      expect(buttonFinder, findsOneWidget);
      expect(tester.widget<ButtonStyleButton>(buttonFinder).onPressed, isNull);
    });

    testWidgets('Set active calls setActiveProject for non-active project',
        (tester) async {
      String? activatedId;
      var activeId = 'p1';

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'getProjects') {
          return sampleProjectsPayload(activeId: activeId);
        }
        if (call.method == 'setActiveProject') {
          final args = Map<Object?, Object?>.from(call.arguments as Map);
          activatedId = args['id'] as String?;
          activeId = activatedId ?? activeId;
          return true;
        }
        return null;
      });

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.theme,
          home: const ProjectDetailScreen(projectId: 'p2'),
        ),
      );
      await tester.pumpAndSettle();

      final setActiveBtn = find.text('Set active');
      await tester.ensureVisible(setActiveBtn);
      await tester.pumpAndSettle();
      await tester.tap(setActiveBtn);
      await tester.pumpAndSettle();

      expect(activatedId, 'p2');
      expect(find.text('Active'), findsOneWidget);
    });

    testWidgets('delete shows confirmation dialog and pops back to Projects',
        (tester) async {
      String? deletedId;

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'getProjects') return sampleProjectsPayload();
        if (call.method == 'deleteProject') {
          final args = Map<Object?, Object?>.from(call.arguments as Map);
          deletedId = args['id'] as String?;
          return true;
        }
        return null;
      });

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.theme,
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) =>
                            const ProjectDetailScreen(projectId: 'p1'),
                      ),
                    );
                  },
                  child: const Text('Projects host'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Projects host'));
      await tester.pumpAndSettle();
      expect(find.text('Build Feedlock'), findsOneWidget);

      await tester.tap(find.byTooltip('Delete project'));
      await tester.pumpAndSettle();
      expect(find.text('Delete this project?'), findsOneWidget);

      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();

      expect(deletedId, 'p1');
      expect(find.text('Projects host'), findsOneWidget);
      expect(find.text('Build Feedlock'), findsNothing);
    });

    testWidgets('shows error with Retry and recovers', (tester) async {
      var shouldFail = true;

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'getProjects') {
          if (shouldFail) {
            throw PlatformException(code: 'STORAGE', message: 'internal detail');
          }
          return sampleProjectsPayload();
        }
        return null;
      });

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.theme,
          home: const ProjectDetailScreen(projectId: 'p1'),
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
      expect(find.text('Build Feedlock'), findsOneWidget);
    });
  });

  group('DashboardScreen', () {
    testWidgets(
        'displays active project, skips 1s poll, refreshes on trigger, and shows Choose a project when none active',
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
      expect(find.text('Launch MVP'), findsOneWidget);
      expect(find.text('2 of 5 done'), findsOneWidget);
      expect(find.text('Ship beta'), findsOneWidget);

      // Advance past two 1-second poll ticks; projects must NOT be reloaded.
      await tester.pump(const Duration(seconds: 2));
      await tester.pump();
      expect(getProjectsCalls, 1);

      // Incrementing the refresh trigger reloads projects.
      refreshTrigger.value++;
      await tester.pumpAndSettle();
      expect(getProjectsCalls, 2);
      expect(find.text('Choose a project'), findsOneWidget);
    });

    testWidgets(
        'stays healthy when getProjects throws STORAGE PlatformException',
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
      expect(find.text('Pause screen'), findsNothing);
      expect(
        find.text("Couldn't load your usage. Pull down to try again."),
        findsNothing,
      );
      expect(find.text("Couldn't load projects"), findsOneWidget);
    });

    testWidgets(
        'does not show streak, time saved, chart, Last 7 days, or Pause screen',
        (tester) async {
      mockDashboardHandlers(onGetProjects: () async => emptyProjectsPayload());

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.theme,
          home: const DashboardScreen(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Streak'), findsNothing);
      expect(find.text('Time saved'), findsNothing);
      expect(find.byType(UsageBarChart), findsNothing);
      expect(find.text('Last 7 days'), findsNothing);
      expect(find.text('Pause screen'), findsNothing);
    });

    testWidgets('hides Cooldown card when cooldown is inactive',
        (tester) async {
      mockDashboardHandlers(
        onGetProjects: () async => emptyProjectsPayload(),
        isCooldownActive: false,
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.theme,
          home: const DashboardScreen(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Cooldown active'), findsNothing);
    });

    testWidgets('shows Cooldown card with countdown when cooldown is active',
        (tester) async {
      mockDashboardHandlers(
        onGetProjects: () async => emptyProjectsPayload(),
        isCooldownActive: true,
        cooldownRemainingMillis: 5 * 60000,
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.theme,
          home: const DashboardScreen(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Cooldown active'), findsWidgets);
      expect(find.text('05:00'), findsOneWidget);
    });

    testWidgets('shows Active chip and routes to detail when pinned',
        (tester) async {
      String? openedDetailId;
      var openedProjectsTab = false;

      mockDashboardHandlers(
        onGetProjects: () async => {
          'activeId': 'p1',
          'projects': [
            {
              'id': 'p1',
              'title': 'Pinned Project',
              'understanding': '',
              'status': 1,
              'createdAt': 1700000000000,
              'steps': [
                {'id': 's1', 'text': 'Ship it', 'done': false, 'taskPending': false},
              ],
            },
          ],
        },
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.theme,
          home: DashboardScreen(
            onOpenProjectDetail: (id) => openedDetailId = id,
            onOpenProjectsTab: () => openedProjectsTab = true,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Pinned Project'), findsOneWidget);
      expect(find.text('Active'), findsOneWidget);
      expect(find.text('Building'), findsNothing);
      expect(find.text('Ship it'), findsOneWidget);

      await tester.tap(find.text('Pinned Project'));
      await tester.pumpAndSettle();

      expect(openedDetailId, 'p1');
      expect(openedProjectsTab, isFalse);
    });

    testWidgets('shows Building chip and routes to detail on Building fallback',
        (tester) async {
      String? openedDetailId;
      var openedProjectsTab = false;

      mockDashboardHandlers(
        onGetProjects: () async => {
          'activeId': null,
          'projects': [
            {
              'id': 'p-build',
              'title': 'Fallback Build',
              'understanding': '',
              'status': 1,
              'createdAt': 1700000002000,
              'steps': [
                {'id': 's1', 'text': 'Build UI', 'done': false, 'taskPending': false},
              ],
            },
            {
              'id': 'p-idea',
              'title': 'Older Idea',
              'understanding': '',
              'status': 0,
              'createdAt': 1700000001000,
              'steps': <Map<String, Object?>>[],
            },
          ],
        },
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.theme,
          home: DashboardScreen(
            onOpenProjectDetail: (id) => openedDetailId = id,
            onOpenProjectsTab: () => openedProjectsTab = true,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Fallback Build'), findsOneWidget);
      expect(find.text('Building'), findsOneWidget);
      expect(find.text('Active'), findsNothing);
      expect(find.text('Build UI'), findsOneWidget);

      await tester.tap(find.text('Fallback Build'));
      await tester.pumpAndSettle();

      expect(openedDetailId, 'p-build');
      expect(openedProjectsTab, isFalse);
    });

    testWidgets('shows Idea chip and routes to detail on Idea fallback',
        (tester) async {
      String? openedDetailId;
      var openedProjectsTab = false;

      mockDashboardHandlers(
        onGetProjects: () async => {
          'activeId': null,
          'projects': [
            {
              'id': 'p-idea',
              'title': 'Fallback Idea',
              'understanding': '',
              'status': 0,
              'createdAt': 1700000002000,
              'steps': <Map<String, Object?>>[],
            },
            {
              'id': 'p-done',
              'title': 'Finished Work',
              'understanding': '',
              'status': 2,
              'createdAt': 1700000001000,
              'steps': <Map<String, Object?>>[],
            },
          ],
        },
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.theme,
          home: DashboardScreen(
            onOpenProjectDetail: (id) => openedDetailId = id,
            onOpenProjectsTab: () => openedProjectsTab = true,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Fallback Idea'), findsOneWidget);
      expect(find.text('Idea'), findsOneWidget);
      expect(find.text('Active'), findsNothing);
      expect(find.text('No steps yet'), findsOneWidget);

      await tester.tap(find.text('Fallback Idea'));
      await tester.pumpAndSettle();

      expect(openedDetailId, 'p-idea');
      expect(openedProjectsTab, isFalse);
    });

    testWidgets(
        'shows Done chip, Completed text in success color, and routes to Projects tab when Done fallback has no open steps',
        (tester) async {
      String? openedDetailId;
      var openedProjectsTab = false;

      mockDashboardHandlers(
        onGetProjects: () async => {
          'activeId': 'p-done',
          'projects': [
            {
              'id': 'p-done',
              'title': 'Shipped App',
              'understanding': '',
              'status': 2,
              'createdAt': 1700000002000,
              'steps': [
                {'id': 's1', 'text': 'Launch', 'done': true, 'taskPending': false},
              ],
            },
          ],
        },
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.theme,
          home: DashboardScreen(
            onOpenProjectDetail: (id) => openedDetailId = id,
            onOpenProjectsTab: () => openedProjectsTab = true,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Shipped App'), findsOneWidget);
      expect(find.text('Done'), findsOneWidget);
      expect(find.text('Active'), findsNothing);
      final completedFinder = find.text('Completed');
      expect(completedFinder, findsOneWidget);
      final completedText = tester.widget<Text>(completedFinder);
      expect(completedText.style?.color, AppTheme.success);

      await tester.tap(find.text('Shipped App'));
      await tester.pumpAndSettle();

      expect(openedProjectsTab, isTrue);
      expect(openedDetailId, isNull);
    });

    testWidgets(
        'shows Done chip, open step text, and routes to Projects tab when Done fallback has open steps',
        (tester) async {
      String? openedDetailId;
      var openedProjectsTab = false;

      mockDashboardHandlers(
        onGetProjects: () async => {
          'activeId': null,
          'projects': [
            {
              'id': 'p-done-open',
              'title': 'Archived Project',
              'understanding': '',
              'status': 2,
              'createdAt': 1700000002000,
              'steps': [
                {'id': 's1', 'text': 'Clean up docs', 'done': false, 'taskPending': false},
              ],
            },
          ],
        },
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.theme,
          home: DashboardScreen(
            onOpenProjectDetail: (id) => openedDetailId = id,
            onOpenProjectsTab: () => openedProjectsTab = true,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Archived Project'), findsOneWidget);
      expect(find.text('Done'), findsOneWidget);
      expect(find.text('Active'), findsNothing);
      expect(find.text('Clean up docs'), findsOneWidget);
      expect(find.text('Completed'), findsNothing);

      await tester.tap(find.text('Archived Project'));
      await tester.pumpAndSettle();

      expect(openedProjectsTab, isTrue);
      expect(openedDetailId, isNull);
    });
  });
}
