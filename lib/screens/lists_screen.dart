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
    return Scaffold(
      backgroundColor: NColors.canvas,
      appBar: AppBar(
        title: const Text('Belongings & Checklists', style: NText.h2),
        backgroundColor: Colors.transparent,
      ),
      body: checklists.isEmpty
          ? const Center(
              child: Text(
                'Add checklist items to a reminder to see them here.',
              ),
            )
          : ListView(
              padding: const EdgeInsets.all(20),
              children: [
                for (final reminder in checklists)
                  Card(
                    child: Column(
                      children: [
                        ListTile(title: Text(reminder.title, style: NText.h3)),
                        for (final (index, item) in reminder.items.indexed)
                          CheckboxListTile(
                            value: item.checked,
                            title: Text(item.label),
                            onChanged: (_) => onToggleItem(reminder, index),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
    );
  }
}
