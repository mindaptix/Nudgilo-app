import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:record/record.dart';

import '../models/reminder.dart';
import '../services/reminder_api.dart';
import '../theme/nudgilo_tokens.dart';

class VoiceRecorderScreen extends StatefulWidget {
  const VoiceRecorderScreen({
    super.key,
    required this.api,
    required this.onRemindersCreated,
  });

  final ReminderApi api;
  final Future<void> Function(List<Reminder>) onRemindersCreated;

  @override
  State<VoiceRecorderScreen> createState() => _VoiceRecorderScreenState();
}

class _VoiceRecorderScreenState extends State<VoiceRecorderScreen> {
  final _text = TextEditingController();
  AudioRecorder? _recorder;
  Directory? _directory;
  Timer? _recordingLimit;
  StreamSubscription<Amplitude>? _levels;
  double _level = 0;
  late bool _capture;

  @override
  void initState() {
    super.initState();
    _capture = _supportsRecording;
    if (_capture) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_toggleRecording());
      });
    }
  }

  Map<String, dynamic>? _draft;
  String? _message;
  bool _busy = false;
  bool _recording = false;
  bool _processingRecording = false;
  bool _needsClarification = false;

  bool get _supportsRecording =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  @override
  void dispose() {
    _recordingLimit?.cancel();
    _levels?.cancel();
    _text.dispose();
    final directory = _directory;
    final recorder = _recorder;
    if (recorder != null) unawaited(_disposeRecording(recorder, directory));
    super.dispose();
  }

  Future<void> _disposeRecording(
    AudioRecorder recorder,
    Directory? directory,
  ) async {
    try {
      await recorder.dispose();
    } catch (error) {
      debugPrint('Recorder cleanup failed: $error');
    } finally {
      try {
        if (directory != null && await directory.exists()) {
          await directory.delete(recursive: true);
        }
      } on FileSystemException catch (error) {
        debugPrint('Recording cleanup failed: ${error.message}');
      }
    }
  }

  void _error(Object error, String fallback) {
    if (!mounted) return;
    setState(
      () => _message = error is ReminderApiException ? error.message : fallback,
    );
  }

  Future<void> _toggleRecording() async {
    if (_busy) return;
    final stopping = _recording;
    setState(() {
      _busy = true;
      _capture = true;
      _processingRecording = stopping;
      _message = null;
      _draft = null;
    });
    try {
      if (_recording) {
        _recordingLimit?.cancel();
        await _levels?.cancel();
        _levels = null;
        if (!mounted) return;
        setState(() => _recording = false);
        final path = await _recorder!.stop();
        if (!mounted || path == null) return;
        final file = File(path);
        final bytes = await file.readAsBytes();
        await file.delete();
        if (!mounted) return;
        final transcript = await widget.api.transcribe(bytes);
        if (!mounted) return;
        _text.text = _needsClarification
            ? '${_text.text}\n$transcript'
            : transcript;
        await _parseText();
      } else {
        final recorder = _recorder ??= AudioRecorder();
        final allowed = await recorder.hasPermission();
        if (!mounted) return;
        if (!allowed) {
          setState(
            () => _message = 'Allow microphone access in your device settings, or type your reminder.',
          );
          return;
        }
        final directory =
            _directory ??
            await Directory.systemTemp.createTemp('nudgilo-voice-');
        if (!mounted) {
          await directory.delete(recursive: true);
          return;
        }
        _directory = directory;
        await recorder.start(
          const RecordConfig(
            encoder: AudioEncoder.aacLc,
            numChannels: 1,
            bitRate: 64000,
          ),
          path: '${directory.path}/reminder.m4a',
        );
        if (!mounted) return;
        setState(() {
          _level = 0;
          _recording = true;
        });
        _levels = recorder
            .onAmplitudeChanged(const Duration(milliseconds: 100))
            .listen((amplitude) {
              if (mounted && _recording) {
                setState(
                  () =>
                      _level = ((amplitude.current + 55) / 55).clamp(0.0, 1.0),
                );
              }
            }, onError: (Object _) {});
        _recordingLimit = Timer(const Duration(seconds: 45), _toggleRecording);
      }
    } catch (error) {
      _error(
        error,
        'Could not record or transcribe. Check your microphone and server connection.',
      );
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          if (stopping || !_recording) _capture = false;
        });
      }
    }
  }

  Future<void> _parseText() async {
    final command = _text.text.trim();
    if (command.isEmpty) {
      setState(() => _message = 'Enter a task and when to remind you.');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _draft = null;
      _message = null;
    });
    try {
      final result = await widget.api.parse(command);
      if (!mounted) return;
      setState(() {
        _message = result['clarification'] as String?;
        _needsClarification = _message != null;
        _draft = _needsClarification ? null : result;
      });
    } catch (error) {
      _error(
        error,
        'Could not parse the reminder. Check your server connection.',
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final onSaved = widget.onRemindersCreated;
      final reminders = await widget.api.saveDraft(_draft!);
      await onSaved(reminders);
      if (mounted) Navigator.of(context).pop();
    } catch (error) {
      _error(
        error,
        'Could not save the reminders. Check your server connection.',
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: DecoratedBox(
      decoration: const BoxDecoration(gradient: NColors.voiceBg),
      child: SafeArea(
        child: Column(
          children: [
            Align(
              alignment: Alignment.centerRight,
              child: IconButton(
                tooltip: 'Close',
                color: Colors.white,
                icon: const Icon(Icons.close),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ),
            Expanded(child: _capture ? _buildCapture() : _buildReview()),
          ],
        ),
      ),
    ),
  );

  Widget _buildCapture() => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (_recording)
          SizedBox(
            height: 96,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final weight in [0.45, 0.7, 0.9, 1.0, 0.8, 0.65, 0.4])
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 100),
                    width: 8,
                    height: 10 + 66 * weight * _level,
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
              ],
            ),
          )
        else
          const CircularProgressIndicator(color: Colors.white),
        const SizedBox(height: 24),
        Text(
          _recording
              ? 'Listening…'
              : _processingRecording
              ? 'Processing recording…'
              : 'Starting microphone…',
          style: NText.h2.copyWith(color: Colors.white),
        ),
        if (_recording) ...[
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: _busy ? null : _toggleRecording,
            icon: const Icon(Icons.stop_rounded),
            label: const Text('Stop recording'),
          ),
        ],
      ],
    ),
  );

  Widget _buildReview() => SingleChildScrollView(
    padding: const EdgeInsets.all(24),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _text,
          enabled: !_busy && !_recording,
          maxLength: 2000,
          maxLines: 3,
          style: const TextStyle(color: Colors.white),
          onChanged: (_) {
            if (_draft != null || _message != null) {
              setState(() {
                _draft = null;
                _message = null;
              });
            }
          },
          decoration: const InputDecoration(
            labelText: 'Reminder command',
            hintText: 'At 10 AM, remind me to go to the office and take my charger, earphones, and lunch.',
            labelStyle: TextStyle(color: Colors.white),
            hintStyle: TextStyle(color: Colors.white70),
            counterStyle: TextStyle(color: Colors.white70),
            border: OutlineInputBorder(),
          ),
        ),
        if (_message != null)
          Text(_message!, style: const TextStyle(color: Colors.white)),
        if (_busy) const LinearProgressIndicator(),
        if (_draft case {'reminders': final List reminders}) ...[
          for (final reminder in reminders)
            ListTile(
              contentPadding: EdgeInsets.zero,
              textColor: Colors.white,
              title: Text(reminder['title'] as String),
              subtitle: Text(
                'Alert at ${DateFormat.yMMMd().add_jm().format(DateTime.parse(reminder['nudgeAt'] as String).toLocal())}'
                '${reminder['spokenText'] == null ? '' : '\n\n“${reminder['spokenText']}”'}',
              ),
            ),
          FilledButton(
            onPressed: _busy ? null : _save,
            child: Text(reminders.length == 1 ? 'Set alarm' : 'Set alarms'),
          ),
        ] else
          FilledButton(
            onPressed: _busy || _recording ? null : _parseText,
            child: const Text('Review reminder'),
          ),
        if (_supportsRecording)
          FilledButton.tonalIcon(
            onPressed: _busy ? null : _toggleRecording,
            icon: Icon(_recording ? Icons.stop : Icons.mic),
            label: Text(_recording ? 'Stop and transcribe' : 'Record command'),
          ),
      ],
    ),
  );
}
