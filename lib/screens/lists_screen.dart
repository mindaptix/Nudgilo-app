import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../models/reminder.dart';
import '../theme/nudgilo_tokens.dart';

class ListsScreen extends StatelessWidget {
  const ListsScreen({
    super.key,
    required this.reminders,
    required this.onToggleItem,
    this.onCreateNew,
  });

  final List<Reminder> reminders;
  final void Function(Reminder, int) onToggleItem;
  final VoidCallback? onCreateNew;

  @override
  Widget build(BuildContext context) {
    final checklists = reminders
        .where((reminder) => reminder.items.isNotEmpty)
        .toList();

    return Scaffold(
      backgroundColor: NColors.canvas,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.symmetric(
            horizontal: NSpace.page,
            vertical: 14,
          ),
          children: [
            // Header (.home-head)
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Before you leave',
                      style: NText.caption.copyWith(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: NColors.muted,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Checklists',
                      style: NText.h1.copyWith(
                        fontSize: 24,
                        letterSpacing: -0.7,
                      ),
                    ),
                  ],
                ),
                if (onCreateNew != null)
                  GestureDetector(
                    onTap: onCreateNew,
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: NColors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: NColors.line),
                      ),
                      child: const Icon(
                        Icons.add_rounded,
                        color: NColors.ink,
                        size: 20,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 16),

            const Text('Attached to reminders', style: NText.h3),
            const SizedBox(height: 10),

            if (checklists.isEmpty)
              Material(
                color: NColors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(NRadius.lg),
                  side: const BorderSide(color: NColors.line),
                ),
                child: const Padding(
                  padding: EdgeInsets.all(20),
                  child: Text(
                    'Add checklist items to a reminder to see them here.',
                    style: NText.body,
                    textAlign: TextAlign.center,
                  ),
                ),
              )
            else
              for (final reminder in checklists) ...[
                Material(
                  color: NColors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(NRadius.lg),
                    side: BorderSide(
                      color: reminder.category.color.withValues(alpha: 0.2),
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Column(
                      children: [
                        ListTile(
                          leading: Container(
                            width: 40,
                            height: 40,
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: reminder.category.bg,
                              borderRadius: BorderRadius.circular(NRadius.sm),
                            ),
                            child: SvgPicture.asset(
                              reminder.category.illustration,
                            ),
                          ),
                          title: Text(reminder.title, style: NText.h3),
                        ),
                        for (final (index, item) in reminder.items.indexed)
                          CheckboxListTile(
                            value: item.checked,
                            activeColor: reminder.category.color,
                            title: Text(item.label),
                            onChanged: (_) => onToggleItem(reminder, index),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
              ],

            const SizedBox(height: 22),
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }
}
