import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:feedlock/core/theme/app_theme.dart';
import 'package:feedlock/features/ideas/idea_settings_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('com.devpatel.feedlock/monitor');

  late Map<String, dynamic> state;
  late List<MethodCall> calls;
  late bool sendTestResult;
  late bool failGet;
  Completer<Map<String, dynamic>>? pendingGet;

  Map<String, dynamic> makeState({
    bool captureEnabled = false,
    bool remindersEnabled = false,
    List<int>? times,
    bool notificationsAllowed = true,
    int? nextReminderAt,
  }) {
    return {
      'captureEnabled': captureEnabled,
      'remindersEnabled': remindersEnabled,
      'times': times ?? [600, 840, 1200],
      'notificationsAllowed': notificationsAllowed,
      'nextReminderAt': nextReminderAt,
    };
  }

  setUp(() {
    calls = [];
    sendTestResult = true;
    failGet = false;
    pendingGet = null;
    state = makeState();

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      switch (call.method) {
        case 'getIdeaSettings':
          if (pendingGet != null) {
            return pendingGet!.future;
          }
          if (failGet) {
            throw PlatformException(code: 'STORAGE', message: 'fail');
          }
          return Map<String, dynamic>.from(state);
        case 'saveIdeaSettings':
          final args = Map<String, dynamic>.from(call.arguments as Map);
          final savedTimes =
              (args['times'] as List).map((e) => e as int).toList()..sort();
          state = makeState(
            captureEnabled: args['captureEnabled'] as bool,
            remindersEnabled: args['remindersEnabled'] as bool,
            times: savedTimes,
            notificationsAllowed: state['notificationsAllowed'] as bool,
            nextReminderAt: state['nextReminderAt'] as int?,
          );
          return Map<String, dynamic>.from(state);
        case 'sendTestIdeaNotification':
          return sendTestResult;
        case 'openNotificationSettings':
          return null;
        default:
          return null;
      }
    });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  Widget buildSubject({TextScaler? textScaler}) {
    return MaterialApp(
      theme: AppTheme.theme,
      builder: (context, child) {
        if (textScaler == null) return child!;
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: textScaler),
          child: child!,
        );
      },
      home: const IdeaSettingsScreen(),
    );
  }

  testWidgets('shows loading indicator while loading settings', (tester) async {
    pendingGet = Completer<Map<String, dynamic>>();

    await tester.pumpWidget(buildSubject());
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('Idea settings'), findsOneWidget);

    pendingGet!.complete(makeState());
    pendingGet = null;
    await tester.pumpAndSettle();

    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text('Capture notification'), findsOneWidget);
    expect(find.text('Remind me'), findsOneWidget);
  });

  testWidgets('hides reminder section when remindersEnabled is false',
      (tester) async {
    state = makeState(remindersEnabled: false, notificationsAllowed: true);

    await tester.pumpWidget(buildSubject());
    await tester.pumpAndSettle();

    expect(find.text('Times per day'), findsNothing);
    expect(find.text('Notifications are blocked'), findsNothing);
    expect(find.text('Send test notification'), findsOneWidget);
  });

  testWidgets('shows reminder section with Next time and time rows when enabled',
      (tester) async {
    final nextAt = DateTime(2026, 12, 26, 14, 0).millisecondsSinceEpoch;
    state = makeState(
      remindersEnabled: true,
      times: [600, 840, 1200],
      nextReminderAt: nextAt,
    );

    await tester.pumpWidget(buildSubject());
    await tester.pumpAndSettle();

    expect(find.text('Times per day'), findsOneWidget);
    expect(find.textContaining('Next: '), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
    expect(find.text('10:00 AM'), findsOneWidget);
    expect(find.text('2:00 PM'), findsOneWidget);
    expect(find.text('8:00 PM'), findsOneWidget);
  });

  testWidgets(
      'shows blocked warning banner only when notificationsAllowed is false and Fix opens settings',
      (tester) async {
    state = makeState(notificationsAllowed: false);

    await tester.pumpWidget(buildSubject());
    await tester.pumpAndSettle();

    expect(find.text('Notifications are blocked'), findsOneWidget);
    expect(find.text('Fix'), findsOneWidget);

    await tester.tap(find.text('Fix'));
    await tester.pumpAndSettle();

    expect(
      calls.any((c) => c.method == 'openNotificationSettings'),
      isTrue,
    );
  });

  testWidgets('toggling switches calls saveIdeaSettings', (tester) async {
    state = makeState(
      captureEnabled: false,
      remindersEnabled: false,
      notificationsAllowed: true,
    );

    await tester.pumpWidget(buildSubject());
    await tester.pumpAndSettle();

    final switches = find.byType(Switch);
    expect(switches, findsNWidgets(2));

    await tester.tap(switches.at(0));
    await tester.pumpAndSettle();

    await tester.tap(switches.at(1));
    await tester.pumpAndSettle();

    final saveCalls =
        calls.where((c) => c.method == 'saveIdeaSettings').toList();
    expect(saveCalls.length, 2);

    final firstArgs = saveCalls[0].arguments as Map;
    expect(firstArgs['captureEnabled'], isTrue);
    expect(firstArgs['remindersEnabled'], isFalse);

    final secondArgs = saveCalls[1].arguments as Map;
    expect(secondArgs['captureEnabled'], isTrue);
    expect(secondArgs['remindersEnabled'], isTrue);
  });

  testWidgets('stepper adds default 1020 and 1320 sorted and enforces 1..5',
      (tester) async {
    state = makeState(
      remindersEnabled: true,
      times: [600, 840, 1200],
    );

    await tester.pumpWidget(buildSubject());
    await tester.pumpAndSettle();

    final addButton = find.byTooltip('Increase times per day');
    final removeButton = find.byTooltip('Decrease times per day');

    // Add first slot -> 1020 (17:00)
    await tester.tap(addButton);
    await tester.pumpAndSettle();

    var lastSave =
        calls.lastWhere((c) => c.method == 'saveIdeaSettings').arguments as Map;
    expect(lastSave['times'], [600, 840, 1020, 1200]);

    // Add second slot -> 1320 (22:00)
    await tester.tap(addButton);
    await tester.pumpAndSettle();

    lastSave =
        calls.lastWhere((c) => c.method == 'saveIdeaSettings').arguments as Map;
    expect(lastSave['times'], [600, 840, 1020, 1200, 1320]);

    // Upper bound 5: tapping add again does not save
    final saveCountAtMax =
        calls.where((c) => c.method == 'saveIdeaSettings').length;
    await tester.tap(addButton);
    await tester.pumpAndSettle();
    expect(
      calls.where((c) => c.method == 'saveIdeaSettings').length,
      saveCountAtMax,
    );

    // Remove down to 1 slot
    for (var i = 0; i < 4; i++) {
      await tester.tap(removeButton);
      await tester.pumpAndSettle();
    }
    lastSave =
        calls.lastWhere((c) => c.method == 'saveIdeaSettings').arguments as Map;
    expect(lastSave['times'], [600]);

    // Lower bound 1: tapping remove again does not save
    final saveCountAtMin =
        calls.where((c) => c.method == 'saveIdeaSettings').length;
    await tester.tap(removeButton);
    await tester.pumpAndSettle();
    expect(
      calls.where((c) => c.method == 'saveIdeaSettings').length,
      saveCountAtMin,
    );
  });

  testWidgets('Send test notification invokes sendTestIdeaNotification',
      (tester) async {
    state = makeState(notificationsAllowed: true);
    sendTestResult = true;

    await tester.pumpWidget(buildSubject());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Send test notification'));
    await tester.pumpAndSettle();

    expect(
      calls.any((c) => c.method == 'sendTestIdeaNotification'),
      isTrue,
    );
    expect(find.text('Test notification sent.'), findsOneWidget);
  });

  testWidgets('shows error and Retry reloads on load failure', (tester) async {
    failGet = true;

    await tester.pumpWidget(buildSubject());
    await tester.pumpAndSettle();

    expect(find.text('Retry'), findsOneWidget);

    failGet = false;
    state = makeState(captureEnabled: true);

    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(find.text('Retry'), findsNothing);
    expect(find.text('Capture notification'), findsOneWidget);
    final captureSwitch = tester.widget<Switch>(find.byType(Switch).at(0));
    expect(captureSwitch.value, isTrue);
  });

  testWidgets('renders without overflow at text scale 1.3', (tester) async {
    final nextAt = DateTime(2026, 12, 26, 20, 0).millisecondsSinceEpoch;
    state = makeState(
      captureEnabled: true,
      remindersEnabled: true,
      times: [600, 840, 1020, 1200, 1320],
      notificationsAllowed: false,
      nextReminderAt: nextAt,
    );

    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      buildSubject(textScaler: const TextScaler.linear(1.3)),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Notifications are blocked'), findsOneWidget);
    expect(find.text('Times per day'), findsOneWidget);
  });
}
