import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_tts/flutter_tts.dart';

import '../services/account_session_store.dart';
import '../services/connected_apps_store.dart';
import '../services/voice_wake_service.dart';
import '../theme/nudgilo_tokens.dart';
import '../widgets/nudgilo_common.dart';
import 'account_screen.dart';
import 'apps_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key, this.session, this.onSessionChanged});

  final AccountSession? session;
  final ValueChanged<AccountSession?>? onSessionChanged;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late AccountSession? _accountSession = widget.session;
  Future<SharedPreferences> get _prefs => SharedPreferences.getInstance();
  final _preview = FlutterTts();
  String _speakLang = 'Auto';
  String _voice = 'Normal';
  bool _backgroundVoice = false;
  int _headsUp = 0;
  int _snooze = 5;

  @override
  void initState() {
    super.initState();
    _loadDefaults();
  }

  Future<void> _loadDefaults() async {
    try {
      final language = (await _prefs).getString('recognitionLanguage');
      final pace = (await _prefs).getString('voicePace');
      final bgVoice = (await _prefs).getBool('backgroundVoiceEnabled');
      final headsUp = (await _prefs).getInt('headsUpMinutes');
      final snooze = (await _prefs).getInt('snoozeMinutes');
      if (!mounted) return;
      setState(() {
        _speakLang = language ?? 'Auto';
        _voice = pace ?? 'Normal';
        _backgroundVoice = bgVoice ?? false;
        _headsUp = headsUp ?? 0;
        _snooze = snooze ?? 5;
      });
    } on MissingPluginException {
      // Defaults remain available when the platform has no preferences plugin.
    }
  }

  @override
  void dispose() {
    _preview.stop().ignore();
    super.dispose();
  }

  Future<void> _changeVoicePace() async {
    final pace = _voice == 'Normal' ? 'Slow' : 'Normal';
    await (await _prefs).setString('voicePace', pace);
    if (!mounted) return;
    setState(() => _voice = pace);
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
      await _preview.setSharedInstance(true);
      await _preview.setIosAudioCategory(
        IosTextToSpeechAudioCategory.playback,
        [IosTextToSpeechAudioCategoryOptions.mixWithOthers],
      );
    }
    await _preview.setSpeechRate(pace == 'Slow' ? 0.4 : 0.5);
    await _preview.speak('This is how Nudgilo sounds.');
  }

  Future<void> _openAlertSoundSettings(
    BuildContext context, {
    required bool isIOS,
  }) async {
    try {
      await const MethodChannel('nudgilo/alarms').invokeMethod<void>(
        isIOS ? 'openAppSettings' : 'openAlertSoundSettings',
      );
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open sound settings.')),
      );
    }
  }

  Future<void> _toggleBackgroundVoice(BuildContext context) async {
    if (_backgroundVoice) {
      await VoiceWakeService.stop();
      await (await _prefs).setBool('backgroundVoiceEnabled', false);
      if (mounted) setState(() => _backgroundVoice = false);
      return;
    }

    var granted = false;
    try {
      granted =
          await const MethodChannel('nudgilo/alarms').invokeMethod<bool>(
            'requestPermission',
            {'permission': 'backgroundVoice'},
          ) ??
          false;
    } catch (_) {
      granted = await VoiceWakeService.start();
    }
    if (!mounted) return;
    await (await _prefs).setBool('backgroundVoiceEnabled', granted);
    if (!mounted) return;
    setState(() => _backgroundVoice = granted);
    if (!granted && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Allow Microphone and Speech/Notification permissions to use “Hey Nudgilo” in the background.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isAndroid =
        !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
    final isIOS = !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

    return Scaffold(
      backgroundColor: NColors.canvas,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.symmetric(
            horizontal: NSpace.page,
            vertical: 14,
          ),
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Make it yours',
                  style: NText.caption.copyWith(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: NColors.muted,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Settings',
                  style: NText.h1.copyWith(fontSize: 24, letterSpacing: -0.7),
                ),
              ],
            ),
            const SizedBox(height: 18),

            ListTile(
              leading: const Icon(Icons.person_outline_rounded),
              title: Text(
                _accountSession?.email ?? 'Sign in or create an account',
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (accountContext) => AccountScreen(
                    session: _accountSession,
                    onSessionChanged: (session) {
                      if (mounted) setState(() => _accountSession = session);
                      final onSessionChanged = widget.onSessionChanged;
                      if (onSessionChanged != null) {
                        if (session == null) Navigator.of(accountContext).pop();
                        onSessionChanged(session);
                      }
                    },
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),

            ListenableBuilder(
              listenable: ConnectedAppsStore.instance,
              builder: (context, _) {
                final connected = ConnectedAppsStore.instance.connectedApps;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Connected apps', style: NText.h3),
                        GestureDetector(
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => const ConnectedAppsScreen(),
                            ),
                          ),
                          child: Text(
                            'Manage',
                            style: NText.caption.copyWith(
                              fontSize: 12,
                              color: NColors.brand,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (connected.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      NudgiloGroupCard(
                        children: [
                          for (final (index, app) in connected.indexed) ...[
                            if (index > 0)
                              const Divider(height: 1, color: NColors.line),
                            NudgiloGroupRow(
                              leading: Container(
                                width: 34,
                                height: 34,
                                decoration: BoxDecoration(
                                  color: app.color,
                                  borderRadius: BorderRadius.circular(11),
                                ),
                                child: Icon(
                                  app.icon,
                                  color: Colors.white,
                                  size: 18,
                                ),
                              ),
                              title: app.name,
                              subtitle: app.lastSyncedLabel,
                              trailing: const Icon(
                                Icons.chevron_right_rounded,
                                color: NColors.muted,
                                size: 20,
                              ),
                              onTap: () => Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => AppDetailScreen(app: app),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ],
                );
              },
            ),
            const SizedBox(height: 16),
            const Text('Voice', style: NText.h3),
            const SizedBox(height: 10),
            NudgiloGroupCard(
              children: [
                _SetValueRow(
                  icon: Icons.language_rounded,
                  color: NColors.meeting,
                  bg: NColors.meetingBg,
                  title: 'Recognition language',
                  subtitle: 'Used for live voice capture',
                  value: _speakLang,
                  onTap: () async {
                    const options = ['Auto', 'English', 'Hindi'];
                    final language =
                        options[(options.indexOf(_speakLang) + 1) %
                            options.length];
                    await (await _prefs).setString(
                      'recognitionLanguage',
                      language,
                    );
                    if (mounted) setState(() => _speakLang = language);
                  },
                ),
                const Divider(height: 1, color: NColors.line),
                _SetValueRow(
                  icon: Icons.volume_up_rounded,
                  color: NColors.brand,
                  bg: NColors.brandSoft,
                  title: 'In-app voice speed',
                  subtitle: 'Tap to change and preview the device voice',
                  value: _voice,
                  onTap: _changeVoicePace,
                ),
                if (isAndroid || isIOS) ...[
                  const Divider(height: 1, color: NColors.line),
                  NudgiloGroupRow(
                    leading: NudgiloMiniIcon(
                      icon: Icons.record_voice_over_rounded,
                      color: NColors.pink,
                      bg: const Color(0xFFFFE6F2),
                    ),
                    title: '“Hey Nudgilo” background voice',
                    subtitle: isIOS
                        ? 'Listen while backgrounded, or use “Hey Siri, set a reminder in Nudgilo” when closed.'
                        : 'Listen in the background and set reminders hands-free.',
                    trailing: NudgiloToggle(value: _backgroundVoice),
                    onTap: () => _toggleBackgroundVoice(context),
                  ),
                ],
              ],
            ),

            const SizedBox(height: 10),
            const Text('Defaults', style: NText.h3),
            const SizedBox(height: 10),
            NudgiloGroupCard(
              children: [
                if (isAndroid || isIOS) ...[
                  NudgiloGroupRow(
                    leading: NudgiloMiniIcon(
                      icon: Icons.music_note_rounded,
                      color: NColors.brand,
                      bg: NColors.brandSoft,
                    ),
                    title: 'Alarm sound',
                    subtitle: isIOS
                        ? 'Open iPhone Settings to enable notification sounds.'
                        : 'Tap Sound in Android settings to choose a tone.',
                    trailing: const Icon(
                      Icons.chevron_right_rounded,
                      color: NColors.muted,
                      size: 20,
                    ),
                    onTap: () => _openAlertSoundSettings(context, isIOS: isIOS),
                  ),
                  const Divider(height: 1, color: NColors.line),
                ],
                _SetValueRow(
                  icon: Icons.notifications_active_rounded,
                  color: NColors.personal,
                  bg: NColors.personalBg,
                  title: 'Default heads-up',
                  subtitle: 'Preselected when you create a manual reminder',
                  value: '$_headsUp min',
                  onTap: () async {
                    const options = [0, 5, 10, 15, 30];
                    final minutes =
                        options[(options.indexOf(_headsUp) + 1) %
                            options.length];
                    await (await _prefs).setInt('headsUpMinutes', minutes);
                    if (mounted) setState(() => _headsUp = minutes);
                  },
                ),
                const Divider(height: 1, color: NColors.line),
                _SetValueRow(
                  icon: Icons.snooze_rounded,
                  color: NColors.travel,
                  bg: NColors.travelBg,
                  title: 'Snooze length',
                  value: '$_snooze min',
                  onTap: () async {
                    const options = [5, 10, 15];
                    final minutes =
                        options[(options.indexOf(_snooze) + 1) %
                            options.length];
                    await (await _prefs).setInt('snoozeMinutes', minutes);
                    if (mounted) setState(() => _snooze = minutes);
                  },
                ),
              ],
            ),

            const SizedBox(height: 10),

            const SizedBox(height: 6),
            NudgiloGroupCard(children: []),
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }
}

class _SetValueRow extends StatelessWidget {
  const _SetValueRow({
    required this.icon,
    required this.color,
    required this.bg,
    required this.title,
    this.subtitle,
    required this.value,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final Color bg;
  final String title;
  final String? subtitle;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return NudgiloGroupRow(
      leading: NudgiloMiniIcon(icon: icon, color: color, bg: bg),
      title: title,
      subtitle: subtitle,
      trailing: Text(
        value,
        style: NText.label.copyWith(
          fontSize: 12.5,
          color: NColors.brand,
          fontWeight: FontWeight.w700,
        ),
      ),
      onTap: onTap,
    );
  }
}
