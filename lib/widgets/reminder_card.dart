import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/reminder.dart';
import '../theme/nudgilo_tokens.dart';

class ReminderCard extends StatelessWidget {
  final Reminder reminder;
  /// Null hides the check mark, for example on a preview of a later repeat.
  final VoidCallback? onToggleDone;
  final Function(int itemIndex)? onToggleItem;
  final VoidCallback? onTap;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;
  final VoidCallback? onMove;
  final String? moveLabel;

  const ReminderCard({
    super.key,
    required this.reminder,
    required this.onToggleDone,
    this.onToggleItem,
    this.onTap,
    this.onEdit,
    this.onDelete,
    this.onMove,
    this.moveLabel,
  });

  Future<void> _joinMeeting(BuildContext context, Uri url) async {
    try {
      if (await launchUrl(url, mode: LaunchMode.externalApplication)) return;
    } on Exception {
      // Show the same message if the platform cannot open the link.
    }
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open the meeting link.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final meetingUrl = Uri.tryParse(reminder.joinUrl ?? '');
    final isDone = reminder.status == ReminderStatus.done;
    final timeNum = DateFormat('h:mm').format(reminder.eventAt);
    final timeAmPm = DateFormat('a').format(reminder.eventAt);
    final nudgeTimeStr = DateFormat('h:mm a').format(reminder.nudgeAt);
    final nudgeStr = reminder.leadMinutes == 0
        ? 'Exact alarm'
        : '🔔 $nudgeTimeStr';

    return GestureDetector(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Left 50px right-aligned time column (matches .t-time)
            SizedBox(
              width: 50,
              child: Padding(
                padding: const EdgeInsets.only(top: 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      timeNum,
                      style: NText.label.copyWith(
                        color: isDone ? NColors.muted : NColors.ink,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      timeAmPm,
                      style: NText.caption.copyWith(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 12),

            // Card with thick 4px left border (matches .t-card)
            Expanded(
              child: Opacity(
                opacity: isDone ? 0.55 : 1.0,
                child: Container(
                  decoration: BoxDecoration(
                    color: NColors.white,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: NColors.line),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(19),
                    child: Container(
                      decoration: BoxDecoration(
                        border: Border(
                          left: BorderSide(
                            color: reminder.category.color,
                            width: 4,
                          ),
                        ),
                      ),
                      child: Column(
                        children: [
                          Padding(
                            padding: const EdgeInsets.all(13),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                Container(
                                  width: 52,
                                  height: 52,
                                  decoration: BoxDecoration(
                                    color: reminder.category.bg,
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                  padding: const EdgeInsets.all(3),
                                  child: SvgPicture.asset(
                                    reminder.category.illustration,
                                    fit: BoxFit.contain,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        reminder.title,
                                        style: NText.h3.copyWith(
                                          fontSize: 14,
                                          decoration: isDone
                                              ? TextDecoration.lineThrough
                                              : null,
                                          color: NColors.ink,
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      Wrap(
                                        spacing: 6,
                                        runSpacing: 4,
                                        crossAxisAlignment:
                                            WrapCrossAlignment.center,
                                        children: [
                                          Text(
                                            nudgeStr,
                                            style: NText.caption.copyWith(
                                              fontSize: 11.5,
                                              color: NColors.muted,
                                            ),
                                          ),
                                          if (reminder.items.isNotEmpty)
                                            Text(
                                              '· 🎒 ${reminder.items.length} items',
                                              style: NText.caption.copyWith(
                                                fontSize: 11.5,
                                              ),
                                            ),
                                          _buildSourceBadge(reminder.source),
                                        ],
                                      ),
                                      const SizedBox(height: 7),
                                      Wrap(
                                        spacing: 6,
                                        runSpacing: 4,
                                        children: [
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 9,
                                              vertical: 3,
                                            ),
                                            decoration: BoxDecoration(
                                              color: reminder.category.bg,
                                              borderRadius: BorderRadius.circular(
                                                8,
                                              ),
                                            ),
                                            child: Text(
                                              reminder.category.label.toUpperCase(),
                                              style: NText.eyebrow.copyWith(
                                                color: reminder.category.color,
                                                fontSize: 10,
                                                letterSpacing: 0.2,
                                              ),
                                            ),
                                          ),
                                          if (reminder.isRepeating)
                                            Container(
                                              padding: const EdgeInsets.symmetric(
                                                horizontal: 8,
                                                vertical: 3,
                                              ),
                                              decoration: BoxDecoration(
                                                color: NColors.brandSoft,
                                                borderRadius:
                                                    BorderRadius.circular(8),
                                              ),
                                              child: Text(
                                                '🔁 ${reminder.scheduleLabel}',
                                                style: NText.eyebrow.copyWith(
                                                  color: NColors.brand,
                                                  fontSize: 10,
                                                  letterSpacing: 0.2,
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                                if (onEdit != null && onDelete != null)
                                  EntryMenu(
                                    onEdit: onEdit!,
                                    onDelete: onDelete!,
                                    onMove: onMove,
                                    moveLabel: moveLabel,
                                  ),
                                const SizedBox(width: 6),
                                if (onToggleDone != null) GestureDetector(
                                  onTap: onToggleDone,
                                  child: Container(
                                    width: 30,
                                    height: 30,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: isDone
                                          ? NColors.labs
                                          : Colors.transparent,
                                      border: Border.all(
                                        color: isDone
                                            ? NColors.labs
                                            : const Color(0xFFD7D2E6),
                                        width: 2,
                                      ),
                                    ),
                                    child: isDone
                                        ? const Icon(
                                            Icons.check_rounded,
                                            size: 16,
                                            color: Colors.white,
                                          )
                                        : null,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (meetingUrl != null &&
                              meetingUrl.scheme == 'https' &&
                              meetingUrl.host.isNotEmpty &&
                              meetingUrl.userInfo.isEmpty)
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                              ),
                              child: Align(
                                alignment: Alignment.centerLeft,
                                child: TextButton.icon(
                                  onPressed: () =>
                                      _joinMeeting(context, meetingUrl),
                                  icon: const Icon(Icons.videocam_outlined),
                                  label: const Text('Join meeting'),
                                ),
                              ),
                            ),
                          if (reminder.items.isNotEmpty)
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.fromLTRB(13, 8, 13, 10),
                              decoration: const BoxDecoration(
                                color: Color(0xFFFAFAFE),
                                border: Border(
                                  top: BorderSide(
                                    color: NColors.line,
                                    width: 0.8,
                                  ),
                                ),
                              ),
                              child: Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: List.generate(reminder.items.length, (
                                  idx,
                                ) {
                                  final item = reminder.items[idx];
                                  return GestureDetector(
                                    onTap: () => onToggleItem?.call(idx),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 9,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: item.checked
                                            ? NColors.labsBg
                                            : NColors.white,
                                        borderRadius: BorderRadius.circular(
                                          NRadius.chip,
                                        ),
                                        border: Border.all(
                                          color: item.checked
                                              ? NColors.labs
                                              : NColors.line,
                                        ),
                                      ),
                                      child: Text(
                                        item.label,
                                        style: NText.caption.copyWith(
                                          fontWeight: FontWeight.w600,
                                          color: item.checked
                                              ? NColors.labs
                                              : NColors.ink,
                                          decoration: item.checked
                                              ? TextDecoration.lineThrough
                                              : null,
                                        ),
                                      ),
                                    ),
                                  );
                                }),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSourceBadge(ReminderSource source) {
    String label;
    IconData icon;
    Color color;

    switch (source) {
      case ReminderSource.googleCalendar:
        label = 'Calendar';
        icon = Icons.calendar_today_rounded;
        color = const Color(0xFF1A73E8);
        break;
      case ReminderSource.slack:
        label = 'Slack';
        icon = Icons.tag_rounded;
        color = const Color(0xFF4A154B);
        break;
      case ReminderSource.gmail:
        label = 'Gmail';
        icon = Icons.mail_outline_rounded;
        color = const Color(0xFFEA4335);
        break;
      case ReminderSource.voice:
        label = 'Voice';
        icon = Icons.graphic_eq_rounded;
        color = NColors.brand;
        break;
      default:
        label = 'Manual';
        icon = Icons.edit_note_rounded;
        color = NColors.ink2;
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('· ', style: NText.caption),
        Container(
          width: 14,
          height: 14,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(4),
          ),
          child: Icon(icon, size: 9, color: Colors.white),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: NText.caption.copyWith(
            color: NColors.ink2,
            fontWeight: FontWeight.w700,
            fontSize: 11.5,
          ),
        ),
      ],
    );
  }
}

/// Edit, move, and delete actions for a reminder or to-do.
class EntryMenu extends StatelessWidget {
  const EntryMenu({
    super.key,
    required this.onEdit,
    required this.onDelete,
    this.onMove,
    this.moveLabel,
  });

  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback? onMove;
  final String? moveLabel;

  @override
  Widget build(BuildContext context) => PopupMenuButton<VoidCallback>(
    tooltip: 'More options',
    icon: const Icon(Icons.more_vert_rounded, size: 20, color: NColors.muted),
    padding: EdgeInsets.zero,
    onSelected: (action) => action(),
    itemBuilder: (_) => [
      PopupMenuItem(value: onEdit, child: const Text('Edit')),
      if (onMove != null)
        PopupMenuItem(value: onMove, child: Text(moveLabel ?? 'Move')),
      PopupMenuItem(
        value: onDelete,
        child: const Text('Delete', style: TextStyle(color: Color(0xFFBE123C))),
      ),
    ],
  );
}
