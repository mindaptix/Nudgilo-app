import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'account_session_store.dart';
import 'connected_apps_store.dart';
import 'device_reminder_alarms.dart';
import 'reminder_api.dart';
import 'voice_wake_service.dart';

/// Clears this phone after the server has deleted the account. Every step runs
/// even if an earlier one fails, because the account is already gone.
/// Returns false if something could not be cleared.
Future<bool> clearDeletedAccountData() async {
  var cleared = true;
  Future<void> attempt(String step, Future<void> Function() action) async {
    try {
      await action();
    } catch (error) {
      cleared = false;
      debugPrint('Account deletion could not $step: ${error.runtimeType}');
    }
  }

  final reminders = LocalReminderApi();
  try {
    await attempt('stop background voice', () async {
      final preferences = await SharedPreferences.getInstance();
      await preferences.setBool('backgroundVoiceEnabled', false);
      await VoiceWakeService.stop();
    });
    await attempt('cancel alarms', () async {
      final alarms = DeviceReminderAlarms();
      for (final reminder in await reminders.list()) {
        if (reminder.isTodo) continue;
        await attempt('cancel an alarm', () => alarms.cancel(reminder.id));
      }
    });
    await attempt('delete reminders', reminders.deleteAll);
    await attempt('disconnect apps', ConnectedAppsStore.instance.forgetAll);
    await attempt('clear the session', AccountSessionStore.clear);
  } finally {
    reminders.close();
  }
  return cleared;
}
