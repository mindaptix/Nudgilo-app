import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nudgilo/models/reminder.dart';
import 'package:nudgilo/services/interstitial_ads.dart';
import 'package:nudgilo/theme/nudgilo_tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

Reminder _reminderIn(Duration delay) => Reminder(
  id: 'r',
  title: 'Call home',
  category: ReminderCategory.personal,
  eventAt: DateTime.now().add(delay),
  leadMinutes: 0,
  alertStyle: AlertStyle.notification,
  source: ReminderSource.manual,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('nudgilo/ads');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final calls = <MethodCall>[];
  var adReady = true;
  final later = [_reminderIn(const Duration(hours: 2))];

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    calls.clear();
    adReady = true;
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return call.method == 'showInterstitial' ? adReady : null;
    });
  });

  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    messenger.setMockMethodCallHandler(channel, null);
  });

  test('shows an ad on every third saved reminder', () async {
    final ads = InterstitialAds();
    final shownAfter = <int>[];
    for (var i = 1; i <= 7; i++) {
      final before = calls.length;
      await ads.onRemindersSaved(1, later);
      if (calls.length > before) shownAfter.add(i);
    }
    expect(shownAfter, [3, 6]);
  });

  test('tries again on the next save when no ad was ready', () async {
    final ads = InterstitialAds();
    adReady = false;
    await ads.onRemindersSaved(3, later);
    adReady = true;
    await ads.onRemindersSaved(1, later);
    expect(calls, hasLength(2));
    await ads.onRemindersSaved(1, later);
    expect(calls, hasLength(2));
  });

  test('stays away when a reminder is about to ring', () async {
    await InterstitialAds().onRemindersSaved(3, [
      _reminderIn(const Duration(minutes: 1)),
    ]);
    expect(calls, isEmpty);
  });

  test('uses test ads outside release builds', () async {
    await InterstitialAds().prepare();
    expect(calls.single.arguments, {'testAds': true});
  });

  test('shows an ad on iOS too', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    await InterstitialAds().onRemindersSaved(3, later);
    expect(calls.single.method, 'showInterstitial');
  });

  test('does nothing on unsupported platforms', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    final ads = InterstitialAds();
    await ads.prepare();
    await ads.onRemindersSaved(3, later);
    expect(calls, isEmpty);
  });
}
