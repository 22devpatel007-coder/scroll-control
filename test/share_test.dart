import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:feedlock/core/channels/share_channel.dart';
import 'package:feedlock/core/theme/app_theme.dart';
import 'package:feedlock/features/share/share_card.dart';
import 'package:feedlock/features/share/share_screen.dart';
import 'package:feedlock/features/usage/usage_screen.dart';
import 'package:feedlock/models/share_data.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('com.devpatel.feedlock/monitor');

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  group('SharePeriod', () {
    test('wireValue and label match contract', () {
      expect(SharePeriod.daily.wireValue, 'daily');
      expect(SharePeriod.weekly.wireValue, 'weekly');
      expect(SharePeriod.monthly.wireValue, 'monthly');

      expect(SharePeriod.daily.label, 'Daily');
      expect(SharePeriod.weekly.label, 'Weekly');
      expect(SharePeriod.monthly.label, 'Monthly');
    });
  });

  group('ShareCardData.fromMap', () {
    test('parses a full map including spentMinutes and recordedDays', () {
      final data = ShareCardData.fromMap({
        'streak': 6,
        'savedMinutes': 45,
        'usedMinutes': 22.8,
        'spentMinutes': 185,
        'recordedDays': 18,
        'focusDays': 5,
        'days': [
          {'used': 20, 'focus': true},
          {'used': 75, 'focus': false},
          {'used': null, 'focus': false},
        ],
        'reference': 50.5,
        'tasksDone': 12,
        'stepsDone': 3,
        'stepsTotal': 7,
        'level': 4,
      });

      expect(data.streak, 6);
      expect(data.savedMinutes, 45);
      expect(data.usedMinutes, 22);
      expect(data.spentMinutes, 185);
      expect(data.recordedDays, 18);
      expect(data.focusDays, 5);
      expect(data.days.length, 3);
      expect(data.reference, 50);
      expect(data.tasksDone, 12);
      expect(data.stepsDone, 3);
      expect(data.stepsTotal, 7);
      expect(data.level, 4);
      expect(data.hasRecords, isTrue);
      expect(data.levelName, 'Builder');
    });

    test('handles missing and null new and optional fields cleanly', () {
      final data = ShareCardData.fromMap({
        'savedMinutes': null,
        'usedMinutes': null,
        'spentMinutes': null,
        'stepsDone': null,
        'stepsTotal': null,
        'days': [
          {'used': null, 'focus': false},
          'invalid-entry',
        ],
        'level': 0,
        'reference': -10,
      });

      expect(data.streak, 0);
      expect(data.savedMinutes, isNull);
      expect(data.usedMinutes, isNull);
      expect(data.spentMinutes, isNull);
      expect(data.recordedDays, isNull);
      expect(data.focusDays, 0);
      expect(data.days.length, 1);
      expect(data.reference, 60);
      expect(data.tasksDone, 0);
      expect(data.stepsDone, isNull);
      expect(data.stepsTotal, isNull);
      expect(data.level, 1);
      expect(data.hasRecords, isFalse);
      expect(data.levelName, 'Starter');
    });

    test('clamps negative recordedDays to 0 and ignores non-numeric spentMinutes',
        () {
      final data = ShareCardData.fromMap({
        'spentMinutes': 'bad',
        'recordedDays': -3,
      });
      expect(data.spentMinutes, isNull);
      expect(data.recordedDays, 0);
    });

    test('maps levelName for 1, 2, 3, 4, and 10', () {
      String nameFor(int level) => ShareCardData(
            streak: 0,
            focusDays: 0,
            days: const [],
            reference: 60,
            tasksDone: 0,
            level: level,
          ).levelName;

      expect(nameFor(1), 'Starter');
      expect(nameFor(2), 'Focused');
      expect(nameFor(3), 'Focused');
      expect(nameFor(4), 'Builder');
      expect(nameFor(10), 'Builder');
    });
  });

  group('ShareCard.formatDuration', () {
    test('formats zero, under-60, exact hours, hours+minutes, and large values',
        () {
      expect(ShareCard.formatDuration(0), '0m');
      expect(ShareCard.formatDuration(45), '45m');
      expect(ShareCard.formatDuration(60), '1h 0m');
      expect(ShareCard.formatDuration(180), '3h 0m');
      expect(ShareCard.formatDuration(200), '3h 20m');
      expect(ShareCard.formatDuration(999 * 60 + 59), '999h 59m');
    });
  });

  group('ShareChannel', () {
    test('getShareCard passes period wire value and parses result', () async {
      final calls = <MethodCall>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        return {
          'streak': 3,
          'savedMinutes': 30,
          'usedMinutes': 25,
          'spentMinutes': 125,
          'recordedDays': 14,
          'focusDays': 4,
          'days': [
            {'used': 25, 'focus': true},
          ],
          'reference': 60,
          'tasksDone': 5,
          'stepsDone': 2,
          'stepsTotal': 4,
          'level': 2,
        };
      });

      final daily = await ShareChannel.instance.getShareCard(
        period: SharePeriod.daily,
      );
      final weekly = await ShareChannel.instance.getShareCard();
      final monthly = await ShareChannel.instance.getShareCard(
        period: SharePeriod.monthly,
      );

      expect(calls.length, 3);
      expect(calls[0].arguments, {'period': 'daily'});
      expect(calls[1].arguments, {'period': 'weekly'});
      expect(calls[2].arguments, {'period': 'monthly'});
      expect(daily.spentMinutes, 125);
      expect(weekly.recordedDays, 14);
      expect(monthly.levelName, 'Focused');
    });

    test('getShareCard throws ShareChannelException on null response', () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (_) async => null);

      await expectLater(
        ShareChannel.instance.getShareCard(),
        throwsA(
          isA<ShareChannelException>()
              .having((e) => e.code, 'code', 'STORAGE')
              .having((e) => e.message, 'message', "Couldn't load share card."),
        ),
      );
    });

    test('shareImage passes bytes arg and returns bool', () async {
      final bytes = Uint8List.fromList([137, 80, 78, 71]);
      String? invokedMethod;
      Object? invokedArgs;

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
        invokedMethod = call.method;
        invokedArgs = call.arguments;
        return true;
      });

      final ok = await ShareChannel.instance.shareImage(bytes);

      expect(ok, isTrue);
      expect(invokedMethod, 'shareImage');
      final argsMap = invokedArgs as Map<Object?, Object?>;
      expect(argsMap['bytes'], bytes);
    });

    test('shareImage throws ShareChannelException on null response', () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (_) async => null);

      await expectLater(
        ShareChannel.instance.shareImage(Uint8List.fromList([1, 2, 3])),
        throwsA(
          isA<ShareChannelException>()
              .having((e) => e.code, 'code', 'SHARE_FAILED')
              .having((e) => e.message, 'message', "Couldn't share image."),
        ),
      );
    });

    test('mapError maps known codes and hides raw exception text', () {
      expect(
        ShareChannel.mapError(
          PlatformException(code: 'INVALID_ARG', message: 'secret 1'),
        ),
        "Couldn't create the share image.",
      );
      expect(
        ShareChannel.mapError(
          PlatformException(code: 'SHARE_FAILED', message: 'secret 2'),
        ),
        "Couldn't open the share menu.",
      );
      expect(
        ShareChannel.mapError(
          PlatformException(code: 'STORAGE', message: 'secret 3'),
        ),
        "Couldn't load share card.",
      );
      expect(
        ShareChannel.mapError(Exception('raw internal failure')),
        'Something went wrong. Please try again.',
      );
    });
  });

  group('ShareScreen', () {
    List<Map<String, Object?>> emptyDays(int count) => List.generate(
          count,
          (_) => {'used': null, 'focus': false},
        );

    List<Map<String, Object?>> activeWeekDays() => [
          {'used': 40, 'focus': true},
          {'used': 30, 'focus': true},
          {'used': 55, 'focus': false},
          {'used': 25, 'focus': true},
          {'used': null, 'focus': false},
          {'used': 20, 'focus': true},
          {'used': 15, 'focus': true},
        ];

    testWidgets('defaults to Weekly and switches between Daily and Monthly',
        (tester) async {
      final requestedPeriods = <String>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'getShareCard') {
          final args = call.arguments as Map<Object?, Object?>;
          final period = args['period'] as String;
          requestedPeriods.add(period);
          return {
            'streak': 6,
            'savedMinutes': 200,
            'spentMinutes': 45,
            'recordedDays': 20,
            'focusDays': 5,
            'days': period == 'daily'
                ? [
                    {'used': 45, 'focus': true},
                  ]
                : activeWeekDays(),
            'reference': 60,
            'tasksDone': 12,
            'stepsDone': 3,
            'stepsTotal': 7,
            'level': 4,
          };
        }
        return null;
      });

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.theme,
          home: const ShareScreen(),
        ),
      );
      await tester.pumpAndSettle();

      expect(requestedPeriods, ['weekly']);
      expect(find.text('This week'), findsOneWidget);
      expect(find.text('3h 20m'), findsOneWidget);

      await tester.tap(find.text('Daily'));
      await tester.pumpAndSettle();
      expect(requestedPeriods, ['weekly', 'daily']);
      expect(find.text('Yesterday'), findsOneWidget);

      await tester.tap(find.text('Monthly'));
      await tester.pumpAndSettle();
      expect(requestedPeriods, ['weekly', 'daily', 'monthly']);
      expect(find.text('This month'), findsOneWidget);
    });

    testWidgets('disables Share during reveal animation and enables after',
        (tester) async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'getShareCard') {
          return {
            'streak': 4,
            'savedMinutes': 90,
            'spentMinutes': 60,
            'recordedDays': 14,
            'focusDays': 4,
            'days': activeWeekDays(),
            'reference': 60,
            'tasksDone': 6,
            'stepsDone': 2,
            'stepsTotal': 5,
            'level': 2,
          };
        }
        return null;
      });

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.theme,
          home: const ShareScreen(),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      final shareBtnDuring = tester.widget<ElevatedButton>(
        find.widgetWithText(ElevatedButton, 'Share'),
      );
      expect(shareBtnDuring.onPressed, isNull);

      await tester.pump(const Duration(milliseconds: 1600));
      await tester.pump();

      final shareBtnAfter = tester.widget<ElevatedButton>(
        find.widgetWithText(ElevatedButton, 'Share'),
      );
      expect(shareBtnAfter.onPressed, isNotNull);
    });

    testWidgets('enables Share immediately when disableAnimations is true',
        (tester) async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'getShareCard') {
          return {
            'streak': 4,
            'savedMinutes': 90,
            'spentMinutes': 60,
            'recordedDays': 14,
            'focusDays': 4,
            'days': activeWeekDays(),
            'reference': 60,
            'tasksDone': 6,
            'stepsDone': 2,
            'stepsTotal': 5,
            'level': 2,
          };
        }
        return null;
      });

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.theme,
          home: const MediaQuery(
            data: MediaQueryData(disableAnimations: true),
            child: ShareScreen(),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();

      final shareBtn = tester.widget<ElevatedButton>(
        find.widgetWithText(ElevatedButton, 'Share'),
      );
      expect(shareBtn.onPressed, isNotNull);
    });

    testWidgets('shows empty state and hides card and Share when no records',
        (tester) async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'getShareCard') {
          return {
            'streak': 0,
            'savedMinutes': null,
            'spentMinutes': null,
            'recordedDays': 0,
            'focusDays': 0,
            'days': emptyDays(7),
            'reference': 60,
            'tasksDone': 0,
            'stepsDone': null,
            'stepsTotal': null,
            'level': 1,
          };
        }
        return null;
      });

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.theme,
          home: const ShareScreen(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('No data for this period yet'), findsOneWidget);
      expect(find.byType(ShareCard), findsNothing);
      expect(find.text('Share'), findsNothing);
    });

    testWidgets('shows Retry on load error and recovers', (tester) async {
      var shouldFail = true;

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'getShareCard') {
          if (shouldFail) {
            throw PlatformException(code: 'STORAGE', message: 'internal boom');
          }
          return {
            'streak': 2,
            'savedMinutes': null,
            'spentMinutes': 45,
            'recordedDays': 5,
            'focusDays': 2,
            'days': activeWeekDays(),
            'reference': 60,
            'tasksDone': 1,
            'stepsDone': null,
            'stepsTotal': null,
            'level': 1,
          };
        }
        return null;
      });

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.theme,
          home: const ShareScreen(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Retry'), findsOneWidget);
      expect(find.textContaining('internal boom'), findsNothing);

      shouldFail = false;
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();

      expect(find.text('No data'), findsOneWidget);
      expect(find.text('45m'), findsOneWidget);
      expect(find.text('under my daily goal'), findsOneWidget);
      expect(find.text('Locked'), findsNothing);
      expect(find.text('Unlocks after 14 recorded days'), findsNothing);
      expect(find.text('task'), findsOneWidget);
    });
  });

  group('ShareCard receipt UI', () {
    testWidgets('shows 0m for zero/negative saved, No data for null, and under my daily goal',
        (tester) async {
      const zeroSaved = ShareCardData(
        streak: 2,
        savedMinutes: -15,
        spentMinutes: 0,
        recordedDays: 10,
        focusDays: 2,
        days: [ShareCardDay(used: 0, focus: true)],
        reference: 60,
        tasksDone: 3,
        stepsDone: 1,
        stepsTotal: 4,
        level: 2,
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.theme,
          home: const Scaffold(
            body: Center(
              child: ShareCard(
                period: SharePeriod.daily,
                data: zeroSaved,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Yesterday'), findsOneWidget);
      expect(find.text('under my daily goal'), findsOneWidget);
      expect(find.text('Locked'), findsNothing);
      expect(find.text('Unlocks after 14 recorded days'), findsNothing);
      expect(find.text('0m'), findsNWidgets(2));
      expect(find.text('tasks'), findsOneWidget);
      expect(find.text('1/4'), findsOneWidget);
      expect(find.text('project steps'), findsOneWidget);
      expect(find.text('2 Focused'), findsOneWidget);
      expect(find.text('Less scrolling. More building.'), findsOneWidget);
      expect(find.text('Feedlock locks Instagram'), findsOneWidget);
      expect(find.text('when you scroll too long.'), findsOneWidget);

      const noData = ShareCardData(
        streak: 2,
        savedMinutes: null,
        spentMinutes: null,
        recordedDays: 14,
        focusDays: 0,
        days: [ShareCardDay(used: null, focus: false)],
        reference: 60,
        tasksDone: 0,
        level: 1,
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.theme,
          home: const Scaffold(
            body: Center(
              child: ShareCard(
                period: SharePeriod.weekly,
                data: noData,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('This week'), findsOneWidget);
      expect(find.text('No data'), findsNWidgets(2));
      expect(find.text('under my daily goal'), findsOneWidget);
      expect(find.text('Locked'), findsNothing);
      expect(find.text('Unlocks after 14 recorded days'), findsNothing);
      expect(find.text('project steps'), findsNothing);
    });

    testWidgets('hides project steps box when stepsTotal is 0', (tester) async {
      const noSteps = ShareCardData(
        streak: 1,
        savedMinutes: 45,
        spentMinutes: 30,
        recordedDays: 14,
        focusDays: 1,
        days: [ShareCardDay(used: 30, focus: true)],
        reference: 60,
        tasksDone: 2,
        stepsDone: 0,
        stepsTotal: 0,
        level: 1,
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.theme,
          home: const Scaffold(
            body: Center(
              child: ShareCard(
                period: SharePeriod.daily,
                data: noSteps,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('45m'), findsOneWidget);
      expect(find.text('project steps'), findsNothing);
      expect(find.text('2'), findsOneWidget);
    });

    testWidgets('handles long values without overflow and ignores text scale',
        (tester) async {
      const extreme = ShareCardData(
        streak: 999,
        savedMinutes: 999 * 60 + 59,
        spentMinutes: 999 * 60 + 59,
        recordedDays: 30,
        focusDays: 30,
        days: [ShareCardDay(used: 10, focus: true)],
        reference: 60,
        tasksDone: 9999,
        stepsDone: 20,
        stepsTotal: 20,
        level: 99,
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.theme,
          home: const MediaQuery(
            data: MediaQueryData(textScaler: TextScaler.linear(1.5)),
            child: Scaffold(
              body: Center(
                child: ShareCard(
                  period: SharePeriod.monthly,
                  data: extreme,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('999h 59m'), findsNWidgets(2));
      expect(find.text('9999'), findsOneWidget);
      expect(find.text('20/20'), findsOneWidget);
      expect(find.text('99 Builder'), findsOneWidget);

      final textFinder = find.descendant(
        of: find.byType(ShareCard),
        matching: find.byType(Text),
      );
      expect(textFinder, findsWidgets);
      final textElement = tester.element(textFinder.first);
      expect(MediaQuery.textScalerOf(textElement).scale(14), 14);
    });
  });

  group('UsageScreen', () {
    testWidgets('shows Share progress button', (tester) async {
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
                'dayKey': '2026-12-25',
                'opens': 1,
                'scrollMillis': 60000,
                'tasksDone': 1,
              },
            ];
          case 'getInsights':
            return {
              'todayMinutes': 1,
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
        find.widgetWithText(OutlinedButton, 'Share progress'),
        findsOneWidget,
      );
    });
  });
}
