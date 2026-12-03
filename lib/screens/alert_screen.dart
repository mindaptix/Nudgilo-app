import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:intl/intl.dart';

import '../models/reminder.dart';
import '../theme/nudgilo_tokens.dart';

class AlertScreen extends StatelessWidget {
  final Reminder reminder;
  final int snoozeMinutes;

  final Future<void> Function() onPlay;
  final Future<bool> Function() onSnooze;
  final Future<bool> Function() onDone;

  const AlertScreen({
    super.key,
    required this.reminder,
    this.snoozeMinutes = 5,
    required this.onPlay,
    required this.onSnooze,
    required this.onDone,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(gradient: NColors.alertBg),
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
            child: Column(
              children: [
                // Top header
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(NRadius.chip),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.volume_up_rounded,
                            color: NColors.success,
                            size: 14,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'REMINDER ALARM',
                            style: NText.eyebrow.copyWith(
                              color: Colors.white,
                              fontSize: 10,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, color: Colors.white70),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),

                const SizedBox(height: 24),
                // Center visual clock + ripple + illustration
                Column(
                  children: [
                    Text(
                      DateFormat.jm().format(reminder.nudgeAt),
                      style: NText.clock.copyWith(fontSize: 72),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      DateFormat.yMMMd().format(reminder.nudgeAt),
                      style: NText.eyebrow.copyWith(
                        color: Colors.white.withValues(alpha: 0.8),
                        letterSpacing: 2,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 36),

                    // Concentric circle ring around illustration
                    Stack(
                      alignment: Alignment.center,
                      children: [
                        Container(
                          width: 200,
                          height: 200,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.1),
                              width: 2,
                            ),
                          ),
                        ),
                        Container(
                          width: 160,
                          height: 160,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.white.withValues(alpha: 0.1),
                          ),
                        ),
                        Container(
                          width: 120,
                          height: 120,
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: reminder.category.bg,
                            boxShadow: [
                              BoxShadow(
                                color: reminder.category.color.withValues(
                                  alpha: 0.4,
                                ),
                                blurRadius: 24,
                                spreadRadius: 4,
                              ),
                            ],
                          ),
                          child: SvgPicture.asset(
                            reminder.category.illustration,
                            fit: BoxFit.contain,
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 30),
                    Text(
                      reminder.title,
                      style: NText.h1.copyWith(
                        color: Colors.white,
                        fontSize: 24,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 12),

                    // Spoken voice bubble
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(NRadius.md),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.15),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SvgPicture.asset(
                            mascotAsset(MascotMood.talk, onDark: true),
                            width: 22,
                            height: 22,
                          ),
                          const SizedBox(width: 10),
                          Flexible(
                            child: Text(
                              reminder.announcement,
                              style: NText.caption.copyWith(
                                color: Colors.white,
                                fontStyle: FontStyle.italic,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 24),
                // Playback and alarm actions
                Column(
                  children: [
                    SizedBox(
                      width: double.infinity,
                      height: 54,
                      child: ElevatedButton.icon(
                        onPressed: onPlay,
                        icon: const Icon(Icons.volume_up_rounded, size: 20),
                        label: const Text('Play spoken reminder'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: NColors.brand,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(NRadius.button),
                          ),
                          textStyle: NText.button.copyWith(fontSize: 16),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () async {
                              final updated = await onSnooze();
                              if (updated &&
                                  context.mounted &&
                                  ModalRoute.of(context)?.isCurrent == true) {
                                Navigator.of(context).pop();
                              }
                            },
                            icon: const Icon(Icons.snooze_rounded, size: 18),
                            label: Text('Snooze ${snoozeMinutes}m'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.white,
                              side: BorderSide(
                                color: Colors.white.withValues(alpha: 0.35),
                              ),
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(
                                  NRadius.button,
                                ),
                              ),
                              textStyle: NText.button.copyWith(fontSize: 14),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () async {
                              final updated = await onDone();
                              if (updated &&
                                  context.mounted &&
                                  ModalRoute.of(context)?.isCurrent == true) {
                                Navigator.of(context).pop();
                              }
                            },
                            icon: const Icon(
                              Icons.check_circle_outline_rounded,
                              size: 18,
                            ),
                            label: const Text('Done'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.white,
                              side: BorderSide(
                                color: Colors.white.withValues(alpha: 0.35),
                              ),
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(
                                  NRadius.button,
                                ),
                              ),
                              textStyle: NText.button.copyWith(fontSize: 14),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
