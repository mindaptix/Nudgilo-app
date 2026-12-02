import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:record/record.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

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
  static _VoiceRecorderScreenState? _speechOwner;
  static final _stopCommand = RegExp(
    r'(?:^|[\s,.!?;:])stop(?: recording)?[\s,.!?;:]*$',
    caseSensitive: false,
  );

  final _text = TextEditingController();
  final _speech = SpeechToText();
  String _speechWords = '';
  bool _usingSpeech = false;
  List<Reminder>? _saved;
  Timer? _stopWordTimer;
  AudioRecorder? _recorder;
  Directory? _directory;
  Timer? _recordingLimit;
  Timer? _silenceTimer;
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
    _silenceTimer?.cancel();
    _stopWordTimer?.cancel();
    if (identical(_speechOwner, this)) {
      _speechOwner = null;
      _speech.cancel().ignore();
    }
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

  Future<bool> _startSpeech() async {
    try {
      final available = await _speech.initialize(
        onStatus: (status) {
          if (status == SpeechToText.doneStatus) {
            _speechOwner?._finishSpeech();
          }
        },
        onError: (_) => _speechOwner?._speechInterrupted(),
      );
      if (!mounted || !available) return false;
      _speechOwner = this;
      _usingSpeech = true;
      _speechWords = '';
      setState(() {
        _recording = true;
        _level = 0;
      });
      await _speech.listen(
        onResult: _onSpeechResult,
        onSoundLevelChange: (level) {
          if (mounted && _recording && _usingSpeech) {
            setState(() => _level = (level.abs() / 12).clamp(0.0, 1.0));
          }
        },
        listenOptions: SpeechListenOptions(
          listenMode: ListenMode.dictation,
          listenFor: const Duration(seconds: 45),
          pauseFor: const Duration(seconds: 5),
          partialResults: true,
          cancelOnError: true,
        ),
      );
      if (mounted && _usingSpeech) {
        _recordingLimit = Timer(const Duration(seconds: 45), _finishSpeech);
      }
      return true;
    } catch (_) {
      if (identical(_speechOwner, this)) _speechOwner = null;
      _usingSpeech = false;
      if (mounted) setState(() => _recording = false);
      return false;
    }
  }

  void _onSpeechResult(SpeechRecognitionResult result) {
    if (!mounted || !_recording || !_usingSpeech) return;
    setState(() => _speechWords = result.recognizedWords.trim());
    _stopWordTimer?.cancel();
    if (_stopCommand.hasMatch(_speechWords)) {
      if (result.finalResult) {
        unawaited(_finishSpeech());
      } else {
        // Wait briefly so "stop" in the middle of a sentence can be revised.
        _stopWordTimer = Timer(
          const Duration(milliseconds: 600),
          _finishSpeech,
        );
      }
    }
  }

  void _speechInterrupted() {
    if (!mounted || !_usingSpeech) return;
    unawaited(_finishSpeech(autoSave: _stopCommand.hasMatch(_speechWords)));
  }

  void _setTranscript(String transcript) {
    _text.text = _needsClarification
        ? '${_text.text}\n$transcript'
        : transcript;
  }

  Future<void> _finishSpeech({bool autoSave = true}) async {
    if (!mounted || !_recording || !_usingSpeech) return;
    _usingSpeech = false;
    _speechOwner = null;
    _stopWordTimer?.cancel();
    _recordingLimit?.cancel();
    final transcript = _speechWords.replaceFirst(_stopCommand, '').trim();
    setState(() {
      _recording = false;
      _processingRecording = true;
      _busy = true;
    });
    try {
      await _speech.stop();
    } catch (_) {
      // The recognizer can already be stopped after its final result.
    }
    if (!mounted) return;
    setState(() {
      _capture = false;
      _busy = false;
    });
    if (transcript.isEmpty) {
      setState(
        () => _message =
            'No reminder was heard. Try again or type your reminder.',
      );
      return;
    }
    _setTranscript(transcript);
    await _parseText(autoSave: autoSave);
  }

  Future<void> _toggleRecording() async {
    if (_busy) return;
    if (_recording && _usingSpeech) {
      await _finishSpeech();
      return;
    }
    final stopping = _recording;
    setState(() {
      _busy = true;
      _capture = true;
      _processingRecording = stopping;
      _message = null;
      _draft = null;
      _saved = null;
    });
    try {
      if (_recording) {
        _recordingLimit?.cancel();
        _silenceTimer?.cancel();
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
        _setTranscript(transcript.replaceFirst(_stopCommand, '').trim());
        await _parseText(autoSave: true);
      } else {
        if (await _startSpeech() || !mounted) return;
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
                if (amplitude.current.isFinite && amplitude.current > -40) {
                  _silenceTimer?.cancel();
                  _silenceTimer = Timer(
                    const Duration(seconds: 3),
                    _toggleRecording,
                  );
                }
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

  Future<void> _parseText({bool autoSave = false}) async {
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
      if (autoSave &&
          !_needsClarification &&
          result['reminders'] is List &&
          (result['reminders'] as List).isNotEmpty) {
        await _save(stayOnScreen: true);
      }
    } catch (error) {
      _error(
        error,
        'Could not parse the reminder. Check your server connection.',
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _save({bool stayOnScreen = false}) async {
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final onSaved = widget.onRemindersCreated;
      final reminders = await widget.api.saveDraft(_draft!);
      await onSaved(reminders);
      if (!mounted) return;
      if (stayOnScreen) {
        setState(() {
          _saved = reminders;
          _draft = null;
        });
      } else {
        Navigator.of(context).pop();
      }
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
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Text(
              !_usingSpeech
                  ? 'Pause when you’re done. Recording will finish automatically.'
                  : _speechWords.isEmpty
                  ? 'Say “stop” when you’re done.'
                  : _speechWords,
              textAlign: TextAlign.center,
              maxLines: 4,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.white),
            ),
          ),
          const SizedBox(height: 12),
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
          enabled: !_busy && !_recording && _saved == null,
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
        if (_saved case final reminders?) ...[
          const Text(
            'Reminder saved',
            style: TextStyle(color: Colors.white, fontSize: 22),
          ),
          for (final reminder in reminders)
            ListTile(
              contentPadding: EdgeInsets.zero,
              textColor: Colors.white,
              leading: const Icon(
                Icons.check_circle_outline,
                color: Colors.white,
              ),
              title: Text(reminder.title),
              subtitle: Text(
                DateFormat.yMMMd().add_jm().format(reminder.nudgeAt),
              ),
            ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Done'),
          ),
        ] else if (_draft case {'reminders': final List reminders}) ...[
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
        if (_supportsRecording && _saved == null)
          FilledButton.tonalIcon(
            onPressed: _busy ? null : _toggleRecording,
            icon: Icon(_recording ? Icons.stop : Icons.mic),
            label: Text(_recording ? 'Stop and transcribe' : 'Record command'),
          ),
      ],
    ),
  );
}
