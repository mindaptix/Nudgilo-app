import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/intl.dart';
import 'package:nudgilo/models/reminder.dart';
import 'package:nudgilo/screens/create_reminder_sheet.dart';
import 'package:nudgilo/services/device_reminder_alarms.dart';
import 'package:nudgilo/services/reminder_api.dart';
import 'package:nudgilo/theme/nudgilo_tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const timezoneChannel = MethodChannel('flutter_timezone');
  const alarmsChannel = MethodChannel('nudgilo/alarms');

  setUp(() {
    SharedPreferences.setMockInitialValues({'installation_id': 'sched-test'});
    messenger.setMockMethodCallHandler(timezoneChannel, (call) async {
      if (call.method == 'getLocalTimezone') return 'Asia/Kolkata';
      return null;
    });
  });

  tearDown(() {
    messenger.setMockMethodCallHandler(timezoneChannel, null);
    messenger.setMockMethodCallHandler(alarmsChannel, null);
  });

  group('ReminderSchedule recurrence logic', () {
    test('weekdays skips Saturday and Sunday', () {
      // 2030-01-04 is a Friday.
      final friday = DateTime(2030, 1, 4, 9, 0);
      final reminder = Reminder(
        id: 'w1',
        title: 'Standup',
        category: ReminderCategory.meeting,
        eventAt: friday,
        leadMinutes: 10,
        schedule: ReminderSchedule.weekdays,
      );

      final next = reminder.nextScheduledEvent(now: friday);
      expect(next, DateTime(2030, 1, 7, 9, 0)); // Monday
      expect(next!.weekday, DateTime.monday);
    });

    test('weekdays snaps a Saturday start date to Monday', () {
      // 2030-01-05 is a Saturday.
      final saturday = DateTime(2030, 1, 5, 8, 30);
      final reminder = Reminder(
        id: 'w2',
        title: 'Work check-in',
        category: ReminderCategory.meeting,
        eventAt: saturday,
        leadMinutes: 0,
        schedule: ReminderSchedule.weekdays,
      );

      final aligned = reminder.alignEventToSchedule(
        now: DateTime(2030, 1, 5, 7, 0),
      );
      expect(aligned, DateTime(2030, 1, 7, 8, 30)); // Monday
    });

    test('weekends only matches Saturday and Sunday', () {
      // 2030-01-02 is a Wednesday.
      final wednesday = DateTime(2030, 1, 2, 10, 0);
      final reminder = Reminder(
        id: 'we1',
        title: 'Water plants',
        category: ReminderCategory.personal,
        eventAt: wednesday,
        leadMinutes: 0,
        schedule: ReminderSchedule.weekends,
      );

      final aligned = reminder.alignEventToSchedule(
        now: DateTime(2030, 1, 2, 9, 0),
      );
      expect(aligned, DateTime(2030, 1, 5, 10, 0)); // Saturday

      final nextAfterSat = Reminder(
        id: 'we1',
        title: 'Water plants',
        category: ReminderCategory.personal,
        eventAt: aligned,
        leadMinutes: 0,
        schedule: ReminderSchedule.weekends,
      ).nextScheduledEvent(now: aligned);
      expect(nextAfterSat, DateTime(2030, 1, 6, 10, 0)); // Sunday

      final nextAfterSun = Reminder(
        id: 'we1',
        title: 'Water plants',
        category: ReminderCategory.personal,
        eventAt: nextAfterSat!,
        leadMinutes: 0,
        schedule: ReminderSchedule.weekends,
      ).nextScheduledEvent(now: nextAfterSat);
      expect(nextAfterSun, DateTime(2030, 1, 12, 10, 0)); // Next Saturday
    });

    test('allDays advances every calendar day', () {
      final monday = DateTime(2030, 1, 7, 7, 15);
      final reminder = Reminder(
        id: 'ad1',
        title: 'Vitamins',
        category: ReminderCategory.personal,
        eventAt: monday,
        leadMinutes: 0,
        schedule: ReminderSchedule.allDays,
      );

      final next = reminder.nextScheduledEvent(now: monday);
      expect(next, DateTime(2030, 1, 8, 7, 15));
    });

    test('fromJsonValue parses values safely with once fallback', () {
      expect(
        ReminderSchedule.fromJsonValue('weekdays'),
        ReminderSchedule.weekdays,
      );
      expect(
        ReminderSchedule.fromJsonValue('weekends'),
        ReminderSchedule.weekends,
      );
      expect(
        ReminderSchedule.fromJsonValue('allDays'),
        ReminderSchedule.allDays,
      );
      expect(
        ReminderSchedule.fromJsonValue('all_days'),
        ReminderSchedule.allDays,
      );
      expect(ReminderSchedule.fromJsonValue(null), ReminderSchedule.once);
      expect(ReminderSchedule.fromJsonValue('invalid'), ReminderSchedule.once);
    });
  });

  group('Persistence and API payloads', () {
    test('LocalReminderApi persists schedule, edits, and rolls repeating done', () async {
      final api = LocalReminderApi();
      addTearDown(api.close);

      final created = await api.saveManual(
        Reminder(
          id: 'draft',
          title: 'Daily standup',
          category: ReminderCategory.meeting,
          eventAt: DateTime(2030, 1, 4, 9, 0), // Friday
          leadMinutes: 10,
          schedule: ReminderSchedule.weekdays,
          source: ReminderSource.manual,
        ),
      );
      expect(created.schedule, ReminderSchedule.weekdays);
      expect(created.eventAt, DateTime(2030, 1, 4, 9, 0));

      // Edit to Weekends
      created.schedule = ReminderSchedule.weekends;
      created.title = 'Weekend brunch';
      final updated = await api.updateReminder(created);
      expect(updated.title, 'Weekend brunch');
      expect(updated.schedule, ReminderSchedule.weekends);
      // Friday 2030-01-04 snapped to Saturday 2030-01-05
      expect(updated.eventAt, DateTime(2030, 1, 5, 9, 0));

      // Marking done on a repeating reminder advances to next matching day
      final rolled = await api.changeStatus(updated, ReminderStatus.done);
      expect(rolled.status, ReminderStatus.upcoming);
      expect(rolled.eventAt, DateTime(2030, 1, 6, 9, 0)); // Sunday
    });

    test('ReminderApi sends schedule and daysOfWeek on create and update', () async {
      final requests = <Map<String, dynamic>>[];
      final api = ReminderApi(
        client: MockClient((request) async {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          requests.add({'method': request.method, 'path': request.url.path, 'body': body});
          final reminderJson = {
            'id': 'rem-1',
            'title': body['title'],
            'category': body['category'],
            'eventAt': '2030-01-07T09:00:00.000Z',
            'leadMinutes': body['leadMinutes'],
            'alertStyle': body['alertStyle'],
            'schedule': body['schedule'],
            'source': 'manual',
            'status': 'upcoming',
            'items': const [],
          };
          if (request.method == 'POST') {
            return http.Response(jsonEncode({'reminders': [reminderJson]}), 201);
          }
          return http.Response(jsonEncode(reminderJson), 200);
        }),
      );
      addTearDown(api.close);

      final saved = await api.saveManual(
        Reminder(
          id: 'draft',
          title: 'Team sync',
          category: ReminderCategory.meeting,
          eventAt: DateTime(2030, 1, 7, 9, 0),
          leadMinutes: 5,
          schedule: ReminderSchedule.weekdays,
          source: ReminderSource.manual,
        ),
      );
      expect(saved.schedule, ReminderSchedule.weekdays);
      expect(requests.first['body']['schedule'], 'weekdays');
      expect(requests.first['body']['daysOfWeek'], [1, 2, 3, 4, 5]);

      saved.schedule = ReminderSchedule.allDays;
      await api.updateReminder(saved);
      expect(requests.last['method'], 'PATCH');
      expect(requests.last['body']['schedule'], 'allDays');
      expect(requests.last['body']['daysOfWeek'], [1, 2, 3, 4, 5, 6, 7]);
    });
  });

  group('DeviceReminderAlarms channel arguments', () {
    test('passes schedule, daysOfWeek, and nudgeHour/nudgeMinute to native channel', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);

      Map<Object?, Object?>? capturedArgs;
      messenger.setMockMethodCallHandler(alarmsChannel, (call) async {
        if (call.method == 'schedule') {
          capturedArgs = call.arguments as Map<Object?, Object?>;
          return true;
        }
        return null;
      });

      final alarms = DeviceReminderAlarms();
      final futureDate = DateTime.now().add(const Duration(days: 2));
      final reminder = Reminder(
        id: 'alarm-1',
        title: 'Morning meds',
        category: ReminderCategory.personal,
        eventAt: DateTime(futureDate.year, futureDate.month, futureDate.day, 8, 15),
        leadMinutes: 15,
        schedule: ReminderSchedule.weekdays,
      );

      final result = await alarms.schedule(reminder, requestPermissions: false);
      expect(result, DeviceAlarmResult.scheduled);
      expect(capturedArgs?['schedule'], 'weekdays');
      expect(capturedArgs?['daysOfWeek'], [1, 2, 3, 4, 5]);
      expect(capturedArgs?['nudgeHour'], 8);
      expect(capturedArgs?['nudgeMinute'], 0);
      expect(capturedArgs?['leadMinutes'], 15);
    });
  });

  group('CreateReminderSheet UI & Edit Flow', () {
    testWidgets('repeat chips show the next matching start date', (
      tester,
    ) async {
      final event = DateTime.now().add(const Duration(days: 30));
      final reminder = Reminder(
        id: 'repeat-preview',
        title: 'Pack backpack',
        category: ReminderCategory.personal,
        eventAt: event,
        leadMinutes: 0,
      );
      await tester.pumpWidget(
        MaterialApp(
          home: CreateReminderSheet(
            existingReminder: reminder,
            onCreated: (value) async => value,
          ),
        ),
      );
      for (final schedule in [
        ReminderSchedule.weekdays,
        ReminderSchedule.weekends,
      ]) {
        final chip = find.text(schedule.label);
        await tester.ensureVisible(chip);
        await tester.tap(chip);
        await tester.pumpAndSettle();
        final now = DateTime.now();
        final expected = Reminder(
          id: reminder.id,
          title: reminder.title,
          category: reminder.category,
          eventAt: DateTime(
            now.year,
            now.month,
            now.day,
            event.hour,
            event.minute,
          ),
          leadMinutes: 0,
          schedule: schedule,
        ).alignEventToSchedule(now: now);
        expect(
          find.textContaining(
            'Starts ${DateFormat('EEE, MMM d').format(expected)}',
          ),
          findsOneWidget,
        );
      }
    });

    testWidgets('shows schedule options, validates empty title, and supports editing', (tester) async {
      Reminder? submitted;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: CreateReminderSheet(
              onCreated: (r) async {
                submitted = r;
                return r;
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Once'), findsOneWidget);
      expect(find.text('Weekdays'), findsOneWidget);
      expect(find.text('Weekends'), findsOneWidget);
      expect(find.text('All Days'), findsOneWidget);

      // Empty title shows inline error
      await tester.scrollUntilVisible(
        find.text('Save Reminder'),
        120,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Save Reminder'));
      await tester.pumpAndSettle();
      expect(find.text('Please enter a reminder title'), findsWidgets);
      expect(submitted, isNull);

      // Let the error message leave the bottom of the screen.
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();

      // Enter title and select Weekdays
      await tester.enterText(find.byType(TextField).first, 'Morning jog');
      await tester.ensureVisible(find.text('Weekdays'));
      await tester.tap(find.text('Weekdays'));
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('Save Reminder'),
        120,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Save Reminder'));
      await tester.pumpAndSettle();
      expect(submitted?.title, 'Morning jog');
      expect(submitted?.schedule, ReminderSchedule.weekdays);

      // Edit flow pre-fills existing reminder
      final existing = Reminder(
        id: 'edit-1',
        title: 'Morning jog',
        category: ReminderCategory.personal,
        eventAt: DateTime.now().add(const Duration(days: 1)),
        leadMinutes: 10,
        schedule: ReminderSchedule.weekends,
        source: ReminderSource.manual,
      );
      Reminder? edited;
      await tester.pumpWidget(
        MaterialApp(
          // Saving closed the only route of the first app.
          key: const ValueKey('edit-app'),
          home: Scaffold(
            body: CreateReminderSheet(
              key: const ValueKey('edit-sheet'),
              existingReminder: existing,
              onCreated: (r) async {
                edited = r;
                return r;
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Edit Reminder'), findsOneWidget);
      expect(find.text('Morning jog'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('All Days'),
        120,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('All Days'));
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('Save Changes'),
        120,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Save Changes'));
      await tester.pumpAndSettle();
      expect(edited?.id, 'edit-1');
      expect(edited?.schedule, ReminderSchedule.allDays);
    });
  });
}
