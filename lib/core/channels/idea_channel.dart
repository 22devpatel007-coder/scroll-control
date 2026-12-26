import 'package:flutter/services.dart';
import '../../models/idea_settings.dart';

class IdeaChannelException implements Exception {
  final String code;
  final String message;

  IdeaChannelException(this.code, this.message);

  @override
  String toString() => 'IdeaChannelException($code): $message';
}

class IdeaChannel {
  IdeaChannel._();
  static final IdeaChannel instance = IdeaChannel._();

  static const MethodChannel _channel =
      MethodChannel('com.devpatel.feedlock/monitor');

  Future<IdeaSettings> getIdeaSettings() async {
    final result =
        await _channel.invokeMethod<Map<dynamic, dynamic>>('getIdeaSettings');
    if (result == null) {
      throw IdeaChannelException('STORAGE', "Couldn't read idea settings.");
    }
    return IdeaSettings.fromMap(result);
  }

  Future<IdeaSettings> saveIdeaSettings({
    required bool captureEnabled,
    required bool remindersEnabled,
    required List<int> times,
  }) async {
    final result = await _channel.invokeMethod<Map<dynamic, dynamic>>(
      'saveIdeaSettings',
      {
        'captureEnabled': captureEnabled,
        'remindersEnabled': remindersEnabled,
        'times': times,
      },
    );
    if (result == null) {
      throw IdeaChannelException('STORAGE', "Couldn't save idea settings.");
    }
    return IdeaSettings.fromMap(result);
  }

  Future<bool> sendTestIdeaNotification() async {
    final result = await _channel.invokeMethod<bool>('sendTestIdeaNotification');
    if (result == null) {
      throw IdeaChannelException(
        'STORAGE',
        "Couldn't send test notification.",
      );
    }
    return result;
  }

  Future<String?> consumeLaunchIdea() async {
    return _channel.invokeMethod<String>('consumeLaunchIdea');
  }

  static String mapError(dynamic error) {
    if (error is IdeaChannelException) {
      return error.message;
    }
    if (error is PlatformException) {
      switch (error.code) {
        case 'INVALID_ARG':
          return 'Please check your reminder times and try again.';
        case 'STORAGE':
          return "Couldn't save or read idea settings.";
        default:
          return 'Something went wrong. Please try again.';
      }
    }
    return 'Something went wrong. Please try again.';
  }
}
