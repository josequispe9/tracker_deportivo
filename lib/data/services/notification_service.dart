import 'package:flutter/services.dart';

class NotificationService {
  static const _channel = MethodChannel('com.josequispe.tracker_deportivo/notification');

  static Future<void> updateStats({
    required String distance,
    required String duration,
    required String pace,
    bool isPaused = false,
  }) async {
    try {
      final icon = isPaused ? '⏸' : '⏺';
      await _channel.invokeMethod('updateNotification', {
        'title': '$icon  $distance km   •   $duration   •   $pace /km',
        'body': '',
      });
    } catch (e) {
      // Silently ignore errors
    }
  }

  static Future<void> cancel() async {
    try {
      await _channel.invokeMethod('cancelNotification');
    } catch (e) {
      // Silently ignore errors
    }
  }
}
