import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:feedlock/core/channels/share_channel.dart';
import 'package:feedlock/core/theme/app_theme.dart';
import 'package:feedlock/features/share/share_card.dart';
import 'package:feedlock/features/share/share_screen.dart';
import 'package:feedlock/features/usage/usage_screen.dart';
import 'package:feedlock/models/share_card.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('com.devpatel.feedlock/monitor');

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  group('ShareCardData.fromMap', () {
    test('parses a full map accurately', () {
      final data = ShareCardData.fromMap({
        'streak': 6,
        'savedMinutes': 45,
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
        'stepsDone': null,
        'stepsTotal': null,
        'days': [
          {'used': null, 'focus': false},
          'invalid-entry',
        ],
        'level': 0,
      });

      expect(data.streak, 0);
      expect(data.savedMinutes, isNull);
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
    test('getShareCard invokes method and parses result', () async {
      String? invokedMethod;
      Object? invokedArgs;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
        invokedMethod = call.method;
        invokedArgs = call.arguments;
        return {
          'streak': 3,
          'savedMinutes': 30,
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

      final card = await ShareChannel.instance.getShareCard();

      expect(invokedMethod, 'getShareCard');
      expect(invokedArgs, {'period': 'weekly'});
      expect(card.streak, 3);
      expect(card.savedMinutes, 30);
      expect(card.focusDays, 4);
      expect(card.days.length, 1);
      expect(card.levelName, 'Focused');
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

    test('shareImage invokes method with bytes arg and returns bool', () async {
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
    List<Map<String, Object?>> emptyDays() => List.generate(
          7,
          (_) => {'used': null, 'focus': false},
        );

    List<Map<String, Object?>> activeDays() => [
          {'used': 40, 'focus': true},
          {'used': 30, 'focus': true},
          {'used': 55, 'focus': false},
          {'used': 25, 'focus': true},
          {'used': null, 'focus': false},
          {'used': 20, 'focus': true},
          {'used': 15, 'focus': true},
        ];

    testWidgets('shows empty message and no Share button when no records exist',
        (tester) async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'getShareCard') {
          return {
            'streak': 0,
            'savedMinutes': null,
            'focusDays': 0,
            'days': emptyDays(),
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
      expect(find.text('Share'), findsNothing);
    });

    testWidgets('shows saved hero card details and Share button',
        (tester) async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'getShareCard') {
          return {
            'streak': 6,
            'savedMinutes': 45,
            'focusDays': 5,
            'days': activeDays(),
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
      expect(find.textContaining('45'), findsOneWidget);
      expect(find.text('back in my life this week'), findsOneWidget);
      expect(find.textContaining('6 days'), findsOneWidget);
      expect(find.textContaining('Builder'), findsOneWidget);
      expect(find.textContaining('12'), findsOneWidget);
      expect(find.textContaining('3/7'), findsOneWidget);
      expect(find.text('Beat my streak. Try Feedlock'), findsOneWidget);
      expect(find.text('Share'), findsOneWidget);
    });

    testWidgets('shows focus days hero and hides steps when null',
        (tester) async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'getShareCard') {
          return {
            'streak': 3,
            'savedMinutes': null,
            'focusDays': 4,
            'days': activeDays(),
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

      expect(find.text('Building my focus.'), findsOneWidget);
      expect(find.text('4 focus days'), findsOneWidget);
      expect(find.text('this week'), findsOneWidget);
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
            'focusDays': 2,
            'days': activeDays(),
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
    testWidgets('renders without overflow and ignores system text scale',
        (tester) async {
      const data = ShareCardData(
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
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.theme,
          home: const MediaQuery(
            data: MediaQueryData(textScaler: TextScaler.linear(1.5)),
            child: Scaffold(
              body: Center(
                child: ShareCard(
                  period: SharePeriod.weekly,
                  data: data,
                  dayInitials: ['M', 'T', 'W', 'T', 'F', 'S', 'S'],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);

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

      expect(find.widgetWithText(OutlinedButton, 'Share progress'), findsOneWidget);
    });
  });
}
