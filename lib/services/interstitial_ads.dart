import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/reminder.dart';

/// Shows a full-screen ad after every third reminder the person saves.
class InterstitialAds {
  static const _channel = MethodChannel('nudgilo/ads');
  static const _countKey = 'remindersSavedSinceAd';
  static const remindersPerAd = 3;

  /// Lets the reminder sheet close, or a permission prompt open, first.
  static const _settleTime = Duration(milliseconds: 600);

  bool get _supported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  Future<void> prepare() async {
    if (!_supported) return;
    try {
      await _channel.invokeMethod<void>('prepare', {'testAds': !kReleaseMode});
    } on MissingPluginException {
      return;
    } on PlatformException catch (error) {
      debugPrint('Ads unavailable: ${error.code}');
    }
  }

  Future<void> onRemindersSaved(int saved, List<Reminder> all) async {
    if (!_supported || saved == 0) return;
    try {
      final preferences = await SharedPreferences.getInstance();
      final count = (preferences.getInt(_countKey) ?? 0) + saved;
      await preferences.setInt(_countKey, count);
      if (count < remindersPerAd) return;
      // An ad must not cover a reminder that is about to ring.
      final now = DateTime.now();
      final soon = now.add(const Duration(minutes: 2));
      if (all.any(
        (reminder) =>
            !reminder.isTodo &&
            reminder.nudgeAt.isAfter(now) &&
            reminder.nudgeAt.isBefore(soon),
      )) {
        return;
      }
      await Future<void>.delayed(_settleTime);
      final shown = await _channel.invokeMethod<bool>('showInterstitial');
      // If no ad was ready, the next saved reminder tries again.
      if (shown == true) await preferences.setInt(_countKey, 0);
    } on MissingPluginException {
      return;
    } on PlatformException catch (error) {
      debugPrint('Ad not shown: ${error.code}');
    }
  }
}
