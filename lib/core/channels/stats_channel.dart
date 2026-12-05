import 'package:flutter/services.dart';
import '../../models/daily_stats.dart';

/// Wraps stats, pause-overlay, and accessibility-counting methods on the
/// `com.devpatel.feedlock/monitor` MethodChannel.
class StatsChannel {
  StatsChannel._();
  static final StatsChannel instance = StatsChannel._();

  static const MethodChannel _channel =
      MethodChannel('com.devpatel.feedlock/monitor');

  Future<List<DailyStats>> getDailyStats({int days = 7}) async {
    try {
      final result = await _channel.invokeMethod<List<dynamic>>(
        'getDailyStats',
        {'days': days},
      );
      if (result == null) return [];
      return result
          .whereType<Map<Object?, Object?>>()
          .map(DailyStats.fromMap)
          .toList();
    } on PlatformException catch (e) {
      throw StatsChannelException(
        _mapError('getDailyStats', e),
      );
    }
  }

  Future<bool> getPauseEnabled() async {
    try {
      final result = await _channel.invokeMethod<bool>('getPauseEnabled');
      return result ?? true;
    } on PlatformException catch (e) {
      throw StatsChannelException(_mapError('getPauseEnabled', e));
    }
  }

  Future<void> setPauseEnabled(bool enabled) async {
    try {
      await _channel.invokeMethod('setPauseEnabled', {'enabled': enabled});
    } on PlatformException catch (e) {
      throw StatsChannelException(_mapError('setPauseEnabled', e));
    }
  }

  Future<bool> isCountingEnabled() async {
    try {
      final result = await _channel.invokeMethod<bool>('isCountingEnabled');
      return result ?? false;
    } on PlatformException catch (e) {
      throw StatsChannelException(_mapError('isCountingEnabled', e));
    }
  }

  Future<void> openAccessibilitySettings() async {
    try {
      await _channel.invokeMethod('openAccessibilitySettings');
    } on PlatformException catch (e) {
      throw StatsChannelException(_mapError('openAccessibilitySettings', e));
    }
  }

  static String _mapError(String method, PlatformException e) {
    switch (e.code) {
      case 'INVALID_ARGS':
        return '$method invalid arguments: ${e.message ?? 'unknown'}';
      case 'INTERNAL':
        return '$method failed: ${e.message ?? 'internal error'}';
      default:
        return '$method failed: ${e.message ?? e.code}';
    }
  }
}

class StatsChannelException implements Exception {
  final String message;
  StatsChannelException(this.message);

  @override
  String toString() => 'StatsChannelException: $message';
}
