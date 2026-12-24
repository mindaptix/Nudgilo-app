import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/reminder.dart';
import '../services/reminder_api.dart';
import '../theme/nudgilo_tokens.dart';

class CreateReminderSheet extends StatefulWidget {
  final Future<Reminder> Function(Reminder newReminder) onCreated;
  final Reminder? existingReminder;

  const CreateReminderSheet({
    super.key,
    required this.onCreated,
    this.initialLeadMinutes = 0,
    this.existingReminder,
    this.initialDate,
  });

  /// The day a new reminder starts on. Defaults to an hour from now.
  final DateTime? initialDate;
  final int initialLeadMinutes;

  @override
  State<CreateReminderSheet> createState() => _CreateReminderSheetState();
}

class _CreateReminderSheetState extends State<CreateReminderSheet> {
  final _messengerKey = GlobalKey<ScaffoldMessengerState>();
  final _titleController = TextEditingController();
  final _itemController = TextEditingController();
  late ReminderCategory _selectedCategory;
  late int _leadMinutes;
  late Set<int> _repeatDays;
  late DateTime _eventTime;
  late final List<ChecklistItem> _items;
  String? _titleError;
  String? _timeError;
  bool _saving = false;

  ReminderSchedule get _selectedSchedule =>
      ReminderSchedule.fromDays(_repeatDays);

  List<int> get _customDays => _selectedSchedule == ReminderSchedule.custom
      ? (_repeatDays.toList()..sort())
      : const [];

  void _setRepeatDays(Set<int> days) {
    setState(() {
      _repeatDays = days;
      if (days.isNotEmpty) {
        final now = DateTime.now();
        _eventTime = DateTime(
          now.year,
          now.month,
          now.day,
          _eventTime.hour,
          _eventTime.minute,
        );
      }
      _timeError = null;
    });
  }

  bool get _isEditing => widget.existingReminder != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.existingReminder;
    if (existing != null) {
      _titleController.text = existing.title;
      _selectedCategory = existing.category;
      _leadMinutes = existing.leadMinutes;
      _repeatDays = existing.daysOfWeek.toSet();
      _eventTime = existing.eventAt;
      _items = existing.items
          .map(
            (item) => ChecklistItem(
              label: item.label,
              hint: item.hint,
              checked: item.checked,
              emoji: item.emoji,
            ),
          )
          .toList();
    } else {
      _selectedCategory = ReminderCategory.meeting;
      _leadMinutes = widget.initialLeadMinutes;
      _repeatDays = {};
      _eventTime = DateTime.now().add(const Duration(hours: 1));
      final date = widget.initialDate;
      if (date != null && date.isAfter(DateTime.now())) {
        _eventTime = DateTime(
          date.year,
          date.month,
          date.day,
          _eventTime.hour,
          _eventTime.minute,
        );
      }
      _items = [];
    }
  }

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
    final nextEvent = _previewNextEvent();
    final date = await showDatePicker(
      context: context,
      initialDate: nextEvent.isBefore(now) ? now : nextEvent,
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
      const msg =
          'That time is skipped by a clock change. Choose another time.';
      setState(() => _timeError = msg);
      _showSnackBar(msg);
      return;
    }
    setState(() {
      _eventTime = selected;
      _timeError = null;
    });
  }

  DateTime _previewNextEvent() {
    final draft = Reminder(
      id: 'preview',
      title: 'preview',
      category: _selectedCategory,
      eventAt: _eventTime,
      leadMinutes: _leadMinutes,
      schedule: _selectedSchedule,
      customDays: _customDays,
    );
    return draft.alignEventToSchedule();
  }

  Future<void> _save() async {
    if (_saving) return;
    final title = _titleController.text.trim();
    if (title.isEmpty) {
      setState(() => _titleError = 'Title is required');
      _showSnackBar('Please enter a reminder title');
      return;
    }

    final existing = widget.existingReminder;
    final reminder = Reminder(
      id: existing?.id ?? 'manual-${DateTime.now().millisecondsSinceEpoch}',
      title: title,
      category: _selectedCategory,
      eventAt: _eventTime,
      leadMinutes: _leadMinutes,
      alertStyle: existing?.alertStyle ?? AlertStyle.voiceAlarm,
      schedule: _selectedSchedule,
      customDays: _customDays,
      items: _items,
      note: existing?.note,
      source: existing?.source ?? ReminderSource.manual,
      externalId: existing?.externalId,
      joinUrl: existing?.joinUrl,
      leaveTrigger: existing?.leaveTrigger ?? false,
      syncTo: existing?.syncTo ?? const [],
    );
    final effectiveEvent = reminder.alignEventToSchedule();
    reminder.eventAt = effectiveEvent;

    if (!_repeatDays.isNotEmpty &&
        !reminder.nudgeAt.isAfter(DateTime.now())) {
      final alertTime = TimeOfDay.fromDateTime(reminder.nudgeAt)
          .format(context);
      final msg =
          'The alert time ($alertTime) has already passed. '
          'Choose a later reminder time or a shorter lead time.';
      setState(() => _timeError = msg);
      _showSnackBar(msg);
      return;
    }

    setState(() {
      _titleError = null;
      _timeError = null;
      _saving = true;
    });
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

  Widget _dayButton(int day) {
    final isSelected = _repeatDays.contains(day);
    final name = Reminder.weekdayNames[day - 1];
    return Semantics(
      button: true,
      selected: isSelected,
      label: name,
      excludeSemantics: true,
      child: InkWell(
        key: ValueKey('repeat-$name'),
        customBorder: const CircleBorder(),
        onTap: _saving
            ? null
            : () => _setRepeatDays(
                isSelected
                    ? _repeatDays.difference({day})
                    : {..._repeatDays, day},
              ),
        child: Container(
          height: 40,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: isSelected ? NColors.brand : Colors.white,
            border: Border.all(
              color: isSelected ? NColors.brand : NColors.line,
            ),
          ),
          child: Text(
            name[0],
            style: NText.label.copyWith(
              color: isSelected ? Colors.white : NColors.ink,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final nextEvent = _previewNextEvent();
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
                            child: Text(
                              _isEditing ? 'Edit Reminder' : 'Create Reminder',
                              style: NText.h2,
                            ),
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
                            autofocus: !_isEditing,
                            onChanged: (_) {
                              if (_titleError != null) {
                                setState(() => _titleError = null);
                              }
                            },
                            style: NText.h3,
                            decoration: InputDecoration(
                              hintText: 'What do you want to be nudged for?',
                              errorText: _titleError,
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
                              _repeatDays.isNotEmpty
                                  ? '${DateFormat.jm().format(nextEvent)} · Starts ${DateFormat('EEE, MMM d').format(nextEvent)}'
                                  : DateFormat.yMMMd().add_jm().format(_eventTime),
                            ),
                          ),
                          if (_timeError != null) ...[
                            const SizedBox(height: 8),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFFF1F2),
                                borderRadius: BorderRadius.circular(NRadius.md),
                                border: Border.all(
                                  color: const Color(0xFFFDA4AF),
                                ),
                              ),
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.error_outline_rounded,
                                    color: Color(0xFFBE123C),
                                    size: 18,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      _timeError!,
                                      style: NText.caption.copyWith(
                                        color: const Color(0xFF9F1239),
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                          const SizedBox(height: 20),

                          // Repeat / Schedule Selector
                          Text('REPEAT SCHEDULE', style: NText.eyebrow),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: ReminderSchedule.values
                                .where((s) => s != ReminderSchedule.custom)
                                .map((sched) {
                              final isSelected = sched == _selectedSchedule;
                              return ChoiceChip(
                                label: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      sched.label,
                                      style: NText.label.copyWith(
                                        color: isSelected
                                            ? NColors.brand
                                            : NColors.ink,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    Text(
                                      sched.description,
                                      style: NText.caption.copyWith(
                                        fontSize: 10.5,
                                        color: isSelected
                                            ? NColors.brand
                                            : NColors.muted,
                                      ),
                                    ),
                                  ],
                                ),
                                selected: isSelected,
                                selectedColor: NColors.brandSoft,
                                backgroundColor: Colors.white,
                                showCheckmark: false,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 6,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(
                                    NRadius.md,
                                  ),
                                  side: BorderSide(
                                    color: isSelected
                                        ? NColors.brand
                                        : NColors.line,
                                    width: isSelected ? 1.6 : 1,
                                  ),
                                ),
                                onSelected: _saving
                                    ? null
                                    : (selected) {
                                        if (selected) {
                                          _setRepeatDays(
                                            sched.daysOfWeek.toSet(),
                                          );
                                        }
                                      },
                              );
                            }).toList(),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Or choose the days',
                            style: NText.caption,
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              for (var day = 1; day <= 7; day++)
                                Expanded(child: _dayButton(day)),
                            ],
                          ),
                          if (_repeatDays.isNotEmpty) ...[
                            const SizedBox(height: 10),
                            Builder(
                              builder: (context) {
                                final nextNudge = nextEvent.subtract(
                                  Duration(minutes: _leadMinutes),
                                );
                                final nextStr = DateFormat(
                                  'EEE, MMM d · h:mm a',
                                ).format(nextNudge);
                                return Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 10,
                                  ),
                                  decoration: BoxDecoration(
                                    color: NColors.brandSoft,
                                    borderRadius: BorderRadius.circular(
                                      NRadius.md,
                                    ),
                                  ),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Icon(
                                        Icons.repeat_rounded,
                                        size: 16,
                                        color: NColors.brand,
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          'Repeats ${_selectedSchedule == ReminderSchedule.custom ? _customDays.map((day) => Reminder.weekdayNames[day - 1]).join(', ') : _selectedSchedule.description} · Next nudge: $nextStr',
                                          style: NText.caption.copyWith(
                                            color: NColors.brandInk,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
                          ],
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
                          child: Text(
                            _isEditing ? 'Save Changes' : 'Save Reminder',
                          ),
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
