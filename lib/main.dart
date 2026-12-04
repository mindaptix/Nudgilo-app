import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/services.dart' show MissingPluginException;
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import 'models/reminder.dart';
import 'screens/alert_screen.dart';
import 'screens/apps_screen.dart';
import 'screens/arrival_screen.dart';
import 'screens/checklist_detail_screen.dart';
import 'screens/create_reminder_sheet.dart';
import 'screens/leaving_screen.dart';
import 'screens/lists_screen.dart';
import 'screens/onboarding_screen.dart';
import 'screens/permissions_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/voice_recorder_screen.dart';
import 'services/connected_apps_store.dart';
import 'services/device_reminder_alarms.dart';
import 'services/foreground_reminder_alerts.dart';
import 'services/reminder_api.dart';
import 'theme/nudgilo_tokens.dart';
import 'widgets/hero_next_card.dart';
import 'widgets/just_say_it_carousel.dart';
import 'widgets/reminder_card.dart';
import 'widgets/sync_strip.dart';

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
        textTheme: GoogleFonts.plusJakartaSansTextTheme(
          Theme.of(context).textTheme,
        ),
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

enum _StartupStage { splash, onboard, perms, home }

class _BrandedStartupState extends State<_BrandedStartup>
    with SingleTickerProviderStateMixin {
  late final Timer _startupTimer;
  late final AnimationController _dotsController;
  _StartupStage _stage = _StartupStage.splash;

  @override
  void initState() {
    super.initState();
    _dotsController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..repeat();
    _startupTimer = Timer(
      const Duration(milliseconds: 1800),
      _advanceFromSplash,
    );
  }

  void _advanceFromSplash() {
    if (!mounted || _stage != _StartupStage.splash) return;
    setState(() => _stage = _StartupStage.onboard);
  }

  @override
  void dispose() {
    _startupTimer.cancel();
    _dotsController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_stage == _StartupStage.home) {
      return widget.child;
    }
    if (_stage == _StartupStage.onboard) {
      return OnboardingScreen(
        onComplete: () => setState(() => _stage = _StartupStage.perms),
      );
    }
    if (_stage == _StartupStage.perms) {
      return PermissionsScreen(
        onContinue: () => setState(() => _stage = _StartupStage.home),
      );
    }

    return GestureDetector(
      onTap: () {
        _startupTimer.cancel();
        _advanceFromSplash();
      },
      child: Scaffold(
        backgroundColor: NColors.brandDeep,
        body: Stack(
          fit: StackFit.expand,
          children: [
            Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Image.asset(
                    'assets/brand/logo_mark_white.png',
                    width: 150,
                    height: 150,
                    semanticLabel: 'Nudgilo',
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Nudgilo',
                    style: NText.display.copyWith(
                      color: Colors.white,
                      fontSize: 40,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -1.4,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'A little nudge. Right on time.',
                    style: NText.body.copyWith(
                      fontSize: 15,
                      color: const Color(0xFFC2B6FF),
                    ),
                  ),
                ],
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 70,
              child: Center(
                child: AnimatedBuilder(
                  animation: _dotsController,
                  builder: (context, _) {
                    return Row(
                      mainAxisSize: MainAxisSize.min,
                      children: List.generate(3, (i) {
                        final phase = (_dotsController.value - i * 0.18) % 1.0;
                        final pulse = 0.5 - (phase - 0.5).abs(); // 0..0.5..0
                        final t = (pulse * 2).clamp(0.0, 1.0);
                        return Container(
                          width: 7,
                          height: 7,
                          margin: const EdgeInsets.symmetric(horizontal: 4.5),
                          decoration: BoxDecoration(
                            color: Color.lerp(
                              const Color(0xFF8E7BFF).withValues(alpha: 0.35),
                              const Color(0xFFE5DEFF),
                              t,
                            ),
                            shape: BoxShape.circle,
                          ),
                        );
                      }),
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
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

  Future<T> _readDefault<T>(
    T? Function(SharedPreferences) read,
    T fallback,
  ) async {
    try {
      return read(await SharedPreferences.getInstance()) ?? fallback;
    } on MissingPluginException {
      return fallback;
    }
  }

  final _deviceAlarms = DeviceReminderAlarms();
  final Map<String, DateTime> _scheduledOnDevice = {};
  Future<void> _alarmQueue = Future.value();
  final List<Reminder> _reminders = [];
  final Set<String> _updating = {};
  bool _loadFailed = false;
  String _reminderFilterTab = 'upcoming'; // 'upcoming', 'done', 'all'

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
    ConnectedAppsStore.instance.onImportReminder = _importSyncedReminder;
    _loadReminders();
  }

  Future<void> _importSyncedReminder(Reminder reminder) async {
    Reminder saved = reminder;
    try {
      saved = await _api.saveManual(reminder);
    } catch (_) {
      // Keep the synced item locally if the backend is offline or unconfigured.
    }
    if (!mounted) return;
    setState(() => _reminders.insert(0, saved));
    _refreshForegroundAlarms();
    await _syncDeviceAlarms([saved], requestPermissions: true);
  }

  @override
  void dispose() {
    ConnectedAppsStore.instance.onImportReminder = null;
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
        _reminders.addAll(
          reminders.where((reminder) => !existing.contains(reminder.id)),
        );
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
    messenger.showSnackBar(
      SnackBar(content: Text('Reminder: ${reminder.title}')),
    );
    if (reminder.alertStyle != AlertStyle.voiceAlarm) return;
    await _speakReminder(reminder);
  }

  Future<void> _speakReminder(Reminder reminder) async {
    try {
      final tts = _tts ??= FlutterTts();
      final pace = await _readDefault(
        (prefs) => prefs.getString('voicePace'),
        'Normal',
      );
      await tts.setSpeechRate(pace == 'Slow' ? 0.4 : 0.5);
      await tts.awaitSpeakCompletion(true);
      if (mounted) await tts.speak(reminder.announcement);
    } catch (error) {
      debugPrint('Reminder speech failed: $error');
    }
  }

  void _refreshForegroundAlarms() => _alerts.update(
    _reminders.where(
      (reminder) => _scheduledOnDevice[reminder.id] != reminder.nudgeAt,
    ),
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
      for (final reminder
          in _reminders.where((entry) => ids.contains(entry.id)).toList()) {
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
                  const SnackBar(
                    content: Text('The phone could not cancel this alarm.'),
                  ),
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
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(message)));
        }
        return;
      }
      final message = unavailable
          ? 'Reminder saved. Enable phone alarm or notification access for alerts when Nudgilo is closed.'
          : defaultTargetPlatform == TargetPlatform.android
          ? 'Reminder saved. Allow Alarms & reminders for exact spoken alerts.'
          : 'Reminder saved. Allow Alarms and notifications for the full spoken alert.';
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    });
    _alarmQueue = sync.catchError((Object error) {
      debugPrint('Device alarm sync failed: $error');
    });
    return _alarmQueue;
  }

  Future<void> _openVoiceRecorder() async {
    final language = await _readDefault(
      (prefs) => prefs.getString('recognitionLanguage'),
      'Auto',
    );
    if (!mounted) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => VoiceRecorderScreen(
          api: _api,
          localeId: switch (language) {
            'English' => 'en_IN',
            'Hindi' => 'hi_IN',
            _ => null,
          },
          onRemindersCreated: (newItems) async {
            if (!mounted) return;
            setState(() => _reminders.insertAll(0, newItems));
            _refreshForegroundAlarms();
            await _syncDeviceAlarms(newItems, requestPermissions: true);
          },
        ),
      ),
    );
  }

  Future<void> _openCreateSheet() async {
    final headsUp = await _readDefault(
      (prefs) => prefs.getInt('headsUpMinutes'),
      0,
    );
    if (!mounted) return;
    final saved = await showModalBottomSheet<Reminder>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      isDismissible: false,
      enableDrag: false,
      backgroundColor: Colors.transparent,
      builder: (_) => CreateReminderSheet(
        onCreated: _api.saveManual,
        initialLeadMinutes: headsUp,
      ),
    );
    if (!mounted || saved == null) return;
    setState(() => _reminders.insert(0, saved));
    _refreshForegroundAlarms();
    await _syncDeviceAlarms([saved], requestPermissions: true);
  }

  void _toggleChecklistItem(Reminder reminder, int index) {
    setState(() {
      final item = reminder.items[index];
      item.checked = !item.checked;
    });
  }

  Future<void> _openAlertPreview(Reminder reminder) async {
    final snooze = await _readDefault(
      (prefs) => prefs.getInt('snoozeMinutes'),
      5,
    );
    if (!mounted) return;
    if (reminder.category == ReminderCategory.travel &&
        reminder.items.isNotEmpty) {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => ArrivalScreen(
            reminder: reminder,
            snoozeMinutes: snooze,
            onSnooze: () => _changeStatus(
              reminder,
              ReminderStatus.snoozed,
              snoozeMinutes: snooze,
            ),
            onOpenChecklist: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) =>
                    const ChecklistDetailScreen(initialType: 'travel'),
              ),
            ),
          ),
          fullscreenDialog: true,
        ),
      );
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => AlertScreen(
          reminder: reminder,
          snoozeMinutes: snooze,
          onPlay: () => _speakReminder(reminder),
          onSnooze: () => _changeStatus(
            reminder,
            ReminderStatus.snoozed,
            snoozeMinutes: snooze,
          ),
          onDone: () => _changeStatus(reminder, ReminderStatus.done),
        ),
        fullscreenDialog: true,
      ),
    );
  }

  Future<bool> _toggleDone(Reminder reminder) => _changeStatus(
    reminder,
    reminder.status == ReminderStatus.done
        ? ReminderStatus.upcoming
        : ReminderStatus.done,
  );

  Future<bool> _changeStatus(
    Reminder reminder,
    ReminderStatus status, {
    int? snoozeMinutes,
  }) async {
    if (!_updating.add(reminder.id)) return false;
    try {
      final saved = await _api.changeStatus(
        reminder,
        status,
        snoozeMinutes: snoozeMinutes,
      );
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
        const SnackBar(
          content: Text('Could not update the reminder. Try again.'),
        ),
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
            onCreateNew: _openCreateSheet,
          ),
          const SettingsScreen(),
        ],
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
      floatingActionButton: Container(
        height: 76,
        width: 76,
        margin: const EdgeInsets.only(top: 12),
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: NColors.canvas,
          borderRadius: BorderRadius.circular(28),
        ),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            gradient: NColors.aiGradient,
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF7A2DF5).withValues(alpha: 0.45),
                blurRadius: 24,
                spreadRadius: -4,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(22),
              onTap: () => _openVoiceRecorder(),
              child: const Center(
                child: Icon(Icons.mic, color: Colors.white, size: 27),
              ),
            ),
          ),
        ),
      ),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: NColors.line, width: 1)),
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 68,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _buildNavItem(
                    0,
                    _currentTabIndex == 0
                        ? Icons.home_rounded
                        : Icons.home_outlined,
                    'Today',
                  ),
                  _buildNavItem(
                    1,
                    _currentTabIndex == 1
                        ? Icons.calendar_today_rounded
                        : Icons.calendar_today_outlined,
                    'Reminders',
                  ),
                  const SizedBox(width: 76),
                  _buildNavItem(2, Icons.format_list_bulleted_rounded, 'Lists'),
                  _buildNavItem(
                    3,
                    _currentTabIndex == 3
                        ? Icons.settings_rounded
                        : Icons.settings_outlined,
                    'Settings',
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNavItem(int index, IconData icon, String label) {
    final isSelected = _currentTabIndex == index;
    final color = isSelected ? NColors.brand : NColors.muted;
    return Expanded(
      child: Semantics(
        button: true,
        selected: isSelected,
        child: InkWell(
          onTap: () => setState(() => _currentTabIndex = index),
          child: SizedBox.expand(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, color: color, size: 22),
                const SizedBox(height: 4),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: NText.caption.copyWith(
                    fontSize: 10.5,
                    color: color,
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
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
            // Top header (matches .home-head in prototype)
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        dateStr,
                        style: NText.caption.copyWith(
                          color: NColors.muted,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(greeting, style: NText.h1),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                GestureDetector(
                  onTap: () {
                    if (heroReminder != null) {
                      _openAlertPreview(heroReminder);
                    } else {
                      _openCreateSheet();
                    }
                  },
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(15),
                          gradient: NColors.aiGradient,
                        ),
                        child: Center(
                          child: Text(
                            'N',
                            style: NText.h3.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        top: -2,
                        right: -2,
                        child: Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            color: NColors.travel,
                            shape: BoxShape.circle,
                            border: Border.all(color: NColors.canvas, width: 2),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Hero Card
            if (heroReminder != null) ...[
              HeroNextCard(
                reminder: heroReminder,
                onPreviewAlert: () => _openAlertPreview(heroReminder),
                onEdit: _openCreateSheet,
              ),
              const SizedBox(height: 6),
            ],

            // Sync Strip -> Connected Apps
            SyncStrip(
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const ConnectedAppsScreen(),
                ),
              ),
            ),

            // Just Say It Carousel -> Voice Recorder
            JustSayItCarousel(onTapSample: _openVoiceRecorder),

            const SizedBox(height: 22),

            // Today Timeline Section
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Today', style: NText.h3),
                TextButton(
                  onPressed: () => setState(() => _currentTabIndex = 1),
                  child: const Text('See all'),
                ),
              ],
            ),
            const SizedBox(height: 6),

            if (_loadFailed)
              TextButton(
                onPressed: _loadReminders,
                child: const Text('Could not load reminders. Retry'),
              ),
            ..._reminders.map(
              (rem) => ReminderCard(
                reminder: rem,
                onToggleDone: () => _toggleDone(rem),
                onToggleItem: (idx) => _toggleChecklistItem(rem, idx),
                onTap: () => _openAlertPreview(rem),
              ),
            ),

            const SizedBox(height: 12),

            // Before you leave (2 gradient tiles)
            const Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(child: Text('Before you leave', style: NText.h3)),
                SizedBox(width: 8),
                Text('Checklists', style: NText.caption),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _HomeLeaveTile(
                    title: 'Travel essentials',
                    subtitle: 'Bus · arrives 5:00 AM',
                    icon: Icons.directions_bus_rounded,
                    illustration:
                        'assets/illustrations/ill_suitcase_yellow.svg',
                    gradient: const LinearGradient(
                      colors: [Color(0xFFF2603D), Color(0xFFD94322)],
                    ),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) =>
                            const ChecklistDetailScreen(initialType: 'travel'),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _HomeLeaveTile(
                    title: 'Hotel checkout',
                    subtitle: 'Tomorrow · 11:00 AM',
                    icon: Icons.hotel_rounded,
                    illustration: 'assets/illustrations/ill_hotel.svg',
                    gradient: const LinearGradient(
                      colors: [Color(0xFF0E9F9A), Color(0xFF087571)],
                    ),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) =>
                            const ChecklistDetailScreen(initialType: 'hotel'),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            // Leave-behind detection Labs card
            Material(
              color: NColors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(NRadius.lg),
                side: const BorderSide(color: NColors.line),
              ),
              child: ListTile(
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const LeavingAlertScreen(),
                  ),
                ),
                leading: Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: NColors.labsBg,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(Icons.science_rounded, color: NColors.labs),
                ),
                title: Row(
                  children: [
                    const Flexible(
                      child: Text(
                        'Leave-behind detection',
                        style: NText.label,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: NColors.labsBg,
                        borderRadius: BorderRadius.circular(5),
                      ),
                      child: Text(
                        'LABS',
                        style: NText.eyebrow.copyWith(
                          color: NColors.labs,
                          fontSize: 8.5,
                        ),
                      ),
                    ),
                  ],
                ),
                subtitle: const Text(
                  'Get nudged when you get up from a seat.',
                  style: NText.caption,
                ),
                trailing: const Icon(
                  Icons.chevron_right_rounded,
                  color: NColors.muted,
                ),
              ),
            ),

            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }

  Widget _buildRemindersTab() {
    final upcomingCount = _reminders.where(_isUpcoming).length;
    final filtered = _reminders.where((r) {
      if (_reminderFilterTab == 'upcoming') {
        return r.status != ReminderStatus.done;
      }
      if (_reminderFilterTab == 'done') return r.status == ReminderStatus.done;
      return true;
    }).toList();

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
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('$upcomingCount upcoming', style: NText.caption),
                      const SizedBox(height: 2),
                      const Text('Reminders', style: NText.h1),
                    ],
                  ),
                  IconButton(
                    icon: const Icon(
                      Icons.add_circle_outline_rounded,
                      color: NColors.brand,
                      size: 28,
                    ),
                    onPressed: _openCreateSheet,
                  ),
                ],
              ),
            ),

            // Segmented control: Upcoming | Done | All
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: NSpace.page),
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: const Color(0xFFEDEBF5),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    for (final (key, label) in const [
                      ('upcoming', 'Upcoming'),
                      ('done', 'Done'),
                      ('all', 'All'),
                    ])
                      Expanded(
                        child: GestureDetector(
                          onTap: () => setState(() => _reminderFilterTab = key),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 9),
                            decoration: BoxDecoration(
                              color: _reminderFilterTab == key
                                  ? NColors.white
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Center(
                              child: Text(
                                label,
                                style: NText.label.copyWith(
                                  color: _reminderFilterTab == key
                                      ? NColors.ink
                                      : NColors.muted,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),

            // Reminder List
            Expanded(
              child: filtered.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 32),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            SvgPicture.asset(
                              mascotAsset(MascotMood.sleep),
                              width: 84,
                            ),
                            const SizedBox(height: 14),
                            Text(
                              'All quiet here. Tap the mic and just say it.',
                              style: NText.body.copyWith(color: NColors.muted),
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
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

class _HomeLeaveTile extends StatelessWidget {
  const _HomeLeaveTile({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.illustration,
    required this.gradient,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final String illustration;
  final Gradient gradient;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          gradient: gradient,
          borderRadius: BorderRadius.circular(NRadius.lg),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Icon(icon, color: Colors.white, size: 16),
                ),
                SvgPicture.asset(illustration, width: 34, height: 34),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              title,
              style: NText.label.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              style: NText.caption.copyWith(
                color: Colors.white.withValues(alpha: 0.85),
                fontSize: 10.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
