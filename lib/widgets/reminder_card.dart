import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:intl/intl.dart';

import '../models/reminder.dart';
import '../theme/nudgilo_tokens.dart';

class ReminderCard extends StatelessWidget {
  final Reminder reminder;
  final VoidCallback onToggleDone;
  final Function(int itemIndex)? onToggleItem;
  final VoidCallback? onTap;

  const ReminderCard({
    super.key,
    required this.reminder,
    required this.onToggleDone,
    this.onToggleItem,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDone = reminder.status == ReminderStatus.done;
    final timeStr = DateFormat('h:mm a').format(reminder.eventAt);
    final nudgeStr = reminder.leadMinutes == 0
        ? 'Exact time alarm'
        : '${reminder.leadMinutes} min before';

    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 14),
        decoration: BoxDecoration(
          color: NColors.white,
          borderRadius: BorderRadius.circular(NRadius.lg),
          border: Border.all(
            color: isDone
                ? NColors.line
                : NColors.brand.withValues(alpha: 0.16),
            width: 1.2,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.03),
              offset: const Offset(0, 4),
              blurRadius: 12,
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(NRadius.lg),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Monochrome + Purple Category Icon Tile
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: isDone ? NColors.canvas : NColors.brandSoft,
                        borderRadius: BorderRadius.circular(NRadius.md),
                      ),
                      padding: const EdgeInsets.all(12),
                      child: SvgPicture.asset(
                        reminder.category.icon,
                        colorFilter: ColorFilter.mode(
                          isDone ? NColors.muted : NColors.brand,
                          BlendMode.srcIn,
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),

                    // Main Info
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: 8,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2.5,
                                ),
                                decoration: BoxDecoration(
                                  color: isDone
                                      ? NColors.canvas
                                      : NColors.brandSoft,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  reminder.category.label.toUpperCase(),
                                  style: NText.eyebrow.copyWith(
                                    color: isDone
                                        ? NColors.muted
                                        : NColors.brand,
                                    fontSize: 9.5,
                                  ),
                                ),
                              ),
                              _buildSourceBadge(reminder.source),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            reminder.title,
                            style: NText.h3.copyWith(
                              decoration: isDone
                                  ? TextDecoration.lineThrough
                                  : null,
                              color: isDone ? NColors.muted : NColors.ink,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 8,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                timeStr,
                                style: NText.label.copyWith(
                                  color: isDone ? NColors.muted : NColors.brand,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                nudgeStr,
                                style: NText.caption.copyWith(
                                  color: NColors.muted,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),

                    // Checkbox
                    IconButton(
                      icon: Icon(
                        isDone
                            ? Icons.check_circle
                            : Icons.radio_button_unchecked,
                        color: isDone
                            ? NColors.brand
                            : NColors.muted.withValues(alpha: 0.5),
                        size: 26,
                      ),
                      onPressed: onToggleDone,
                    ),
                  ],
                ),
              ),

              // Checklist Items if any
              if (reminder.items.isNotEmpty)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                  decoration: const BoxDecoration(
                    color: NColors.canvas,
                    border: Border(
                      top: BorderSide(color: NColors.line, width: 0.8),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(
                            Icons.checklist_rounded,
                            size: 14,
                            color: NColors.muted,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            'BELONGINGS CHECKLIST',
                            style: NText.eyebrow.copyWith(
                              fontSize: 9.5,
                              color: NColors.muted,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: List.generate(reminder.items.length, (idx) {
                          final item = reminder.items[idx];
                          return GestureDetector(
                            onTap: () => onToggleItem?.call(idx),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: item.checked
                                    ? NColors.brandSoft
                                    : NColors.white,
                                borderRadius: BorderRadius.circular(
                                  NRadius.chip,
                                ),
                                border: Border.all(
                                  color: item.checked
                                      ? NColors.brand
                                      : NColors.line,
                                  width: 1,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    item.label,
                                    style: NText.caption.copyWith(
                                      fontWeight: FontWeight.w600,
                                      color: item.checked
                                          ? NColors.brand
                                          : NColors.ink,
                                      decoration: item.checked
                                          ? TextDecoration.lineThrough
                                          : null,
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  Icon(
                                    item.checked
                                        ? Icons.check
                                        : Icons.circle_outlined,
                                    size: 13,
                                    color: item.checked
                                        ? NColors.brand
                                        : NColors.muted,
                                  ),
                                ],
                              ),
                            ),
                          );
                        }),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSourceBadge(ReminderSource source) {
    String label;
    IconData icon;
    final bool isVoice = source == ReminderSource.voice;

    switch (source) {
      case ReminderSource.googleCalendar:
        label = 'Calendar';
        icon = Icons.calendar_today_rounded;
        break;
      case ReminderSource.slack:
        label = 'Slack';
        icon = Icons.tag_rounded;
        break;
      case ReminderSource.gmail:
        label = 'Gmail';
        icon = Icons.mail_outline_rounded;
        break;
      case ReminderSource.voice:
        label = 'Voice AI';
        icon = Icons.graphic_eq_rounded;
        break;
      default:
        label = 'Manual';
        icon = Icons.edit_note_rounded;
    }

    final color = isVoice ? NColors.brand : NColors.ink2;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: isVoice ? NColors.brandTint : NColors.canvas,
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: NColors.line, width: 0.8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 10, color: color),
          const SizedBox(width: 3),
          Text(
            label,
            style: TextStyle(
              fontSize: 9.5,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
