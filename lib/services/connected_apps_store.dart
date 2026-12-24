import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/reminder.dart';
import '../theme/nudgilo_tokens.dart';
import 'google_sync_service.dart';
import 'reminder_api.dart';

class AppPreviewItem {
  const AppPreviewItem({
    required this.title,
    required this.subtitle,
    required this.category,
    required this.source,
    this.leadMinutes = 10,
    this.items = const [],
    this.hoursFromNow = 2,
    this.eventAt,
    this.externalId,
    this.joinUrl,
  });

  final String title;
  final String subtitle;
  final ReminderCategory category;
  final ReminderSource source;
  final int leadMinutes;
  final List<String> items;
  final int hoursFromNow;
  final DateTime? eventAt;
  final String? externalId;
  final String? joinUrl;
}

class AppIntegration {
  AppIntegration({
    required this.id,
    required this.name,
    required this.group,
    required this.desc,
    required this.color,
    required this.icon,
    required this.source,
    required this.accountLabel,
    required this.features,
    required this.permissions,
    required this.previews,
    this.connected = false,
    this.autoImport = true,
    this.smartHeadsUp = true,
    this.lastSyncedLabel = 'Not synced yet',
  });

  final String id;
  final String name;
  final String group;
  final String desc;
  final Color color;
  final IconData icon;
  final ReminderSource source;
  String accountLabel;
  final List<(IconData, String, String)> features;
  final List<String> permissions;
  List<AppPreviewItem> previews;
  bool connected;
  bool autoImport;
  bool smartHeadsUp;
  String lastSyncedLabel;
}

/// Shared state for connected third-party apps, settings, and live Google sync.
class ConnectedAppsStore extends ChangeNotifier {
  ConnectedAppsStore._();

  static final ConnectedAppsStore instance = ConnectedAppsStore._();

  final GoogleSyncService _googleSync = GoogleSyncService();

  /// Optional callback wired by [MainShellScreen] to import a synced item as a reminder.
  Future<void> Function(Reminder reminder)? onImportReminder;

  bool _loaded = false;

  final List<AppIntegration> apps = [
    AppIntegration(
      id: 'gcal',
      name: 'Google Calendar',
      group: 'Calendar & Email',
      desc: 'Import meetings and add nudges automatically',
      color: const Color(0xFF4285F4),
      icon: Icons.calendar_month_rounded,
      source: ReminderSource.googleCalendar,
      accountLabel: 'Google Calendar',
      features: const [
        (
          Icons.auto_awesome_rounded,
          'Automatic meeting nudges',
          'Imports upcoming calendar invites from your Google account',
        ),
        (
          Icons.notifications_active_rounded,
          '10 min heads-up',
          'Spoken alert before meetings begin',
        ),
      ],
      permissions: const [
        'Read upcoming events from Google Calendar (calendar.readonly)',
        'Detect meeting titles, times, and locations',
      ],
      previews: const [],
    ),
    AppIntegration(
      id: 'gmail',
      name: 'Gmail',
      group: 'Calendar & Email',
      desc: 'Detect bus, train, flight & hotel bookings',
      color: const Color(0xFFEA4335),
      icon: Icons.mail_rounded,
      source: ReminderSource.gmail,
      accountLabel: 'Personal Gmail',
      features: const [
        (
          Icons.confirmation_number_rounded,
          'Travel & hotel detection',
          'Scans recent emails for tickets, PNRs, and checkout times',
        ),
        (
          Icons.checklist_rounded,
          'Smart packing checklists',
          'Attaches charger, wallet, and key card reminders',
        ),
      ],
      permissions: const [
        'Read recent booking emails in Gmail (gmail.readonly)',
        'Extract travel and hotel confirmation subjects',
      ],
      previews: const [],
    ),
  ];

  List<AppIntegration> get connectedApps =>
      apps.where((a) => a.connected).toList();

  AppIntegration? byId(String id) {
    for (final app in apps) {
      if (app.id == id) return app;
    }
    return null;
  }

  Future<void> loadPersisted() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      for (final app in apps) {
        app.connected = prefs.getBool('app.${app.id}.connected') ?? false;
        app.autoImport = prefs.getBool('app.${app.id}.autoImport') ?? true;
        app.smartHeadsUp = prefs.getBool('app.${app.id}.smartHeadsUp') ?? true;
        final savedLabel = prefs.getString('app.${app.id}.accountLabel');
        if (savedLabel != null && savedLabel.isNotEmpty) {
          app.accountLabel = savedLabel;
        }
        if (app.connected) {
          app.lastSyncedLabel =
              prefs.getString('app.${app.id}.lastSyncedLabel') ??
              'Synced recently';
        }
      }
      notifyListeners();
    } on MissingPluginException {
      // Skip persistence in widget tests without SharedPreferences plugin.
    } catch (_) {}
  }

  Future<void> _persistApp(AppIntegration app) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('app.${app.id}.connected', app.connected);
      await prefs.setBool('app.${app.id}.autoImport', app.autoImport);
      await prefs.setBool('app.${app.id}.smartHeadsUp', app.smartHeadsUp);
      await prefs.setString('app.${app.id}.accountLabel', app.accountLabel);
      await prefs.setString(
        'app.${app.id}.lastSyncedLabel',
        app.lastSyncedLabel,
      );
    } on MissingPluginException {
      // Ignore in widget tests.
    } catch (_) {}
  }

  /// Connects [app]. Uses real Google OAuth + REST APIs for `gcal` and `gmail`.
  Future<void> connectApp(AppIntegration app) async {
    if (app.id == 'gcal') {
      final result = await _googleSync.syncCalendar();
      app.accountLabel = result.email;
      app.previews = result.items;
      await _importCalendarItems(app);
      app.connected = true;
      app.lastSyncedLabel = 'Synced just now';
    } else if (app.id == 'gmail') {
      final result = await _googleSync.syncGmailBookings();
      app.accountLabel = result.email;
      app.previews = result.items;
      app.connected = true;
      app.lastSyncedLabel = 'Synced just now';
    } else {
      app.connected = true;
      app.lastSyncedLabel = 'Synced just now';
    }
    await _persistApp(app);
    notifyListeners();
  }

  /// Re-syncs [app] and returns the number of fetched items.
  Future<int> syncApp(AppIntegration app) async {
    if (app.id == 'gcal') {
      final result = await _googleSync.syncCalendar();
      app.accountLabel = result.email;
      app.previews = result.items;
      await _importCalendarItems(app);
    } else if (app.id == 'gmail') {
      final result = await _googleSync.syncGmailBookings();
      app.accountLabel = result.email;
      app.previews = result.items;
    }
    app.lastSyncedLabel = 'Synced just now';
    await _persistApp(app);
    notifyListeners();
    return app.previews.length;
  }

  bool _refreshingPreviews = false;

  Future<void> refreshGooglePreviews() async {
    if (_refreshingPreviews) return;
    _refreshingPreviews = true;
    try {
      await loadPersisted();
      for (final app in connectedApps) {
        if (app.id != 'gcal' && app.id != 'gmail') continue;
        final email = app.accountLabel;
        final previous = app.previews;
        try {
          final result = app.id == 'gcal'
              ? await _googleSync.syncCalendar(connectedEmail: email)
              : await _googleSync.syncGmailBookings(connectedEmail: email);
          if (!app.connected ||
              app.accountLabel != email ||
              !identical(previous, app.previews)) {
            continue;
          }
          app.previews = result.items;
          app.lastSyncedLabel = 'Synced just now';
          notifyListeners();
        } catch (_) {
          // A manual sync can prompt for permission if the grant expired.
        }
      }
    } finally {
      _refreshingPreviews = false;
    }
  }

  Future<void> disconnectApp(AppIntegration app) async {
    app.connected = false;
    app.lastSyncedLabel = 'Not synced yet';
    if (app.id == 'gcal' || app.id == 'gmail') {
      app.previews = const [];
      final gcalOn = byId('gcal')?.connected ?? false;
      final gmailOn = byId('gmail')?.connected ?? false;
      if (!gcalOn && !gmailOn) {
        await _googleSync.signOut();
      }
    }
    await _persistApp(app);
    notifyListeners();
  }

  /// Disconnects every app and forgets its account. Used by account deletion.
  Future<void> forgetAll() async {
    for (final app in connectedApps.toList()) {
      app.accountLabel = app.name;
      await disconnectApp(app);
    }
  }

  Future<void> updateSettings(
    AppIntegration app, {
    bool? autoImport,
    bool? smartHeadsUp,
  }) async {
    if (autoImport != null) app.autoImport = autoImport;
    if (smartHeadsUp != null) app.smartHeadsUp = smartHeadsUp;
    await _persistApp(app);
    notifyListeners();
  }

  Future<void> _importCalendarItems(AppIntegration app) async {
    if (!app.autoImport) return;
    final deleted = await LocalReminderApi.deletedExternalIds();
    for (final item in app.previews) {
      if (deleted.contains(item.externalId)) continue;
      await importPreviewItem(item);
    }
  }

  Future<void> importPreviewItem(AppPreviewItem item) async {
    final handler = onImportReminder;
    if (handler == null) return;
    final reminder = Reminder(
      id: 'sync-${item.source.name}-${DateTime.now().millisecondsSinceEpoch}',
      title: item.title,
      category: item.category,
      eventAt:
          item.eventAt ??
          DateTime.now().add(Duration(hours: item.hoursFromNow)),
      leadMinutes: item.leadMinutes,
      items: item.items
          .map((label) => ChecklistItem(label: label, checked: false))
          .toList(),
      source: item.source,
      externalId: item.externalId,
      joinUrl: item.joinUrl,
    );
    await handler(reminder);
  }
}
