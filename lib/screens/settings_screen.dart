import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../theme/nudgilo_tokens.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  String _speakLanguage = 'Hinglish';
  int _headsUpMinutes = 10;
  int _snoozeMinutes = 5;
  bool _quietHoursEnabled = true;
  bool _spokenAlarmsEnabled = true;
  bool _labsLeaveBehind = false;

  static const _languages = ['Auto', 'Hinglish', 'English', 'Hindi'];
  static const _headsUpOptions = [5, 10, 15, 30];
  static const _snoozeOptions = [5, 10, 15];

  Future<void> _openAlertSoundSettings(BuildContext context) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      _showSnack(context, 'Alarm sound picker is available on Android devices.');
      return;
    }
    try {
      await const MethodChannel('nudgilo/alarms')
          .invokeMethod<void>('openAlertSoundSettings');
    } catch (_) {
      if (!context.mounted) return;
      _showSnack(context, 'Could not open Android sound settings.');
    }
  }

  void _showSnack(BuildContext context, String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message, style: const TextStyle(color: Colors.white)),
          backgroundColor: NColors.ink,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(NRadius.sm),
          ),
        ),
      );
  }

  void _cycleLanguage() {
    final nextIndex =
        (_languages.indexOf(_speakLanguage) + 1) % _languages.length;
    setState(() => _speakLanguage = _languages[nextIndex]);
  }

  void _cycleHeadsUp() {
    final nextIndex =
        (_headsUpOptions.indexOf(_headsUpMinutes) + 1) % _headsUpOptions.length;
    setState(() => _headsUpMinutes = _headsUpOptions[nextIndex]);
  }

  void _cycleSnooze() {
    final nextIndex =
        (_snoozeOptions.indexOf(_snoozeMinutes) + 1) % _snoozeOptions.length;
    setState(() => _snoozeMinutes = _snoozeOptions[nextIndex]);
  }

  void _showPermissionsSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: NColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(NRadius.sheet)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 12, 22, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 5,
                  decoration: BoxDecoration(
                    color: NColors.line,
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              const Text('Alarm & Voice Permissions', style: NText.h2),
              const SizedBox(height: 6),
              const Text(
                'Nudgilo uses notifications, exact alarms, and microphone access so nudges ring right on time.',
                style: NText.body,
              ),
              const SizedBox(height: 18),
              const _PermissionRow(
                icon: Icons.notifications_active_rounded,
                title: 'Notifications & Alerts',
                subtitle: 'Deliver nudges even when the app is closed',
              ),
              const SizedBox(height: 10),
              const _PermissionRow(
                icon: Icons.alarm_rounded,
                title: 'Exact Alarms',
                subtitle: 'Ring at the exact scheduled minute',
              ),
              const SizedBox(height: 10),
              const _PermissionRow(
                icon: Icons.mic_rounded,
                title: 'Microphone',
                subtitle: 'Capture Hindi, English & Hinglish voice notes',
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                height: NSpace.buttonHeight,
                child: ElevatedButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: NColors.brand,
                    foregroundColor: NColors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(NRadius.button),
                    ),
                    textStyle: NText.button,
                  ),
                  child: const Text('Got it'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isAndroid = !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

    return Scaffold(
      backgroundColor: NColors.canvas,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.symmetric(horizontal: NSpace.page, vertical: 14),
          children: [
            // Header
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Settings', style: NText.h1),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: NColors.brandSoft,
                    borderRadius: BorderRadius.circular(NRadius.chip),
                  ),
                  child: Text(
                    'v1.0',
                    style: NText.caption.copyWith(
                      color: NColors.brand,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),

            // Concept B: Deep Purple Hero Card
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: NColors.heroCard,
                borderRadius: BorderRadius.circular(NRadius.xl),
                boxShadow: [
                  BoxShadow(
                    color: NColors.brandDeep.withValues(alpha: 0.28),
                    offset: const Offset(0, 10),
                    blurRadius: 24,
                    spreadRadius: -4,
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(NRadius.chip),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 6,
                                    height: 6,
                                    decoration: const BoxDecoration(
                                      color: Colors.white,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    'ENGINE READY',
                                    style: NText.eyebrow.copyWith(
                                      color: Colors.white,
                                      fontSize: 9.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'Voice & Nudge Engine',
                              style: NText.h2.copyWith(
                                color: Colors.white,
                                fontSize: 20,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Spoken alerts & exact alarms',
                              style: NText.caption.copyWith(
                                color: Colors.white.withValues(alpha: 0.8),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Container(
                        width: 62,
                        height: 62,
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(NRadius.md),
                        ),
                        child: SvgPicture.asset(
                          mascotAsset(MascotMood.wave, onDark: true),
                          fit: BoxFit.contain,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () => _openAlertSoundSettings(context),
                          icon: const Icon(Icons.play_arrow_rounded, size: 18),
                          label: const Text('Alarm Sound'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: NColors.white,
                            foregroundColor: NColors.brand,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(NRadius.button),
                            ),
                            textStyle: NText.button.copyWith(fontSize: 13.5),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => _showPermissionsSheet(context),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: NColors.white,
                            side: BorderSide(
                              color: Colors.white.withValues(alpha: 0.35),
                            ),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(NRadius.button),
                            ),
                            textStyle: NText.button.copyWith(fontSize: 13.5),
                          ),
                          child: const Text('Permissions'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),

            // 2x2 Bento Quick-Settings Grid (Black, White & Purple only)
            Row(
              children: [
                Expanded(
                  child: _BentoTile(
                    icon: Icons.record_voice_over_rounded,
                    tag: 'VOICE',
                    label: 'I speak in',
                    value: _speakLanguage,
                    highlighted: true,
                    onTap: _cycleLanguage,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _BentoTile(
                    icon: Icons.notifications_active_rounded,
                    tag: 'HEADS-UP',
                    label: 'Default nudge',
                    value: '$_headsUpMinutes min before',
                    onTap: _cycleHeadsUp,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _BentoTile(
                    icon: Icons.snooze_rounded,
                    tag: 'SNOOZE',
                    label: 'Snooze length',
                    value: '$_snoozeMinutes minutes',
                    onTap: _cycleSnooze,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _BentoTile(
                    icon: Icons.bedtime_rounded,
                    tag: 'QUIET',
                    label: 'Quiet hours',
                    value: _quietHoursEnabled ? '11 PM – 6 AM' : 'Off',
                    highlighted: _quietHoursEnabled,
                    onTap: () =>
                        setState(() => _quietHoursEnabled = !_quietHoursEnabled),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 22),
            const Padding(
              padding: EdgeInsets.only(left: 4, bottom: 8),
              child: Text('SOUND & ALARMS', style: NText.eyebrow),
            ),

            // Grouped Sound & Alarms Card
            Material(
              color: NColors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(NRadius.lg),
                side: const BorderSide(color: NColors.line),
              ),
              child: Column(
                children: [
                  if (isAndroid) ...[
                    ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 4,
                      ),
                      leading: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: NColors.brandSoft,
                          borderRadius: BorderRadius.circular(NRadius.sm),
                        ),
                        child: const Icon(
                          Icons.music_note_rounded,
                          color: NColors.brand,
                          size: 20,
                        ),
                      ),
                      title: const Text('Alarm sound', style: NText.label),
                      subtitle: const Text(
                        'Tap Sound in Android settings to choose a tone.',
                        style: NText.caption,
                      ),
                      trailing: const Icon(
                        Icons.chevron_right_rounded,
                        color: NColors.muted,
                      ),
                      onTap: () => _openAlertSoundSettings(context),
                    ),
                    const Divider(height: 1, indent: 70, color: NColors.line),
                  ],
                  SwitchListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 4,
                    ),
                    secondary: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: NColors.brandSoft,
                        borderRadius: BorderRadius.circular(NRadius.sm),
                      ),
                      child: const Icon(
                        Icons.alarm_rounded,
                        color: NColors.brand,
                        size: 20,
                      ),
                    ),
                    value: _spokenAlarmsEnabled,
                    onChanged: (v) => setState(() => _spokenAlarmsEnabled = v),
                    activeThumbColor: NColors.brand,
                    title: const Text('Spoken alarms', style: NText.label),
                    subtitle: const Text(
                      'Read reminders aloud and manage phone alarm volume.',
                      style: NText.caption,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 22),
            Padding(
              padding: const EdgeInsets.only(left: 4, bottom: 8),
              child: Row(
                children: [
                  const Text('NUDGILO LABS', style: NText.eyebrow),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: NColors.brandSoft,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      'EXPERIMENTAL',
                      style: NText.eyebrow.copyWith(
                        color: NColors.brand,
                        fontSize: 8.5,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Labs Card (Purple & White)
            Material(
              color: NColors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(NRadius.lg),
                side: BorderSide(
                  color: NColors.brand.withValues(alpha: 0.22),
                ),
              ),
              child: SwitchListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 4,
                ),
                secondary: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: NColors.brandTint,
                    borderRadius: BorderRadius.circular(NRadius.sm),
                  ),
                  child: const Icon(
                    Icons.sensors_rounded,
                    color: NColors.brand,
                    size: 20,
                  ),
                ),
                value: _labsLeaveBehind,
                onChanged: (v) => setState(() => _labsLeaveBehind = v),
                activeThumbColor: NColors.brand,
                title: const Text('Leave-behind detection', style: NText.label),
                subtitle: const Text(
                  'Motion check: remind about charger or wallet when leaving.',
                  style: NText.caption,
                ),
              ),
            ),
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }
}

class _BentoTile extends StatelessWidget {
  const _BentoTile({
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
              const SizedBox(height: 12),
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

class _PermissionRow extends StatelessWidget {
  const _PermissionRow({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: NColors.brandSoft,
            borderRadius: BorderRadius.circular(NRadius.sm),
          ),
          child: Icon(icon, color: NColors.brand, size: 19),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: NText.label.copyWith(color: NColors.ink)),
              Text(subtitle, style: NText.caption),
            ],
          ),
        ),
        const Icon(Icons.check_circle_rounded, color: NColors.brand, size: 18),
      ],
    );
  }
}
