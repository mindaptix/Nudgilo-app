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
import 'screens/account_screen.dart';
import 'screens/alert_screen.dart';
import 'screens/apps_screen.dart';
import 'screens/arrival_screen.dart';
import 'screens/create_reminder_sheet.dart';
import 'screens/lists_screen.dart';
import 'screens/onboarding_screen.dart';
import 'screens/permissions_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/voice_recorder_screen.dart';
import 'services/account_session_store.dart';
import 'services/connected_apps_store.dart';
import 'services/device_reminder_alarms.dart';
import 'services/foreground_reminder_alerts.dart';
import 'services/interstitial_ads.dart';
import 'services/local_storage.dart';
import 'services/reminder_api.dart';
import 'services/voice_wake_service.dart';
import 'theme/nudgilo_tokens.dart';
import 'widgets/day_planner.dart';
import 'widgets/hero_next_card.dart';
import 'widgets/google_upcoming_items.dart';
import 'widgets/just_say_it_carousel.dart';
import 'widgets/reminder_card.dart';
import 'widgets/sync_strip.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    final installationId = await LocalStorage.installationId;
    if (kDebugMode) debugPrint('Installation ID: $installationId');
  } catch (error, stackTrace) {
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: error,
        stack: stackTrace,
        context: ErrorDescription('while initializing the installation ID'),
      ),
    );
  }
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
      home: _BrandedStartup(api: api),
    );
  }
}

class _BrandedStartup extends StatefulWidget {
  const _BrandedStartup({this.api});

  final ReminderApi? api;

  @override
  State<_BrandedStartup> createState() => _BrandedStartupState();
}

enum _StartupStage { splash, onboard, perms, app }

class _BrandedStartupState extends State<_BrandedStartup>
    with SingleTickerProviderStateMixin {
  static const _onboardingCompleteKey = 'onboarding_completed';
  late final Timer _startupTimer;
  bool _advancing = false;
  late final AnimationController _dotsController;
  _StartupStage _stage = _StartupStage.splash;
  AccountSession? _session;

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

  Future<void> _advanceFromSplash() async {
    if (!mounted || _stage != _StartupStage.splash || _advancing) return;
    _advancing = true;
    var completed = false;
    try {
      final preferences = await SharedPreferences.getInstance();
      completed = preferences.getBool(_onboardingCompleteKey) ?? false;
    } catch (error) {
      debugPrint('Could not read onboarding completion: $error');
    }
    AccountSession? session;
    if (completed) {
      try {
        session = await AccountSessionStore.read();
      } catch (_) {
        debugPrint('Could not restore the account session.');
      }
    }
    if (mounted) {
      _dotsController.stop();
      setState(() {
        _session = session;
        _stage = completed ? _StartupStage.app : _StartupStage.onboard;
      });
    }
  }

  Future<void> _completeOnboarding() async {
    if (_stage != _StartupStage.perms) return;
    setState(() => _stage = _StartupStage.app);
    try {
      final preferences = await SharedPreferences.getInstance();
      if (!await preferences.setBool(_onboardingCompleteKey, true)) {
        debugPrint('Could not save onboarding completion.');
      }
    } catch (error) {
      debugPrint('Could not save onboarding completion: $error');
    }
  }

  void _setSession(AccountSession? session) {
    setState(() => _session = session);
  }

  @override
  void dispose() {
    _startupTimer.cancel();
    _dotsController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_stage == _StartupStage.app) {
      final session = _session;
      if (session == null) {
        return AccountScreen(onSessionChanged: _setSession);
      }
      return MainShellScreen(
        api: widget.api,
        session: session,
        onSessionChanged: _setSession,
      );
    }
    if (_stage == _StartupStage.onboard) {
      return OnboardingScreen(
        onComplete: () => setState(() => _stage = _StartupStage.perms),
      );
    }
    if (_stage == _StartupStage.perms) {
      return PermissionsScreen(onContinue: _completeOnboarding);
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
  const MainShellScreen({
    super.key,
    this.api,
    this.session,
    this.onSessionChanged,
  });

  final ReminderApi? api;
  final AccountSession? session;
  final ValueChanged<AccountSession?>? onSessionChanged;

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

  final _ads = InterstitialAds();
  final _deviceAlarms = DeviceReminderAlarms();
  final Map<String, String> _scheduledOnDevice = {};
  Future<void> _alarmQueue = Future.value();
  final List<Reminder> _reminders = [];
  final Set<String> _updating = {};
  bool _loadFailed = false;
  final Set<String> _deletedIds = {};

  /// Null follows the current day, so the planner moves on at midnight.
  DateTime? _selectedDay;
  String _reminderFilterTab = 'upcoming'; // 'upcoming', 'done', 'all'

  @override
  void initState() {
    super.initState();
    _api = widget.api ?? LocalReminderApi();
    _alerts = ForegroundReminderAlerts(_announceReminder);
    _lifecycle = AppLifecycleListener(
      onStateChange: (state) {
        final active = state == AppLifecycleState.resumed;
        _alerts.setActive(active);
        if (active) {
          unawaited(ConnectedAppsStore.instance.refreshGooglePreviews());
          unawaited(_loadReminders());
        }
        if (active && _reminders.isNotEmpty) {
          unawaited(_advanceDueRepeating());
          unawaited(_syncDeviceAlarms(List.of(_reminders)));
        }
      },
    );
    ConnectedAppsStore.instance.onImportReminder = _importSyncedReminder;
    VoiceWakeService.setOnReminderCreated(
      () {
        if (mounted) unawaited(_loadReminders());
      },
      onDebug: (message) {
        if (!mounted) return;
        final messenger = ScaffoldMessenger.maybeOf(context);
        if (messenger == null) return;
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(message),
              behavior: SnackBarBehavior.floating,
              duration: const Duration(seconds: 3),
            ),
          );
      },
    );
    unawaited(ConnectedAppsStore.instance.refreshGooglePreviews());
    unawaited(_ads.prepare());
    _loadReminders();
  }

  Future<void> _importSyncedReminder(Reminder reminder) async {
    Reminder saved = reminder;
    try {
      saved = await _api.saveManual(reminder);
    } catch (_) {
      if (reminder.source == ReminderSource.googleCalendar) rethrow;
      // Keep the synced item locally if the backend is offline or unconfigured.
    }
    if (!mounted) return;
    setState(() {
      _reminders.removeWhere((entry) => entry.id == saved.id);
      _reminders.insert(0, saved);
    });
    _refreshForegroundAlarms();
    await _syncDeviceAlarms([saved], requestPermissions: true);
  }

  @override
  void dispose() {
    VoiceWakeService.setOnReminderCreated(null);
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
      final api = _api;
      if (api is LocalReminderApi) {
        await api.advanceDueRepeating();
      }
      final reminders = await api.list();
      if (!mounted) return;
      setState(() {
        final existing = _reminders.map((reminder) => reminder.id).toSet();
        _reminders.addAll(
          reminders.where(
            (reminder) =>
                !existing.contains(reminder.id) &&
                !_deletedIds.contains(reminder.id),
          ),
        );
        _loadFailed = false;
      });
      _refreshForegroundAlarms();
      unawaited(_syncDeviceAlarms(reminders));
    } catch (_) {
      if (mounted) setState(() => _loadFailed = true);
    }
  }

  Future<void> _advanceDueRepeating() async {
    final api = _api;
    if (api is! LocalReminderApi) return;
    try {
      final updated = await api.advanceDueRepeating();
      if (!mounted || updated.isEmpty) return;
      setState(() {
        for (final next in updated) {
          final idx = _reminders.indexWhere((r) => r.id == next.id);
          if (idx >= 0) {
            _reminders[idx] = next;
          }
          _scheduledOnDevice.remove(next.id);
        }
      });
      _refreshForegroundAlarms();
      unawaited(_syncDeviceAlarms(updated));
    } catch (_) {
      // Non-fatal; will retry on next load/resume.
    }
  }

  Future<void> _announceReminder(Reminder reminder) async {
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    messenger.showSnackBar(
      SnackBar(content: Text('Reminder: ${reminder.title}')),
    );
    if (reminder.alertStyle == AlertStyle.voiceAlarm) {
      await _speakReminder(reminder);
    }
    if (mounted && reminder.isRepeating) {
      await _changeStatus(reminder, ReminderStatus.done);
    }
  }

  Future<void> _speakReminder(Reminder reminder) async {
    try {
      final tts = _tts ??= FlutterTts();
      final pace = await _readDefault(
        (prefs) => prefs.getString('voicePace'),
        'Normal',
      );
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
        await tts.setSharedInstance(true);
        await tts.setIosAudioCategory(IosTextToSpeechAudioCategory.playback, [
          IosTextToSpeechAudioCategoryOptions.mixWithOthers,
        ]);
      }
      await tts.setSpeechRate(pace == 'Slow' ? 0.4 : 0.5);
      await tts.awaitSpeakCompletion(true);
      if (mounted) await tts.speak(reminder.announcement);
    } catch (error) {
      debugPrint('Reminder speech failed: $error');
    }
  }

  String _alarmSignature(Reminder reminder) =>
      '${reminder.nudgeAt.millisecondsSinceEpoch}:'
      '${reminder.schedule.name}:'
      '${reminder.daysOfWeek.join(',')}:'
      '${reminder.leadMinutes}:'
      '${reminder.title}:'
      '${reminder.announcement}';

  void _refreshForegroundAlarms() => _alerts.update(
    _reminders.where(
      (reminder) =>
          _scheduledOnDevice[reminder.id] != _alarmSignature(reminder),
    ),
  );

  bool _isUpcoming(Reminder reminder) =>
      !reminder.isTodo &&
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
        final signature = _alarmSignature(reminder);
        if (_scheduledOnDevice[id] == signature) continue;
        final result = await _deviceAlarms.schedule(
          reminder,
          requestPermissions: canPrompt,
        );
        canPrompt = false;
        if (result == DeviceAlarmResult.scheduled) {
          _scheduledOnDevice[id] = signature;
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
          : 'Reminder saved, but iOS could not schedule the full spoken alert. You may hear the default sound.';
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
            unawaited(_ads.onRemindersSaved(newItems.length, _reminders));
          },
        ),
      ),
    );
  }

  Future<void> _openCreateSheet({DateTime? date}) async {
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
        initialDate: date,
      ),
    );
    if (!mounted || saved == null) return;
    setState(() => _reminders.insert(0, saved));
    _refreshForegroundAlarms();
    await _syncDeviceAlarms([saved], requestPermissions: true);
    unawaited(_ads.onRemindersSaved(1, _reminders));
  }

  Future<bool> _addTodo(String title, DateTime day) async {
    try {
      final saved = await _api.saveManual(
        Reminder(
          id: 'todo',
          title: title,
          category: ReminderCategory.personal,
          eventAt: day,
          leadMinutes: 0,
          alertStyle: AlertStyle.notification,
          source: ReminderSource.manual,
          isTodo: true,
        ),
      );
      if (mounted) setState(() => _reminders.insert(0, saved));
      return true;
    } catch (_) {
      _showMessage('Could not save the to-do. Try again.');
      return false;
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _editTodo(Reminder todo) async {
    final edited = await showDialog<Reminder>(
      context: context,
      builder: (_) =>
          EditTodoDialog(todo: todo, today: DateUtils.dateOnly(DateTime.now())),
    );
    if (edited != null) await _saveEdited(edited);
  }

  Future<void> _move(Reminder reminder, DateTime day) async {
    final moved = reminder.copyOn(day);
    if (!moved.isTodo && !moved.nudgeAt.isAfter(DateTime.now())) {
      _showMessage('That time has already passed. Edit the reminder instead.');
      return;
    }
    if (await _saveEdited(moved)) {
      final today = DateUtils.dateOnly(DateTime.now());
      _showMessage('Moved to ${planDayLabel(day, today)}.');
    }
  }

  Future<bool> _saveEdited(Reminder edited) async {
    try {
      final wasDone = _reminders.any(
        (entry) =>
            entry.id == edited.id && entry.status == ReminderStatus.done,
      );
      var saved = await _api.updateReminder(edited);
      if (wasDone) {
        saved = await _api.changeStatus(saved, ReminderStatus.done);
      }
      await _replaceReminder(saved);
      return true;
    } catch (_) {
      _showMessage('Could not save the change. Try again.');
      return false;
    }
  }

  Future<void> _delete(Reminder reminder) async {
    final kind = reminder.isTodo ? 'to-do' : 'reminder';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Delete $kind?'),
        content: Text(
          reminder.isRepeating
              ? '“${reminder.title}” will stop repeating and be deleted.'
              : '“${reminder.title}” will be deleted.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text(
              'Delete',
              style: TextStyle(color: Color(0xFFBE123C)),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted || !_updating.add(reminder.id)) return;
    try {
      // Cancel first. A deleted reminder with a live alarm could not be stopped.
      if (!reminder.isTodo) await _deviceAlarms.cancel(reminder.id);
      _scheduledOnDevice.remove(reminder.id);
      await _api.deleteReminder(reminder);
      _deletedIds.add(reminder.id);
      if (!mounted) return;
      setState(
        () => _reminders.removeWhere((entry) => entry.id == reminder.id),
      );
      _refreshForegroundAlarms();
    } catch (_) {
      _showMessage('Could not delete the $kind. Try again.');
      if (mounted) unawaited(_syncDeviceAlarms([reminder]));
    } finally {
      _updating.remove(reminder.id);
    }
  }

  Future<void> _openEditSheet(Reminder reminder) async {
    if (reminder.isTodo) return _editTodo(reminder);
    final saved = await showModalBottomSheet<Reminder>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      isDismissible: false,
      enableDrag: false,
      backgroundColor: Colors.transparent,
      builder: (_) => CreateReminderSheet(
        existingReminder: reminder,
        onCreated: _api.updateReminder,
      ),
    );
    if (saved != null) await _replaceReminder(saved);
  }

  Future<void> _replaceReminder(Reminder saved) async {
    if (!mounted) return;
    setState(() {
      final index = _reminders.indexWhere((entry) => entry.id == saved.id);
      if (index >= 0) {
        _reminders[index] = saved;
      } else {
        _reminders.insert(0, saved);
      }
      _scheduledOnDevice.remove(saved.id);
    });
    if (saved.isTodo) return;
    _refreshForegroundAlarms();
    await _deviceAlarms.cancel(saved.id).catchError((Object _) {});
    await _syncDeviceAlarms([saved], requestPermissions: true);
  }

  Future<void> _toggleChecklistItem(Reminder reminder, int index) async {
    final item = reminder.items[index];
    final checked = !item.checked;
    final api = _api;
    try {
      if (api is LocalReminderApi) {
        await api.setChecklistItem(reminder.id, index, checked);
      }
      if (mounted) setState(() => item.checked = checked);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not save the checklist change.')),
        );
      }
    }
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
            onOpenChecklist: () => setState(() => _currentTabIndex = 2),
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
        reminder.eventAt = saved.eventAt;
        _scheduledOnDevice.remove(reminder.id);
      });
      if (reminder.isTodo) return true;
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
          SettingsScreen(
            session: widget.session,
            onSessionChanged: widget.onSessionChanged,
          ),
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
    final today = DateUtils.dateOnly(now);
    final selected = _selectedDay ?? today;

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

            WeekStrip(
              selected: selected,
              today: today,
              hasPlans: (day) => _reminders.any((entry) => entry.occursOn(day)),
              onSelected: (day) =>
                  setState(() => _selectedDay = day == today ? null : day),
            ),
            const SizedBox(height: 16),

            // Hero Card
            if (heroReminder != null && selected == today) ...[
              HeroNextCard(
                reminder: heroReminder,
                onPreviewAlert: () => _openAlertPreview(heroReminder),
                onEdit: () => _openEditSheet(heroReminder),
              ),
              const SizedBox(height: 14),
            ],

            if (_loadFailed)
              TextButton(
                onPressed: _loadReminders,
                child: const Text('Could not load reminders. Retry'),
              ),
            DayPlan(
              reminders: _reminders,
              selected: selected,
              today: today,
              onAddTodo: _addTodo,
              onAddReminder: () =>
                  _openCreateSheet(date: selected == today ? null : selected),
              onToggleDone: _toggleDone,
              onToggleItem: _toggleChecklistItem,
              onOpen: _openAlertPreview,
              onEdit: _openEditSheet,
              onMove: _move,
              onDelete: _delete,
            ),
            const SizedBox(height: 14),

            // Sync Strip -> Connected Apps
            SyncStrip(
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const ConnectedAppsScreen(),
                ),
              ),
            ),
            const GoogleUpcomingItems(),

            // Just Say It Carousel -> Voice Recorder
            JustSayItCarousel(onTapSample: _openVoiceRecorder),

            const SizedBox(height: 52),
          ],
        ),
      ),
    );
  }

  Widget _buildRemindersTab() {
    final upcomingCount = _reminders.where(_isUpcoming).length;
    final filtered = _reminders.where((r) {
      if (r.isTodo) return false;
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

            if (_loadFailed)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: NSpace.page),
                child: TextButton.icon(
                  onPressed: _loadReminders,
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: const Text('Could not load reminders. Retry'),
                ),
              ),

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
                              switch (_reminderFilterTab) {
                                'done' => 'No completed reminders yet.',
                                'upcoming' =>
                                  'No upcoming reminders. Tap + or the mic to schedule one.',
                                _ =>
                                  'All quiet here. Tap the mic and just say it.',
                              },
                              style: NText.body.copyWith(color: NColors.muted),
                              textAlign: TextAlign.center,
                            ),
                            if (_reminderFilterTab != 'done') ...[
                              const SizedBox(height: 14),
                              OutlinedButton.icon(
                                onPressed: _openCreateSheet,
                                icon: const Icon(Icons.add_rounded, size: 18),
                                label: const Text('Create reminder'),
                              ),
                            ],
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
                          onEdit: () => _openEditSheet(rem),
                          onDelete: () => _delete(rem),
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
