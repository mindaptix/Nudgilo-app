import 'package:flutter_test/flutter_test.dart';
import 'package:nudgilo/models/reminder.dart';
import 'package:nudgilo/services/foreground_reminder_alerts.dart';
import 'package:nudgilo/theme/nudgilo_tokens.dart';

void main() {
  testWidgets(
    'announces each due time once while active and skips completed reminders',
    (tester) async {
      var now = DateTime.utc(2030);
      final called = <String>[];
      final alerts = ForegroundReminderAlerts(
        (reminder) async => called.add(reminder.id),
        clock: () => now,
      );
      addTearDown(alerts.dispose);
      final reminder = Reminder(
        id: 'voice',
        title: 'Call Mom',
        category: ReminderCategory.personal,
        eventAt: now.add(const Duration(minutes: 1)),
        leadMinutes: 0,
      );
      final done = Reminder(
        id: 'done',
        title: 'Done',
        category: ReminderCategory.personal,
        eventAt: reminder.eventAt,
        leadMinutes: 0,
        status: ReminderStatus.done,
      );
      alerts.update([reminder, done]);
      now = now.add(const Duration(seconds: 59));
      await tester.pump(const Duration(seconds: 59));
      expect(called, isEmpty);
      alerts.setActive(false);
      now = now.add(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      expect(called, isEmpty);
      alerts.setActive(true);
      await tester.pump(Duration.zero);
      expect(called, ['voice']);
      alerts.update([reminder, done]);
      await tester.pump(Duration.zero);
      expect(called, ['voice']);

      reminder.snoozedUntil = now.add(const Duration(minutes: 1));
      reminder.status = ReminderStatus.snoozed;
      alerts.update([reminder, done]);
      now = now.add(const Duration(minutes: 1));
      await tester.pump(const Duration(minutes: 1));
      expect(called, ['voice', 'voice']);
      alerts.dispose();
    },
  );
}
