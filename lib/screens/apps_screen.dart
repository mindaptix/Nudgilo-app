import 'package:flutter/material.dart';

import '../services/connected_apps_store.dart';
import '../services/google_sync_service.dart';
import '../theme/nudgilo_tokens.dart';
import '../widgets/nudgilo_common.dart';

class ConnectedAppsScreen extends StatefulWidget {
  const ConnectedAppsScreen({super.key});

  @override
  State<ConnectedAppsScreen> createState() => _ConnectedAppsScreenState();
}

class _ConnectedAppsScreenState extends State<ConnectedAppsScreen> {
  final _store = ConnectedAppsStore.instance;
  String _query = '';

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _store,
      builder: (context, _) {
        final apps = _store.apps;
        final connectedCount = _store.connectedApps.length;
        final filtered = _query.isEmpty
            ? apps
            : apps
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
                      style: NText.h1.copyWith(
                        color: Colors.white,
                        height: 1.15,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Meetings flow in from your calendar. Travel & hotel bookings sync from your inbox.',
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
                  hintText: 'Search apps',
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
                          const Divider(
                            height: 1,
                            indent: 68,
                            color: NColors.line,
                          ),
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
                            child: Icon(
                              app.icon,
                              color: Colors.white,
                              size: 20,
                            ),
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
                                color: app.connected
                                    ? NColors.labs
                                    : NColors.brand,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => AppDetailScreen(app: app),
                            ),
                          ),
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
      },
    );
  }
}

class AppDetailScreen extends StatefulWidget {
  const AppDetailScreen({super.key, required this.app});

  final AppIntegration app;

  @override
  State<AppDetailScreen> createState() => _AppDetailScreenState();
}

class _AppDetailScreenState extends State<AppDetailScreen> {
  final _store = ConnectedAppsStore.instance;
  final Set<int> _addedIndexes = {};
  bool _connecting = false;
  bool _syncing = false;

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
    try {
      await _store.connectApp(widget.app);
      if (!mounted) return;
      Navigator.of(context, rootNavigator: false).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${widget.app.name} connected 🎉')),
      );
    } on GoogleSyncException catch (error) {
      if (!mounted) return;
      Navigator.of(context, rootNavigator: false).pop();
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error.message)));
    } catch (_) {
      if (!mounted) return;
      Navigator.of(context, rootNavigator: false).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not connect ${widget.app.name}.')),
      );
    } finally {
      if (mounted) setState(() => _connecting = false);
    }
  }

  Future<void> _syncNow() async {
    if (_syncing) return;
    setState(() => _syncing = true);
    try {
      final count = await _store.syncApp(widget.app);
      if (!mounted) return;
      _addedIndexes.clear();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            count == 0
                ? 'Synced just now · No new upcoming items'
                : 'Synced just now · $count ${count == 1 ? 'item' : 'items'} found',
          ),
        ),
      );
    } on GoogleSyncException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error.message)));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Sync failed. Try again.')));
    } finally {
      if (mounted) setState(() => _syncing = false);
    }
  }

  Future<void> _importItem(int index, AppPreviewItem item) async {
    try {
      await _store.importPreviewItem(item);
      if (!mounted) return;
      setState(() => _addedIndexes.add(index));
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Added "${item.title}" to reminders')),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not import reminder right now.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = widget.app;
    return ListenableBuilder(
      listenable: _store,
      builder: (context, _) {
        return Scaffold(
          backgroundColor: NColors.canvas,
          appBar: AppBar(
            title: Text(
              app.connected ? 'Settings' : 'Connect',
              style: NText.h2,
            ),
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
                  Text(
                    app.desc,
                    style: NText.body,
                    textAlign: TextAlign.center,
                  ),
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
                    title: Text(app.accountLabel, style: NText.label),
                    subtitle: Text(app.lastSyncedLabel, style: NText.caption),
                    trailing: TextButton.icon(
                      onPressed: _syncing ? null : _syncNow,
                      icon: _syncing
                          ? const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.sync_rounded, size: 16),
                      label: Text(_syncing ? 'Syncing' : 'Sync'),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                const Text('SETTINGS', style: NText.eyebrow),
                const SizedBox(height: 8),
                Container(
                  decoration: BoxDecoration(
                    color: NColors.white,
                    borderRadius: BorderRadius.circular(NRadius.lg),
                    border: Border.all(color: NColors.line),
                  ),
                  child: Column(
                    children: [
                      _DetailToggleRow(
                        title: 'Auto-import events',
                        subtitle: 'Create nudges automatically from new items',
                        value: app.autoImport,
                        onChanged: (v) =>
                            _store.updateSettings(app, autoImport: v),
                      ),
                      const Divider(height: 1, color: NColors.line),
                      _DetailToggleRow(
                        title: 'Smart heads-up',
                        subtitle: 'Nudge 10 min before scheduled events',
                        value: app.smartHeadsUp,
                        onChanged: (v) =>
                            _store.updateSettings(app, smartHeadsUp: v),
                      ),
                    ],
                  ),
                ),
                if (app.previews.isNotEmpty) ...[
                  const SizedBox(height: 18),
                  Text(
                    'UPCOMING FROM ${app.name.toUpperCase()}',
                    style: NText.eyebrow,
                  ),
                  const SizedBox(height: 8),
                  Material(
                    color: NColors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(NRadius.lg),
                      side: const BorderSide(color: NColors.line),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      children: [
                        for (final (idx, item) in app.previews.indexed) ...[
                          if (idx > 0)
                            const Divider(height: 1, color: NColors.line),
                          ListTile(
                            title: Text(item.title, style: NText.label),
                            subtitle: Text(item.subtitle, style: NText.caption),
                            trailing: _addedIndexes.contains(idx)
                                ? const Icon(
                                    Icons.check_circle_rounded,
                                    color: NColors.labs,
                                  )
                                : TextButton(
                                    onPressed: () => _importItem(idx, item),
                                    child: const Text('+ Add nudge'),
                                  ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 20),
                TextButton(
                  onPressed: () async {
                    await _store.disconnectApp(app);
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('${app.name} disconnected')),
                    );
                  },
                  child: Text(
                    'Disconnect ${app.name}',
                    style: NText.button.copyWith(color: NColors.travel),
                  ),
                ),
              ] else ...[
                const Text('WHAT YOU’LL GET', style: NText.eyebrow),
                const SizedBox(height: 10),
                for (final (icon, title, subtitle) in app.features) ...[
                  _FeatureCard(icon: icon, title: title, subtitle: subtitle),
                  const SizedBox(height: 8),
                ],
                const SizedBox(height: 10),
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
                      for (final (idx, perm) in app.permissions.indexed) ...[
                        if (idx > 0) const SizedBox(height: 8),
                        _PermBullet(text: perm),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  'You’ll sign in on ${app.name}’s own page. Nudgilo never sees your password.',
                  style: NText.caption.copyWith(
                    color: NColors.muted,
                    height: 1.5,
                  ),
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
      },
    );
  }
}

class _DetailToggleRow extends StatelessWidget {
  const _DetailToggleRow({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => onChanged(!value),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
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
            const SizedBox(width: 12),
            NudgiloToggle(value: value),
          ],
        ),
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
