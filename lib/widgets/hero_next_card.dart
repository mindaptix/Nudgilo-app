import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:intl/intl.dart';

import '../models/reminder.dart';
import '../theme/nudgilo_tokens.dart';

class HeroNextCard extends StatelessWidget {
  final Reminder reminder;
  final VoidCallback onPreviewAlert;
  final VoidCallback? onEdit;

  const HeroNextCard({
    super.key,
    required this.reminder,
    required this.onPreviewAlert,
    this.onEdit,
  });

  String _bgIllustration(ReminderCategory cat) => switch (cat) {
        ReminderCategory.meeting => 'assets/illustrations/ill_meeting_bg.svg',
        ReminderCategory.travel => 'assets/illustrations/ill_travel_bus_bg.svg',
        ReminderCategory.hotel => 'assets/illustrations/ill_hotel_bg.svg',
        ReminderCategory.personal => 'assets/illustrations/ill_personal_bg.svg',
        ReminderCategory.wake => 'assets/illustrations/ill_wake_up_bg.svg',
      };

  @override
  Widget build(BuildContext context) {
    final timeFormatter = DateFormat('h:mm a');
    final eventTime = timeFormatter.format(reminder.eventAt);
    final nudgeTime = timeFormatter.format(reminder.nudgeAt);
    final minsUntil = reminder.nudgeAt.difference(DateTime.now()).inMinutes;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: NColors.heroCard,
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: NColors.brandDeep.withValues(alpha: 0.3),
            offset: const Offset(0, 10),
            blurRadius: 24,
            spreadRadius: -4,
          ),
        ],
      ),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            right: -6,
            top: 12,
            child: SizedBox(
              width: 112,
              height: 112,
              child: SvgPicture.asset(
                _bgIllustration(reminder.category),
                fit: BoxFit.contain,
              ),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 7,
                    height: 7,
                    decoration: BoxDecoration(
                      color: NColors.success,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: NColors.success.withValues(alpha: 0.3),
                          spreadRadius: 3,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 7),
                  Text(
                    'UP NEXT',
                    style: NText.eyebrow.copyWith(
                      color: const Color(0xFFCFC4FF),
                      letterSpacing: 1.2,
                      fontSize: 11,
                    ),
                  ),
                  if (minsUntil > 0) ...[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        'in $minsUntil min',
                        style: NText.caption.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                          fontSize: 11.5,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 10),
              Padding(
                padding: const EdgeInsets.only(right: 110),
                child: Text(
                  reminder.title,
                  style: NText.h1.copyWith(
                    color: Colors.white,
                    fontSize: 22,
                    letterSpacing: -0.5,
                    height: 1.18,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  const Icon(
                    Icons.access_time_rounded,
                    color: Color(0xFFDCD4FF),
                    size: 14,
                  ),
                  const SizedBox(width: 5),
                  Text(
                    eventTime,
                    style: NText.caption.copyWith(
                      color: const Color(0xFFDCD4FF),
                      fontSize: 12.5,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  const Icon(
                    Icons.notifications_none_rounded,
                    color: Color(0xFFDCD4FF),
                    size: 14,
                  ),
                  const SizedBox(width: 5),
                  Text(
                    reminder.schedule.isRepeating
                        ? 'Nudge at $nudgeTime · ${reminder.schedule.label}'
                        : 'Nudge at $nudgeTime',
                    style: NText.caption.copyWith(
                      color: const Color(0xFFDCD4FF),
                      fontSize: 12.5,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  ElevatedButton.icon(
                    onPressed: onPreviewAlert,
                    icon: const Icon(Icons.notifications_none_rounded, size: 16),
                    label: const Text('Preview alert'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: NColors.brandInk,
                      elevation: 0,
                      minimumSize: const Size(0, 40),
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(13),
                      ),
                      textStyle: NText.caption.copyWith(
                        fontWeight: FontWeight.w700,
                        fontSize: 12.5,
                      ),
                    ),
                  ),
                  if (onEdit != null) ...[
                    const SizedBox(width: 8),
                    ElevatedButton.icon(
                      onPressed: onEdit,
                      icon: const Icon(Icons.edit_outlined, size: 15),
                      label: const Text('Edit'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.white.withValues(alpha: 0.12),
                        foregroundColor: Colors.white,
                        elevation: 0,
                        minimumSize: const Size(0, 40),
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(13),
                        ),
                        textStyle: NText.caption.copyWith(
                          fontWeight: FontWeight.w700,
                          fontSize: 12.5,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}
