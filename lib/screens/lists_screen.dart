import 'package:flutter/material.dart';

import '../models/reminder.dart';
import '../theme/nudgilo_tokens.dart';

class ListsScreen extends StatelessWidget {
  const ListsScreen({
    super.key,
    required this.reminders,
    required this.onToggleItem,
  });

  final List<Reminder> reminders;
  final void Function(Reminder, int) onToggleItem;

  @override
  Widget build(BuildContext context) {
    final checklists = reminders
        .where((reminder) => reminder.items.isNotEmpty)
        .toList();
    final totalItems = checklists.fold<int>(
      0,
      (sum, r) => sum + r.items.length,
    );
    final checkedItems = checklists.fold<int>(
      0,
      (sum, r) => sum + r.items.where((i) => i.checked).length,
    );
    final progress = totalItems == 0 ? 0.0 : checkedItems / totalItems;

    return Scaffold(
      backgroundColor: NColors.canvas,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.symmetric(
            horizontal: NSpace.page,
            vertical: 14,
          ),
          children: [
            // Header
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Lists', style: NText.h1),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: NColors.brandSoft,
                    borderRadius: BorderRadius.circular(NRadius.chip),
                  ),
                  child: Text(
                    '${checklists.length} active',
                    style: NText.caption.copyWith(
                      color: NColors.brand,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            // Purple Hero Card
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: NColors.heroCard,
                borderRadius: BorderRadius.circular(NRadius.lg),
                boxShadow: [
                  BoxShadow(
                    color: NColors.brandDeep.withValues(alpha: 0.25),
                    offset: const Offset(0, 8),
                    blurRadius: 20,
                    spreadRadius: -4,
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Belongings & Checklists',
                        style: NText.h3.copyWith(
                          color: Colors.white,
                          fontSize: 17,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(NRadius.chip),
                        ),
                        child: Text(
                          totalItems == 0
                              ? 'READY'
                              : '$checkedItems / $totalItems',
                          style: NText.eyebrow.copyWith(
                            color: Colors.white,
                            fontSize: 9.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    totalItems == 0
                        ? 'Keep track of chargers, keys & travel essentials'
                        : '$checkedItems of $totalItems items ready',
                    style: NText.caption.copyWith(
                      color: Colors.white.withValues(alpha: 0.8),
                    ),
                  ),
                  if (totalItems > 0) ...[
                    const SizedBox(height: 10),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(
                        value: progress,
                        minHeight: 6,
                        backgroundColor: Colors.white.withValues(alpha: 0.2),
                        valueColor: const AlwaysStoppedAnimation<Color>(
                          Colors.white,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 14),

            if (checklists.isEmpty)
              Material(
                color: NColors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(NRadius.lg),
                  side: const BorderSide(color: NColors.line),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: NColors.brandSoft,
                          borderRadius: BorderRadius.circular(NRadius.md),
                        ),
                        child: const Icon(
                          Icons.checklist_rounded,
                          color: NColors.brand,
                          size: 24,
                        ),
                      ),
                      const SizedBox(height: 14),
                      const Text('No checklists yet', style: NText.h3),
                      const SizedBox(height: 6),
                      const Text(
                        'Add checklist items to a reminder to see them here.',
                        style: NText.body,
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              )
            else ...[
              for (final reminder in checklists) ...[
                _ChecklistCard(
                  reminder: reminder,
                  onToggleItem: (index) => onToggleItem(reminder, index),
                ),
                const SizedBox(height: 12),
              ],
            ],
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }
}

class _ChecklistCard extends StatelessWidget {
  const _ChecklistCard({
    required this.reminder,
    required this.onToggleItem,
  });

  final Reminder reminder;
  final void Function(int index) onToggleItem;

  @override
  Widget build(BuildContext context) {
    final checkedCount = reminder.items.where((i) => i.checked).length;

    return Material(
      color: NColors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(NRadius.lg),
        side: const BorderSide(color: NColors.line),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          children: [
            ListTile(
              leading: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: NColors.brandSoft,
                  borderRadius: BorderRadius.circular(NRadius.sm),
                ),
                child: const Icon(
                  Icons.checklist_rounded,
                  color: NColors.brand,
                  size: 20,
                ),
              ),
              title: Text(reminder.title, style: NText.h3),
              trailing: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: NColors.brandSoft,
                  borderRadius: BorderRadius.circular(NRadius.chip),
                ),
                child: Text(
                  '$checkedCount/${reminder.items.length}',
                  style: NText.caption.copyWith(
                    color: NColors.brand,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            const Divider(height: 1, indent: 16, endIndent: 16, color: NColors.line),
            for (final (index, item) in reminder.items.indexed)
              CheckboxListTile(
                value: item.checked,
                activeColor: NColors.brand,
                checkColor: NColors.white,
                controlAffinity: ListTileControlAffinity.leading,
                title: Text(
                  item.label,
                  style: NText.body.copyWith(
                    color: item.checked ? NColors.muted : NColors.ink,
                    decoration: item.checked
                        ? TextDecoration.lineThrough
                        : null,
                  ),
                ),
                onChanged: (_) => onToggleItem(index),
              ),
          ],
        ),
      ),
    );
  }
}
