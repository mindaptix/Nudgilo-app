import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/reminder.dart';
import '../theme/nudgilo_tokens.dart';
import 'reminder_card.dart';

/// "Today", "Tomorrow", "Yesterday", or a date such as "Fri, 26 Dec".
String planDayLabel(DateTime day, DateTime today) {
  final difference = DateTime.utc(
    day.year,
    day.month,
    day.day,
  ).difference(DateTime.utc(today.year, today.month, today.day)).inDays;
  return switch (difference) {
    0 => 'Today',
    1 => 'Tomorrow',
    -1 => 'Yesterday',
    _ => DateFormat(
      day.year == today.year ? 'EEE, d MMM' : 'EEE, d MMM y',
    ).format(day),
  };
}

DateTime addDays(DateTime day, int days) =>
    DateTime(day.year, day.month, day.day + days);

/// One week of dates. The month opens a calendar for any other day.
class WeekStrip extends StatelessWidget {
  const WeekStrip({
    super.key,
    required this.selected,
    required this.today,
    required this.hasPlans,
    required this.onSelected,
  });

  final DateTime selected;
  final DateTime today;
  final bool Function(DateTime day) hasPlans;
  final ValueChanged<DateTime> onSelected;

  Future<void> _pickDate(BuildContext context) async {
    final date = await showDatePicker(
      context: context,
      initialDate: selected,
      firstDate: DateTime(2020),
      lastDate: DateTime(today.year + 10, 12, 31),
    );
    if (date != null) onSelected(DateUtils.dateOnly(date));
  }

  @override
  Widget build(BuildContext context) {
    final monday = addDays(selected, 1 - selected.weekday);
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () => _pickDate(context),
                  style: TextButton.styleFrom(
                    foregroundColor: NColors.ink,
                    padding: EdgeInsets.zero,
                  ),
                  icon: const Icon(
                    Icons.calendar_month_rounded,
                    size: 18,
                    color: NColors.brand,
                  ),
                  label: Text(
                    DateFormat('MMMM y').format(selected),
                    style: NText.h3,
                  ),
                ),
              ),
            ),
            IconButton(
              tooltip: 'Previous week',
              onPressed: () => onSelected(addDays(selected, -7)),
              icon: const Icon(Icons.chevron_left_rounded),
            ),
            IconButton(
              tooltip: 'Next week',
              onPressed: () => onSelected(addDays(selected, 7)),
              icon: const Icon(Icons.chevron_right_rounded),
            ),
          ],
        ),
        Row(
          children: [
            for (var index = 0; index < 7; index++)
              Expanded(child: _day(addDays(monday, index))),
          ],
        ),
      ],
    );
  }

  Widget _day(DateTime day) {
    final isSelected = day == selected;
    final isToday = day == today;
    final planned = hasPlans(day);
    return Semantics(
      button: true,
      selected: isSelected,
      label:
          '${DateFormat('EEEE, d MMMM').format(day)}${planned ? ', has plans' : ''}',
      excludeSemantics: true,
      child: InkWell(
        key: ValueKey('day-${DateFormat('yyyy-MM-dd').format(day)}'),
        borderRadius: BorderRadius.circular(16),
        onTap: () => onSelected(day),
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 2),
          padding: const EdgeInsets.symmetric(vertical: 9),
          decoration: BoxDecoration(
            color: isSelected ? NColors.brand : NColors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isSelected || isToday ? NColors.brand : NColors.line,
            ),
          ),
          child: Column(
            children: [
              Text(
                DateFormat('E').format(day),
                style: NText.caption.copyWith(
                  fontSize: 10.5,
                  color: isSelected ? Colors.white : NColors.muted,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                '${day.day}',
                style: NText.h3.copyWith(
                  color: isSelected ? Colors.white : NColors.ink,
                ),
              ),
              const SizedBox(height: 4),
              Container(
                width: 5,
                height: 5,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: !planned
                      ? Colors.transparent
                      : isSelected
                      ? Colors.white
                      : NColors.brand,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The reminders and to-dos of one day.
class DayPlan extends StatefulWidget {
  const DayPlan({
    super.key,
    required this.reminders,
    required this.selected,
    required this.today,
    required this.onAddTodo,
    required this.onAddReminder,
    required this.onToggleDone,
    required this.onToggleItem,
    required this.onOpen,
    required this.onEdit,
    required this.onMove,
    required this.onDelete,
  });

  final List<Reminder> reminders;
  final DateTime selected;
  final DateTime today;
  final Future<bool> Function(String title, DateTime day) onAddTodo;
  final VoidCallback onAddReminder;
  final void Function(Reminder) onToggleDone;
  final void Function(Reminder, int index) onToggleItem;
  final void Function(Reminder) onOpen;
  final void Function(Reminder) onEdit;
  final void Function(Reminder, DateTime day) onMove;
  final void Function(Reminder) onDelete;

  @override
  State<DayPlan> createState() => _DayPlanState();
}

class _DayPlanState extends State<DayPlan> {
  final _title = TextEditingController();
  bool _adding = false;

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    final title = _title.text.trim();
    if (title.isEmpty || _adding) return;
    setState(() => _adding = true);
    final saved = await widget.onAddTodo(title, widget.selected);
    if (!mounted) return;
    if (saved) _title.clear();
    setState(() => _adding = false);
  }

  /// Unfinished work moves to the day after, but never into the past.
  DateTime _nextDay(DateTime day) =>
      day.isBefore(widget.today) ? widget.today : addDays(day, 1);

  Widget _todo(Reminder todo, {bool showDay = false}) {
    final target = _nextDay(todo.day);
    return TodoTile(
      key: ValueKey(todo.id),
      todo: todo,
      dayLabel: showDay ? planDayLabel(todo.day, widget.today) : null,
      moveLabel: 'Move to ${planDayLabel(target, widget.today)}',
      onToggleDone: () => widget.onToggleDone(todo),
      onMove: () => widget.onMove(todo, target),
      onEdit: () => widget.onEdit(todo),
      onDelete: () => widget.onDelete(todo),
    );
  }

  @override
  Widget build(BuildContext context) {
    final selected = widget.selected;
    final today = widget.today;
    final isPast = selected.isBefore(today);
    final timed =
        widget.reminders
            .where((entry) => !entry.isTodo && entry.occursOn(selected))
            .toList()
          ..sort((a, b) => _minutes(a).compareTo(_minutes(b)));
    final todos = widget.reminders
        .where((entry) => entry.isTodo && entry.day == selected)
        .toList();
    final openTodos = todos.where((todo) => !_isDone(todo)).toList();
    final doneTodos = todos.where(_isDone).toList();
    final overdue = selected == today
        ? (widget.reminders
              .where(
                (entry) =>
                    entry.isTodo && !_isDone(entry) && entry.day.isBefore(today),
              )
              .toList()
            ..sort((a, b) => a.eventAt.compareTo(b.eventAt)))
        : const <Reminder>[];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(planDayLabel(selected, today), style: NText.h2),
            ),
            if (!isPast)
              TextButton.icon(
                onPressed: widget.onAddReminder,
                icon: const Icon(Icons.alarm_add_rounded, size: 18),
                label: const Text('Reminder'),
              ),
          ],
        ),
        if (!isPast) ...[
          const SizedBox(height: 6),
          TextField(
            controller: _title,
            enabled: !_adding,
            maxLength: 160,
            textInputAction: TextInputAction.done,
            textCapitalization: TextCapitalization.sentences,
            onSubmitted: (_) => _add(),
            decoration: InputDecoration(
              hintText: 'Add a to-do, no time needed',
              counterText: '',
              filled: true,
              fillColor: NColors.white,
              prefixIcon: const Icon(
                Icons.check_circle_outline_rounded,
                color: NColors.muted,
              ),
              suffixIcon: IconButton(
                tooltip: 'Add to-do',
                onPressed: _adding ? null : _add,
                icon: const Icon(Icons.add_rounded, color: NColors.brand),
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(NRadius.md),
                borderSide: const BorderSide(color: NColors.line),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(NRadius.md),
                borderSide: const BorderSide(color: NColors.line),
              ),
            ),
          ),
        ],
        const SizedBox(height: 12),
        if (overdue.isNotEmpty) ...[
          Text(
            'UNFINISHED FROM EARLIER',
            style: NText.eyebrow.copyWith(color: NColors.travel),
          ),
          const SizedBox(height: 8),
          for (final todo in overdue) _todo(todo, showDay: true),
          const SizedBox(height: 8),
        ],
        for (final reminder in timed) _reminder(reminder),
        for (final todo in openTodos) _todo(todo),
        for (final todo in doneTodos) _todo(todo),
        if (timed.isEmpty && todos.isEmpty && overdue.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Center(
              child: Text('Nothing planned for this day.', style: NText.body),
            ),
          ),
      ],
    );
  }

  static bool _isDone(Reminder reminder) =>
      reminder.status == ReminderStatus.done;

  static int _minutes(Reminder reminder) {
    final time = reminder.eventAt.toLocal();
    return time.hour * 60 + time.minute;
  }

  Widget _reminder(Reminder reminder) {
    // A later repeat is only a preview. Finishing it would skip today's alert.
    final isPreview = reminder.day != widget.selected;
    final target = _nextDay(widget.selected);
    return ReminderCard(
      key: ValueKey(reminder.id),
      reminder: reminder,
      onToggleDone: isPreview ? null : () => widget.onToggleDone(reminder),
      onToggleItem: isPreview
          ? null
          : (index) => widget.onToggleItem(reminder, index),
      onTap: () => widget.onOpen(reminder),
      onEdit: () => widget.onEdit(reminder),
      onDelete: () => widget.onDelete(reminder),
      moveLabel: 'Move to ${planDayLabel(target, widget.today)}',
      onMove: reminder.isRepeating || _isDone(reminder)
          ? null
          : () => widget.onMove(reminder, target),
    );
  }
}

class TodoTile extends StatelessWidget {
  const TodoTile({
    super.key,
    required this.todo,
    required this.moveLabel,
    required this.onToggleDone,
    required this.onMove,
    required this.onEdit,
    required this.onDelete,
    this.dayLabel,
  });

  final Reminder todo;
  final String? dayLabel;
  final String moveLabel;
  final VoidCallback onToggleDone;
  final VoidCallback onMove;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final done = todo.status == ReminderStatus.done;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: NColors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(NRadius.md),
          side: const BorderSide(color: NColors.line),
        ),
        child: Row(
          children: [
            Checkbox(
              value: done,
              activeColor: NColors.labs,
              shape: const CircleBorder(),
              onChanged: (_) => onToggleDone(),
            ),
            Expanded(
              child: InkWell(
                onTap: onEdit,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        todo.title,
                        style: NText.h3.copyWith(
                          fontSize: 14,
                          color: done ? NColors.muted : NColors.ink,
                          decoration: done ? TextDecoration.lineThrough : null,
                        ),
                      ),
                      if (dayLabel != null)
                        Text(dayLabel!, style: NText.caption),
                    ],
                  ),
                ),
              ),
            ),
            if (!done)
              IconButton(
                tooltip: moveLabel,
                onPressed: onMove,
                icon: const Icon(
                  Icons.event_repeat_rounded,
                  size: 20,
                  color: NColors.brand,
                ),
              ),
            EntryMenu(onEdit: onEdit, onDelete: onDelete),
          ],
        ),
      ),
    );
  }
}

/// Changes the title or day of a to-do. Pops the edited copy.
class EditTodoDialog extends StatefulWidget {
  const EditTodoDialog({super.key, required this.todo, required this.today});

  final Reminder todo;
  final DateTime today;

  @override
  State<EditTodoDialog> createState() => _EditTodoDialogState();
}

class _EditTodoDialogState extends State<EditTodoDialog> {
  late final _title = TextEditingController(text: widget.todo.title);
  late DateTime _day = widget.todo.day;

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  Future<void> _pickDay() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _day,
      firstDate: _day.isBefore(widget.today) ? _day : widget.today,
      lastDate: DateTime(widget.today.year + 10, 12, 31),
    );
    if (mounted && date != null) setState(() => _day = date);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Edit to-do'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          controller: _title,
          autofocus: true,
          maxLength: 160,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: _pickDay,
          icon: const Icon(Icons.calendar_today_rounded, size: 16),
          label: Text(planDayLabel(_day, widget.today)),
        ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: _title.text.trim().isEmpty
            ? null
            : () => Navigator.of(
                context,
              ).pop(widget.todo.copyOn(_day, title: _title.text.trim())),
        child: const Text('Save'),
      ),
    ],
  );
}
