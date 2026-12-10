import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:nudgilo/main.dart';
import 'package:nudgilo/screens/account_screen.dart';
import 'package:nudgilo/screens/create_reminder_sheet.dart';
import 'package:nudgilo/screens/voice_recorder_screen.dart';
import 'package:nudgilo/services/account_session_store.dart';
import 'package:nudgilo/services/reminder_api.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const timezone = MethodChannel('flutter_timezone');
  const recorder = MethodChannel('com.llfbandit.record/messages');
  const alarms = MethodChannel('nudgilo/alarms');
  const speech = MethodChannel('plugin.csdcorp.com/speech_to_text');

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    messenger.setMockMethodCallHandler(speech, (_) async => false);
  });

  testWidgets('completed onboarding still requires an account', (tester) async {
    SharedPreferences.setMockInitialValues({'onboarding_completed': true});
    await tester.pumpWidget(const NudgiloApp());
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();

    expect(find.byType(MainShellScreen), findsNothing);
    expect(find.byType(AccountScreen), findsOneWidget);
    await tester.tap(find.text('New to Nudgilo? Create an account'));
    await tester.pumpAndSettle();
    expect(find.text('Create your account'), findsOneWidget);
  });

  testWidgets('a saved session opens Home after onboarding', (tester) async {
    SharedPreferences.setMockInitialValues({'onboarding_completed': true});
    await AccountSessionStore.save((
      name: 'Test',
      email: 'test@example.com',
      token: 'test',
    ));
    final api = ReminderApi(
      client: MockClient((_) async => http.Response('{"reminders":[]}', 200)),
    );
    addTearDown(api.close);
    await tester.pumpWidget(NudgiloApp(api: api));
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();

    expect(find.byType(MainShellScreen), findsOneWidget);
    expect(find.byType(AccountScreen), findsNothing);
  });

  test('sign-out clears the saved account session', () async {
    await AccountSessionStore.save((
      name: 'Test',
      email: 'test@example.com',
      token: 'test',
    ));
    expect((await AccountSessionStore.read())?.token, 'test');
    await AccountSessionStore.clear();
    expect(await AccountSessionStore.read(), isNull);
  });

  test('sign-up returns the session and preserves server error messages', () async {
    const email = 'example@example.test';
    final api = ReminderApi(
      client: MockClient((request) async {
        expect(request.url.path, '/api/v1/auth/sign-up');
        return http.Response(
          '{"account":{"name":"Example","email":"$email"},"token":"test-token"}',
          201,
        );
      }),
    );
    final duplicate = ReminderApi(
      client: MockClient(
        (_) async => http.Response(
          '{"error":"An account with this email already exists."}',
          409,
        ),
      ),
    );
    addTearDown(api.close);
    addTearDown(duplicate.close);
    final session = await api.authenticate(
      name: 'Example',
      email: email,
      password: 'sample-password',
    );
    expect(session.token, 'test-token');
    await expectLater(
      duplicate.authenticate(
        name: 'Example',
        email: email,
        password: 'sample-password',
      ),
      throwsA(
        isA<ReminderApiException>().having(
          (error) => error.message,
          'message',
          'An account with this email already exists.',
        ),
      ),
    );
  });

  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    messenger.setMockMethodCallHandler(timezone, null);
    messenger.setMockMethodCallHandler(recorder, null);
    messenger.setMockMethodCallHandler(alarms, null);
    messenger.setMockMethodCallHandler(speech, null);
  });

  testWidgets('loads server reminders into the app', (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final api = ReminderApi(
      token: 'test-token',
      client: MockClient((request) async {
        expect(
          request.url,
          Uri.parse('https://clock.mindaptix.com/api/v1/reminders'),
        );
        expect(request.headers['Authorization'], 'Bearer test-token');
        return http.Response('{"reminders":[]}', 200);
      }),
    );
    addTearDown(api.close);
    await tester.pumpWidget(MaterialApp(home: MainShellScreen(api: api)));
    await tester.pumpAndSettle();
    expect(find.byType(MainShellScreen), findsOneWidget);
    expect(find.text('Could not load reminders. Retry'), findsNothing);
    await tester.tap(find.text('Lists'));
    await tester.pumpAndSettle();
    expect(
      find.text('Add checklist items to a reminder to see them here.'),
      findsOneWidget,
    );
    expect(find.byType(CheckboxListTile), findsNothing);
  });

  testWidgets('reminder sheet shows validation above a small keyboard', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 460));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(320, 460),
            viewInsets: EdgeInsets.only(bottom: 220),
          ),
          child: CreateReminderSheet(onCreated: (reminder) async => reminder),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final save = find.text('Save Reminder');
    await tester.scrollUntilVisible(
      save,
      120,
      scrollable: find.byType(Scrollable).first,
    );
    await Scrollable.ensureVisible(tester.element(save), alignment: 0.5);
    await tester.pumpAndSettle();
    await tester.tap(save);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Please enter a reminder title'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('requests microphone access and offers typed input if denied', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    final microphoneCalls = <MethodCall>[];
    messenger.setMockMethodCallHandler(recorder, (call) async {
      microphoneCalls.add(call);
      return call.method == 'hasPermission' ? false : null;
    });
    final api = ReminderApi(
      client: MockClient(
        (_) async => throw StateError('Unexpected API request'),
      ),
    );
    addTearDown(api.close);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: VoiceRecorderScreen(api: api, onRemindersCreated: (_) async {}),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final permission = microphoneCalls.singleWhere(
      (call) => call.method == 'hasPermission',
    );
    expect(permission.arguments['request'], isTrue);
    expect(find.textContaining('Allow microphone access'), findsOneWidget);
    expect(tester.widget<TextField>(find.byType(TextField)).enabled, isTrue);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('saying stop saves and schedules the full announcement', (
    tester,
  ) async {
    messenger.setMockMethodCallHandler(timezone, (_) async => 'Asia/Kolkata');
    messenger.setMockMethodCallHandler(
      recorder,
      (call) async => call.method == 'hasPermission' ? false : null,
    );
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    messenger.setMockMethodCallHandler(speech, (call) async {
      return switch (call.method) {
        'initialize' || 'listen' => true,
        _ => null,
      };
    });
    final alarmCalls = <MethodCall>[];
    messenger.setMockMethodCallHandler(alarms, (call) async {
      alarmCalls.add(call);
      return call.method == 'schedule' ? true : null;
    });
    final requests = <String>[];
    const command =
        'At 10 AM I have to go to the office. Remind me to pick up my charger, earphones, and lunch.';
    const announcement =
        "It's time to go to the office. Remember to take your charger, earphones, and lunch.";
    final draft = {
      'title': 'Go to the office',
      'category': 'personal',
      'localDateTime': '2037-05-10T10:00',
      'eventAt': '2037-05-10T04:30:00.000Z',
      'nudgeAt': '2037-05-10T04:30:00.000Z',
      'leadMinutes': 0,
      'items': ['charger', 'earphones', 'lunch'],
      'spokenText': announcement,
    };
    final api = ReminderApi(
      client: MockClient((request) async {
        final path = request.url.path;
        if (request.method == 'GET') {
          expectSync(path, '/api/v1/reminders');
          return http.Response('{"reminders":[]}', 200);
        }
        requests.add(path);
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        expectSync(body['timeZone'], 'Asia/Kolkata');
        if (path.endsWith('/voice/parse')) {
          expectSync(body['command'], command, reason: request.body);
          return http.Response(
            jsonEncode({
              'clarification': null,
              'timeZone': 'Asia/Kolkata',
              'reminders': [draft],
            }),
            200,
          );
        }
        expectSync(path, '/api/v1/reminders');
        expectSync(body['source'], 'voice');
        expectSync(body['reminders'], [draft]);
        return http.Response(
          jsonEncode({
            'reminders': [
              {
                ...draft,
                'id': 'saved-id',
                'alertStyle': 'voiceAlarm',
                'source': 'voice',
                'status': 'upcoming',
                'items': (draft['items'] as List)
                    .map((item) => {'label': item})
                    .toList(),
              },
            ],
          }),
          201,
        );
      }),
    );
    addTearDown(api.close);

    await tester.pumpWidget(MaterialApp(home: MainShellScreen(api: api)));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.mic));
    await tester.pumpAndSettle();
    expect(find.byType(VoiceRecorderScreen), findsOneWidget);
    expect(find.byType(BottomSheet), findsNothing);
    await messenger.handlePlatformMessage(
      speech.name,
      const StandardMethodCodec().encodeMethodCall(
        const MethodCall('notifyStatus', 'listening'),
      ),
      (_) {},
    );
    await messenger.handlePlatformMessage(
      speech.name,
      const StandardMethodCodec().encodeMethodCall(
        MethodCall(
          'textRecognition',
          jsonEncode({
            'alternates': [
              {'recognizedWords': '$command Stop', 'confidence': 1.0},
            ],
            'resultType': 0,
          }),
        ),
      ),
      (_) {},
    );
    await tester.pump(const Duration(milliseconds: 650));
    await tester.pumpAndSettle();
    expect(requests, ['/api/v1/voice/parse', '/api/v1/reminders']);
    expect(find.text('Reminder saved'), findsOneWidget);
    expect(find.text('Set alarm'), findsNothing);
    expect(alarmCalls.single.method, 'schedule');
    expect(alarmCalls.single.arguments, {
      'id': 'saved-id',
      'atMillis': DateTime.parse(draft['nudgeAt'] as String)
          .millisecondsSinceEpoch,
      'title': 'Go to the office',
      'spokenText': announcement,
      'voice': true,
      'requestPermissions': true,
    });

    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lists'));
    await tester.pumpAndSettle();
    expect(find.text('Go to the office'), findsOneWidget);
    expect(find.byType(CheckboxListTile), findsNWidgets(3));
    await tester.tap(find.text('charger'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<CheckboxListTile>(
            find.widgetWithText(CheckboxListTile, 'charger'),
          )
          .value,
      isTrue,
    );
    debugDefaultTargetPlatformOverride = null;
  });
}
