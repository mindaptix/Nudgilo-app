import 'package:flutter/material.dart';

import '../models/reminder.dart';
import '../theme/nudgilo_tokens.dart';

class AppPreviewItem {
  const AppPreviewItem({
    required this.title,
    required this.subtitle,
    required this.category,
    required this.source,
    this.leadMinutes = 10,
    this.items = const [],
    this.hoursFromNow = 2,
  });

  final String title;
  final String subtitle;
  final ReminderCategory category;
  final ReminderSource source;
  final int leadMinutes;
  final List<String> items;
  final int hoursFromNow;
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
    this.lastSyncedLabel = 'Synced 2 min ago',
  });

  final String id;
  final String name;
  final String group;
  final String desc;
  final Color color;
  final IconData icon;
  final ReminderSource source;
  final String accountLabel;
  final List<(IconData, String, String)> features;
  final List<String> permissions;
  final List<AppPreviewItem> previews;
  bool connected;
  bool autoImport;
  bool smartHeadsUp;
  String lastSyncedLabel;
}

/// Shared state for connected third-party apps, settings, and synced previews.
class ConnectedAppsStore extends ChangeNotifier {
  ConnectedAppsStore._();

  static final ConnectedAppsStore instance = ConnectedAppsStore._();

  /// Optional callback wired by [MainShellScreen] to import a synced item as a reminder.
  Future<void> Function(Reminder reminder)? onImportReminder;

  final List<AppIntegration> apps = [
    AppIntegration(
      id: 'gcal',
      name: 'Google Calendar',
      group: 'Calendar & Email',
      desc: 'Import meetings and add nudges automatically',
      color: const Color(0xFF4285F4),
      icon: Icons.calendar_month_rounded,
      source: ReminderSource.googleCalendar,
      accountLabel: 'Work Calendar',
      connected: true,
      features: const [
        (
          Icons.auto_awesome_rounded,
          'Automatic meeting nudges',
          'Imports upcoming calendar invites with video links',
        ),
        (
          Icons.notifications_active_rounded,
          '10 min heads-up',
          'Spoken alert before meetings begin',
        ),
      ],
      permissions: const [
        'Read upcoming events from Google Calendar',
        'Detect meeting titles, times, and attendees',
      ],
      previews: const [
        AppPreviewItem(
          title: 'Product sync with Rahul',
          subtitle: 'Google Meet · 10 min heads-up',
          category: ReminderCategory.meeting,
          source: ReminderSource.googleCalendar,
          leadMinutes: 10,
          hoursFromNow: 1,
        ),
        AppPreviewItem(
          title: 'Weekly design review',
          subtitle: 'Team Calendar · 15 min heads-up',
          category: ReminderCategory.meeting,
          source: ReminderSource.googleCalendar,
          leadMinutes: 15,
          hoursFromNow: 4,
        ),
      ],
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
      connected: true,
      features: const [
        (
          Icons.confirmation_number_rounded,
          'Travel & hotel detection',
          'Finds tickets, PNRs, and checkout times in emails',
        ),
        (
          Icons.checklist_rounded,
          'Smart packing checklists',
          'Attaches charger, wallet, and key card reminders',
        ),
      ],
      permissions: const [
        'Read travel & booking confirmation emails',
        'Extract departure and checkout times',
      ],
      previews: const [
        AppPreviewItem(
          title: 'Bus arrives in Jaipur',
          subtitle: 'RedBus booking · 3 checklist items',
          category: ReminderCategory.travel,
          source: ReminderSource.gmail,
          leadMinutes: 10,
          items: ['Charger', 'Wallet', 'Earphones'],
          hoursFromNow: 5,
        ),
        AppPreviewItem(
          title: 'Hotel checkout',
          subtitle: 'Booking confirmation · 4 checklist items',
          category: ReminderCategory.hotel,
          source: ReminderSource.gmail,
          leadMinutes: 15,
          items: ['Charger', 'Wallet', 'Key card', 'Headphones'],
          hoursFromNow: 18,
        ),
      ],
    ),
    AppIntegration(
      id: 'outlook',
      name: 'Outlook',
      group: 'Calendar & Email',
      desc: 'Sync work meetings and reminders',
      color: const Color(0xFF0078D4),
      icon: Icons.mark_email_unread_rounded,
      source: ReminderSource.outlook,
      accountLabel: 'Work Outlook',
      features: const [
        (
          Icons.event_available_rounded,
          'Outlook calendar sync',
          'Imports Teams calls and office meetings',
        ),
        (
          Icons.notifications_active_rounded,
          '10 min heads-up',
          'Never miss a back-to-back work call',
        ),
      ],
      permissions: const [
        'Read upcoming Outlook calendar events',
        'Sync reminder completion status',
      ],
      previews: const [
        AppPreviewItem(
          title: 'Sprint planning call',
          subtitle: 'Microsoft Teams · 10 min heads-up',
          category: ReminderCategory.meeting,
          source: ReminderSource.outlook,
          leadMinutes: 10,
          hoursFromNow: 3,
        ),
      ],
    ),
    AppIntegration(
      id: 'slack',
      name: 'Slack',
      group: 'Team & Chat',
      desc: 'Turn saved messages into nudges & notify teams',
      color: const Color(0xFFE01E5A),
      icon: Icons.tag_rounded,
      source: ReminderSource.slack,
      accountLabel: 'Mindaptix Workspace',
      connected: true,
      features: const [
        (
          Icons.bookmark_rounded,
          'Saved messages → nudges',
          'Convert Slack “Remind me” items into spoken alerts',
        ),
        (
          Icons.campaign_rounded,
          'Team status updates',
          'Let channels know when you’re stepping into a call',
        ),
      ],
      permissions: const [
        'Read saved messages and mentions',
        'Post optional status updates on your behalf',
      ],
      previews: const [
        AppPreviewItem(
          title: 'Reply to #product-launch thread',
          subtitle: 'Saved in Slack · 5 min heads-up',
          category: ReminderCategory.personal,
          source: ReminderSource.slack,
          leadMinutes: 5,
          hoursFromNow: 2,
        ),
      ],
    ),
    AppIntegration(
      id: 'whatsapp',
      name: 'WhatsApp',
      group: 'Team & Chat',
      desc: 'Forward voice notes or get backup nudges',
      color: const Color(0xFF25D366),
      icon: Icons.chat_rounded,
      source: ReminderSource.manual,
      accountLabel: 'WhatsApp Bot',
      features: const [
        (
          Icons.mic_rounded,
          'Voice note to reminder',
          'Forward Hinglish voice notes to create nudges',
        ),
        (
          Icons.notifications_rounded,
          'Backup WhatsApp ping',
          'Get a backup message for critical travel alerts',
        ),
      ],
      permissions: const [
        'Receive forwarded messages and voice notes',
        'Send reminder confirmations to your number',
      ],
      previews: const [
        AppPreviewItem(
          title: 'Pick up dry cleaning',
          subtitle: 'Forwarded note · 15 min heads-up',
          category: ReminderCategory.personal,
          source: ReminderSource.manual,
          leadMinutes: 15,
          hoursFromNow: 3,
        ),
      ],
    ),
    AppIntegration(
      id: 'notion',
      name: 'Notion',
      group: 'Tasks & Notes',
      desc: 'Sync tasks with due dates into Nudgilo',
      color: NColors.ink,
      icon: Icons.article_rounded,
      source: ReminderSource.notion,
      accountLabel: 'Personal Workspace',
      features: const [
        (
          Icons.sync_rounded,
          'Two-way database sync',
          'Tasks with due dates become timed nudges',
        ),
        (
          Icons.check_circle_rounded,
          'Auto-complete in Notion',
          'Checking off a nudge marks the Notion task done',
        ),
      ],
      permissions: const [
        'Read tasks and due dates from selected databases',
        'Update task status when completed',
      ],
      previews: const [
        AppPreviewItem(
          title: 'Publish release notes in Notion',
          subtitle: 'Tasks DB · 10 min heads-up',
          category: ReminderCategory.personal,
          source: ReminderSource.notion,
          leadMinutes: 10,
          hoursFromNow: 6,
        ),
      ],
    ),
    AppIntegration(
      id: 'todoist',
      name: 'Todoist',
      group: 'Tasks & Notes',
      desc: 'Two-way sync for daily tasks',
      color: const Color(0xFFE44332),
      icon: Icons.check_circle_rounded,
      source: ReminderSource.todoist,
      accountLabel: 'Todoist Account',
      features: const [
        (
          Icons.today_rounded,
          'Today & Inbox sync',
          'Pulls scheduled Todoist tasks into your timeline',
        ),
        (
          Icons.volume_up_rounded,
          'Spoken reminders',
          'Hear your Todoist tasks out loud when due',
        ),
      ],
      permissions: const [
        'Read your Todoist tasks and due times',
        'Mark Todoist tasks complete when done',
      ],
      previews: const [
        AppPreviewItem(
          title: 'Pay electricity bill',
          subtitle: 'Todoist Inbox · 10 min heads-up',
          category: ReminderCategory.personal,
          source: ReminderSource.todoist,
          leadMinutes: 10,
          hoursFromNow: 4,
        ),
      ],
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

  void setConnected(AppIntegration app, bool value) {
    app.connected = value;
    if (value) {
      app.lastSyncedLabel = 'Synced just now';
    }
    notifyListeners();
  }

  void updateSettings(
    AppIntegration app, {
    bool? autoImport,
    bool? smartHeadsUp,
  }) {
    if (autoImport != null) app.autoImport = autoImport;
    if (smartHeadsUp != null) app.smartHeadsUp = smartHeadsUp;
    notifyListeners();
  }

  void markSynced(AppIntegration app) {
    app.lastSyncedLabel = 'Synced just now';
    notifyListeners();
  }

  Future<void> importPreviewItem(AppPreviewItem item) async {
    final handler = onImportReminder;
    if (handler == null) return;
    final reminder = Reminder(
      id: 'sync-${item.source.name}-${DateTime.now().millisecondsSinceEpoch}',
      title: item.title,
      category: item.category,
      eventAt: DateTime.now().add(Duration(hours: item.hoursFromNow)),
      leadMinutes: item.leadMinutes,
      items: item.items
          .map((label) => ChecklistItem(label: label, checked: false))
          .toList(),
      source: item.source,
    );
    await handler(reminder);
  }
}
