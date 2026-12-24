import 'dart:async';

import '../models/reminder.dart';

class ForegroundReminderAlerts {
  ForegroundReminderAlerts(this._announce, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now {
    _startedAt = _clock();
  }

  final Future<void> Function(Reminder) _announce;
  final DateTime Function() _clock;
  late final DateTime _startedAt;
  final Map<String, DateTime> _announced = {};
  List<Reminder> _reminders = [];
  Timer? _timer;
  bool _active = true;
  bool _announcing = false;

  void update(Iterable<Reminder> reminders) {
    _reminders =
        reminders.where((reminder) {
            return !reminder.isTodo &&
                (reminder.status == ReminderStatus.upcoming ||
                    reminder.status == ReminderStatus.snoozed) &&
                !reminder.nudgeAt.isBefore(_startedAt);
          }).toList()
          ..sort((first, second) => first.nudgeAt.compareTo(second.nudgeAt));
    _schedule();
  }

  void setActive(bool active) {
    _active = active;
    _schedule();
  }

  void _schedule() {
    _timer?.cancel();
    if (!_active || _announcing) return;
    for (final reminder in _reminders) {
      if (_announced[reminder.id] == reminder.nudgeAt) continue;
      final delay = reminder.nudgeAt.difference(_clock());
      _timer = Timer(delay, () => _fire(reminder));
      break;
    }
  }

  Future<void> _fire(Reminder reminder) async {
    _announcing = true;
    _announced[reminder.id] = reminder.nudgeAt;
    try {
      await _announce(reminder);
    } finally {
      _announcing = false;
      _schedule();
    }
  }

  void dispose() => setActive(false);
}
