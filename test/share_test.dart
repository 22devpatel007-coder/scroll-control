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
    test('parses a full map including usedMinutes', () {
      final data = ShareCardData.fromMap({
        'streak': 6,
        'savedMinutes': 45,
        'usedMinutes': 22.8,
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
      expect(data.focusDays, 5);
      expect(data.days.length, 3);
      expect(data.days[0].used, 20);
      expect(data.days[0].focus, isTrue);
      expect(data.days[1].used, 75);
      expect(data.days[1].focus, isFalse);
      expect(data.days[2].used, isNull);
      expect(data.days[2].focus, isFalse);
      expect(data.reference, 50);
      expect(data.tasksDone, 12);
      expect(data.stepsDone, 3);
      expect(data.stepsTotal, 7);
      expect(data.level, 4);
      expect(data.hasRecords, isTrue);
      expect(data.levelName, 'Builder');
    });

    test('handles missing and null optional fields with defaults', () {
      final data = ShareCardData.fromMap({
        'savedMinutes': null,
        'usedMinutes': null,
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
      expect(data.focusDays, 0);
      expect(data.days.length, 1);
      expect(data.days.single.used, isNull);
      expect(data.reference, 60);
      expect(data.tasksDone, 0);
      expect(data.stepsDone, isNull);
      expect(data.stepsTotal, isNull);
      expect(data.level, 1);
      expect(data.hasRecords, isFalse);
      expect(data.levelName, 'Starter');
    });

    test('leaves usedMinutes null when omitted or non-numeric', () {
      expect(ShareCardData.fromMap({}).usedMinutes, isNull);
      expect(ShareCardData.fromMap({'usedMinutes': '30'}).usedMinutes, isNull);
    });

    test('defaults days to empty when missing or not a list', () {
      final data = ShareCardData.fromMap({'days': 'not-a-list'});
      expect(data.days, isEmpty);
      expect(data.hasRecords, isFalse);
    });

    test('hasRecords returns true when any day has non-null used', () {
      const noRecords = ShareCardData(
        streak: 0,
        focusDays: 0,
        days: [
          ShareCardDay(used: null, focus: false),
          ShareCardDay(used: null, focus: false),
        ],
        reference: 60,
        tasksDone: 0,
        level: 1,
      );
      const withRecord = ShareCardData(
        streak: 1,
        focusDays: 1,
        days: [
          ShareCardDay(used: null, focus: false),
          ShareCardDay(used: 0, focus: true),
        ],
        reference: 60,
        tasksDone: 0,
        level: 1,
      );

      expect(noRecords.hasRecords, isFalse);
      expect(withRecord.hasRecords, isTrue);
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
      expect(calls[0].method, 'getShareCard');
      expect(calls[0].arguments, {'period': 'daily'});
      expect(calls[1].method, 'getShareCard');
      expect(calls[1].arguments, {'period': 'weekly'});
      expect(calls[2].method, 'getShareCard');
      expect(calls[2].arguments, {'period': 'monthly'});

      expect(daily.usedMinutes, 25);
      expect(weekly.streak, 3);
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
      expect(invokedArgs, isA<Map<Object?, Object?>>());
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
          ShareChannelException('STORAGE', "Couldn't load share card."),
        ),
        "Couldn't load share card.",
      );
      expect(
        ShareChannel.mapError(
          PlatformException(code: 'INVALID_ARG', message: 'secret detail 1'),
        ),
        "Couldn't create the share image.",
      );
      expect(
        ShareChannel.mapError(
          PlatformException(code: 'SHARE_FAILED', message: 'secret detail 2'),
        ),
        "Couldn't open the share menu.",
      );
      expect(
        ShareChannel.mapError(
          PlatformException(code: 'STORAGE', message: 'secret detail 3'),
        ),
        "Couldn't load share card.",
      );
      expect(
        ShareChannel.mapError(
          PlatformException(code: 'UNKNOWN_CODE', message: 'secret detail 4'),
        ),
        'Something went wrong. Please try again.',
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

    List<Map<String, Object?>> activeMonthDays(int focusCount) =>
        List.generate(30, (i) {
          final isFocus = i < focusCount;
          return {
            'used': isFocus ? 20 : 70,
            'focus': isFocus,
          };
        });

    testWidgets('defaults to Weekly and switches between Daily and Monthly',
        (tester) async {
      final requestedPeriods = <String>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'getShareCard') {
          final args = call.arguments as Map<Object?, Object?>;
          final period = args['period'] as String;
          requestedPeriods.add(period);
          if (period == 'daily') {
            return {
              'streak': 4,
              'savedMinutes': 25,
              'usedMinutes': 35,
              'focusDays': 1,
              'days': [
                {'used': 35, 'focus': true},
              ],
              'reference': 60,
              'tasksDone': 3,
              'stepsDone': 1,
              'stepsTotal': 4,
              'level': 2,
            };
          }
          if (period == 'monthly') {
            return {
              'streak': 10,
              'savedMinutes': 180,
              'usedMinutes': null,
              'focusDays': 22,
              'days': activeMonthDays(22),
              'reference': 60,
              'tasksDone': 40,
              'stepsDone': 5,
              'stepsTotal': 8,
              'level': 6,
            };
          }
          return {
            'streak': 6,
            'savedMinutes': 45,
            'usedMinutes': null,
            'focusDays': 5,
            'days': activeWeekDays(),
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
      expect(find.text('Instagram lost. I won.'), findsOneWidget);

      await tester.tap(find.text('Daily'));
      await tester.pumpAndSettle();
      expect(requestedPeriods, ['weekly', 'daily']);
      expect(find.text('Yesterday I chose me.'), findsOneWidget);

      await tester.tap(find.text('Monthly'));
      await tester.pumpAndSettle();
      expect(requestedPeriods, ['weekly', 'daily', 'monthly']);
      expect(find.text('I reached the summit.'), findsOneWidget);
    });

    testWidgets('shows Daily saved hero and non-saved hero', (tester) async {
      var saved = true;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'getShareCard') {
          return {
            'streak': 3,
            'savedMinutes': saved ? 28 : null,
            'usedMinutes': 42,
            'focusDays': saved ? 1 : 0,
            'days': [
              {'used': 42, 'focus': saved},
            ],
            'reference': 60,
            'tasksDone': 2,
            'stepsDone': 1,
            'stepsTotal': 3,
            'level': 2,
          };
        }
        return null;
      });

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.theme,
          home: const ShareScreen(initialPeriod: SharePeriod.daily),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Yesterday I chose me.'), findsOneWidget);
      expect(find.text('28 min'), findsOneWidget);
      expect(find.text('won back yesterday'), findsOneWidget);
      expect(find.text('Can you match it?'), findsOneWidget);

      saved = false;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.theme,
          home: const ShareScreen(
            key: ValueKey('daily-non-saved'),
            initialPeriod: SharePeriod.daily,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Building my focus.'), findsOneWidget);
      expect(find.text('42 min'), findsOneWidget);
      expect(find.text('on Instagram yesterday'), findsOneWidget);
      expect(find.text('Can you match it?'), findsOneWidget);
    });

    testWidgets('shows Weekly saved hero and non-saved hero', (tester) async {
      var saved = true;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'getShareCard') {
          return {
            'streak': 6,
            'savedMinutes': saved ? 45 : null,
            'usedMinutes': null,
            'focusDays': 5,
            'days': activeWeekDays(),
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

      expect(find.text('Instagram lost. I won.'), findsOneWidget);
      expect(find.text('45 min'), findsOneWidget);
      expect(find.text('back in my life this week'), findsOneWidget);
      expect(find.text('Beat my streak. Try Feedlock'), findsOneWidget);
      expect(find.text('Share'), findsOneWidget);

      saved = false;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.theme,
          home: const ShareScreen(key: ValueKey('weekly-non-saved')),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Building my focus.'), findsOneWidget);
      expect(find.text('5 focus days'), findsOneWidget);
      expect(find.text('this week'), findsOneWidget);
      expect(find.text('Beat my streak. Try Feedlock'), findsOneWidget);
    });

    testWidgets('shows Monthly summit hero (>=20), climbing hero (<20), and stats row',
        (tester) async {
      var focusDays = 20;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'getShareCard') {
          return {
            'streak': 12,
            'savedMinutes': 120,
            'usedMinutes': null,
            'focusDays': focusDays,
            'days': activeMonthDays(focusDays),
            'reference': 60,
            'tasksDone': 33,
            'stepsDone': 4,
            'stepsTotal': 8,
            'level': 5,
          };
        }
        return null;
      });

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.theme,
          home: const ShareScreen(initialPeriod: SharePeriod.monthly),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('I reached the summit.'), findsOneWidget);
      expect(find.text('won back this month'), findsOneWidget);
      expect(find.text('Start your climb on Feedlock'), findsOneWidget);
      expect(find.text('20/30'), findsOneWidget);
      expect(find.text('Focus days'), findsOneWidget);
      expect(find.text('Tasks'), findsOneWidget);
      expect(find.text('33'), findsOneWidget);

      focusDays = 19;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.theme,
          home: const ShareScreen(
            key: ValueKey('monthly-climbing'),
            initialPeriod: SharePeriod.monthly,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('I am climbing.'), findsOneWidget);
      expect(find.text('won back this month'), findsOneWidget);
      expect(find.text('Start your climb on Feedlock'), findsOneWidget);
      expect(find.text('19/30'), findsOneWidget);
      expect(find.text('Focus days'), findsOneWidget);
      expect(find.text('Tasks'), findsOneWidget);
    });

    testWidgets('shows empty state and hides card and Share button when all days null',
        (tester) async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'getShareCard') {
          return {
            'streak': 0,
            'savedMinutes': null,
            'usedMinutes': null,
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

    testWidgets('hides project steps when stepsDone or stepsTotal is null',
        (tester) async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'getShareCard') {
          return {
            'streak': 3,
            'savedMinutes': null,
            'usedMinutes': null,
            'focusDays': 4,
            'days': activeWeekDays(),
            'reference': 60,
            'tasksDone': 8,
            'stepsDone': null,
            'stepsTotal': null,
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
      await tester.pumpAndSettle();

      expect(
        find.textContaining(RegExp('steps', caseSensitive: false)),
        findsNothing,
      );
      expect(find.textContaining('/'), findsNothing);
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
            'usedMinutes': null,
            'focusDays': 2,
            'days': activeWeekDays(),
            'reference': 60,
            'tasksDone': 4,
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

      expect(find.text('Building my focus.'), findsOneWidget);
      expect(find.text('2 focus days'), findsOneWidget);
    });
  });

  group('ShareCard', () {
    testWidgets(
        'renders Daily, Weekly, and Monthly without overflow and ignores text scale',
        (tester) async {
      final monthlyDays = List<ShareCardDay>.generate(
        30,
        (i) => ShareCardDay(
          used: i % 5 == 0 ? null : 20,
          focus: i % 5 != 0,
        ),
      );

      final cases = <(SharePeriod, ShareCardData)>[
        (
          SharePeriod.daily,
          const ShareCardData(
            streak: 14,
            savedMinutes: 35,
            usedMinutes: 25,
            focusDays: 1,
            days: [ShareCardDay(used: 25, focus: true)],
            reference: 60,
            tasksDone: 5,
            stepsDone: 2,
            stepsTotal: 4,
            level: 3,
          ),
        ),
        (
          SharePeriod.weekly,
          const ShareCardData(
            streak: 14,
            savedMinutes: 135,
            focusDays: 6,
            days: [
              ShareCardDay(used: 15, focus: true),
              ShareCardDay(used: 25, focus: true),
              ShareCardDay(used: 45, focus: true),
              ShareCardDay(used: 60, focus: false),
              ShareCardDay(used: 10, focus: true),
              ShareCardDay(used: null, focus: false),
              ShareCardDay(used: 20, focus: true),
            ],
            reference: 60,
            tasksDone: 28,
            stepsDone: 4,
            stepsTotal: 9,
            level: 5,
          ),
        ),
        (
          SharePeriod.monthly,
          ShareCardData(
            streak: 24,
            savedMinutes: 420,
            focusDays: 24,
            days: monthlyDays,
            reference: 60,
            tasksDone: 90,
            stepsDone: 8,
            stepsTotal: 10,
            level: 10,
          ),
        ),
      ];

      for (final (period, data) in cases) {
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.theme,
            home: MediaQuery(
              data: const MediaQueryData(textScaler: TextScaler.linear(1.5)),
              child: Scaffold(
                body: Center(
                  child: ShareCard(
                    period: period,
                    data: data,
                    dayInitials: const ['M', 'T', 'W', 'T', 'F', 'S', 'S'],
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull, reason: 'overflow for $period');

        final textFinder = find.descendant(
          of: find.byType(ShareCard),
          matching: find.byType(Text),
        );
        expect(textFinder, findsWidgets);
        final textElement = tester.element(textFinder.first);
        expect(MediaQuery.textScalerOf(textElement).scale(14), 14);
      }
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
