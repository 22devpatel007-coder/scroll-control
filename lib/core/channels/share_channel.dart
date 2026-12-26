import 'package:flutter/services.dart';
import '../../models/share_data.dart';

class ShareChannelException implements Exception {
  final String code;
  final String message;

  ShareChannelException(this.code, this.message);

  @override
  String toString() => 'ShareChannelException($code): $message';
}

class ShareChannel {
  ShareChannel._();
  static final ShareChannel instance = ShareChannel._();

  static const MethodChannel _channel =
      MethodChannel('com.devpatel.feedlock/monitor');

  Future<ShareCardData> getShareCard({
    SharePeriod period = SharePeriod.weekly,
  }) async {
    final result = await _channel.invokeMethod<Map<Object?, Object?>>(
      'getShareCard',
      {'period': period.wireValue},
    );
    if (result == null) {
      throw ShareChannelException('STORAGE', "Couldn't load share card.");
    }
    return ShareCardData.fromMap(result);
  }

  Future<bool> shareImage(Uint8List bytes) async {
    final result = await _channel.invokeMethod<bool>(
      'shareImage',
      {'bytes': bytes},
    );
    if (result == null) {
      throw ShareChannelException('SHARE_FAILED', "Couldn't share image.");
    }
    return result;
  }

  static String mapError(dynamic error) {
    if (error is ShareChannelException) {
      return error.message;
    }
    if (error is PlatformException) {
      switch (error.code) {
        case 'INVALID_ARG':
          return "Couldn't create the share image.";
        case 'SHARE_FAILED':
          return "Couldn't open the share menu.";
        case 'STORAGE':
          return "Couldn't load share card.";
      }
    }
    return 'Something went wrong. Please try again.';
  }
}
