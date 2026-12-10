import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/reminder.dart';
import '../services/reminder_api.dart';
import '../theme/nudgilo_tokens.dart';

class CreateReminderSheet extends StatefulWidget {
  final Future<Reminder> Function(Reminder newReminder) onCreated;

  const CreateReminderSheet({
    super.key,
    required this.onCreated,
    this.initialLeadMinutes = 0,
  });

  final int initialLeadMinutes;

  @override
  State<CreateReminderSheet> createState() => _CreateReminderSheetState();
}

class _CreateReminderSheetState extends State<CreateReminderSheet> {
  final _messengerKey = GlobalKey<ScaffoldMessengerState>();
  final _titleController = TextEditingController();
  final _itemController = TextEditingController();
  ReminderCategory _selectedCategory = ReminderCategory.meeting;
  late int _leadMinutes = widget.initialLeadMinutes;
  DateTime _eventTime = DateTime.now().add(const Duration(hours: 1));
  final List<ChecklistItem> _items = [];
  bool _saving = false;

  @override
  void dispose() {
    _titleController.dispose();
    _itemController.dispose();
    super.dispose();
  }

  void _addItem() {
    final text = _itemController.text.trim();
    if (text.isNotEmpty) {
      setState(() {
        _items.add(ChecklistItem(label: text, checked: false));
        _itemController.clear();
      });
    }
  }

  void _showSnackBar(String message) {
    _messengerKey.currentState
      ?..clearSnackBars()
      ..showSnackBar(
        SnackBar(content: Text(message), behavior: SnackBarBehavior.fixed),
      );
  }

  Future<void> _chooseTime() async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: _eventTime.isBefore(now) ? now : _eventTime,
      firstDate: DateUtils.dateOnly(now),
      lastDate: DateTime(now.year + 10, 12, 31),
    );
    if (!mounted || date == null) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_eventTime),
    );
    if (!mounted || time == null) return;
    final selected = DateTime(
      date.year,
      date.month,
      date.day,
      time.hour,
      time.minute,
    );
    if (selected.hour != time.hour || selected.minute != time.minute) {
      _showSnackBar(
        'That time is skipped by a clock change. Choose another time.',
      );
      return;
    }
    setState(() => _eventTime = selected);
  }

  Future<void> _save() async {
    if (_saving) return;
    final title = _titleController.text.trim();
    if (title.isEmpty) {
      _showSnackBar('Please enter a reminder title');
      return;
    }

    final reminder = Reminder(
      id: 'manual-${DateTime.now().millisecondsSinceEpoch}',
      title: title,
      category: _selectedCategory,
      eventAt: _eventTime,
      leadMinutes: _leadMinutes,
      items: _items,
      source: ReminderSource.manual,
    );
    if (!reminder.nudgeAt.isAfter(DateTime.now())) {
      final alertTime = TimeOfDay.fromDateTime(reminder.nudgeAt)
          .format(context);
      _showSnackBar(
        'The alert time ($alertTime) has already passed. '
        'Choose a later reminder time or a shorter lead time.',
      );
      return;
    }

    setState(() => _saving = true);
    try {
      final saved = await widget.onCreated(reminder);
      if (mounted && ModalRoute.of(context)?.isCurrent == true) {
        Navigator.of(context).pop(saved);
      }
    } catch (error) {
      if (!mounted) return;
      final message = error is ReminderApiException
          ? error.message
          : 'Could not save the reminder. Check your server connection.';
      _showSnackBar(message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_saving,
      child: ScaffoldMessenger(
        key: _messengerKey,
        child: Scaffold(
          backgroundColor: Colors.transparent,
          body: Align(
            alignment: Alignment.bottomCenter,
            child: Container(
              height: MediaQuery.of(context).size.height * 0.85,
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(
                  top: Radius.circular(NRadius.sheet),
                ),
              ),
              child: SafeArea(
                top: false,
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    const SizedBox(height: 12),
                    Center(
                      child: Container(
                        width: 44,
                        height: 5,
                        decoration: BoxDecoration(
                          color: NColors.line,
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),

                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 22),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text('Create Reminder', style: NText.h2),
                          ),
                          IconButton(
                            icon: const Icon(Icons.close),
                            onPressed: _saving
                                ? null
                                : () => Navigator.of(context).pop(),
                          ),
                        ],
                      ),
                    ),

                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 22,
                        vertical: 10,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Title Input
                          TextField(
                            controller: _titleController,
                            autofocus: true,
                            style: NText.h3,
                            decoration: InputDecoration(
                              hintText: 'What do you want to be nudged for?',
                              hintStyle: NText.h3.copyWith(
                                color: NColors.muted,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(NRadius.md),
                                borderSide: const BorderSide(
                                  color: NColors.line,
                                ),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(NRadius.md),
                                borderSide: const BorderSide(
                                  color: NColors.brand,
                                  width: 1.8,
                                ),
                              ),
                            ),
                          ),

                          const SizedBox(height: 20),

                          OutlinedButton.icon(
                            onPressed: _saving ? null : _chooseTime,
                            icon: const Icon(Icons.schedule),
                            label: Text(
                              DateFormat.yMMMd().add_jm().format(_eventTime),
                            ),
                          ),
                          const SizedBox(height: 20),

                          // Category Selector
                          Text('CATEGORY', style: NText.eyebrow),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: ReminderCategory.values.map((cat) {
                              final isSelected = cat == _selectedCategory;
                              return ChoiceChip(
                                label: Text(cat.label),
                                selected: isSelected,
                                selectedColor: cat.color,
                                backgroundColor: cat.bg,
                                labelStyle: NText.label.copyWith(
                                  color: isSelected ? Colors.white : cat.color,
                                  fontWeight: FontWeight.w700,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(
                                    NRadius.chip,
                                  ),
                                  side: BorderSide(
                                    color: isSelected
                                        ? cat.color
                                        : Colors.transparent,
                                  ),
                                ),
                                onSelected: (selected) {
                                  if (selected) {
                                    setState(() => _selectedCategory = cat);
                                  }
                                },
                              );
                            }).toList(),
                          ),

                          const SizedBox(height: 24),

                          // Lead Time Selector
                          Text(
                            'LEAD TIME (NUDGE BEFORE)',
                            style: NText.eyebrow,
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [0, 5, 10, 15, 30].map((mins) {
                              final isSelected = mins == _leadMinutes;
                              return Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 3,
                                  ),
                                  child: OutlinedButton(
                                    onPressed: () =>
                                        setState(() => _leadMinutes = mins),
                                    style: OutlinedButton.styleFrom(
                                      backgroundColor: isSelected
                                          ? NColors.brandSoft
                                          : Colors.white,
                                      side: BorderSide(
                                        color: isSelected
                                            ? NColors.brand
                                            : NColors.line,
                                        width: isSelected ? 1.6 : 1,
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 8,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(
                                          NRadius.chip,
                                        ),
                                      ),
                                    ),
                                    child: Text(
                                      mins == 0 ? 'Exact' : '${mins}m',
                                      style: NText.caption.copyWith(
                                        color: isSelected
                                            ? NColors.brand
                                            : NColors.ink,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            }).toList(),
                          ),

                          const SizedBox(height: 24),

                          // Belongings / Checklist Section
                          Text(
                            'BELONGINGS CHECKLIST (OPTIONAL)',
                            style: NText.eyebrow,
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _itemController,
                                  decoration: InputDecoration(
                                    hintText: 'e.g. Charger, Keys, Wallet',
                                    hintStyle: NText.body.copyWith(
                                      color: NColors.muted,
                                    ),
                                    contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 10,
                                    ),
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(
                                        NRadius.md,
                                      ),
                                      borderSide: const BorderSide(
                                        color: NColors.line,
                                      ),
                                    ),
                                  ),
                                  onSubmitted: (_) => _addItem(),
                                ),
                              ),
                              const SizedBox(width: 8),
                              IconButton.filled(
                                onPressed: _addItem,
                                icon: const Icon(Icons.add),
                                style: IconButton.styleFrom(
                                  backgroundColor: _selectedCategory.color,
                                ),
                              ),
                            ],
                          ),

                          if (_items.isNotEmpty) ...[
                            const SizedBox(height: 12),
                            Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              children: _items.map((it) {
                                return Chip(
                                  label: Text(it.label, style: NText.caption),
                                  deleteIcon: const Icon(Icons.close, size: 14),
                                  onDeleted: () =>
                                      setState(() => _items.remove(it)),
                                  backgroundColor: const Color(0xFFF7F6FB),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(
                                      NRadius.chip,
                                    ),
                                    side: const BorderSide(color: NColors.line),
                                  ),
                                );
                              }).toList(),
                            ),
                          ],
                        ],
                      ),
                    ),

                    // Save button
                    Padding(
                      padding: const EdgeInsets.all(20),
                      child: SizedBox(
                        width: double.infinity,
                        height: 52,
                        child: ElevatedButton(
                          onPressed: _saving ? null : _save,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _selectedCategory.color,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(
                                NRadius.button,
                              ),
                            ),
                            textStyle: NText.button,
                          ),
                          child: const Text('Save Reminder'),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
