import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import 'local_storage.dart';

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

  static const _publicUrl = 'https://clock.mindaptix.com';
  static const _configuredUrl = String.fromEnvironment('NUDGILO_API_URL');

  static String get _defaultUrl =>
      _configuredUrl.isEmpty ? _publicUrl : _configuredUrl;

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
    if (response.statusCode == 204) return {};
    final Map<String, dynamic>? data;
    try {
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      data = decoded is Map<String, dynamic> ? decoded : null;
    } on FormatException {
      throw ReminderApiException(
        'The server returned an unreadable response (HTTP ${response.statusCode}). Try again.',
      );
    }
    if (response.statusCode >= 400) {
      final message = data?['error'];
      throw ReminderApiException(
        message is String && message.isNotEmpty
            ? message
            : 'Request failed (HTTP ${response.statusCode}). Try again.',
      );
    }
    if (data == null) {
      throw const ReminderApiException(
        'The server returned an unexpected response.',
      );
    }
    return data;
  }

  Future<({String name, String email, String token})> authenticate({
    required String email,
    required String password,
    String? name,
  }) async {
    final result = await _request(
      'POST',
      name == null ? 'auth/sign-in' : 'auth/sign-up',
      json: {'email': email, 'password': password, 'name': ?name},
    );
    if (result
        case {
          'account': {'name': final String name, 'email': final String email},
          'token': final String token,
        }
        when token.trim().isNotEmpty) {
      return (name: name, email: email, token: token);
    }
    throw ReminderApiException(
      name == null
          ? 'The server did not return a sign-in session. Try signing in again.'
          : 'The server did not return a sign-in session. Try signing in with the email you just registered.',
    );
  }

  Future<void> signOut(String token) async {
    await _request('POST', 'auth/sign-out', json: {'token': token});
  }

  /// Permanently deletes the account and its server data.
  Future<void> deleteAccount({
    required String email,
    required String password,
  }) async {
    await _request(
      'POST',
      'auth/delete-account',
      json: {'email': email, 'password': password},
    );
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
      json: {
        'command': command,
        'timeZone': zone.identifier,
        'supportsRepeat': true,
      },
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
    final effectiveEventAt = reminder.alignEventToSchedule();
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
        ).format(effectiveEventAt),
        'leadMinutes': reminder.leadMinutes,
        'alertStyle': reminder.alertStyle.name,
        'schedule': reminder.schedule.name,
        'daysOfWeek': reminder.daysOfWeek,
        'items': reminder.items.map((item) => item.label).toList(),
      },
    );
    return _reminders(data).single;
  }

  Future<Reminder> updateReminder(Reminder reminder) async {
    final zone = await FlutterTimezone.getLocalTimezone();
    final effectiveEventAt = reminder.alignEventToSchedule();
    final data = await _request(
      'PATCH',
      'reminders/${reminder.id}',
      json: {
        'title': reminder.title,
        'category': reminder.category.name,
        'timeZone': zone.identifier,
        'localDateTime': DateFormat(
          "yyyy-MM-dd'T'HH:mm",
          'en_US',
        ).format(effectiveEventAt),
        'leadMinutes': reminder.leadMinutes,
        'alertStyle': reminder.alertStyle.name,
        'schedule': reminder.schedule.name,
        'daysOfWeek': reminder.daysOfWeek,
        'status': ReminderStatus.upcoming.name,
        'snoozedUntil': null,
        'items': reminder.items.map((item) => item.label).toList(),
      },
    );
    return _reminder(data);
  }

  Future<void> deleteReminder(Reminder reminder) async {
    await _request('DELETE', 'reminders/${reminder.id}');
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
    // A to-do keeps its calendar date even if the phone changes time zone.
    eventAt: DateTime.parse(
      (data['todoDate'] ?? data['eventAt']) as String,
    ).toLocal(),
    leadMinutes: data['leadMinutes'] as int,
    alertStyle: AlertStyle.values.byName(data['alertStyle'] as String),
    schedule: ReminderSchedule.fromJsonValue(data['schedule']),
    customDays:
        data['schedule'] == ReminderSchedule.custom.name
        ? (data['daysOfWeek'] as List? ?? const []).cast<int>()
        : const [],
    isTodo: data['todoDate'] != null,
    source: ReminderSource.values.byName(data['source'] as String),
    status: ReminderStatus.values.byName(data['status'] as String),
    spokenText: data['spokenText'] as String?,
    snoozedUntil: data['snoozedUntil'] == null
        ? null
        : DateTime.parse(data['snoozedUntil'] as String).toLocal(),
    note: data['note'] as String?,
    externalId: data['externalId'] as String?,
    joinUrl: data['joinUrl'] as String?,
    leaveTrigger: data['leaveTrigger'] == true,
    syncTo: (data['syncTo'] as List?)?.cast<String>() ?? const [],
    items: (data['items'] as List)
        .cast<Map<String, dynamic>>()
        .map(ChecklistItem.fromJson)
        .toList(),
  );
}

/// Keeps reminders private to this installation. Voice processing still uses
/// the server, while reminder creation and updates stay on the phone.
class LocalReminderApi extends ReminderApi {
  LocalReminderApi({super.client});

  Future<void> _pendingWrite = Future<void>.value();

  Future<String> get _storageKey async =>
      'reminders:${await LocalStorage.installationId}';

  Future<List<Reminder>> _read() async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.reload();
    final value = preferences.getString(await _storageKey);
    if (value == null) return [];
    return (jsonDecode(value) as List)
        .cast<Map<String, dynamic>>()
        .map(_reminder)
        .toList();
  }

  Future<T> _write<T>(T Function(List<Reminder>) update) {
    final operation = _pendingWrite.then((_) async {
      final reminders = await _read();
      final result = update(reminders);
      final preferences = await SharedPreferences.getInstance();
      if (!await preferences.setString(
        await _storageKey,
        jsonEncode(reminders.map(_encode).toList()),
      )) {
        await preferences.reload();
        throw const ReminderApiException(
          'Could not save reminders on this phone.',
        );
      }
      return result;
    });
    _pendingWrite = operation.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    return operation;
  }

  @override
  Future<List<Reminder>> list() async {
    await _pendingWrite;
    return _read();
  }

  @override
  Future<Reminder> saveManual(Reminder reminder) => _write((reminders) {
    final externalId = reminder.externalId;
    final index = externalId == null
        ? -1
        : reminders.indexWhere(
            (entry) =>
                entry.source == reminder.source &&
                entry.externalId == externalId,
          );
    if (index >= 0) {
      final existing = reminders[index];
      existing.title = reminder.title;
      existing.eventAt = reminder.eventAt;
      existing.joinUrl = reminder.joinUrl;
      return existing;
    }
    final effectiveEventAt = reminder.alignEventToSchedule();
    final saved = _reminder({
      ..._encode(reminder),
      'id': const Uuid().v4(),
      'eventAt': effectiveEventAt.toUtc().toIso8601String(),
    });
    reminders.insert(0, saved);
    return saved;
  });

  @override
  Future<Reminder> updateReminder(Reminder reminder) => _write((reminders) {
    final index = reminders.indexWhere((entry) => entry.id == reminder.id);
    if (index < 0) {
      throw const ReminderApiException('Reminder could not be found.');
    }
    final existing = reminders[index];
    existing.title = reminder.title;
    existing.category = reminder.category;
    existing.schedule = reminder.schedule;
    existing.customDays = reminder.customDays;
    existing.leadMinutes = reminder.leadMinutes;
    existing.alertStyle = reminder.alertStyle;
    existing.items = List<ChecklistItem>.from(reminder.items);
    existing.eventAt = reminder.eventAt;
    existing.eventAt = existing.alignEventToSchedule();
    existing.snoozedUntil = null;
    existing.status = ReminderStatus.upcoming;
    return existing;
  });

  @override
  Future<List<Reminder>> saveDraft(Map<String, dynamic> draft) =>
      _write((reminders) {
        final saved = (draft['reminders'] as List)
            .cast<Map<String, dynamic>>()
            .map(
              (entry) => _reminder({
                ...entry,
                'id': const Uuid().v4(),
                'source': ReminderSource.voice.name,
                'alertStyle': AlertStyle.voiceAlarm.name,
                'status': ReminderStatus.upcoming.name,
                'items': (entry['items'] as List)
                    .map((label) => {'label': label})
                    .toList(),
              }),
            )
            .toList();
        reminders.insertAll(0, saved);
        return saved;
      });

  @override
  Future<Reminder> changeStatus(
    Reminder reminder,
    ReminderStatus status, {
    int? snoozeMinutes,
  }) => _write((reminders) {
    final saved = reminders.firstWhere((entry) => entry.id == reminder.id);
    if (status == ReminderStatus.snoozed) {
      if (snoozeMinutes == null || snoozeMinutes < 1 || snoozeMinutes > 1440) {
        throw const ReminderApiException(
          'Choose a snooze between 1 and 1440 minutes.',
        );
      }
      saved.snoozedUntil = DateTime.now().add(Duration(minutes: snoozeMinutes));
      saved.status = status;
    } else if (status == ReminderStatus.done && saved.isRepeating) {
      final nextEvent = saved.nextScheduledEvent();
      if (nextEvent != null) {
        saved.eventAt = nextEvent;
        saved.snoozedUntil = null;
        saved.status = ReminderStatus.upcoming;
      } else {
        saved.status = status;
      }
    } else {
      if (status == ReminderStatus.upcoming) {
        saved.snoozedUntil = null;
      }
      saved.status = status;
    }
    return saved;
  });

  @override
  Future<void> deleteReminder(Reminder reminder) async {
    await _write((reminders) {
      reminders.removeWhere((entry) => entry.id == reminder.id);
    });
    final externalId = reminder.externalId;
    if (externalId == null) return;
    // Remember deleted calendar events so the next sync does not add them back.
    final preferences = await SharedPreferences.getInstance();
    final deleted = await deletedExternalIds()
      ..remove(externalId)
      ..add(externalId);
    await preferences.setStringList(
      _deletedExternalIdsKey,
      deleted.skip(deleted.length > 500 ? deleted.length - 500 : 0).toList(),
    );
  }

  static const _deletedExternalIdsKey = 'deleted_external_ids';

  static Future<List<String>> deletedExternalIds() async {
    final preferences = await SharedPreferences.getInstance();
    return [...?preferences.getStringList(_deletedExternalIdsKey)];
  }

  /// Removes every reminder and to-do saved on this phone.
  Future<void> deleteAll() async {
    await _write((reminders) => reminders.clear());
    final preferences = await SharedPreferences.getInstance();
    await preferences.remove(_deletedExternalIdsKey);
  }

  Future<List<Reminder>> advanceDueRepeating({DateTime? now}) => _write((reminders) {
    final reference = now ?? DateTime.now();
    final updated = <Reminder>[];
    for (final reminder in reminders) {
      if (!reminder.isRepeating) continue;
      if (reminder.status == ReminderStatus.done) continue;
      if (reminder.nudgeAt.isAfter(reference)) continue;
      final nextEvent = reminder.nextScheduledEvent(now: reference);
      if (nextEvent != null) {
        reminder.eventAt = nextEvent;
        reminder.snoozedUntil = null;
        reminder.status = ReminderStatus.upcoming;
        updated.add(reminder);
      }
    }
    return updated;
  });

  Future<void> setChecklistItem(String id, int index, bool checked) =>
      _write((reminders) {
        reminders.firstWhere((entry) => entry.id == id).items[index].checked =
            checked;
      });

  Map<String, dynamic> _encode(Reminder reminder) => {
    'id': reminder.id,
    'title': reminder.title,
    'category': reminder.category.name,
    'eventAt': reminder.eventAt.toUtc().toIso8601String(),
    'leadMinutes': reminder.leadMinutes,
    'alertStyle': reminder.alertStyle.name,
    'schedule': reminder.schedule.name,
    'daysOfWeek': reminder.daysOfWeek,
    if (reminder.isTodo)
      'todoDate': DateFormat('yyyy-MM-dd', 'en_US').format(reminder.eventAt),
    'source': reminder.source.name,
    'status': reminder.status.name,
    'spokenText': reminder.spokenText,
    'snoozedUntil': reminder.snoozedUntil?.toUtc().toIso8601String(),
    'note': reminder.note,
    'items': reminder.items.map((item) => item.toJson()).toList(),
    'externalId': reminder.externalId,
    'joinUrl': reminder.joinUrl,
    'leaveTrigger': reminder.leaveTrigger,
    'syncTo': reminder.syncTo,
  };
}
