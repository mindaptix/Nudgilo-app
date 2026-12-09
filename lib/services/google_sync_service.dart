import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';

import '../models/reminder.dart';
import '../theme/nudgilo_tokens.dart';
import 'connected_apps_store.dart';

class GoogleSyncException implements Exception {
  const GoogleSyncException(this.message);
  final String message;

  @override
  String toString() => message;
}

class GoogleSyncResult {
  const GoogleSyncResult({
    required this.email,
    required this.items,
  });

  final String email;
  final List<AppPreviewItem> items;
}

/// Real Google Sign-In + Google Calendar & Gmail REST API client.
class GoogleSyncService {
  GoogleSyncService({http.Client? client})
    : _client = client ?? http.Client();

  static const calendarScope =
      'https://www.googleapis.com/auth/calendar.readonly';
  static const gmailScope = 'https://www.googleapis.com/auth/gmail.readonly';

  static const _iosClientId = String.fromEnvironment('GOOGLE_IOS_CLIENT_ID');
  static const _serverClientId = String.fromEnvironment(
    'GOOGLE_SERVER_CLIENT_ID',
  );

  final http.Client _client;
  bool _initialized = false;
  GoogleSignInAccount? _account;

  String? get signedInEmail => _account?.email;

  Future<void> _ensureInitialized() async {
    if (_initialized) return;
    final clientId = (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS && _iosClientId.isNotEmpty)
        ? _iosClientId
        : null;
    final serverClientId = _serverClientId.isNotEmpty ? _serverClientId : null;
    await GoogleSignIn.instance.initialize(
      clientId: clientId,
      serverClientId: serverClientId,
    );
    _initialized = true;
  }

  Future<GoogleSignInAccount> _authenticate(List<String> scopes) async {
    await _ensureInitialized();
    try {
      final existing =
          _account ??
          await GoogleSignIn.instance.attemptLightweightAuthentication();
      if (existing != null) {
        _account = existing;
        return existing;
      }
      final account = await GoogleSignIn.instance.authenticate(
        scopeHint: scopes,
      );
      _account = account;
      return account;
    } on GoogleSignInException catch (error) {
      if (error.code == GoogleSignInExceptionCode.canceled) {
        throw const GoogleSyncException('Google sign-in was cancelled.');
      }
      throw GoogleSyncException(
        error.description ??
            'Google Sign-In failed. Add your OAuth Client ID / GoogleService-Info.plist configuration.',
      );
    } catch (error) {
      throw GoogleSyncException(
        'Google Sign-In is not configured on this build ($error).',
      );
    }
  }

  Future<Map<String, String>> _authHeaders(List<String> scopes) async {
    final account = await _authenticate(scopes);
    try {
      final headers = await account.authorizationClient.authorizationHeaders(
        scopes,
        promptIfNecessary: true,
      );
      if (headers == null) {
        throw const GoogleSyncException(
          'Google authorization was not granted for the requested scopes.',
        );
      }
      return headers;
    } on GoogleSignInException catch (error) {
      if (error.code == GoogleSignInExceptionCode.canceled) {
        throw const GoogleSyncException('Permission grant was cancelled.');
      }
      throw GoogleSyncException(
        error.description ?? 'Could not authorize Google API access.',
      );
    }
  }

  /// Signs in (if needed) and fetches upcoming primary Google Calendar events.
  Future<GoogleSyncResult> syncCalendar() async {
    final headers = await _authHeaders(const [calendarScope]);
    final nowUtc = DateTime.now().toUtc().toIso8601String();
    final uri = Uri.https(
      'www.googleapis.com',
      '/calendar/v3/calendars/primary/events',
      {
        'timeMin': nowUtc,
        'singleEvents': 'true',
        'orderBy': 'startTime',
        'maxResults': '12',
      },
    );
    final response = await _client
        .get(uri, headers: headers)
        .timeout(const Duration(seconds: 20));
    if (response.statusCode >= 400) {
      throw GoogleSyncException(
        'Google Calendar returned ${response.statusCode}.',
      );
    }
    final data = jsonDecode(utf8.decode(response.bodyBytes))
        as Map<String, dynamic>;
    final rawItems = (data['items'] as List? ?? const [])
        .cast<Map<String, dynamic>>();
    final items = <AppPreviewItem>[];
    for (final ev in rawItems) {
      final summary = (ev['summary'] as String?)?.trim();
      if (summary == null || summary.isEmpty) continue;
      final start = ev['start'] as Map<String, dynamic>?;
      final startStr =
          (start?['dateTime'] ?? start?['date']) as String?;
      if (startStr == null) continue;
      final parsed = DateTime.tryParse(startStr)?.toLocal();
      if (parsed == null) continue;
      final timeLabel = DateFormat('EEE, d MMM · h:mm a').format(parsed);
      final location = (ev['location'] as String?)?.trim();
      items.add(
        AppPreviewItem(
          title: summary,
          subtitle: location != null && location.isNotEmpty
              ? '$timeLabel · $location'
              : '$timeLabel · 10 min heads-up',
          category: ReminderCategory.meeting,
          source: ReminderSource.googleCalendar,
          leadMinutes: 10,
          eventAt: parsed,
        ),
      );
    }
    return GoogleSyncResult(
      email: _account?.email ?? 'Google account',
      items: items,
    );
  }

  /// Signs in (if needed) and scans recent Gmail messages for travel/hotel bookings.
  Future<GoogleSyncResult> syncGmailBookings() async {
    final headers = await _authHeaders(const [gmailScope]);
    final listUri = Uri.https(
      'gmail.googleapis.com',
      '/gmail/v1/users/me/messages',
      {
        'q': '(flight OR bus OR train OR hotel OR booking OR checkout) newer_than:21d',
        'maxResults': '8',
      },
    );
    final listResp = await _client
        .get(listUri, headers: headers)
        .timeout(const Duration(seconds: 20));
    if (listResp.statusCode >= 400) {
      throw GoogleSyncException('Gmail API returned ${listResp.statusCode}.');
    }
    final listData = jsonDecode(utf8.decode(listResp.bodyBytes))
        as Map<String, dynamic>;
    final refs = (listData['messages'] as List? ?? const [])
        .cast<Map<String, dynamic>>();

    final items = <AppPreviewItem>[];
    for (final ref in refs.take(6)) {
      final id = ref['id'] as String?;
      if (id == null) continue;
      final msgUri = Uri.https(
        'gmail.googleapis.com',
        '/gmail/v1/users/me/messages/$id',
        {
          'format': 'metadata',
          'metadataHeaders': ['Subject', 'From'],
        },
      );
      final msgResp = await _client
          .get(msgUri, headers: headers)
          .timeout(const Duration(seconds: 15));
      if (msgResp.statusCode >= 400) continue;
      final msgData = jsonDecode(utf8.decode(msgResp.bodyBytes))
          as Map<String, dynamic>;
      final payload = msgData['payload'] as Map<String, dynamic>?;
      final msgHeaders = (payload?['headers'] as List? ?? const [])
          .cast<Map<String, dynamic>>();
      String subject = 'Travel or booking update';
      String from = 'Gmail';
      for (final h in msgHeaders) {
        final name = (h['name'] as String?)?.toLowerCase();
        final value = (h['value'] as String?)?.trim();
        if (name == 'subject' && value != null && value.isNotEmpty) {
          subject = value;
        } else if (name == 'from' && value != null && value.isNotEmpty) {
          from = value.split('<').first.trim().replaceAll('"', '');
        }
      }
      final lower = subject.toLowerCase();
      final isHotel = lower.contains('hotel') || lower.contains('checkout') || lower.contains('stay');
      items.add(
        AppPreviewItem(
          title: subject,
          subtitle: 'From $from · 15 min heads-up',
          category: isHotel ? ReminderCategory.hotel : ReminderCategory.travel,
          source: ReminderSource.gmail,
          leadMinutes: 15,
          items: isHotel
              ? const ['Charger', 'Wallet', 'Key card', 'Headphones']
              : const ['Charger', 'Wallet', 'Earphones'],
          hoursFromNow: 6,
        ),
      );
    }
    return GoogleSyncResult(
      email: _account?.email ?? 'Google account',
      items: items,
    );
  }

  Future<void> signOut() async {
    _account = null;
    try {
      await _ensureInitialized();
      await GoogleSignIn.instance.signOut();
    } catch (_) {}
  }
}
