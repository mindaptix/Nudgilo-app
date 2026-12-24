import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/intl.dart';
import 'package:nudgilo/main.dart';
import 'package:nudgilo/models/reminder.dart';
import 'package:nudgilo/screens/account_screen.dart';
import 'package:nudgilo/screens/create_reminder_sheet.dart';
import 'package:nudgilo/services/account_session_store.dart';
import 'package:nudgilo/services/connected_apps_store.dart';
import 'package:nudgilo/services/device_reminder_alarms.dart';
import 'package:nudgilo/services/local_storage.dart';
import 'package:nudgilo/services/reminder_api.dart';
import 'package:nudgilo/theme/nudgilo_tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const alarmsChannel = MethodChannel('nudgilo/alarms');
  final today = DateUtils.dateOnly(DateTime.now());
  DateTime inDays(int days) =>
      DateTime(today.year, today.month, today.day + days);

  setUp(() {
    LocalStorage.resetForTesting();
    SharedPreferences.setMockInitialValues({'installation_id': 'planner'});
  });

  Reminder todo(String title, DateTime day) => Reminder(
    id: 'draft',
    title: title,
    category: ReminderCategory.personal,
    eventAt: day,
    source: ReminderSource.manual,
    isTodo: true,
  );

  Reminder timed(
    String title,
    DateTime at, {
    ReminderSchedule schedule = ReminderSchedule.once,
    List<int> customDays = const [],
    int leadMinutes = 0,
    String? externalId,
  }) => Reminder(
    id: 'draft',
    title: title,
    category: ReminderCategory.personal,
    eventAt: at,
    leadMinutes: leadMinutes,
    schedule: schedule,
    customDays: customDays,
    externalId: externalId,
    source: externalId == null
        ? ReminderSource.manual
        : ReminderSource.googleCalendar,
  );

  Future<LocalReminderApi> openPlanner(
    WidgetTester tester,
    List<Reminder> saved,
  ) async {
    await tester.binding.setSurfaceSize(const Size(420, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final api = LocalReminderApi();
    addTearDown(api.close);
    for (final reminder in saved) {
      await api.saveManual(reminder);
    }
    await tester.pumpWidget(MaterialApp(home: MainShellScreen(api: api)));
    await tester.pumpAndSettle();
    return api;
  }

  Future<void> openDay(WidgetTester tester, DateTime day) async {
    final finder = find.byKey(
      ValueKey('day-${DateFormat('yyyy-MM-dd').format(day)}'),
    );
    if (finder.evaluate().isEmpty) {
      await tester.tap(find.byTooltip('Next week'));
      await tester.pumpAndSettle();
    }
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  group('day planner', () {
    testWidgets('each day shows only its own plans', (tester) async {
      await openPlanner(tester, [
        todo('Buy milk', today),
        todo('Pay rent', inDays(1)),
        timed('Dentist', inDays(1).add(const Duration(hours: 23))),
      ]);
      expect(find.text('Buy milk'), findsOneWidget);
      expect(find.text('Pay rent'), findsNothing);

      await openDay(tester, inDays(1));
      expect(find.text('Buy milk'), findsNothing);
      expect(find.text('Pay rent'), findsOneWidget);
      expect(find.text('Dentist'), findsOneWidget);
    });

    testWidgets('a to-do is saved on the chosen day without an alarm', (
      tester,
    ) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      final calls = <String>[];
      messenger.setMockMethodCallHandler(alarmsChannel, (call) async {
        calls.add(call.method);
        return true;
      });
      final api = await openPlanner(tester, []);
      await openDay(tester, inDays(1));
      await tester.enterText(find.byType(TextField), 'Doodh lana hai');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(find.text('Doodh lana hai'), findsOneWidget);

      await tester.tap(find.byType(Checkbox));
      await tester.pumpAndSettle();
      final saved = (await api.list()).single;
      expect(saved.isTodo, isTrue);
      expect(saved.day, inDays(1));
      expect(saved.status, ReminderStatus.done);
      expect(calls, isNot(contains('schedule')));
      messenger.setMockMethodCallHandler(alarmsChannel, null);
      debugDefaultTargetPlatformOverride = null;
    });

    testWidgets('unfinished to-dos move to tomorrow or back to today', (
      tester,
    ) async {
      final api = await openPlanner(tester, [
        todo('Today task', today),
        todo('Old task', inDays(-3)),
      ]);
      expect(find.text('UNFINISHED FROM EARLIER'), findsOneWidget);
      await tester.tap(find.byTooltip('Move to Today'));
      await tester.pumpAndSettle();
      expect(find.text('UNFINISHED FROM EARLIER'), findsNothing);

      await tester.tap(find.byTooltip('Move to Tomorrow').last);
      await tester.pumpAndSettle();
      final days = {
        for (final entry in await api.list()) entry.title: entry.day,
      };
      expect(days.values.toSet(), {today, inDays(1)});
    });

    testWidgets('deleting a reminder cancels its alarm', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      final cancelled = <Object?>[];
      messenger.setMockMethodCallHandler(alarmsChannel, (call) async {
        if (call.method == 'cancel') cancelled.add(call.arguments['id']);
        return true;
      });
      final api = await openPlanner(tester, [
        timed('Dentist', inDays(1).add(const Duration(hours: 10))),
      ]);
      final id = (await api.list()).single.id;
      await openDay(tester, inDays(1));
      await tester.tap(find.byTooltip('More options'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      expect(await api.list(), hasLength(1));
      await tester.tap(find.widgetWithText(TextButton, 'Delete'));
      await tester.pumpAndSettle();
      expect(await api.list(), isEmpty);
      expect(cancelled, [id]);
      expect(find.text('Dentist'), findsNothing);
      messenger.setMockMethodCallHandler(alarmsChannel, null);
      debugDefaultTargetPlatformOverride = null;
    });

    test('a to-do keeps its calendar date in storage', () async {
      final api = LocalReminderApi();
      addTearDown(api.close);
      await api.saveManual(todo('Milk', DateTime(2030, 5, 10)));
      final preferences = await SharedPreferences.getInstance();
      final stored =
          jsonDecode(preferences.getString('reminders:planner')!) as List;
      expect(stored.single['todoDate'], '2030-05-10');
      expect((await api.list()).single.day, DateTime(2030, 5, 10));
    });

    test('a deleted calendar event stays deleted for later syncs', () async {
      final api = LocalReminderApi();
      addTearDown(api.close);
      final saved = await api.saveManual(
        timed('Sync', DateTime(2030, 5, 10, 9), externalId: 'cal:1'),
      );
      await api.deleteReminder(saved);
      expect(await api.list(), isEmpty);
      expect(await LocalReminderApi.deletedExternalIds(), ['cal:1']);
    });
  });

  group('custom repeat days', () {
    test('repeat only on the chosen days and survive storage', () async {
      final api = LocalReminderApi();
      addTearDown(api.close);
      // 2030-05-10 is a Friday.
      final saved = await api.saveManual(
        timed(
          'Gym',
          DateTime(2030, 5, 10, 7),
          schedule: ReminderSchedule.custom,
          customDays: [1, 3],
        ),
      );
      expect(saved.eventAt, DateTime(2030, 5, 13, 7));
      final reopened = (await api.list()).single;
      expect(reopened.customDays, [1, 3]);
      expect(reopened.scheduleLabel, 'Mon, Wed');
      expect(reopened.occursOn(DateTime(2030, 5, 15)), isTrue);
      expect(reopened.occursOn(DateTime(2030, 5, 16)), isFalse);
      final next = await api.changeStatus(reopened, ReminderStatus.done);
      expect(next.eventAt, DateTime(2030, 5, 15, 7));
    });

    test('voice drafts keep their repeat days', () async {
      final api = LocalReminderApi();
      addTearDown(api.close);
      final saved = await api.saveDraft({
        'reminders': [
          {
            'title': 'Dawai',
            'category': 'personal',
            'eventAt': '2030-05-13T02:30:00.000Z',
            'leadMinutes': 0,
            'items': <String>[],
            'schedule': 'custom',
            'daysOfWeek': [1, 4],
          },
        ],
      });
      expect(saved.single.daysOfWeek, [1, 4]);
      expect((await api.list()).single.daysOfWeek, [1, 4]);
    });

    test('an alert before midnight is armed on the previous day', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      Map? args;
      messenger.setMockMethodCallHandler(alarmsChannel, (call) async {
        args = call.arguments as Map;
        return true;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(alarmsChannel, null),
      );
      await DeviceReminderAlarms().schedule(
        timed(
          'Night shift',
          DateTime(2030, 5, 13, 0, 5), // Monday
          schedule: ReminderSchedule.custom,
          customDays: [1, 3],
          leadMinutes: 10,
        ),
        requestPermissions: false,
      );
      expect(args?['schedule'], 'custom');
      expect(args?['daysOfWeek'], [7, 2]);
      expect(args?['nudgeHour'], 23);
    });

    testWidgets('day buttons and named choices stay in step', (tester) async {
      await tester.binding.setSurfaceSize(const Size(420, 1600));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      Reminder? submitted;
      await tester.pumpWidget(
        MaterialApp(
          home: CreateReminderSheet(
            onCreated: (value) async => submitted = value,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'Gym');
      await tester.tap(find.text('Weekdays'));
      await tester.pumpAndSettle();
      for (final day in ['Tue', 'Thu']) {
        await tester.tap(find.byKey(ValueKey('repeat-$day')));
        await tester.pumpAndSettle();
      }
      expect(find.textContaining('Repeats Mon, Wed, Fri'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Save Reminder'),
        120,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(find.text('Save Reminder'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save Reminder'));
      await tester.pumpAndSettle();
      expect(submitted?.schedule, ReminderSchedule.custom);
      expect(submitted?.daysOfWeek, [1, 3, 5]);
    });
  });

  testWidgets('deleting the account needs the password and clears the phone', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(420, 1200));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    final cancelled = <Object?>[];
    messenger.setMockMethodCallHandler(alarmsChannel, (call) async {
      if (call.method == 'cancel') cancelled.add(call.arguments['id']);
      return null;
    });
    const voiceWake = MethodChannel('nudgilo/voice_wake');
    messenger.setMockMethodCallHandler(voiceWake, (_) async => true);
    addTearDown(() => messenger.setMockMethodCallHandler(voiceWake, null));
    final local = LocalReminderApi();
    addTearDown(local.close);
    final saved = await local.saveManual(timed('Gym', DateTime(2030, 5, 10)));
    await local.saveManual(todo('Milk', today));
    const session = (name: 'Test', email: 'test@example.com', token: 'token');
    await AccountSessionStore.save(session);
    ConnectedAppsStore.instance.byId('slack')?.connected = true;

    final bodies = <Object?>[];
    final api = ReminderApi(
      client: MockClient((request) async {
        expectSync(request.url.path, '/api/v1/auth/delete-account');
        final body = jsonDecode(request.body) as Map;
        bodies.add(body);
        return body['password'] == 'right-password'
            ? http.Response('', 204)
            : http.Response(
                '{"error":"Email or password is incorrect."}',
                401,
              );
      }),
    );
    addTearDown(api.close);
    AccountSession? current = session;
    await tester.pumpWidget(
      MaterialApp(
        home: AccountScreen(
          session: session,
          api: api,
          onSessionChanged: (value) => current = value,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete account'));
    await tester.pumpAndSettle();
    final confirm = find.widgetWithText(FilledButton, 'Delete account');
    expect(tester.widget<FilledButton>(confirm).onPressed, isNull);

    await tester.enterText(find.byType(TextField), 'wrong-password');
    await tester.pump();
    await tester.tap(confirm);
    await tester.pumpAndSettle();
    expect(find.text('Email or password is incorrect.'), findsOneWidget);
    expect(await local.list(), hasLength(2));
    expect(current, session);

    await tester.enterText(find.byType(TextField), 'right-password');
    await tester.pump();
    await tester.tap(confirm);
    await tester.pumpAndSettle();
    expect(bodies.last, {
      'email': 'test@example.com',
      'password': 'right-password',
    });
    expect(current, isNull);
    expect(await local.list(), isEmpty);
    expect(cancelled, [saved.id]);
    expect(await AccountSessionStore.read(), isNull);
    expect(ConnectedAppsStore.instance.connectedApps, isEmpty);
    messenger.setMockMethodCallHandler(alarmsChannel, null);
    debugDefaultTargetPlatformOverride = null;
  });
}
