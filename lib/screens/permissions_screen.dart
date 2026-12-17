import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:record/record.dart';

import '../services/voice_wake_service.dart';
import '../theme/nudgilo_tokens.dart';
import '../widgets/animated_wave_mascot.dart';
import '../widgets/nudgilo_common.dart';

class PermissionsScreen extends StatefulWidget {
  const PermissionsScreen({super.key, required this.onContinue});

  final VoidCallback onContinue;

  @override
  State<PermissionsScreen> createState() => _PermissionsScreenState();
}

class _PermissionsScreenState extends State<PermissionsScreen>
    with WidgetsBindingObserver {
  static const _channel = MethodChannel('nudgilo/alarms');

  bool _notifications = false;
  bool _exactAlarms = false;
  bool _microphone = false;
  bool _backgroundVoice = false;
  bool _locationLabs = false;
  bool _requesting = false;
  AudioRecorder? _recorder;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_refreshPermissions());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    final recorder = _recorder;
    if (recorder != null) {
      unawaited(recorder.dispose());
    }
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_refreshPermissions());
    }
  }

  Future<void> _refreshPermissions() async {
    try {
      final result = await _channel.invokeMapMethod<String, dynamic>(
        'getPermissions',
      );
      if (!mounted || result == null) return;
      setState(() {
        _notifications = result['notifications'] == true;
        _exactAlarms = result['exactAlarms'] == true;
        _microphone = result['microphone'] == true;
        _backgroundVoice = result['backgroundVoice'] == true;
        _locationLabs = result['location'] == true;
      });
    } catch (_) {
      // Fallback to record package check for microphone if native channel
      // is unavailable (e.g. desktop/widget tests).
      try {
        final recorder = _recorder ??= AudioRecorder();
        final mic = await recorder.hasPermission(request: false);
        if (mounted) setState(() => _microphone = mic);
      } catch (_) {}
    }
  }

  Future<void> _handleToggle(String key, bool openSettings) async {
    if (_requesting) return;
    _requesting = true;
    try {
      if (key == 'backgroundVoice' && _backgroundVoice) {
        await VoiceWakeService.stop();
        if (mounted) setState(() => _backgroundVoice = false);
        return;
      }
      if (openSettings) {
        await _channel.invokeMethod<void>('openAppSettings', {'permission': key});
        return;
      }

      final granted =
          await _channel.invokeMethod<bool>('requestPermission', {
            'permission': key,
          }) ??
          false;
      if (!mounted) return;
      setState(() {
        switch (key) {
          case 'notifications':
            _notifications = granted;
          case 'exactAlarms':
            _exactAlarms = granted;
          case 'microphone':
            _microphone = granted;
          case 'backgroundVoice':
            _backgroundVoice = granted;
          case 'location':
            _locationLabs = granted;
        }
      });
      await _refreshPermissions();
    } on MissingPluginException {
      if (key == 'microphone') {
        try {
          final recorder = _recorder ??= AudioRecorder();
          final mic = await recorder.hasPermission();
          if (mounted) setState(() => _microphone = mic);
          return;
        } catch (_) {}
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Please stop and rebuild the app (flutter run) to enable native permission prompts.',
            ),
          ),
        );
      }
    } on PlatformException {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not open permission settings.')),
        );
      }
    } finally {
      _requesting = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: NColors.white,
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(22, 12, 22, 24),
                children: [
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: AnimatedWaveMascot(size: 100),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Let Nudgilo\nnudge you.',
                    style: NText.display.copyWith(
                      fontSize: 28,
                      height: 1.15,
                      letterSpacing: -1,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'We only ask for what makes reminders work. Your voice is processed to create reminders and never shared.',
                    style: NText.body.copyWith(
                      fontSize: 14,
                      color: NColors.ink2,
                      height: 1.55,
                    ),
                  ),
                  const SizedBox(height: 22),
                  _PermRow(
                    icon: Icons.notifications_active_rounded,
                    color: NColors.brand,
                    bg: NColors.brandSoft,
                    title: 'Notifications',
                    subtitle:
                        'So nudges reach you even when the app is closed.',
                    value: _notifications,
                    onTap: () => _handleToggle('notifications', _notifications),
                  ),
                  _PermRow(
                    icon: Icons.alarm_rounded,
                    color: NColors.meeting,
                    bg: NColors.meetingBg,
                    title: 'Alarms & reminders',
                    subtitle: 'Lets nudges ring at the exact minute.',
                    value: _exactAlarms,
                    onTap: () => _handleToggle('exactAlarms', _exactAlarms),
                  ),
                  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        onPressed: () => _handleToggle('exactAlarms', true),
                        icon: const Icon(Icons.settings_outlined, size: 18),
                        label: const Text('Open iPhone Settings'),
                      ),
                    ),
                  _PermRow(
                    icon: Icons.mic_rounded,
                    color: NColors.pink,
                    bg: const Color(0xFFFFE6F2),
                    title: 'Microphone',
                    subtitle:
                        'Speak your reminders. You can always type instead.',
                    value: _microphone,
                    onTap: () => _handleToggle('microphone', _microphone),
                  ),
                  _PermRow(
                    icon: Icons.record_voice_over_rounded,
                    color: NColors.brand,
                    bg: NColors.brandSoft,
                    title: 'Background voice (“Hey Nudgilo”)',
                    subtitle: !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS
                        ? 'Listen while backgrounded, or say “Hey Siri, set a reminder in Nudgilo” when closed.'
                        : 'Listen in the background for “Hey Nudgilo” to set reminders automatically.',
                    value: _backgroundVoice,
                    onTap: () => _handleToggle('backgroundVoice', false),
                  ),
                  _PermRow(
                    icon: Icons.location_on_rounded,
                    color: NColors.labs,
                    bg: NColors.labsBg,
                    title: 'Location',
                    badge: 'LABS',
                    subtitle: 'Optional. Try “leaving a place” nudges.',
                    value: _locationLabs,
                    activeColor: NColors.labs,
                    onTap: () => _handleToggle('location', _locationLabs),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(22, 12, 22, 18),
              decoration: const BoxDecoration(
                color: NColors.white,
                border: Border(top: BorderSide(color: NColors.line)),
              ),
              child: Column(
                children: [
                  SizedBox(
                    width: double.infinity,
                    height: NSpace.buttonHeight,
                    child: ElevatedButton.icon(
                      onPressed: widget.onContinue,
                      icon: const Text('Continue'),
                      label: const Icon(Icons.arrow_forward_rounded, size: 18),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: NColors.brand,
                        foregroundColor: NColors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(NRadius.button),
                        ),
                        textStyle: NText.button,
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  TextButton(
                    onPressed: widget.onContinue,
                    child: Text(
                      'Maybe later',
                      style: NText.label.copyWith(color: NColors.muted),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PermRow extends StatelessWidget {
  const _PermRow({
    required this.icon,
    required this.color,
    required this.bg,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onTap,
    this.badge,
    this.activeColor = NColors.brand,
  });

  final IconData icon;
  final Color color;
  final Color bg;
  final String title;
  final String subtitle;
  final bool value;
  final VoidCallback onTap;
  final String? badge;
  final Color activeColor;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: NColors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: NColors.line),
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: bg,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(icon, color: color, size: 22),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          title,
                          style: NText.h3.copyWith(fontSize: 14.5),
                        ),
                      ),
                      if (badge != null) ...[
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
                            badge!,
                            style: NText.eyebrow.copyWith(
                              color: NColors.labs,
                              fontSize: 8.5,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: NText.caption.copyWith(
                      fontSize: 12,
                      color: NColors.muted,
                      height: 1.45,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            NudgiloToggle(
              value: value,
              activeColor: activeColor,
            ),
          ],
        ),
      ),
    );
  }
}
