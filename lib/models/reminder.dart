// Reminder data model + AI parse result. Local DB (Isar/Hive/Drift) mein yahi store karo.
import '../theme/nudgilo_tokens.dart';

enum AlertStyle { voiceAlarm, notification }
enum ReminderStatus { upcoming, snoozed, acknowledged, done, missed }
enum ReminderSource { voice, manual, googleCalendar, outlook, slack, gmail, notion, todoist }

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
  });

  final String id;
  String title;
  ReminderCategory category;
  DateTime eventAt;
  int leadMinutes;
  AlertStyle alertStyle;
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
        items: List<String>.from(j['items'] ?? const []),
        confidence: (j['confidence'] ?? 1).toDouble(),
        assumption: j['assumption'],
        clarifyQuestion: j['clarify']?['question'],
        clarifyOptions: List<Map<String, dynamic>>.from(j['clarify']?['options'] ?? const []),
      );
}
