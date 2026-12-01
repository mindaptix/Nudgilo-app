import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';

import '../models/reminder.dart';
import '../theme/nudgilo_tokens.dart';

class ReminderApiException implements Exception {
  const ReminderApiException(this.message);
  final String message;
}

class ReminderApi {
  ReminderApi({http.Client? client, String? baseUrl, String? token})
    : _client = client ?? http.Client(),
      _baseUrl = (baseUrl ?? _defaultUrl).replaceFirst(RegExp(r'/+$'), ''),
      _token = token ?? const String.fromEnvironment('NUDGILO_API_TOKEN');

  static String get _defaultUrl {
    const configured = String.fromEnvironment('NUDGILO_API_URL');
    if (configured.isNotEmpty) return configured;
    return !kIsWeb && defaultTargetPlatform == TargetPlatform.android
        ? 'http://10.0.2.2:3000'
        : 'http://127.0.0.1:3000';
  }

  final http.Client _client;
  final String _baseUrl;
  final String _token;

  void close() => _client.close();

  Future<Map<String, dynamic>> _request(
    String method,
    String path, {
    Map<String, dynamic>? json,
    Uint8List? recording,
  }) async {
    final request = http.Request(method, Uri.parse('$_baseUrl/api/v1/$path'));
    if (_token.isNotEmpty) request.headers['Authorization'] = 'Bearer $_token';
    if (json != null) {
      request.headers['Content-Type'] = 'application/json';
      request.body = jsonEncode(json);
    }
    if (recording != null) {
      request.headers['Content-Type'] = 'audio/mp4';
      request.bodyBytes = recording;
    }
    final response = await _client
        .send(request)
        .then(http.Response.fromStream)
        .timeout(const Duration(seconds: 40));
    final data =
        jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
    if (response.statusCode >= 400) {
      throw ReminderApiException(data['error'] as String? ?? 'Request failed.');
    }
    return data;
  }

  Future<Uint8List?> downloadAlarmAudio(String id) async {
    try {
      final response = await _client
          .get(
            Uri.parse(
              '$_baseUrl/api/v1/reminders/${Uri.encodeComponent(id)}/audio',
            ),
            headers: {if (_token.isNotEmpty) 'Authorization': 'Bearer $_token'},
          )
          .timeout(const Duration(seconds: 27));
      if (response.statusCode == 200 &&
          response.headers['content-type']?.startsWith('audio/mpeg') == true &&
          response.bodyBytes.isNotEmpty &&
          response.bodyBytes.length <= 5 * 1024 * 1024) {
        return response.bodyBytes;
      }
    } on Exception catch (error) {
      debugPrint('Alarm audio download failed: ${error.runtimeType}');
    }
    return null;
  }

  Future<String> transcribe(Uint8List recording) async =>
      (await _request(
            'POST',
            'voice/transcribe',
            recording: recording,
          ))['transcript']
          as String;

  Future<Map<String, dynamic>> parse(String command) async {
    final zone = await FlutterTimezone.getLocalTimezone();
    return _request(
      'POST',
      'voice/parse',
      json: {'command': command, 'timeZone': zone.identifier},
    );
  }

  Future<List<Reminder>> list() async =>
      _reminders(await _request('GET', 'reminders'));

  Future<List<Reminder>> saveDraft(Map<String, dynamic> draft) async =>
      _reminders(
        await _request(
          'POST',
          'reminders',
          json: {
            'timeZone': draft['timeZone'],
            'reminders': draft['reminders'],
            'source': 'voice',
          },
        ),
      );

  Future<Reminder> saveManual(Reminder reminder) async {
    final zone = await FlutterTimezone.getLocalTimezone();
    final data = await _request(
      'POST',
      'reminders',
      json: {
        'title': reminder.title,
        'category': reminder.category.name,
        'timeZone': zone.identifier,
        'localDateTime': DateFormat(
          "yyyy-MM-dd'T'HH:mm",
          'en_US',
        ).format(reminder.eventAt),
        'leadMinutes': reminder.leadMinutes,
        'alertStyle': reminder.alertStyle.name,
        'items': reminder.items.map((item) => item.label).toList(),
      },
    );
    return _reminders(data).single;
  }

  Future<Reminder> changeStatus(
    Reminder reminder,
    ReminderStatus status, {
    int? snoozeMinutes,
  }) async => _reminder(
    await _request(
      'PATCH',
      'reminders/${reminder.id}',
      json: {'status': status.name, 'snoozeMinutes': ?snoozeMinutes},
    ),
  );

  List<Reminder> _reminders(Map<String, dynamic> data) =>
      (data['reminders'] as List)
          .cast<Map<String, dynamic>>()
          .map(_reminder)
          .toList();

  Reminder _reminder(Map<String, dynamic> data) => Reminder(
    id: data['id'] as String,
    title: data['title'] as String,
    category: ReminderCategory.values.byName(data['category'] as String),
    eventAt: DateTime.parse(data['eventAt'] as String).toLocal(),
    leadMinutes: data['leadMinutes'] as int,
    alertStyle: AlertStyle.values.byName(data['alertStyle'] as String),
    source: ReminderSource.values.byName(data['source'] as String),
    status: ReminderStatus.values.byName(data['status'] as String),
    spokenText: data['spokenText'] as String?,
    snoozedUntil: data['snoozedUntil'] == null
        ? null
        : DateTime.parse(data['snoozedUntil'] as String).toLocal(),
    note: data['note'] as String?,
    items: (data['items'] as List)
        .cast<Map<String, dynamic>>()
        .map(ChecklistItem.fromJson)
        .toList(),
  );
}
