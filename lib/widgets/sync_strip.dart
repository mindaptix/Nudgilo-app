import 'package:flutter/material.dart';

import '../services/connected_apps_store.dart';
import '../theme/nudgilo_tokens.dart';

class SyncStrip extends StatelessWidget {
  final VoidCallback onTap;

  const SyncStrip({super.key, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: ConnectedAppsStore.instance,
      builder: (context, _) {
        final connected = ConnectedAppsStore.instance.connectedApps;
        final visible = connected.take(3).toList();
        final stackWidth = visible.isEmpty
            ? 34.0
            : 30.0 + (visible.length - 1) * 21.0;

        final title = connected.isEmpty
            ? 'Connect your apps'
            : 'Synced with ${connected.length} ${connected.length == 1 ? 'app' : 'apps'}';
        final subtitle = connected.isEmpty
            ? 'Calendar, Gmail, Slack, WhatsApp & more'
            : connected.take(3).map((a) => a.name).join(' · ');

        return GestureDetector(
          onTap: onTap,
          child: Container(
            margin: const EdgeInsets.only(top: 12),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
            decoration: BoxDecoration(
              color: NColors.white,
              borderRadius: BorderRadius.circular(NRadius.md),
              border: Border.all(color: NColors.line),
            ),
            child: Row(
              children: [
                SizedBox(
                  width: stackWidth,
                  height: 30,
                  child: visible.isEmpty
                      ? const _AppSquareTile(
                          NColors.brandSoft,
                          Icon(
                            Icons.add_rounded,
                            color: NColors.brand,
                            size: 16,
                          ),
                        )
                      : Stack(
                          children: [
                            for (final (idx, app) in visible.indexed)
                              Positioned(
                                left: idx * 21.0,
                                child: _AppSquareTile(
                                  app.color,
                                  Icon(
                                    app.icon,
                                    color: Colors.white,
                                    size: 14,
                                  ),
                                ),
                              ),
                          ],
                        ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: NText.label.copyWith(
                          color: NColors.ink,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        subtitle,
                        style: NText.caption,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: connected.isEmpty ? NColors.muted : NColors.labs,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: (connected.isEmpty ? NColors.muted : NColors.labs)
                            .withValues(alpha: 0.2),
                        spreadRadius: 4,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _AppSquareTile extends StatelessWidget {
  final Color color;
  final Widget child;

  const _AppSquareTile(this.color, this.child);

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 30,
      height: 30,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: Colors.white, width: 2),
      ),
      child: Center(child: child),
    );
  }
}
