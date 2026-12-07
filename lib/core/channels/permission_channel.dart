import 'package:flutter/services.dart';

/// Permission type identifiers — must match PermissionManager.kt constants.
class PermissionType {
  PermissionType._();

  static const String usageAccess = 'usage_access';
  static const String overlay = 'overlay';
  static const String batteryOptimization = 'battery_optimization';
  static const String notifications = 'notifications';
  static const String exactAlarm = 'exact_alarm';

  static const List<String> required = [
    usageAccess,
    overlay,
    batteryOptimization,
    notifications,
  ];

  static const List<String> all = [
    usageAccess,
    overlay,
    batteryOptimization,
    notifications,
    exactAlarm,
  ];
}

/// Thin wrapper around the native permission channel. No business logic here —
/// just typed calls so the UI layer never touches MethodChannel directly.
class PermissionChannel {
  PermissionChannel._();

  static const MethodChannel _channel = MethodChannel('com.devpatel.feedlock/monitor');

  static Future<bool> isGranted(String type) async {
    try {
      final result = await _channel.invokeMethod<bool>('checkPermission', {'type': type});
      return result ?? false;
    } on PlatformException {
      return false;
    }
  }

  static Future<bool> allGranted() async {
    try {
      final result = await _channel.invokeMethod<bool>('checkAllPermissions');
      return result ?? false;
    } on PlatformException {
      return false;
    }
  }

  static Future<void> request(String type) async {
    try {
      await _channel.invokeMethod('requestPermission', {'type': type});
    } on PlatformException {
      // Settings screen failed to open — UI should let the user retry via the same button.
    }
  }

  static Future<bool> isNotificationEnabled() async {
    try {
      final result = await _channel.invokeMethod<bool>('isNotificationEnabled');
      return result ?? false;
    } on PlatformException {
      return false;
    }
  }

  static Future<void> openNotificationSettings() async {
    try {
      await _channel.invokeMethod('openNotificationSettings');
    } on PlatformException {
      // Settings screen failed to open — UI should let the user retry.
    }
  }
}
