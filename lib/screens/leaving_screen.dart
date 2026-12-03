import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../theme/nudgilo_tokens.dart';

class LeavingAlertScreen extends StatefulWidget {
  const LeavingAlertScreen({super.key});

  @override
  State<LeavingAlertScreen> createState() => _LeavingAlertScreenState();
}

class _LeavingAlertScreenState extends State<LeavingAlertScreen> {
  String _stage = 'alert'; // 'alert', 'ok', 'no'
  String? _feedback;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0E1D19),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 32),
          children: [
            // Context bar
            Row(
              children: [
                IconButton(
                  icon: const Icon(Icons.close, color: Colors.white70),
                  onPressed: () => Navigator.of(context).pop(),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: NColors.labsBg,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    'LABS',
                    style: NText.eyebrow.copyWith(
                      color: NColors.labs,
                      fontSize: 9.5,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Train 12958 · stationary 6h 10m',
                    style: NText.caption.copyWith(color: Colors.white70),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            // Motion / Seat Map Card
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(NRadius.lg),
                border: Border.all(
                  color: NColors.labs.withValues(alpha: 0.35),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.location_on_rounded,
                        color: NColors.success,
                        size: 16,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Your seat · charger plugged in 11:40 PM',
                          style: NText.caption.copyWith(color: Colors.white),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _SignalChip(
                        icon: Icons.directions_walk_rounded,
                        label: 'Standing up',
                      ),
                      _SignalChip(
                        icon: Icons.near_me_rounded,
                        label: 'Moved 40 m',
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),

            // Main Leaving Card
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: NColors.white,
                borderRadius: BorderRadius.circular(NRadius.xl),
              ),
              child: _stage == 'alert'
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: NColors.labsBg,
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      'LOOKS LIKE YOU’RE LEAVING',
                                      style: NText.eyebrow.copyWith(
                                        color: NColors.labs,
                                        fontSize: 9.5,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  const Text(
                                    'Got your charger before you go?',
                                    style: NText.h2,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            SvgPicture.asset(
                              'assets/illustrations/ill_charger.svg',
                              width: 64,
                              height: 64,
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'You plugged it in at your seat last night. Quick check of your things:',
                          style: NText.body,
                        ),
                        const SizedBox(height: 14),
                        const Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            _ItemPill(emoji: '🔌', label: 'Charger'),
                            _ItemPill(emoji: '👛', label: 'Wallet'),
                            _ItemPill(emoji: '🎧', label: 'Earbuds'),
                          ],
                        ),
                        const SizedBox(height: 18),
                        SizedBox(
                          width: double.infinity,
                          height: NSpace.buttonHeight,
                          child: ElevatedButton.icon(
                            onPressed: () => setState(() => _stage = 'ok'),
                            icon: const Icon(Icons.check_rounded, size: 18),
                            label: const Text('Got everything'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: NColors.labs,
                              foregroundColor: Colors.white,
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(
                                  NRadius.button,
                                ),
                              ),
                              textStyle: NText.button,
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        SizedBox(
                          width: double.infinity,
                          child: TextButton(
                            onPressed: () => setState(() => _stage = 'no'),
                            child: Text(
                              'I’m not leaving yet',
                              style: NText.label.copyWith(color: NColors.muted),
                            ),
                          ),
                        ),
                      ],
                    )
                  : Column(
                      children: [
                        Text(
                          _stage == 'ok' ? '🙌' : '👍',
                          style: const TextStyle(fontSize: 40),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _stage == 'ok'
                              ? 'Nice — nothing left behind.'
                              : 'Okay, I’ll stay quiet.',
                          style: NText.h2,
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          _stage == 'ok'
                              ? 'Have a safe journey. This nudge is cleared.'
                              : 'Thanks — this helps me tell a stretch break from actually leaving.',
                          style: NText.body,
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 16),
                        ElevatedButton(
                          onPressed: () => setState(() => _stage = 'alert'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: NColors.brandSoft,
                            foregroundColor: NColors.brand,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(
                                NRadius.button,
                              ),
                            ),
                          ),
                          child: const Text('Replay nudge'),
                        ),
                      ],
                    ),
            ),

            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(NRadius.md),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.info_outline_rounded,
                    color: Colors.white70,
                    size: 18,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Why now? Your phone was still for 6 hours, then you stood up and moved away from the same spot. Labs nudges can be wrong.',
                      style: NText.caption.copyWith(color: Colors.white70),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  'Was this nudge right?',
                  style: NText.caption.copyWith(color: Colors.white70),
                ),
                const SizedBox(width: 12),
                IconButton(
                  onPressed: () {
                    setState(() => _feedback = 'up');
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Thanks! Feedback helps Labs get smarter.'),
                      ),
                    );
                  },
                  icon: Text(
                    '👍',
                    style: TextStyle(
                      fontSize: _feedback == 'up' ? 24 : 20,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () {
                    setState(() => _feedback = 'down');
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Thanks! Feedback helps Labs get smarter.'),
                      ),
                    );
                  },
                  icon: Text(
                    '👎',
                    style: TextStyle(
                      fontSize: _feedback == 'down' ? 24 : 20,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SignalChip extends StatelessWidget {
  const _SignalChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(NRadius.chip),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: NColors.success, size: 14),
          const SizedBox(width: 6),
          Text(
            label,
            style: NText.caption.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _ItemPill extends StatelessWidget {
  const _ItemPill({required this.emoji, required this.label});

  final String emoji;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: NColors.canvas,
        borderRadius: BorderRadius.circular(NRadius.chip),
        border: Border.all(color: NColors.line),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(emoji, style: const TextStyle(fontSize: 15)),
          const SizedBox(width: 6),
          Text(label, style: NText.label),
        ],
      ),
    );
  }
}
