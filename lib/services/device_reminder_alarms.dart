import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../models/reminder.dart';

enum DeviceAlarmResult { scheduled, limited, unavailable }

class DeviceReminderAlarms {
  static const _channel = MethodChannel('nudgilo/alarms');

  bool get supported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  Future<DeviceAlarmResult> schedule(
    Reminder reminder, {
    required bool requestPermissions,
    Uint8List? audio,
  }) async {
    if (!supported || !reminder.nudgeAt.isAfter(DateTime.now())) {
      return DeviceAlarmResult.unavailable;
    }

    try {
      final result = await _channel.invokeMethod<bool>('schedule', {
        'id': reminder.id,
        'atMillis': reminder.nudgeAt.millisecondsSinceEpoch,
        'title': reminder.title,
        'spokenText': reminder.announcement,
        'audio': ?audio,
        'voice': reminder.alertStyle == AlertStyle.voiceAlarm,
        'requestPermissions': requestPermissions,
      });
      return result == true
          ? DeviceAlarmResult.scheduled
          : DeviceAlarmResult.limited;
    } on MissingPluginException {
      return DeviceAlarmResult.unavailable;
    } on PlatformException catch (error) {
      debugPrint('Device alarm scheduling failed: ${error.code}');
      return DeviceAlarmResult.unavailable;
    }
  }

  Future<void> cancel(String id) async {
    if (!supported) return;
    try {
      await _channel.invokeMethod<void>('cancel', {'id': id});
    } on MissingPluginException {
      return;
    } on PlatformException catch (error) {
      debugPrint('Device alarm cancellation failed: ${error.code}');
      rethrow;
    }
  }
}
