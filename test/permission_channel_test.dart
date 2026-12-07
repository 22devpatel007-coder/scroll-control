import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:feedlock/core/channels/permission_channel.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('com.devpatel.feedlock/monitor');

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test('isNotificationEnabled returns native boolean and defaults false on error',
      () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'isNotificationEnabled') return true;
      return null;
    });

    expect(await PermissionChannel.isNotificationEnabled(), isTrue);

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      throw PlatformException(code: 'INTERNAL');
    });

    expect(await PermissionChannel.isNotificationEnabled(), isFalse);
  });

  test('openNotificationSettings invokes openNotificationSettings method',
      () async {
    var invoked = false;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'openNotificationSettings') {
        invoked = true;
      }
      return null;
    });

    await PermissionChannel.openNotificationSettings();
    expect(invoked, isTrue);
  });
}
