import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class VoiceWakeService {
  VoiceWakeService._();

  static const _channel = MethodChannel('nudgilo/voice_wake');

  static bool get supported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  static Future<bool> start() async {
    if (!supported) return false;
    try {
      return await _channel.invokeMethod<bool>('start') ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  static Future<bool> stop() async {
    if (!supported) return false;
    try {
      return await _channel.invokeMethod<bool>('stop') ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  static Future<void> pause() async {
    if (!supported) return;
    try {
      await _channel.invokeMethod<bool>('pause');
    } on MissingPluginException {
      return;
    } on PlatformException {
      return;
    }
  }

  static Future<void> resume() async {
    if (!supported) return;
    try {
      await _channel.invokeMethod<bool>('resume');
    } on MissingPluginException {
      return;
    } on PlatformException {
      return;
    }
  }

  static Future<bool> isRunning() async {
    if (!supported) return false;
    try {
      return await _channel.invokeMethod<bool>('isRunning') ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  static void setOnReminderCreated(
    VoidCallback? onCreated, {
    ValueChanged<String>? onDebug,
  }) {
    if (!supported) return;
    if (onCreated == null && onDebug == null) {
      _channel.setMethodCallHandler(null);
      return;
    }
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onVoiceReminderCreated') {
        debugPrint('[VoiceWake] Reminder created and saved locally.');
        onCreated?.call();
      } else if (call.method == 'onVoiceWakeDebug') {
        final message = call.arguments;
        if (message is String && message.isNotEmpty) {
          debugPrint('[VoiceWake] $message');
          onDebug?.call(message);
        }
      }
    });
  }
}
