import 'package:flutter/material.dart';

import '../screens/apps_screen.dart';
import '../services/connected_apps_store.dart';
import '../theme/nudgilo_tokens.dart';
import 'nudgilo_common.dart';

class GoogleUpcomingItems extends StatelessWidget {
  const GoogleUpcomingItems({super.key});

  @override
  Widget build(BuildContext context) {
    final store = ConnectedAppsStore.instance;
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final now = DateTime.now();
        final rows = [
          for (final app in store.connectedApps)
            if (app.id == 'gcal' || app.id == 'gmail')
              for (final item in app.previews)
                if (app.id == 'gmail' || item.eventAt?.isAfter(now) == true)
                  (app: app, item: item),
        ];
        if (rows.isEmpty) return const SizedBox.shrink();

        return Padding(
          padding: const EdgeInsets.only(top: 16, bottom: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Upcoming events & bookings', style: NText.h3),
              const SizedBox(height: 8),
              NudgiloGroupCard(
                children: [
                  for (final (index, row) in rows.indexed) ...[
                    if (index > 0)
                      const Divider(height: 1, color: NColors.line),
                    ListTile(
                      leading: Icon(row.app.icon, color: row.app.color),
                      title: Text(row.item.title, style: NText.label),
                      subtitle: Text(
                        '${row.app.name} · ${row.item.subtitle}',
                        style: NText.caption,
                      ),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => AppDetailScreen(app: row.app),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}
