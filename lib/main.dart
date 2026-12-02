import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import 'models/reminder.dart';
import 'screens/alert_screen.dart';
import 'screens/create_reminder_sheet.dart';
import 'screens/lists_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/voice_recorder_screen.dart';
import 'services/device_reminder_alarms.dart';
import 'services/foreground_reminder_alerts.dart';
import 'services/reminder_api.dart';
import 'theme/nudgilo_tokens.dart';
import 'widgets/hero_next_card.dart';
import 'widgets/reminder_card.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const NudgiloApp());
}

class NudgiloApp extends StatelessWidget {
  const NudgiloApp({super.key, this.api});

  final ReminderApi? api;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Nudgilo',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: NColors.canvas,
        colorScheme: ColorScheme.fromSeed(
          seedColor: NColors.brand,
          primary: NColors.brand,
          surface: NColors.canvas,
        ),
        textTheme: GoogleFonts.plusJakartaSansTextTheme(Theme.of(context).textTheme),
      ),
      home: _BrandedStartup(child: MainShellScreen(api: api)),
    );
  }
}

class _BrandedStartup extends StatefulWidget {
  const _BrandedStartup({required this.child});

  final Widget child;

  @override
  State<_BrandedStartup> createState() => _BrandedStartupState();
}

class _BrandedStartupState extends State<_BrandedStartup> {
  late final Timer _startupTimer;
  bool _showSplash = true;

  @override
  void initState() {
    super.initState();
    _startupTimer = Timer(const Duration(milliseconds: 1800), () {
      if (mounted) {
        setState(() => _showSplash = false);
      }
    });
  }

  @override
  void dispose() {
    _startupTimer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      ExcludeSemantics(
        excluding: _showSplash,
        child: IgnorePointer(ignoring: _showSplash, child: widget.child),
      ),
      IgnorePointer(
        ignoring: !_showSplash,
        child: AnimatedOpacity(
          opacity: _showSplash ? 1.0 : 0.0,
          duration: NMotion.normal,
          curve: NMotion.curve,
          child: GestureDetector(
            onTap: () {
              _startupTimer.cancel();
              setState(() => _showSplash = false);
            },
            child: ColoredBox(
              color: NColors.brandDeep,
              child: Image.asset(
                'assets/brand/splash_reference.png',
                fit: BoxFit.contain,
                semanticLabel: 'Nudgilo',
              ),
            ),
          ),
        ),
      ),
    ],
  );
}

class MainShellScreen extends StatefulWidget {
  const MainShellScreen({super.key, this.api});

  final ReminderApi? api;

  @override
  State<MainShellScreen> createState() => _MainShellScreenState();
}

class _MainShellScreenState extends State<MainShellScreen> {
  int _currentTabIndex = 0;
  late final ReminderApi _api;
  late final ForegroundReminderAlerts _alerts;
  late final AppLifecycleListener _lifecycle;
  FlutterTts? _tts;
  final _deviceAlarms = DeviceReminderAlarms();
  final Map<String, DateTime> _scheduledOnDevice = {};
  Future<void> _alarmQueue = Future.value();
  final List<Reminder> _reminders = [];
  final Set<String> _updating = {};
  bool _loadFailed = false;
  ReminderCategory? _selectedFilter;

  @override
  void initState() {
    super.initState();
    _api = widget.api ?? ReminderApi();
    _alerts = ForegroundReminderAlerts(_announceReminder);
    _lifecycle = AppLifecycleListener(
      onStateChange: (state) {
        final active = state == AppLifecycleState.resumed;
        _alerts.setActive(active);
        if (active && _reminders.isNotEmpty) {
          unawaited(_syncDeviceAlarms(List.of(_reminders)));
        }
      },
    );
    _loadReminders();
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _alerts.dispose();
    final tts = _tts;
    tts?.stop().ignore();
    if (widget.api == null) _api.close();
    super.dispose();
  }

  Future<void> _loadReminders() async {
    try {
      final reminders = await _api.list();
      if (!mounted) return;
      setState(() {
        final existing = _reminders.map((reminder) => reminder.id).toSet();
        _reminders.addAll(reminders.where((reminder) => !existing.contains(reminder.id)));
        _loadFailed = false;
      });
      _refreshForegroundAlarms();
      unawaited(_syncDeviceAlarms(reminders));
    } catch (_) {
      if (mounted) setState(() => _loadFailed = true);
    }
  }

  Future<void> _announceReminder(Reminder reminder) async {
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    messenger.showSnackBar(SnackBar(content: Text('Reminder: ${reminder.title}')));
    if (reminder.alertStyle != AlertStyle.voiceAlarm) return;
    await _speakReminder(reminder);
  }

  Future<void> _speakReminder(Reminder reminder) async {
    try {
      final tts = _tts ??= FlutterTts();
      await tts.awaitSpeakCompletion(true);
      if (mounted) await tts.speak(reminder.announcement);
    } catch (error) {
      debugPrint('Reminder speech failed: $error');
    }
  }

  void _refreshForegroundAlarms() => _alerts.update(
    _reminders.where((reminder) => _scheduledOnDevice[reminder.id] != reminder.nudgeAt),
  );

  bool _isUpcoming(Reminder reminder) =>
      (reminder.status == ReminderStatus.upcoming ||
          reminder.status == ReminderStatus.snoozed) &&
      reminder.nudgeAt.isAfter(DateTime.now());

  Future<void> _syncDeviceAlarms(
    List<Reminder> reminders, {
    bool requestPermissions = false,
  }) {
    final ids = reminders.map((reminder) => reminder.id).toSet();
    final sync = _alarmQueue.then((_) async {
      if (!mounted) return;
      var canPrompt = requestPermissions;
      var limited = false;
      var unavailable = false;
      final newlyScheduled = <DateTime>[];
      for (final reminder in _reminders.where((entry) => ids.contains(entry.id)).toList()) {
        if (!mounted) return;
        final id = reminder.id;
        if (!_isUpcoming(reminder)) {
          if (reminder.status != ReminderStatus.upcoming &&
              reminder.status != ReminderStatus.snoozed) {
            try {
              await _deviceAlarms.cancel(id);
            } catch (_) {
              if (requestPermissions && mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('The phone could not cancel this alarm.')),
                );
              }
            }
          }
          _scheduledOnDevice.remove(id);
          continue;
        }
        final time = reminder.nudgeAt;
        if (_scheduledOnDevice[id] == time) continue;
        final result = await _deviceAlarms.schedule(
          reminder,
          requestPermissions: canPrompt,
        );
        canPrompt = false;
        if (result == DeviceAlarmResult.scheduled) {
          _scheduledOnDevice[id] = time;
          newlyScheduled.add(time);
        } else {
          _scheduledOnDevice.remove(id);
          limited |= result == DeviceAlarmResult.limited;
          unavailable |= result == DeviceAlarmResult.unavailable;
        }
        if (mounted) _refreshForegroundAlarms();
      }
      if (!mounted) return;
      _refreshForegroundAlarms();
      if (!requestPermissions) return;
      if (!limited && !unavailable) {
        if (newlyScheduled.isNotEmpty) {
          final message = newlyScheduled.length == 1
              ? 'Alarm set for ${DateFormat.yMMMd().add_jm().format(newlyScheduled.single)}.'
              : '${newlyScheduled.length} alarms set.';
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
        }
        return;
      }
      final message = unavailable
          ? 'Reminder saved. Enable phone alarm or notification access for alerts when Nudgilo is closed.'
          : defaultTargetPlatform == TargetPlatform.android
              ? 'Reminder saved. Allow Alarms & reminders for exact spoken alerts.'
              : 'Reminder saved. Allow Alarms and notifications for the full spoken alert.';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
    });
    _alarmQueue = sync.catchError((Object error) {
      debugPrint('Device alarm sync failed: $error');
    });
    return _alarmQueue;
  }

  void _openVoiceRecorder() {
    Navigator.of(context).push(MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (_) => VoiceRecorderScreen(
        api: _api,
        onRemindersCreated: (newItems) async {
          if (!mounted) return;
          setState(() => _reminders.insertAll(0, newItems));
          _refreshForegroundAlarms();
          await _syncDeviceAlarms(newItems, requestPermissions: true);
        },
      ),
    ));
  }

  void _openCreateSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => CreateReminderSheet(
        onCreated: (item) async {
          final saved = await _api.saveManual(item);
          if (!mounted) return;
          setState(() => _reminders.insert(0, saved));
          _refreshForegroundAlarms();
          await _syncDeviceAlarms([saved], requestPermissions: true);
        },
      ),
    );
  }

  void _toggleChecklistItem(Reminder reminder, int index) {
    setState(() {
      final item = reminder.items[index];
      item.checked = !item.checked;
    });
  }

  void _openAlertPreview(Reminder reminder) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => AlertScreen(
          reminder: reminder,
          onPlay: () => _speakReminder(reminder),
          onSnooze: () => _changeStatus(reminder, ReminderStatus.snoozed, snoozeMinutes: 5),
          onDone: () => _changeStatus(reminder, ReminderStatus.done),
        ),
        fullscreenDialog: true,
      ),
    );
  }

  Future<bool> _toggleDone(Reminder reminder) => _changeStatus(
    reminder,
    reminder.status == ReminderStatus.done ? ReminderStatus.upcoming : ReminderStatus.done,
  );

  Future<bool> _changeStatus(
    Reminder reminder,
    ReminderStatus status, {
    int? snoozeMinutes,
  }) async {
    if (!_updating.add(reminder.id)) return false;
    try {
      final saved = await _api.changeStatus(reminder, status, snoozeMinutes: snoozeMinutes);
      if (!mounted) return false;
      setState(() {
        reminder.status = saved.status;
        reminder.snoozedUntil = saved.snoozedUntil;
      });
      _refreshForegroundAlarms();
      await _syncDeviceAlarms([reminder], requestPermissions: true);
      return true;
    } catch (_) {
      if (!mounted) return false;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not update the reminder. Try again.')),
      );
      return false;
    } finally {
      _updating.remove(reminder.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _currentTabIndex,
        children: [
          _buildTodayTab(),
          _buildRemindersTab(),
          ListsScreen(
            reminders: _reminders,
            onToggleItem: _toggleChecklistItem,
          ),
          const SettingsScreen(),
        ],
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
      floatingActionButton: Container(
        height: 64,
        width: 64,
        margin: const EdgeInsets.only(top: 24),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: NColors.heroCard,
          boxShadow: [
            BoxShadow(
              color: NColors.brandDeep.withValues(alpha: 0.35),
              blurRadius: 18,
              spreadRadius: 2,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: () => _openVoiceRecorder(),
            child: const Center(
              child: Icon(Icons.mic, color: Colors.white, size: 30),
            ),
          ),
        ),
      ),
      bottomNavigationBar: Container(
        height: 84,
        decoration: BoxDecoration(
          color: Colors.white,
          border: const Border(top: BorderSide(color: NColors.line, width: 1)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 10,
              offset: const Offset(0, -4),
            ),
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            _buildNavItem(0, Icons.today_rounded, 'Today'),
            _buildNavItem(1, Icons.notifications_none_rounded, 'Reminders'),
            const SizedBox(width: 48), // Spacer for central Mic FAB
            _buildNavItem(2, Icons.checklist_rounded, 'Lists'),
            _buildNavItem(3, Icons.tune_rounded, 'Settings'),
          ],
        ),
      ),
    );
  }

  Widget _buildNavItem(int index, IconData icon, String label) {
    final isSelected = _currentTabIndex == index;
    return GestureDetector(
      onTap: () => setState(() => _currentTabIndex = index),
      behavior: HitTestBehavior.opaque,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            icon,
            color: isSelected ? NColors.brand : NColors.muted,
            size: 24,
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: NText.caption.copyWith(
              color: isSelected ? NColors.brand : NColors.muted,
              fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTodayTab() {
    final now = DateTime.now();
    final dateStr = DateFormat('EEEE, d MMM').format(now);
    final hour = now.hour;
    final greeting = hour < 12
        ? 'Good morning ☀️'
        : (hour < 17 ? 'Good afternoon 🌤️' : 'Good evening 🌙');

    final next = _reminders.where(_isUpcoming).toList()
      ..sort((a, b) => a.nudgeAt.compareTo(b.nudgeAt));
    final heroReminder = next.firstOrNull;

    return Scaffold(
      backgroundColor: NColors.canvas,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
          children: [
            // Top header
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(dateStr.toUpperCase(), style: NText.eyebrow),
                      const SizedBox(height: 4),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(greeting, style: NText.h1),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Row(
                  children: [
                    Material(
                      color: NColors.brandSoft,
                      borderRadius: BorderRadius.circular(NRadius.chip),
                      child: InkWell(
                        onTap: _openCreateSheet,
                        borderRadius: BorderRadius.circular(NRadius.chip),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.add_rounded,
                                color: NColors.brand,
                                size: 18,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                'New',
                                style: NText.caption.copyWith(
                                  color: NColors.brand,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    GestureDetector(
                      onTap: () => setState(() => _currentTabIndex = 3),
                      child: Container(
                        width: 40,
                        height: 40,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: NColors.heroCard,
                        ),
                        child: Center(
                          child: Image.asset(
                            'assets/brand/logo_mark_white.png',
                            width: 22,
                            height: 22,
                            semanticLabel: 'Nudgilo',
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 20),

            // Hero Card
            if (heroReminder != null) ...[
              HeroNextCard(
                reminder: heroReminder,
                onPreviewAlert: () => _openAlertPreview(heroReminder),
              ),
              const SizedBox(height: 14),
            ],

            // 2-Column Bento Quick Summary (matching Settings)
            Row(
              children: [
                Expanded(
                  child: _BentoSummaryTile(
                    icon: Icons.notifications_active_rounded,
                    tag: 'TODAY',
                    label: 'Active nudges',
                    value: '${_reminders.where((r) => r.status != ReminderStatus.done).length} upcoming',
                    highlighted: true,
                    onTap: () => setState(() => _currentTabIndex = 1),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _BentoSummaryTile(
                    icon: Icons.mic_rounded,
                    tag: 'VOICE',
                    label: 'Quick capture',
                    value: 'Tap to speak',
                    onTap: _openVoiceRecorder,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 22),

            // Today Timeline Section
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    const Icon(Icons.timeline_rounded, size: 18, color: NColors.ink),
                    const SizedBox(width: 6),
                    Text('TODAY TIMELINE', style: NText.eyebrow.copyWith(color: NColors.ink)),
                  ],
                ),
                Text(
                  '${_reminders.where((r) => r.status != ReminderStatus.done).length} active',
                  style: NText.caption.copyWith(color: NColors.muted, fontWeight: FontWeight.w600),
                ),
              ],
            ),
            const SizedBox(height: 12),

            if (_loadFailed)
              TextButton(
                onPressed: _loadReminders,
                child: const Text('Could not load reminders. Retry'),
              ),
            ..._reminders.map((rem) => ReminderCard(
              reminder: rem,
              onToggleDone: () => _toggleDone(rem),
              onToggleItem: (idx) => _toggleChecklistItem(rem, idx),
              onTap: () => _openAlertPreview(rem),
            )),

            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }

  Widget _buildRemindersTab() {
    final filtered = _selectedFilter == null
        ? _reminders
        : _reminders.where((r) => r.category == _selectedFilter).toList();
    final upcomingCount = _reminders.where(_isUpcoming).length;
    final doneCount =
        _reminders.where((r) => r.status == ReminderStatus.done).length;

    return Scaffold(
      backgroundColor: NColors.canvas,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Padding(
              padding: const EdgeInsets.fromLTRB(
                NSpace.page,
                14,
                NSpace.page,
                14,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Reminders', style: NText.h1),
                  Row(
                    children: [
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
                          '${_reminders.length} total',
                          style: NText.caption.copyWith(
                            color: NColors.brand,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Material(
                        color: NColors.brand,
                        borderRadius: BorderRadius.circular(NRadius.chip),
                        child: InkWell(
                          onTap: _openCreateSheet,
                          borderRadius: BorderRadius.circular(NRadius.chip),
                          child: const Padding(
                            padding: EdgeInsets.all(7),
                            child: Icon(
                              Icons.add_rounded,
                              color: NColors.white,
                              size: 20,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // 2-Column Bento Stats Row
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: NSpace.page),
              child: Row(
                children: [
                  Expanded(
                    child: _BentoSummaryTile(
                      icon: Icons.upcoming_rounded,
                      tag: 'ACTIVE',
                      label: 'Upcoming',
                      value: '$upcomingCount',
                      highlighted: true,
                      onTap: () => setState(() => _selectedFilter = null),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _BentoSummaryTile(
                      icon: Icons.check_circle_outline_rounded,
                      tag: 'DONE',
                      label: 'Completed',
                      value: '$doneCount',
                      onTap: () => setState(() => _selectedFilter = null),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Monochrome + Purple Filter Chips
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(
                horizontal: NSpace.page,
                vertical: 4,
              ),
              child: Row(
                children: [
                  ChoiceChip(
                    label: const Text('All'),
                    selected: _selectedFilter == null,
                    showCheckmark: false,
                    onSelected: (sel) => setState(() => _selectedFilter = null),
                    selectedColor: NColors.brand,
                    backgroundColor: NColors.white,
                    side: BorderSide(
                      color: _selectedFilter == null
                          ? NColors.brand
                          : NColors.line,
                    ),
                    labelStyle: NText.caption.copyWith(
                      color:
                          _selectedFilter == null ? NColors.white : NColors.ink,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(width: 8),
                  ...ReminderCategory.values.map((cat) {
                    final isSelected = _selectedFilter == cat;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(cat.label),
                        selected: isSelected,
                        showCheckmark: false,
                        onSelected: (sel) =>
                            setState(() => _selectedFilter = sel ? cat : null),
                        selectedColor: NColors.brand,
                        backgroundColor: NColors.white,
                        side: BorderSide(
                          color: isSelected ? NColors.brand : NColors.line,
                        ),
                        labelStyle: NText.caption.copyWith(
                          color: isSelected ? NColors.white : NColors.ink,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    );
                  }),
                ],
              ),
            ),
            const SizedBox(height: 10),

            // Reminder List
            Expanded(
              child: filtered.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          SvgPicture.asset(
                            mascotAsset(MascotMood.sleep),
                            width: 80,
                          ),
                          const SizedBox(height: 14),
                          Text(
                            'No reminders found',
                            style: NText.h3.copyWith(color: NColors.muted),
                          ),
                        ],
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.symmetric(
                        horizontal: NSpace.page,
                        vertical: 8,
                      ),
                      itemCount: filtered.length,
                      itemBuilder: (ctx, i) {
                        final rem = filtered[i];
                        return ReminderCard(
                          reminder: rem,
                          onToggleDone: () => _toggleDone(rem),
                          onToggleItem: (idx) => _toggleChecklistItem(rem, idx),
                          onTap: () => _openAlertPreview(rem),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BentoSummaryTile extends StatelessWidget {
  const _BentoSummaryTile({
    required this.icon,
    required this.tag,
    required this.label,
    required this.value,
    required this.onTap,
    this.highlighted = false,
  });

  final IconData icon;
  final String tag;
  final String label;
  final String value;
  final VoidCallback onTap;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: highlighted ? NColors.brandTint : NColors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(NRadius.md),
        side: BorderSide(
          color: highlighted
              ? NColors.brand.withValues(alpha: 0.22)
              : NColors.line,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(NRadius.md),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: NColors.brandSoft,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(icon, size: 17, color: NColors.brand),
                  ),
                  Text(
                    tag,
                    style: NText.eyebrow.copyWith(
                      color: NColors.brand,
                      fontSize: 9,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(label, style: NText.caption),
              const SizedBox(height: 2),
              Text(
                value,
                style: NText.label.copyWith(
                  color: NColors.ink,
                  fontWeight: FontWeight.w700,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
