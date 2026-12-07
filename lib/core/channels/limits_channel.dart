import 'package:flutter/services.dart';
import '../../models/insights.dart';
import '../../models/limit_settings.dart';

/// Wraps scroll-limit settings and insights methods on the
/// `com.devpatel.feedlock/monitor` MethodChannel.
class LimitsChannel {
  LimitsChannel._();
  static final LimitsChannel instance = LimitsChannel._();

  static const MethodChannel _channel =
      MethodChannel('com.devpatel.feedlock/monitor');

  Future<LimitSettings> getLimitSettings() async {
    try {
      final result =
          await _channel.invokeMethod<Map<Object?, Object?>>('getLimitSettings');
      if (result == null) {
        throw LimitsChannelException('getLimitSettings failed: null response');
      }
      return LimitSettings.fromMap(result);
    } on PlatformException catch (e) {
      throw LimitsChannelException(_mapError('getLimitSettings', e));
    }
  }

  Future<void> setLimitSettings(LimitSettings settings) async {
    try {
      await _channel.invokeMethod('setLimitSettings', settings.toMap());
    } on PlatformException catch (e) {
      throw LimitsChannelException(_mapError('setLimitSettings', e));
    }
  }

  Future<InsightsData> getInsights() async {
    try {
      final result =
          await _channel.invokeMethod<Map<Object?, Object?>>('getInsights');
      if (result == null) {
        throw LimitsChannelException('getInsights failed: null response');
      }
      return InsightsData.fromMap(result);
    } on PlatformException catch (e) {
      throw LimitsChannelException(_mapError('getInsights', e));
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

class LimitsChannelException implements Exception {
  final String message;
  LimitsChannelException(this.message);

  @override
  String toString() => 'LimitsChannelException: $message';
}
