import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:nudgilo/main.dart';
import 'package:nudgilo/screens/voice_recorder_screen.dart';
import 'package:nudgilo/services/reminder_api.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const timezone = MethodChannel('flutter_timezone');
  const recorder = MethodChannel('com.llfbandit.record/messages');
  const alarms = MethodChannel('nudgilo/alarms');

  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    messenger.setMockMethodCallHandler(timezone, null);
    messenger.setMockMethodCallHandler(recorder, null);
    messenger.setMockMethodCallHandler(alarms, null);
  });

  testWidgets('loads server reminders into the app', (tester) async {
    final api = ReminderApi(
      client: MockClient((request) async {
        expect(request.url.path, '/api/v1/reminders');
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

  testWidgets(
    'confirms an office voice reminder and schedules the full announcement',
    (tester) async {
      messenger.setMockMethodCallHandler(timezone, (_) async => 'Asia/Kolkata');
      messenger.setMockMethodCallHandler(
        recorder,
        (call) async => call.method == 'hasPermission' ? false : null,
      );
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
          if (path.endsWith('/saved-id/audio')) {
            return http.Response.bytes(
              [1, 2, 3],
              200,
              headers: {'content-type': 'audio/mpeg'},
            );
          }
          if (request.method == 'GET') {
            return http.Response('{"reminders":[]}', 200);
          }
          requests.add(path);
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          expect(body['timeZone'], 'Asia/Kolkata');
          if (path.endsWith('/voice/parse')) {
            expect(body['command'], command);
            return http.Response(
              jsonEncode({
                'clarification': null,
                'timeZone': 'Asia/Kolkata',
                'reminders': [draft],
              }),
              200,
            );
          }
          expect(path, '/api/v1/reminders');
          expect(body['source'], 'voice');
          expect(body['reminders'], [draft]);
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
      await tester.enterText(find.byType(TextField), command);
      await tester.tap(find.text('Review reminder'));
      await tester.pumpAndSettle();
      expect(find.text('Go to the office'), findsOneWidget);
      expect(find.textContaining(announcement), findsOneWidget);
      expect(requests, ['/api/v1/voice/parse']);
      expect(alarmCalls, isEmpty);

      await tester.tap(find.text('Set alarm'));
      await tester.pumpAndSettle();
      expect(requests.last, '/api/v1/reminders');
      expect(alarmCalls.single.method, 'schedule');
      expect(alarmCalls.single.arguments, {
        'id': 'saved-id',
        'atMillis': DateTime.parse(draft['nudgeAt'] as String)
            .millisecondsSinceEpoch,
        'title': 'Go to the office',
        'spokenText': announcement,
        'voice': true,
        'audio': Uint8List.fromList([1, 2, 3]),
        'requestPermissions': true,
      });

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
    },
  );
}
