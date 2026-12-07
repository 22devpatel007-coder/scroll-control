import 'package:flutter/services.dart';
import '../../models/dashboard_state.dart';

/// Wraps the `com.devpatel.feedlock/monitor` MethodChannel.
/// Mirrors the exact case names implemented in MethodChannelHandler.kt.
class MonitorChannel {
  MonitorChannel._();
  static final MonitorChannel instance = MonitorChannel._();

  static const MethodChannel _channel =
      MethodChannel('com.devpatel.feedlock/monitor');

  Future<void> startMonitoring() async {
    try {
      await _channel.invokeMethod('startMonitoring');
    } on PlatformException catch (e) {
      throw MonitorChannelException('startMonitoring failed: ${e.message}');
    }
  }

  Future<void> stopMonitoring() async {
    try {
      await _channel.invokeMethod('stopMonitoring');
    } on PlatformException catch (e) {
      throw MonitorChannelException('stopMonitoring failed: ${e.message}');
    }
  }

  Future<DashboardState> getDashboardState() async {
    try {
      final result = await _channel.invokeMethod('getDashboardState');
      if (result is Map) {
        return DashboardState.fromMap(result);
      }
      throw MonitorChannelException(
        'getDashboardState failed: invalid or null response',
      );
    } on PlatformException catch (e) {
      throw MonitorChannelException('getDashboardState failed: ${e.message}');
    }
  }
}

class MonitorChannelException implements Exception {
  final String message;
  MonitorChannelException(this.message);

  @override
  String toString() => 'MonitorChannelException: $message';
}