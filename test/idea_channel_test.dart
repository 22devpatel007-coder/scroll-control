import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:feedlock/core/channels/idea_channel.dart';
import 'package:feedlock/models/idea_settings.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('com.devpatel.feedlock/monitor');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  tearDown(() {
    messenger.setMockMethodCallHandler(channel, null);
  });

  group('IdeaSettings.fromMap', () {
    test('parses a full map with num conversions', () {
      final settings = IdeaSettings.fromMap(<String, dynamic>{
        'captureEnabled': true,
        'remindersEnabled': true,
        'times': [480, 720.0, 1080],
        'notificationsAllowed': false,
        'nextReminderAt': 1700000000000.0,
      });

      expect(settings.captureEnabled, isTrue);
      expect(settings.remindersEnabled, isTrue);
      expect(settings.times, [480, 720, 1080]);
      expect(settings.notificationsAllowed, isFalse);
      expect(settings.nextReminderAt, 1700000000000);
    });

    test('handles missing and null optional fields defensively', () {
      final settings = IdeaSettings.fromMap(<String, dynamic>{});

      expect(settings.captureEnabled, isFalse);
      expect(settings.remindersEnabled, isFalse);
      expect(settings.times, [600, 840, 1200]);
      expect(settings.notificationsAllowed, isTrue);
      expect(settings.nextReminderAt, isNull);
    });

    test('falls back to default times when times is empty or invalid', () {
      expect(
        IdeaSettings.fromMap(<String, dynamic>{'times': <dynamic>[]}).times,
        [600, 840, 1200],
      );
      expect(
        IdeaSettings.fromMap(<String, dynamic>{'times': 'bad'}).times,
        [600, 840, 1200],
      );
      expect(
        IdeaSettings.fromMap(<String, dynamic>{
          'times': ['bad', null],
        }).times,
        [600, 840, 1200],
      );
      expect(
        IdeaSettings.fromMap(<String, dynamic>{
          'captureEnabled': 'yes',
          'remindersEnabled': 1,
          'notificationsAllowed': 'no',
          'nextReminderAt': 'later',
        }).notificationsAllowed,
        isTrue,
      );
    });
  });

  group('getIdeaSettings', () {
    test('invokes getIdeaSettings with no args and parses response', () async {
      MethodCall? recorded;
      messenger.setMockMethodCallHandler(channel, (call) async {
        recorded = call;
        return <String, dynamic>{
          'captureEnabled': true,
          'remindersEnabled': false,
          'times': [600, 840, 1200],
          'notificationsAllowed': true,
          'nextReminderAt': null,
        };
      });

      final settings = await IdeaChannel.instance.getIdeaSettings();

      expect(recorded?.method, 'getIdeaSettings');
      expect(recorded?.arguments, isNull);
      expect(settings.captureEnabled, isTrue);
      expect(settings.remindersEnabled, isFalse);
      expect(settings.times, [600, 840, 1200]);
      expect(settings.notificationsAllowed, isTrue);
      expect(settings.nextReminderAt, isNull);
    });

    test('throws IdeaChannelException(STORAGE) on null response', () async {
      messenger.setMockMethodCallHandler(channel, (call) async => null);

      await expectLater(
        () => IdeaChannel.instance.getIdeaSettings(),
        throwsA(
          isA<IdeaChannelException>().having((e) => e.code, 'code', 'STORAGE'),
        ),
      );
    });
  });

  group('saveIdeaSettings', () {
    test('sends expected args and parses updated settings', () async {
      MethodCall? recorded;
      messenger.setMockMethodCallHandler(channel, (call) async {
        recorded = call;
        return <String, dynamic>{
          'captureEnabled': true,
          'remindersEnabled': true,
          'times': [540, 900],
          'notificationsAllowed': true,
          'nextReminderAt': 1700001234000,
        };
      });

      final saved = await IdeaChannel.instance.saveIdeaSettings(
        captureEnabled: true,
        remindersEnabled: true,
        times: const [540, 900],
      );

      expect(recorded?.method, 'saveIdeaSettings');
      expect(recorded?.arguments, {
        'captureEnabled': true,
        'remindersEnabled': true,
        'times': [540, 900],
      });
      expect(saved.captureEnabled, isTrue);
      expect(saved.remindersEnabled, isTrue);
      expect(saved.times, [540, 900]);
      expect(saved.notificationsAllowed, isTrue);
      expect(saved.nextReminderAt, 1700001234000);
    });

    test('throws IdeaChannelException(STORAGE) on null response', () async {
      messenger.setMockMethodCallHandler(channel, (call) async => null);

      await expectLater(
        () => IdeaChannel.instance.saveIdeaSettings(
          captureEnabled: false,
          remindersEnabled: false,
          times: const [600],
        ),
        throwsA(
          isA<IdeaChannelException>().having((e) => e.code, 'code', 'STORAGE'),
        ),
      );
    });
  });

  group('sendTestIdeaNotification', () {
    test('invokes sendTestIdeaNotification and returns bool', () async {
      MethodCall? recorded;
      messenger.setMockMethodCallHandler(channel, (call) async {
        recorded = call;
        return true;
      });

      final sent = await IdeaChannel.instance.sendTestIdeaNotification();

      expect(recorded?.method, 'sendTestIdeaNotification');
      expect(recorded?.arguments, isNull);
      expect(sent, isTrue);
    });

    test('throws IdeaChannelException(STORAGE) on null response', () async {
      messenger.setMockMethodCallHandler(channel, (call) async => null);

      await expectLater(
        () => IdeaChannel.instance.sendTestIdeaNotification(),
        throwsA(
          isA<IdeaChannelException>().having((e) => e.code, 'code', 'STORAGE'),
        ),
      );
    });
  });

  group('consumeLaunchIdea', () {
    test('invokes consumeLaunchIdea and returns id or null', () async {
      final calls = <MethodCall>[];
      var callCount = 0;
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        callCount++;
        return callCount == 1 ? 'idea-123' : null;
      });

      expect(await IdeaChannel.instance.consumeLaunchIdea(), 'idea-123');
      expect(await IdeaChannel.instance.consumeLaunchIdea(), isNull);

      expect(calls.length, 2);
      expect(calls[0].method, 'consumeLaunchIdea');
      expect(calls[0].arguments, isNull);
      expect(calls[1].method, 'consumeLaunchIdea');
      expect(calls[1].arguments, isNull);
    });
  });

  group('mapError', () {
    test('maps known codes and hides raw exception text', () {
      const secret = 'RAW_INTERNAL_DETAIL_456';

      expect(
        IdeaChannel.mapError(
          IdeaChannelException('STORAGE', "Couldn't read idea settings."),
        ),
        "Couldn't read idea settings.",
      );
      expect(
        IdeaChannel.mapError(
          PlatformException(code: 'INVALID_ARG', message: secret),
        ),
        'Please check your reminder times and try again.',
      );
      expect(
        IdeaChannel.mapError(
          PlatformException(code: 'STORAGE', message: secret),
        ),
        "Couldn't save or read idea settings.",
      );
      expect(
        IdeaChannel.mapError(
          PlatformException(code: 'UNKNOWN_CODE', message: secret),
        ),
        'Something went wrong. Please try again.',
      );
      expect(
        IdeaChannel.mapError(Exception(secret)),
        'Something went wrong. Please try again.',
      );
    });
  });
}
