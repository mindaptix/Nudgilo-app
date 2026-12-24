import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:intl/intl.dart';
import 'package:record/record.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../models/reminder.dart';
import '../services/reminder_api.dart';
import '../services/voice_wake_service.dart';
import '../theme/nudgilo_tokens.dart';

class VoiceRecorderScreen extends StatefulWidget {
  const VoiceRecorderScreen({
    super.key,
    required this.api,
    this.localeId,
    required this.onRemindersCreated,
  });

  final ReminderApi api;
  final String? localeId;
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
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (!mounted) return;
        await VoiceWakeService.pause();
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
    unawaited(VoiceWakeService.resume());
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
          localeId: widget.localeId,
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
            // Top bar matching .v-top in prototype
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 6),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _GlassIconBtn(
                    icon: Icons.close_rounded,
                    tooltip: 'Close',
                    onTap: () => Navigator.of(context).pop(),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.14),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 7,
                          height: 7,
                          decoration: const BoxDecoration(
                            color: NColors.success,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          _recording ? 'Hinglish' : 'Auto-detect',
                          style: NText.caption.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                  _GlassIconBtn(
                    icon: Icons.edit_outlined,
                    tooltip: 'Type instead',
                    onTap: () => setState(() => _capture = false),
                  ),
                ],
              ),
            ),
            Expanded(child: _capture ? _buildCapture() : _buildReview()),
          ],
        ),
      ),
    ),
  );

  static String _repeatText(Map draft) {
    final schedule = ReminderSchedule.fromJsonValue(draft['schedule']);
    if (schedule == ReminderSchedule.once) return '';
    final label = schedule == ReminderSchedule.custom
        ? (draft['daysOfWeek'] as List)
              .map((day) => Reminder.weekdayNames[(day as int) - 1])
              .join(', ')
        : schedule.label;
    return '\nRepeats $label';
  }

  static const _samples = [
    (
      'REPEAT',
      ReminderCategory.personal,
      '“Roz subah 8 baje dawai yaad dila dena.”',
      'Roz subah 8 baje dawai yaad dila dena.',
    ),
    (
      'MEETING',
      ReminderCategory.meeting,
      '“Meri aaj 10 baje Rahul ke saath meeting hai. 10 minute pehle…”',
      'Meri aaj 10 baje Rahul ke saath meeting hai. 10 minute pehle remind kara dena.',
    ),
    (
      'BUS ARRIVAL',
      ReminderCategory.travel,
      '“Bus mein charger laga raha hoon. Meri bus 5 baje pahunchegi, 1…”',
      'Bus mein charger laga raha hoon. Meri bus 5 baje pahunchegi, 10 minute pehle yaad dila dena.',
    ),
    (
      'HOTEL CHECKOUT',
      ReminderCategory.hotel,
      '“Kal 11 baje hotel se checkout hai. Charger, wallet aur key car…”',
      'Kal 11 baje hotel se checkout hai. Charger, wallet aur key card check karwa dena.',
    ),
    (
      'MULTIPLE REMINDERS',
      ReminderCategory.wake,
      '“Mujhe 7 baje utha dena, aur 10 baje meri Alex ke saath meeting…”',
      'Mujhe 7 baje utha dena, aur 10 baje meri Alex ke saath meeting hai.',
    ),
  ];

  Widget _buildCapture() {
    final waveHeights = [
      14.0,
      26.0,
      40.0,
      22.0,
      34.0,
      46.0,
      18.0,
      30.0,
      42.0,
      24.0,
      36.0,
      20.0,
      44.0,
      28.0,
      16.0,
      38.0,
      26.0,
      46.0,
      20.0,
      32.0,
      40.0,
      18.0,
      28.0,
      36.0,
    ];

    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(22, 10, 22, 12),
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
                          Row(
                            children: [
                              if (_processingRecording) ...[
                                const SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Color(0xFFFF8FC7),
                                  ),
                                ),
                                const SizedBox(width: 8),
                              ] else if (_recording) ...[
                                Container(
                                  width: 8,
                                  height: 8,
                                  decoration: const BoxDecoration(
                                    color: Color(0xFFFF4FA3),
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 8),
                              ],
                              Flexible(
                                child: Text(
                                  _recording
                                      ? 'LISTENING…'
                                      : _processingRecording
                                      ? 'PROCESSING RECORDING…'
                                      : 'TAP THE MIC AND SPEAK',
                                  style: NText.eyebrow.copyWith(
                                    color: const Color(0xFFB8AAFF),
                                    fontSize: 11.5,
                                    letterSpacing: 1.4,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Text(
                            _recording && _speechWords.isNotEmpty
                                ? '“$_speechWords”'
                                : '“What should I remind you about?”',
                            style: NText.transcript.copyWith(
                              color: _recording && _speechWords.isNotEmpty
                                  ? Colors.white
                                  : const Color(0xFFC9BFFF),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    SvgPicture.asset(
                      mascotAsset(MascotMood.wave, onDark: true),
                      width: 78,
                      height: 78,
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                if (!_processingRecording)
                  for (final (label, cat, preview, fullText) in _samples)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: GestureDetector(
                        onTap: _busy
                            ? null
                            : () {
                                setState(() {
                                  _capture = false;
                                  _text.text = fullText;
                                });
                                unawaited(_parseText());
                              },
                        child: Container(
                          padding: const EdgeInsets.all(13),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.06),
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.11),
                            ),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 46,
                                height: 46,
                                padding: const EdgeInsets.all(4),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.9),
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: SvgPicture.asset(cat.illustration),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      label,
                                      style: NText.eyebrow.copyWith(
                                        color: const Color(0xFFFFB1D8),
                                        fontSize: 10,
                                        letterSpacing: 1.0,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      preview,
                                      style: NText.caption.copyWith(
                                        color: const Color(0xFFE6E0FF),
                                        fontSize: 12.5,
                                        height: 1.4,
                                      ),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
              ],
            ),
          ),
        ),

        // Bottom Glowing Orb + Waveform + Hint
        Padding(
          padding: const EdgeInsets.fromLTRB(22, 6, 22, 18),
          child: Column(
            children: [
              GestureDetector(
                onTap: _busy ? null : _toggleRecording,
                child: Container(
                  width: 108,
                  height: 108,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: NColors.aiGradient,
                    border: Border.all(
                      color: _recording
                          ? const Color(0xFFFF4FA3).withValues(alpha: 0.55)
                          : Colors.white.withValues(alpha: 0.18),
                      width: _recording ? 4 : 2,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFFA23DF5)
                            .withValues(alpha: _recording ? 0.65 : 0.45),
                        blurRadius: _recording ? 44 : 28,
                        spreadRadius: _recording ? 6 : 2,
                      ),
                    ],
                  ),
                  child: Center(
                    child: Icon(
                      _recording ? Icons.stop_rounded : Icons.mic_rounded,
                      color: Colors.white,
                      size: 36,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              SizedBox(
                height: 32,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (final h in waveHeights)
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 100),
                        width: 3.5,
                        height: _recording ? (6 + (h * 0.55 * _level)) : 4,
                        margin: const EdgeInsets.symmetric(horizontal: 2),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(4),
                          color: _recording
                              ? const Color(0xFFFF8FC7)
                              : Colors.white.withValues(alpha: 0.3),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Text(
                _recording
                    ? 'Tap to stop · Say “stop” when you’re done'
                    : 'Hindi, English or Hinglish — all good.',
                style: NText.caption.copyWith(
                  color: const Color(0xFFB8AAFF),
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildReview() => SingleChildScrollView(
    padding: const EdgeInsets.all(22),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(NRadius.lg),
            border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
          ),
          child: TextField(
            controller: _text,
            enabled: !_busy && !_recording && _saved == null,
            maxLength: 2000,
            maxLines: 3,
            style: const TextStyle(color: Colors.white, fontSize: 15),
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
              labelStyle: TextStyle(color: Color(0xFFC9BFFF)),
              hintStyle: TextStyle(color: Colors.white54),
              counterStyle: TextStyle(color: Colors.white54),
              border: InputBorder.none,
            ),
          ),
        ),
        if (_message != null) ...[
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SvgPicture.asset(
                  mascotAsset(MascotMood.talk),
                  width: 34,
                  height: 34,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    _message!,
                    style: NText.label.copyWith(color: NColors.ink),
                  ),
                ),
              ],
            ),
          ),
        ],
        if (_busy) ...[
          const SizedBox(height: 12),
          const LinearProgressIndicator(color: Color(0xFFFF8FC7)),
        ],
        const SizedBox(height: 16),
        if (_saved case final reminders?) ...[
          Center(
            child: SvgPicture.asset(
              mascotAsset(MascotMood.cheer, onDark: true),
              width: 80,
              height: 80,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'Reminder saved',
            style: NText.h2.copyWith(color: Colors.white),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 12),
          for (final reminder in reminders)
            Container(
              margin: const EdgeInsets.only(bottom: 10),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
              ),
              child: ListTile(
                leading: const Icon(
                  Icons.check_circle_rounded,
                  color: NColors.labs,
                ),
                title: Text(reminder.title, style: NText.h3),
                subtitle: Text(
                  '${DateFormat.yMMMd().add_jm().format(reminder.nudgeAt)}'
                  '${reminder.isRepeating ? '\nRepeats ${reminder.scheduleLabel}' : ''}',
                  style: NText.caption,
                ),
              ),
            ),
          const SizedBox(height: 8),
          SizedBox(
            height: NSpace.buttonHeight,
            child: ElevatedButton(
              onPressed: () => Navigator.of(context).pop(),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: NColors.brandInk,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(NRadius.button),
                ),
                textStyle: NText.button,
              ),
              child: const Text('Done'),
            ),
          ),
        ] else if (_draft case {'reminders': final List reminders}) ...[
          for (final reminder in reminders)
            Container(
              margin: const EdgeInsets.only(bottom: 10),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
              ),
              child: ListTile(
                title: Text(reminder['title'] as String, style: NText.h3),
                subtitle: Text(
                  'Alert at ${DateFormat.yMMMd().add_jm().format(DateTime.parse(reminder['nudgeAt'] as String).toLocal())}'
                  '${_repeatText(reminder as Map)}'
                  '${reminder['spokenText'] == null ? '' : '\n\n“${reminder['spokenText']}”'}',
                  style: NText.caption,
                ),
              ),
            ),
          const SizedBox(height: 8),
          SizedBox(
            height: NSpace.buttonHeight,
            child: ElevatedButton(
              onPressed: _busy ? null : _save,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: NColors.brandInk,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(NRadius.button),
                ),
                textStyle: NText.button,
              ),
              child: Text(reminders.length == 1 ? 'Set alarm' : 'Set alarms'),
            ),
          ),
        ] else
          SizedBox(
            height: NSpace.buttonHeight,
            child: ElevatedButton(
              onPressed: _busy || _recording ? null : _parseText,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: NColors.brandInk,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(NRadius.button),
                ),
                textStyle: NText.button,
              ),
              child: const Text('Review reminder'),
            ),
          ),
        if (_supportsRecording && _saved == null) ...[
          const SizedBox(height: 10),
          SizedBox(
            height: NSpace.buttonHeight,
            child: OutlinedButton.icon(
              onPressed: _busy ? null : _toggleRecording,
              icon: Icon(_recording ? Icons.stop : Icons.mic),
              label: Text(
                _recording ? 'Stop and transcribe' : 'Record command',
              ),
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.white,
                side: BorderSide(color: Colors.white.withValues(alpha: 0.25)),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(NRadius.button),
                ),
                textStyle: NText.button,
              ),
            ),
          ),
        ],
      ],
    ),
  );
}

class _GlassIconBtn extends StatelessWidget {
  const _GlassIconBtn({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.white.withValues(alpha: 0.08),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: Colors.white.withValues(alpha: 0.14)),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: SizedBox(
            width: 40,
            height: 40,
            child: Icon(icon, color: Colors.white, size: 20),
          ),
        ),
      ),
    );
  }
}
