import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:feedlock/core/channels/project_channel.dart';
import 'package:feedlock/models/project.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('com.devpatel.feedlock/monitor');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  tearDown(() {
    messenger.setMockMethodCallHandler(channel, null);
  });

  group('getProjects', () {
    test('invokes getProjects and parses ProjectList without taskId', () async {
      MethodCall? recorded;
      messenger.setMockMethodCallHandler(channel, (call) async {
        recorded = call;
        return <String, dynamic>{
          'activeId': 'p1',
          'projects': [
            <String, dynamic>{
              'id': 'p1',
              'title': 'Build portfolio',
              'understanding': 'Static site',
              'status': 1,
              'createdAt': 1700000000000,
              'steps': [
                <String, dynamic>{
                  'id': 's1',
                  'text': 'Pick layout',
                  'done': true,
                  'taskPending': false,
                },
                <String, dynamic>{
                  'id': 's2',
                  'text': 'Deploy site',
                  'done': false,
                  'taskPending': true,
                },
              ],
            },
          ],
        };
      });

      final list = await ProjectChannel.instance.getProjects();

      expect(recorded?.method, 'getProjects');
      expect(recorded?.arguments, isNull);
      expect(list.activeId, 'p1');
      expect(list.projects.length, 1);
      final project = list.projects.first;
      expect(project.id, 'p1');
      expect(project.title, 'Build portfolio');
      expect(project.understanding, 'Static site');
      expect(project.status, ProjectStatus.building);
      expect(project.createdAt, 1700000000000);
      expect(project.steps.length, 2);
      expect(project.steps[0].done, isTrue);
      expect(project.steps[0].taskPending, isFalse);
      expect(project.steps[1].done, isFalse);
      expect(project.steps[1].taskPending, isTrue);
      expect(project.nextStep?.id, 's2');
      expect(project.progressLabel, '1 of 2');
    });

    test('handles missing and null optional fields defensively', () async {
      messenger.setMockMethodCallHandler(channel, (call) async {
        return <String, dynamic>{
          'activeId': '',
          'projects': [
            <String, dynamic>{
              'id': 'p2',
              'title': 'Minimal',
            },
          ],
        };
      });

      final list = await ProjectChannel.instance.getProjects();

      expect(list.activeId, isNull);
      expect(list.projects.length, 1);
      expect(list.projects.first.understanding, '');
      expect(list.projects.first.status, ProjectStatus.idea);
      expect(list.projects.first.createdAt, 0);
      expect(list.projects.first.steps, isEmpty);
    });

    test('throws ProjectChannelException(STORAGE) on null response', () async {
      messenger.setMockMethodCallHandler(channel, (call) async => null);

      await expectLater(
        () => ProjectChannel.instance.getProjects(),
        throwsA(
          isA<ProjectChannelException>().having((e) => e.code, 'code', 'STORAGE'),
        ),
      );
    });
  });

  group('saveProject', () {
    test('sends expected args and never sends taskId or taskPending', () async {
      MethodCall? recorded;
      messenger.setMockMethodCallHandler(channel, (call) async {
        recorded = call;
        return <String, dynamic>{
          'id': 'p1',
          'title': 'Ship app',
          'understanding': 'Release v1',
          'status': 1,
          'createdAt': 100,
          'steps': [
            <String, dynamic>{
              'id': 's1',
              'text': 'Write tests',
              'done': true,
              'taskPending': false,
            },
            <String, dynamic>{
              'id': 's2',
              'text': 'Tag build',
              'done': false,
              'taskPending': false,
            },
          ],
        };
      });

      final saved = await ProjectChannel.instance.saveProject(
        id: 'p1',
        title: 'Ship app',
        understanding: 'Release v1',
        status: ProjectStatus.building,
        steps: const [
          ProjectStep(id: 's1', text: 'Write tests', done: true, taskPending: true),
          ProjectStep(id: '', text: 'Tag build', done: false, taskPending: true),
        ],
      );

      expect(recorded?.method, 'saveProject');
      final args = recorded?.arguments as Map<dynamic, dynamic>;
      expect(args.keys.toSet(), {'id', 'title', 'understanding', 'status', 'steps'});
      expect(args['id'], 'p1');
      expect(args['title'], 'Ship app');
      expect(args['understanding'], 'Release v1');
      expect(args['status'], 1);

      final sentSteps = args['steps'] as List<dynamic>;
      expect(sentSteps.length, 2);
      final firstStep = sentSteps[0] as Map<dynamic, dynamic>;
      expect(firstStep, {'id': 's1', 'text': 'Write tests', 'done': true});
      expect(firstStep.containsKey('taskId'), isFalse);
      expect(firstStep.containsKey('taskPending'), isFalse);

      final secondStep = sentSteps[1] as Map<dynamic, dynamic>;
      expect(secondStep, {'text': 'Tag build', 'done': false});
      expect(secondStep.containsKey('id'), isFalse);
      expect(secondStep.containsKey('taskId'), isFalse);
      expect(secondStep.containsKey('taskPending'), isFalse);

      expect(saved.id, 'p1');
      expect(saved.steps.length, 2);
    });

    test('omits id when creating a new project', () async {
      MethodCall? recorded;
      messenger.setMockMethodCallHandler(channel, (call) async {
        recorded = call;
        return <String, dynamic>{
          'id': 'new-id',
          'title': 'New idea',
          'understanding': '',
          'status': 0,
          'createdAt': 200,
          'steps': <dynamic>[],
        };
      });

      final created = await ProjectChannel.instance.saveProject(
        title: 'New idea',
      );

      final args = recorded?.arguments as Map<dynamic, dynamic>;
      expect(args.containsKey('id'), isFalse);
      expect(args['title'], 'New idea');
      expect(args['understanding'], '');
      expect(args['status'], 0);
      expect(args['steps'], isEmpty);
      expect(created.id, 'new-id');
    });

    test('throws ProjectChannelException(STORAGE) on null response', () async {
      messenger.setMockMethodCallHandler(channel, (call) async => null);

      await expectLater(
        () => ProjectChannel.instance.saveProject(title: 'Test'),
        throwsA(
          isA<ProjectChannelException>().having((e) => e.code, 'code', 'STORAGE'),
        ),
      );
    });
  });

  group('deleteProject', () {
    test('invokes deleteProject with id and returns bool', () async {
      MethodCall? recorded;
      messenger.setMockMethodCallHandler(channel, (call) async {
        recorded = call;
        return true;
      });

      final result = await ProjectChannel.instance.deleteProject('p1');

      expect(recorded?.method, 'deleteProject');
      expect(recorded?.arguments, {'id': 'p1'});
      expect(result, isTrue);
    });

    test('throws ProjectChannelException(STORAGE) on null response', () async {
      messenger.setMockMethodCallHandler(channel, (call) async => null);

      await expectLater(
        () => ProjectChannel.instance.deleteProject('p1'),
        throwsA(
          isA<ProjectChannelException>().having((e) => e.code, 'code', 'STORAGE'),
        ),
      );
    });
  });

  group('setActiveProject', () {
    test('invokes setActiveProject with id or null', () async {
      final calls = <MethodCall>[];
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        return true;
      });

      expect(await ProjectChannel.instance.setActiveProject('p1'), isTrue);
      expect(await ProjectChannel.instance.setActiveProject(null), isTrue);

      expect(calls.length, 2);
      expect(calls[0].method, 'setActiveProject');
      expect(calls[0].arguments, {'id': 'p1'});
      expect(calls[1].method, 'setActiveProject');
      expect(calls[1].arguments, {'id': null});
    });

    test('throws ProjectChannelException(STORAGE) on null response', () async {
      messenger.setMockMethodCallHandler(channel, (call) async => null);

      await expectLater(
        () => ProjectChannel.instance.setActiveProject('p1'),
        throwsA(
          isA<ProjectChannelException>().having((e) => e.code, 'code', 'STORAGE'),
        ),
      );
    });
  });

  group('setStepDone', () {
    test('invokes setProjectStepDone with exact args and parses Project', () async {
      MethodCall? recorded;
      messenger.setMockMethodCallHandler(channel, (call) async {
        recorded = call;
        return <String, dynamic>{
          'id': 'p1',
          'title': 'Ship app',
          'understanding': '',
          'status': 1,
          'createdAt': 100,
          'steps': [
            <String, dynamic>{
              'id': 's1',
              'text': 'Step one',
              'done': true,
              'taskPending': false,
            },
          ],
        };
      });

      final updated = await ProjectChannel.instance.setStepDone(
        projectId: 'p1',
        stepId: 's1',
        done: true,
      );

      expect(recorded?.method, 'setProjectStepDone');
      expect(recorded?.arguments, {
        'projectId': 'p1',
        'stepId': 's1',
        'done': true,
      });
      expect(updated.steps.single.done, isTrue);
      expect(updated.steps.single.taskPending, isFalse);
    });

    test('throws ProjectChannelException(STORAGE) on null response', () async {
      messenger.setMockMethodCallHandler(channel, (call) async => null);

      await expectLater(
        () => ProjectChannel.instance.setStepDone(
          projectId: 'p1',
          stepId: 's1',
          done: false,
        ),
        throwsA(
          isA<ProjectChannelException>().having((e) => e.code, 'code', 'STORAGE'),
        ),
      );
    });
  });

  group('addNextStepToTasks', () {
    test('returns true when native returns added: true', () async {
      MethodCall? recorded;
      messenger.setMockMethodCallHandler(channel, (call) async {
        recorded = call;
        return <String, dynamic>{'added': true};
      });

      final added = await ProjectChannel.instance.addNextStepToTasks('p1');

      expect(recorded?.method, 'addNextStepToTasks');
      expect(recorded?.arguments, {'projectId': 'p1'});
      expect(added, isTrue);
    });

    test('returns false when native returns added: false', () async {
      messenger.setMockMethodCallHandler(channel, (call) async {
        return <String, dynamic>{'added': false};
      });

      expect(await ProjectChannel.instance.addNextStepToTasks('p1'), isFalse);
    });

    test('throws ProjectChannelException(STORAGE) on null or invalid response', () async {
      messenger.setMockMethodCallHandler(channel, (call) async => null);
      await expectLater(
        () => ProjectChannel.instance.addNextStepToTasks('p1'),
        throwsA(
          isA<ProjectChannelException>().having((e) => e.code, 'code', 'STORAGE'),
        ),
      );

      messenger.setMockMethodCallHandler(channel, (call) async => <String, dynamic>{});
      await expectLater(
        () => ProjectChannel.instance.addNextStepToTasks('p1'),
        throwsA(
          isA<ProjectChannelException>().having((e) => e.code, 'code', 'STORAGE'),
        ),
      );

      messenger.setMockMethodCallHandler(
        channel,
        (call) async => <String, dynamic>{'added': 'yes'},
      );
      await expectLater(
        () => ProjectChannel.instance.addNextStepToTasks('p1'),
        throwsA(
          isA<ProjectChannelException>().having((e) => e.code, 'code', 'STORAGE'),
        ),
      );
    });
  });

  group('mapError', () {
    test('maps known codes and hides raw exception text', () {
      const secret = 'RAW_INTERNAL_DETAIL_123';

      expect(
        ProjectChannel.mapError(PlatformException(code: 'INVALID_ARG', message: secret)),
        'Please check your project details and try again.',
      );
      expect(
        ProjectChannel.mapError(PlatformException(code: 'NOT_FOUND', message: secret)),
        'Project not found.',
      );
      expect(
        ProjectChannel.mapError(PlatformException(code: 'LIMIT', message: secret)),
        'Project or step limit reached.',
      );
      expect(
        ProjectChannel.mapError(PlatformException(code: 'STORAGE', message: secret)),
        "Couldn't read saved projects.",
      );
      expect(
        ProjectChannel.mapError(PlatformException(code: 'UNKNOWN_CODE', message: secret)),
        'Something went wrong. Please try again.',
      );
      expect(
        ProjectChannel.mapError(Exception(secret)),
        'Something went wrong. Please try again.',
      );
      expect(
        ProjectChannel.mapError(ProjectChannelException('STORAGE', "Couldn't save project.")),
        "Couldn't save project.",
      );
    });
  });

  group('ProjectList dashboard selection', () {
    const stepOpen = ProjectStep(id: 's1', text: 'Next step', done: false);
    const stepDone = ProjectStep(id: 's2', text: 'Finished step', done: true);

    test('activeProject remains unchanged including Done and missing activeId', () {
      const done = Project(id: 'p-done', title: 'Done', status: ProjectStatus.done, createdAt: 100);
      const building = Project(id: 'p-b', title: 'Building', status: ProjectStatus.building, createdAt: 200);

      const withDone = ProjectList(activeId: 'p-done', projects: [done, building]);
      expect(withDone.activeProject?.id, 'p-done');

      const withMissing = ProjectList(activeId: 'missing', projects: [done, building]);
      expect(withMissing.activeProject, isNull);

      const withNull = ProjectList(activeId: null, projects: [done, building]);
      expect(withNull.activeProject, isNull);
    });

    test('isPinnedActive is true only when activeId matches a non-Done project', () {
      const idea = Project(id: 'p-i', title: 'Idea', status: ProjectStatus.idea);
      const building = Project(id: 'p-b', title: 'Building', status: ProjectStatus.building);
      const done = Project(id: 'p-d', title: 'Done', status: ProjectStatus.done);

      const pinnedIdea = ProjectList(activeId: 'p-i', projects: [idea, building, done]);
      expect(pinnedIdea.isPinnedActive(idea), isTrue);
      expect(pinnedIdea.isPinnedActive(building), isFalse);
      expect(pinnedIdea.isPinnedActive(done), isFalse);

      const pinnedBuilding = ProjectList(activeId: 'p-b', projects: [idea, building, done]);
      expect(pinnedBuilding.isPinnedActive(building), isTrue);
      expect(pinnedBuilding.isPinnedActive(idea), isFalse);

      const pinnedDone = ProjectList(activeId: 'p-d', projects: [idea, building, done]);
      expect(pinnedDone.isPinnedActive(done), isFalse);

      const noActive = ProjectList(activeId: null, projects: [idea, building, done]);
      expect(noActive.isPinnedActive(idea), isFalse);
      expect(noActive.isPinnedActive(building), isFalse);
      expect(noActive.isPinnedActive(done), isFalse);
    });

    test('dashboardProject follows full fallback priority order', () {
      const doneOld = Project(id: 'd1', title: 'Done old', status: ProjectStatus.done, createdAt: 100);
      const doneNew = Project(id: 'd2', title: 'Done new', status: ProjectStatus.done, createdAt: 200);
      const ideaOld = Project(id: 'i1', title: 'Idea old', status: ProjectStatus.idea, createdAt: 150);
      const ideaNew = Project(id: 'i2', title: 'Idea new', status: ProjectStatus.idea, createdAt: 250);
      const bDoneOld = Project(
        id: 'bd1',
        title: 'Building done old',
        status: ProjectStatus.building,
        createdAt: 180,
        steps: [stepDone],
      );
      const bDoneNew = Project(
        id: 'bd2',
        title: 'Building done new',
        status: ProjectStatus.building,
        createdAt: 280,
      );
      const bOpenOld = Project(
        id: 'bo1',
        title: 'Building open old',
        status: ProjectStatus.building,
        createdAt: 190,
        steps: [stepOpen],
      );
      const bOpenNew = Project(
        id: 'bo2',
        title: 'Building open new',
        status: ProjectStatus.building,
        createdAt: 290,
        steps: [stepOpen],
      );

      // Empty list -> null
      expect(ProjectList.empty.dashboardProject, isNull);

      // 1. Pinned non-Done activeId beats newer Building with open steps
      const pinnedIdeaList = ProjectList(
        activeId: 'i1',
        projects: [doneNew, ideaOld, ideaNew, bDoneNew, bOpenNew],
      );
      expect(pinnedIdeaList.dashboardProject?.id, 'i1');

      // Done activeId is not pinned, so falls through
      const doneActiveList = ProjectList(
        activeId: 'd2',
        projects: [doneOld, doneNew, ideaOld, ideaNew, bDoneOld, bDoneNew, bOpenOld, bOpenNew],
      );
      expect(doneActiveList.dashboardProject?.id, 'bo2');

      // Missing activeId falls through
      const missingActiveList = ProjectList(
        activeId: 'missing',
        projects: [doneOld, doneNew, ideaOld, ideaNew, bDoneOld, bDoneNew, bOpenOld, bOpenNew],
      );
      expect(missingActiveList.dashboardProject?.id, 'bo2');

      // 2. Newest Building with incomplete steps
      const bOpenList = ProjectList(
        projects: [doneNew, ideaNew, bDoneNew, bOpenOld, bOpenNew],
      );
      expect(bOpenList.dashboardProject?.id, 'bo2');

      // 3. Newest Building (when none have incomplete steps)
      const bDoneList = ProjectList(
        projects: [doneNew, ideaNew, bDoneOld, bDoneNew],
      );
      expect(bDoneList.dashboardProject?.id, 'bd2');

      // 4. Newest Idea (when no Building projects exist)
      const ideaList = ProjectList(
        projects: [doneNew, ideaOld, ideaNew],
      );
      expect(ideaList.dashboardProject?.id, 'i2');

      // 5. Latest Done (when only Done projects exist)
      const doneList = ProjectList(
        projects: [doneOld, doneNew],
      );
      expect(doneList.dashboardProject?.id, 'd2');
    });
  });
}
