// Reminder data model + AI parse result. Local DB (Isar/Hive/Drift) mein yahi store karo.
import '../theme/nudgilo_tokens.dart';

enum AlertStyle { voiceAlarm, notification }
enum ReminderStatus { upcoming, snoozed, acknowledged, done, missed }
enum ReminderSource { voice, manual, googleCalendar, outlook, slack, gmail, notion, todoist }

enum ReminderSchedule {
  once,
  weekdays,
  weekends,
  allDays,
  custom;

  String get label => switch (this) {
    ReminderSchedule.once => 'Once',
    ReminderSchedule.weekdays => 'Weekdays',
    ReminderSchedule.weekends => 'Weekends',
    ReminderSchedule.allDays => 'All Days',
    ReminderSchedule.custom => 'Custom',
  };

  String get description => switch (this) {
    ReminderSchedule.once => 'One-time',
    ReminderSchedule.weekdays => 'Mon–Fri',
    ReminderSchedule.weekends => 'Sat–Sun',
    ReminderSchedule.allDays => 'Every day',
    ReminderSchedule.custom => 'Chosen days',
  };

  /// ISO weekdays (DateTime.monday = 1 .. DateTime.sunday = 7).
  /// A [custom] schedule keeps its days in [Reminder.customDays].
  List<int> get daysOfWeek => switch (this) {
    ReminderSchedule.once || ReminderSchedule.custom => const [],
    ReminderSchedule.weekdays => const [
      DateTime.monday,
      DateTime.tuesday,
      DateTime.wednesday,
      DateTime.thursday,
      DateTime.friday,
    ],
    ReminderSchedule.weekends => const [
      DateTime.saturday,
      DateTime.sunday,
    ],
    ReminderSchedule.allDays => const [
      DateTime.monday,
      DateTime.tuesday,
      DateTime.wednesday,
      DateTime.thursday,
      DateTime.friday,
      DateTime.saturday,
      DateTime.sunday,
    ],
  };

  /// The named schedule for a set of ISO weekdays, or [custom] if none matches.
  static ReminderSchedule fromDays(Set<int> days) => values.firstWhere(
    (value) =>
        value != custom &&
        value.daysOfWeek.length == days.length &&
        days.containsAll(value.daysOfWeek),
    orElse: () => custom,
  );

  static ReminderSchedule fromJsonValue(Object? raw) {
    if (raw is String) {
      final normalized = raw.trim();
      for (final value in ReminderSchedule.values) {
        if (value.name == normalized ||
            value.name.toLowerCase() == normalized.toLowerCase() ||
            (normalized == 'all_days' && value == ReminderSchedule.allDays)) {
          return value;
        }
      }
    }
    return ReminderSchedule.once;
  }
}

class ChecklistItem {
  ChecklistItem({required this.label, this.hint, this.checked = false, this.emoji});
  final String label; // "Charger"
  final String? hint; // "At your seat socket"
  final String? emoji; // "🔌"
  bool checked;

  Map<String, dynamic> toJson() => {'label': label, 'hint': hint, 'emoji': emoji, 'checked': checked};
  factory ChecklistItem.fromJson(Map<String, dynamic> j) =>
      ChecklistItem(label: j['label'], hint: j['hint'], emoji: j['emoji'], checked: j['checked'] ?? false);
}

class Reminder {
  Reminder({
    required this.id,
    required this.title,
    required this.category,
    required this.eventAt, // event ka time (meeting 10:00)
    this.leadMinutes = 10, // kitni der pehle nudge (0 = exact time alarm, e.g. wake-up)
    this.alertStyle = AlertStyle.voiceAlarm,
    this.schedule = ReminderSchedule.once,
    this.items = const [],
    this.note,
    this.source = ReminderSource.voice,
    this.externalId, // calendar event id / slack message ts
    this.joinUrl, // Meet/Zoom link from calendar
    this.leaveTrigger = false, // Labs: nudge when leaving place
    this.syncTo = const [], // ['gcal','slack']
    this.status = ReminderStatus.upcoming,
    this.snoozedUntil,
    this.spokenText,
    this.customDays = const [],
    this.isTodo = false,
  });

  final String id;
  String title;
  ReminderCategory category;
  DateTime eventAt;
  int leadMinutes;
  AlertStyle alertStyle;
  ReminderSchedule schedule;
  List<ChecklistItem> items;
  String? note;
  ReminderSource source;
  String? externalId;
  String? joinUrl;
  bool leaveTrigger;
  List<String> syncTo;
  ReminderStatus status;
  DateTime? snoozedUntil;
  final String? spokenText;

  /// ISO weekdays for [ReminderSchedule.custom].
  List<int> customDays;

  /// A to-do belongs to the calendar day of [eventAt]. It has no time or alert.
  final bool isTodo;

  List<int> get daysOfWeek => schedule == ReminderSchedule.custom
      ? customDays
      : schedule.daysOfWeek;

  bool get isRepeating => daysOfWeek.isNotEmpty;

  /// For example "Weekdays" or "Mon, Wed, Fri".
  String get scheduleLabel => schedule == ReminderSchedule.custom
      ? customDays.map((day) => weekdayNames[day - 1]).join(', ')
      : schedule.label;

  static const weekdayNames = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

  DateTime get day {
    final local = eventAt.toLocal();
    return DateTime(local.year, local.month, local.day);
  }

  /// Whether this belongs on [date], including future repeats.
  bool occursOn(DateTime date) =>
      day == date ||
      (isRepeating && date.isAfter(day) && daysOfWeek.contains(date.weekday));

  /// An editable copy on [date] at the same time of day.
  Reminder copyOn(DateTime date, {String? title}) {
    final local = eventAt.toLocal();
    return Reminder(
      id: id,
      title: title ?? this.title,
      category: category,
      eventAt: DateTime(
        date.year,
        date.month,
        date.day,
        local.hour,
        local.minute,
      ),
      leadMinutes: leadMinutes,
      alertStyle: alertStyle,
      schedule: schedule,
      customDays: customDays,
      items: items,
      note: note,
      source: source,
      externalId: externalId,
      joinUrl: joinUrl,
      leaveTrigger: leaveTrigger,
      syncTo: syncTo,
      spokenText: spokenText,
      isTodo: isTodo,
    );
  }

  String get announcement {
    final saved = spokenText?.trim();
    if (saved != null && saved.isNotEmpty && saved != 'Reminder: $title') {
      return saved;
    }
    if (items.isEmpty) return 'Reminder: $title';
    return 'Reminder: $title. Checklist: ${items.map((item) => item.label).join(', ')}.';
  }

  /// Asli alarm/notification is time pe fire hoga.
  DateTime get nudgeAt => snoozedUntil ?? eventAt.subtract(Duration(minutes: leadMinutes));

  /// Returns the earliest valid local occurrence on or after [eventAt] (and after [now])
  /// that matches [schedule]. For [ReminderSchedule.once], returns [eventAt].
  DateTime alignEventToSchedule({DateTime? now}) {
    final localEvent = eventAt.toLocal();
    if (!isRepeating) return localEvent;
    final reference = (now ?? DateTime.now()).toLocal();
    final eventDate = DateTime(localEvent.year, localEvent.month, localEvent.day);
    final refDate = DateTime(reference.year, reference.month, reference.day);
    final startDate = eventDate.isAfter(refDate) ? eventDate : refDate;
    return _findNextMatchingOccurrence(
      startDate: startDate,
      hour: localEvent.hour,
      minute: localEvent.minute,
      leadMinutes: leadMinutes,
      daysOfWeek: daysOfWeek,
      after: reference,
    ) ?? localEvent;
  }

  /// Returns the next occurrence strictly after the current [eventAt] (and after [now]),
  /// or null for one-time reminders.
  DateTime? nextScheduledEvent({DateTime? now}) {
    if (!isRepeating) return null;
    final localEvent = eventAt.toLocal();
    final reference = (now ?? DateTime.now()).toLocal();
    final nextDayAfterEvent = DateTime(
      localEvent.year,
      localEvent.month,
      localEvent.day + 1,
    );
    final refDate = DateTime(reference.year, reference.month, reference.day);
    final startDate =
        nextDayAfterEvent.isAfter(refDate) ? nextDayAfterEvent : refDate;
    return _findNextMatchingOccurrence(
      startDate: startDate,
      hour: localEvent.hour,
      minute: localEvent.minute,
      leadMinutes: leadMinutes,
      daysOfWeek: daysOfWeek,
      after: reference,
    );
  }

  static DateTime? _findNextMatchingOccurrence({
    required DateTime startDate,
    required int hour,
    required int minute,
    required int leadMinutes,
    required List<int> daysOfWeek,
    required DateTime after,
  }) {
    for (var offset = 0; offset < 14; offset++) {
      final candidate = DateTime(
        startDate.year,
        startDate.month,
        startDate.day + offset,
        hour,
        minute,
      );
      if (candidate.hour != hour || candidate.minute != minute) {
        continue;
      }
      if (!daysOfWeek.contains(candidate.weekday)) {
        continue;
      }
      final candidateNudge = candidate.subtract(Duration(minutes: leadMinutes));
      if (candidateNudge.isAfter(after)) {
        return candidate;
      }
    }
    return null;
  }
}

/// LLM se aane wala JSON (ek sentence mein MULTIPLE reminders ho sakte hain).
/// Example: "Mujhe 7 baje utha dena, aur 10 baje meri Alex ke saath meeting hai."
/// {
///   "language": "hinglish",
///   "reminders": [
///     {"title":"Wake up","category":"wake","date":"2026-11-27","time":"07:00","lead_minutes":0,
///      "items":[],"confidence":0.86,"assumption":"AM guessed from 'utha dena'"},
///     {"title":"Meeting with Alex","category":"meeting","date":null,"time":"10:00","lead_minutes":10,
///      "items":[],"confidence":0.55,
///      "clarify":{"question":"Your meeting with Alex — tomorrow at 10 AM, or today (in 19 min)?",
///                 "options":[{"label":"Tomorrow 10 AM","date":"2026-11-27"},{"label":"Today 10 AM","date":"2026-11-26"}]}}
///   ],
///   "spoken_confirmation": "Done — 2 reminders set. Alarm at 7:00 AM tomorrow..."
/// }
class ParsedReminder {
  ParsedReminder({
    required this.title,
    required this.category,
    this.date,
    this.time,
    this.leadMinutes,
    this.schedule = ReminderSchedule.once,
    this.items = const [],
    this.confidence = 1,
    this.assumption,
    this.clarifyQuestion,
    this.clarifyOptions = const [],
  });

  final String title;
  final ReminderCategory category;
  final String? date; // yyyy-MM-dd, null = ambiguous
  final String? time; // HH:mm 24h
  final int? leadMinutes; // null → user default (Settings)
  final ReminderSchedule schedule;
  final List<String> items;
  final double confidence;
  final String? assumption; // UI mein "✨ AM guessed from…" dikhana
  final String? clarifyQuestion; // non-null → ek quick question pucho
  final List<Map<String, dynamic>> clarifyOptions;

  bool get needsClarification => clarifyQuestion != null;

  factory ParsedReminder.fromJson(Map<String, dynamic> j) => ParsedReminder(
        title: j['title'],
        category: ReminderCategory.values.firstWhere((c) => c.name == j['category'], orElse: () => ReminderCategory.personal),
        date: j['date'],
        time: j['time'],
        leadMinutes: j['lead_minutes'],
        schedule: ReminderSchedule.fromJsonValue(j['schedule']),
        items: List<String>.from(j['items'] ?? const []),
        confidence: (j['confidence'] ?? 1).toDouble(),
        assumption: j['assumption'],
        clarifyQuestion: j['clarify']?['question'],
        clarifyOptions: List<Map<String, dynamic>>.from(j['clarify']?['options'] ?? const []),
      );
}
