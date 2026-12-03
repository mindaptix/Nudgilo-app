import 'package:flutter/material.dart';

import '../theme/nudgilo_tokens.dart';

class AppIntegration {
  AppIntegration({
    required this.id,
    required this.name,
    required this.group,
    required this.desc,
    required this.color,
    required this.icon,
    this.connected = false,
  });

  final String id;
  final String name;
  final String group;
  final String desc;
  final Color color;
  final IconData icon;
  bool connected;
}

class ConnectedAppsScreen extends StatefulWidget {
  const ConnectedAppsScreen({super.key});

  @override
  State<ConnectedAppsScreen> createState() => _ConnectedAppsScreenState();
}

class _ConnectedAppsScreenState extends State<ConnectedAppsScreen> {
  final List<AppIntegration> _apps = [
    AppIntegration(
      id: 'gcal',
      name: 'Google Calendar',
      group: 'Calendar & Email',
      desc: 'Import meetings and add nudges automatically',
      color: const Color(0xFF4285F4),
      icon: Icons.calendar_month_rounded,
    ),
    AppIntegration(
      id: 'gmail',
      name: 'Gmail',
      group: 'Calendar & Email',
      desc: 'Detect bus, train, flight & hotel bookings',
      color: const Color(0xFFEA4335),
      icon: Icons.mail_rounded,
    ),
    AppIntegration(
      id: 'outlook',
      name: 'Outlook',
      group: 'Calendar & Email',
      desc: 'Sync work meetings and reminders',
      color: const Color(0xFF0078D4),
      icon: Icons.mark_email_unread_rounded,
    ),
    AppIntegration(
      id: 'slack',
      name: 'Slack',
      group: 'Team & Chat',
      desc: 'Turn saved messages into nudges & notify teams',
      color: const Color(0xFFE01E5A),
      icon: Icons.tag_rounded,
    ),
    AppIntegration(
      id: 'whatsapp',
      name: 'WhatsApp',
      group: 'Team & Chat',
      desc: 'Forward voice notes or get backup nudges',
      color: const Color(0xFF25D366),
      icon: Icons.chat_rounded,
    ),
    AppIntegration(
      id: 'notion',
      name: 'Notion',
      group: 'Tasks & Notes',
      desc: 'Sync tasks with due dates into Nudgilo',
      color: NColors.ink,
      icon: Icons.article_rounded,
    ),
    AppIntegration(
      id: 'todoist',
      name: 'Todoist',
      group: 'Tasks & Notes',
      desc: 'Two-way sync for daily tasks',
      color: const Color(0xFFE44332),
      icon: Icons.check_circle_rounded,
    ),
  ];

  String _query = '';

  @override
  Widget build(BuildContext context) {
    final connectedCount = _apps.where((a) => a.connected).length;
    final filtered = _query.isEmpty
        ? _apps
        : _apps
              .where(
                (a) =>
                    a.name.toLowerCase().contains(_query.toLowerCase()) ||
                    a.desc.toLowerCase().contains(_query.toLowerCase()),
              )
              .toList();
    final groups = filtered.map((a) => a.group).toSet().toList();

    return Scaffold(
      backgroundColor: NColors.canvas,
      appBar: AppBar(
        title: const Text('Connected apps', style: NText.h2),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(22, 8, 22, 32),
        children: [
          // Indigo Hero
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: NColors.heroCard,
              borderRadius: BorderRadius.circular(NRadius.xl),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    '$connectedCount CONNECTED',
                    style: NText.eyebrow.copyWith(
                      color: Colors.white,
                      fontSize: 9.5,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Nudgilo works\nwhere you work.',
                  style: NText.h1.copyWith(color: Colors.white, height: 1.15),
                ),
                const SizedBox(height: 8),
                Text(
                  'Meetings flow in from your calendar. Nudges reach you on Slack or WhatsApp.',
                  style: NText.caption.copyWith(
                    color: Colors.white.withValues(alpha: 0.85),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Search
          TextField(
            onChanged: (v) => setState(() => _query = v),
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search, color: NColors.muted),
              hintText: 'Search 40+ apps',
              filled: true,
              fillColor: NColors.white,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(NRadius.md),
                borderSide: const BorderSide(color: NColors.line),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(NRadius.md),
                borderSide: const BorderSide(color: NColors.line),
              ),
            ),
          ),
          const SizedBox(height: 18),

          for (final g in groups) ...[
            Text(g.toUpperCase(), style: NText.eyebrow),
            const SizedBox(height: 8),
            Material(
              color: NColors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(NRadius.lg),
                side: const BorderSide(color: NColors.line),
              ),
              child: Column(
                children: [
                  for (final (idx, app)
                      in filtered.where((a) => a.group == g).indexed) ...[
                    if (idx > 0)
                      const Divider(height: 1, indent: 68, color: NColors.line),
                    ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 4,
                      ),
                      leading: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: app.color,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(app.icon, color: Colors.white, size: 20),
                      ),
                      title: Text(app.name, style: NText.label),
                      subtitle: Text(app.desc, style: NText.caption),
                      trailing: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: app.connected
                              ? NColors.labsBg
                              : NColors.brandSoft,
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: Text(
                          app.connected ? '● Connected' : 'Connect',
                          style: NText.caption.copyWith(
                            color: app.connected ? NColors.labs : NColors.brand,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      onTap: () async {
                        await Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => AppDetailScreen(
                              app: app,
                              onChanged: () => setState(() {}),
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 18),
          ],
        ],
      ),
    );
  }
}

class AppDetailScreen extends StatefulWidget {
  const AppDetailScreen({
    super.key,
    required this.app,
    required this.onChanged,
  });

  final AppIntegration app;
  final VoidCallback onChanged;

  @override
  State<AppDetailScreen> createState() => _AppDetailScreenState();
}

class _AppDetailScreenState extends State<AppDetailScreen> {
  bool _autoImport = true;
  bool _quickNudge = true;
  bool _connecting = false;

  Future<void> _connectApp() async {
    if (_connecting) return;
    setState(() => _connecting = true);
    showModalBottomSheet<void>(
      context: context,
      isDismissible: false,
      enableDrag: false,
      backgroundColor: Colors.transparent,
      builder: (_) => _OAuthConnectingSheet(app: widget.app),
    );
    await Future<void>.delayed(const Duration(milliseconds: 1400));
    if (!mounted) return;
    Navigator.of(context, rootNavigator: false).pop();
    setState(() {
      _connecting = false;
      widget.app.connected = true;
    });
    widget.onChanged();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('${widget.app.name} connected 🎉')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final app = widget.app;
    return Scaffold(
      backgroundColor: NColors.canvas,
      appBar: AppBar(
        title: Text(app.connected ? 'Settings' : 'Connect', style: NText.h2),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: ListView(
        padding: const EdgeInsets.all(22),
        children: [
          Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: Image.asset(
                      'assets/brand/logo_mark_indigo.png',
                      width: 54,
                      height: 54,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Icon(
                    app.connected ? Icons.sync_rounded : Icons.add_rounded,
                    color: NColors.muted,
                  ),
                  const SizedBox(width: 14),
                  Container(
                    width: 54,
                    height: 54,
                    decoration: BoxDecoration(
                      color: app.color,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Icon(app.icon, color: Colors.white, size: 28),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text(app.name, style: NText.h1),
              if (app.connected) ...[
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: NColors.labsBg,
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text(
                    '● Connected',
                    style: NText.caption.copyWith(
                      color: NColors.labs,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 8),
              Text(app.desc, style: NText.body, textAlign: TextAlign.center),
            ],
          ),
          const SizedBox(height: 24),
          if (app.connected) ...[
            Material(
              color: NColors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(NRadius.lg),
                side: const BorderSide(color: NColors.line),
              ),
              child: ListTile(
                leading: Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: app.color,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(app.icon, color: Colors.white, size: 18),
                ),
                title: const Text('Work account', style: NText.label),
                subtitle: const Text(
                  'Last synced 2 min ago',
                  style: NText.caption,
                ),
                trailing: TextButton.icon(
                  onPressed: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Synced just now')),
                    );
                  },
                  icon: const Icon(Icons.sync_rounded, size: 16),
                  label: const Text('Sync'),
                ),
              ),
            ),
            const SizedBox(height: 18),
            const Text('SETTINGS', style: NText.eyebrow),
            const SizedBox(height: 8),
            Material(
              color: NColors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(NRadius.lg),
                side: const BorderSide(color: NColors.line),
              ),
              child: Column(
                children: [
                  SwitchListTile(
                    value: _autoImport,
                    activeThumbColor: NColors.brand,
                    title: const Text('Auto-import events', style: NText.label),
                    subtitle: const Text(
                      'Create nudges automatically from new items',
                      style: NText.caption,
                    ),
                    onChanged: (v) => setState(() => _autoImport = v),
                  ),
                  const Divider(height: 1, indent: 16, color: NColors.line),
                  SwitchListTile(
                    value: _quickNudge,
                    activeThumbColor: NColors.brand,
                    title: const Text('Smart heads-up', style: NText.label),
                    subtitle: const Text(
                      'Nudge 10 min before scheduled events',
                      style: NText.caption,
                    ),
                    onChanged: (v) => setState(() => _quickNudge = v),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            TextButton(
              onPressed: () {
                setState(() => app.connected = false);
                widget.onChanged();
              },
              child: Text(
                'Disconnect ${app.name}',
                style: NText.button.copyWith(color: NColors.travel),
              ),
            ),
          ] else ...[
            const Text('WHAT YOU’LL GET', style: NText.eyebrow),
            const SizedBox(height: 10),
            const _FeatureCard(
              icon: Icons.auto_awesome_rounded,
              title: 'Automatic nudges',
              subtitle: 'Turns upcoming events and messages into timed nudges',
            ),
            const SizedBox(height: 8),
            const _FeatureCard(
              icon: Icons.notifications_active_rounded,
              title: '10 min heads-up',
              subtitle: 'Spoken alerts before meetings, travel, or deadlines',
            ),
            const SizedBox(height: 18),
            const Text('NUDGILO WILL BE ABLE TO', style: NText.eyebrow),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: NColors.white,
                borderRadius: BorderRadius.circular(NRadius.lg),
                border: Border.all(color: NColors.line),
              ),
              child: Column(
                children: [
                  _PermBullet(text: 'Read upcoming items from ${app.name}'),
                  const SizedBox(height: 8),
                  const _PermBullet(text: 'Sync completion status back'),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'You’ll sign in on ${app.name}’s own page. Nudgilo never sees your password.',
              style: NText.caption.copyWith(color: NColors.muted, height: 1.5),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              height: NSpace.buttonHeight,
              child: ElevatedButton.icon(
                onPressed: _connecting ? null : _connectApp,
                icon: const Icon(Icons.power_rounded, size: 18),
                label: Text('Connect ${app.name}'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: app.color,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(NRadius.button),
                  ),
                  textStyle: NText.button,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _FeatureCard extends StatelessWidget {
  const _FeatureCard({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: NColors.white,
        borderRadius: BorderRadius.circular(NRadius.md),
        border: Border.all(color: NColors.line),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: NColors.brandSoft,
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(icon, color: NColors.brand, size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: NText.label),
                const SizedBox(height: 2),
                Text(subtitle, style: NText.caption),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PermBullet extends StatelessWidget {
  const _PermBullet({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Icon(Icons.check_circle_rounded, color: NColors.labs, size: 18),
        const SizedBox(width: 10),
        Expanded(child: Text(text, style: NText.body.copyWith(fontSize: 13))),
      ],
    );
  }
}

class _OAuthConnectingSheet extends StatelessWidget {
  const _OAuthConnectingSheet({required this.app});

  final AppIntegration app;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(24, 14, 24, 34),
      decoration: const BoxDecoration(
        color: NColors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: NColors.line,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          const SizedBox(height: 24),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Image.asset(
                  'assets/brand/logo_mark_indigo.png',
                  width: 48,
                  height: 48,
                ),
              ),
              const SizedBox(width: 14),
              const SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  color: NColors.brand,
                ),
              ),
              const SizedBox(width: 14),
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: app.color,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(app.icon, color: Colors.white, size: 24),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Text('Opening ${app.name}…', style: NText.h2),
          const SizedBox(height: 8),
          Text(
            'Pick your account and approve access there. You’ll come right back here.',
            style: NText.body.copyWith(color: NColors.muted, fontSize: 13),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
