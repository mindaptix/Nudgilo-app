import 'package:flutter/material.dart';
import '../theme/nudgilo_tokens.dart';

class SyncStrip extends StatelessWidget {
  final VoidCallback onTap;

  const SyncStrip({super.key, required this.onTap});

  @override
  Widget build(BuildContext context) {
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
              width: 72,
              height: 30,
              child: Stack(
                children: [
                  Positioned(
                    left: 0,
                    child: _AppSquareTile(
                      const Color(0xFF1A73E8),
                      const Icon(
                        Icons.calendar_today_rounded,
                        color: Colors.white,
                        size: 14,
                      ),
                    ),
                  ),
                  Positioned(
                    left: 21,
                    child: _AppSquareTile(
                      const Color(0xFF4A154B),
                      const Text(
                        '#',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 42,
                    child: _AppSquareTile(
                      const Color(0xFFEA4335),
                      const Icon(
                        Icons.mail_outline_rounded,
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
                    'Synced with 3 apps',
                    style: NText.label.copyWith(
                      color: NColors.ink,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    '2 new from Calendar · 2 from Gmail',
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
                color: NColors.labs,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: NColors.labs.withValues(alpha: 0.2),
                    spreadRadius: 4,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 4),
          ],
        ),
      ),
    );
  }
}

class _AppSquareTile extends StatelessWidget {
  const _AppSquareTile(this.color, this.child);
  final Color color;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 28,
      height: 28,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: NColors.white, width: 2),
      ),
      child: Center(child: child),
    );
  }
}
