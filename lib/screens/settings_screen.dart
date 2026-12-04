import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_tts/flutter_tts.dart';

import '../services/connected_apps_store.dart';
import '../theme/nudgilo_tokens.dart';
import '../widgets/nudgilo_common.dart';
import 'apps_screen.dart';
import 'onboarding_screen.dart';
import 'permissions_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  Future<SharedPreferences> get _prefs => SharedPreferences.getInstance();
  final _preview = FlutterTts();
  String _speakLang = 'Auto';
  String _voice = 'Normal';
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
      final headsUp = (await _prefs).getInt('headsUpMinutes');
      final snooze = (await _prefs).getInt('snoozeMinutes');
      if (!mounted) return;
      setState(() {
        _speakLang = language ?? 'Auto';
        _voice = pace ?? 'Normal';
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
    await _preview.setSpeechRate(pace == 'Slow' ? 0.4 : 0.5);
    await _preview.speak('This is how Nudgilo sounds.');
  }

  Future<void> _openAlertSoundSettings(BuildContext context) async {
    try {
      await const MethodChannel('nudgilo/alarms')
          .invokeMethod<void>('openAlertSoundSettings');
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open Android sound settings.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isAndroid =
        !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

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
                    const SizedBox(height: 10),
                    NudgiloGroupCard(
                      children: [
                        for (final app in connected) ...[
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
                          const Divider(height: 1, color: NColors.line),
                        ],
                        NudgiloGroupRow(
                          leading: const NudgiloMiniIcon(
                            icon: Icons.add_rounded,
                            color: NColors.brand,
                            bg: NColors.brandSoft,
                          ),
                          title: 'Connect more apps',
                          titleColor: NColors.brand,
                          subtitle: 'Outlook, Teams, Zoom, WhatsApp…',
                          trailing: const SizedBox.shrink(),
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => const ConnectedAppsScreen(),
                            ),
                          ),
                        ),
                      ],
                    ),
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
              ],
            ),

            const SizedBox(height: 10),
            const Text('Defaults', style: NText.h3),
            const SizedBox(height: 10),
            NudgiloGroupCard(
              children: [
                if (isAndroid) ...[
                  NudgiloGroupRow(
                    leading: NudgiloMiniIcon(
                      icon: Icons.music_note_rounded,
                      color: NColors.brand,
                      bg: NColors.brandSoft,
                    ),
                    title: 'Alarm sound',
                    subtitle: 'Tap Sound in Android settings to choose a tone.',
                    trailing: const Icon(
                      Icons.chevron_right_rounded,
                      color: NColors.muted,
                      size: 20,
                    ),
                    onTap: () => _openAlertSoundSettings(context),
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
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Labs', style: NText.h3),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: NColors.labsBg,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    'Experimental',
                    style: NText.caption.copyWith(
                      color: NColors.labs,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            NudgiloGroupCard(
              children: [
                NudgiloGroupRow(
                  leading: const NudgiloMiniIcon(
                    icon: Icons.directions_walk_rounded,
                    color: NColors.labs,
                    bg: NColors.labsBg,
                  ),
                  title: 'Leave-behind detection',
                  subtitle:
                      'Automatic location and motion alerts are unavailable.',
                ),
                const Divider(height: 1, color: NColors.line),
                NudgiloGroupRow(
                  leading: const NudgiloMiniIcon(
                    icon: Icons.location_on_rounded,
                    color: NColors.labs,
                    bg: NColors.labsBg,
                  ),
                  title: 'Arrival time updates',
                  subtitle: 'Live transit updates are unavailable.',
                ),
              ],
            ),

            const SizedBox(height: 6),
            NudgiloGroupCard(
              children: [
                NudgiloGroupRow(
                  leading: const NudgiloMiniIcon(
                    icon: Icons.slideshow_rounded,
                    color: NColors.brand,
                    bg: NColors.brandSoft,
                  ),
                  title: 'View Onboarding & Permissions',
                  trailing: const Icon(
                    Icons.chevron_right_rounded,
                    color: NColors.muted,
                    size: 20,
                  ),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (obCtx) => OnboardingScreen(
                        onComplete: () => Navigator.of(obCtx).pushReplacement(
                          MaterialPageRoute<void>(
                            builder: (pCtx) => PermissionsScreen(
                              onContinue: () => Navigator.of(pCtx).pop(),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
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
