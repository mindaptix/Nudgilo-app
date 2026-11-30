package com.nudgilo.nudgilo

import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.media.MediaPlayer
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.PowerManager
import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener
import android.util.Log

class ReminderPlaybackService : Service() {
    private val main = Handler(Looper.getMainLooper())
    private val queued = ArrayDeque<ScheduledReminder>()
    private val audio = alarmAudioAttributes()
    private val timeout = Runnable { finish(failed = true) }
    private lateinit var alarms: ReminderAlarms
    private var wakeLock: PowerManager.WakeLock? = null
    private var audioFocus: AudioFocusRequest? = null
    private var focusListener: AudioManager.OnAudioFocusChangeListener? = null
    private var hasFocus = false
    private var latestStart = 0
    private var current: ScheduledReminder? = null
    private var player: MediaPlayer? = null
    private var speech: TextToSpeech? = null

    override fun onCreate() {
        super.onCreate()
        alarms = ReminderAlarms(this)
        instance = this
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        latestStart = startId
        val reminder = intent?.getStringExtra("reminder")?.let(ScheduledReminder::decode)
        if (reminder != null) queued.addLast(reminder)
        playNext()
        return START_NOT_STICKY
    }

    private fun playNext() {
        if (current != null) return
        val reminder = queued.removeFirstOrNull()
        if (reminder == null) {
            stopForeground(STOP_FOREGROUND_REMOVE)
            stopSelfResult(latestStart)
            return
        }
        current = reminder
        try {
            val notification = alarms.notification(reminder, playing = true)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                startForeground(PLAYBACK_NOTIFICATION, notification, ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK)
            } else {
                startForeground(PLAYBACK_NOTIFICATION, notification)
            }
            if (!requestFocus(reminder)) {
                finish(failed = true)
                return
            }
            wakeLock = getSystemService(PowerManager::class.java)
                .newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "$packageName:reminder")
                .apply { acquire(60_000L) }
            main.postDelayed(timeout, 55_000)
            val recording = alarms.audioFile(reminder)
            if (recording != null && recording.isFile) {
                playRecording(reminder, recording.absolutePath)
            } else {
                speak(reminder)
            }
        } catch (error: RuntimeException) {
            Log.w("NudgiloAlarm", "Alarm playback unavailable", error)
            finish(failed = true)
        }
    }

    private fun playRecording(reminder: ScheduledReminder, path: String) {
        try {
            val recording = MediaPlayer()
            player = recording
            recording.apply {
                setAudioAttributes(audio)
                setDataSource(path)
                setOnPreparedListener { prepared ->
                    if (prepared === player) {
                        runCatching { prepared.start() }.onFailure { useDeviceSpeech(reminder) }
                    }
                }
                setOnCompletionListener { completed ->
                    if (completed === player) finish(failed = false)
                }
                setOnErrorListener { failed, _, _ ->
                    if (failed === player) useDeviceSpeech(reminder)
                    true
                }
            }
            recording.prepareAsync()
        } catch (error: Exception) {
            Log.w("NudgiloAlarm", "Recorded speech could not be played", error)
            useDeviceSpeech(reminder)
        }
    }

    private fun useDeviceSpeech(reminder: ScheduledReminder) {
        player?.release()
        player = null
        speak(reminder)
    }

    private fun speak(reminder: ScheduledReminder) {
        val utterance = "${reminder.id}:${reminder.atMillis}"
        speech = TextToSpeech(this) { status ->
            main.post {
                if (current !== reminder) return@post
                val engine = speech
                if (status != TextToSpeech.SUCCESS || engine == null) {
                    finish(failed = true)
                    return@post
                }
                engine.setAudioAttributes(audio)
                engine.setOnUtteranceProgressListener(object : UtteranceProgressListener() {
                    override fun onStart(utteranceId: String?) = Unit
                    override fun onDone(utteranceId: String?) = complete(false)
                    @Deprecated("TextToSpeech compatibility callback")
                    override fun onError(utteranceId: String?) = complete(true)
                    override fun onError(utteranceId: String?, errorCode: Int) = complete(true)

                    private fun complete(failed: Boolean) {
                        main.post { if (current === reminder) finish(failed) }
                    }
                })
                if (engine.speak(reminder.spokenText, TextToSpeech.QUEUE_FLUSH, null, utterance) == TextToSpeech.ERROR) {
                    finish(failed = true)
                }
            }
        }
    }

    private fun requestFocus(reminder: ScheduledReminder): Boolean {
        val manager = getSystemService(AudioManager::class.java)
        val listener = AudioManager.OnAudioFocusChangeListener { change ->
            if (current === reminder &&
                (change == AudioManager.AUDIOFOCUS_LOSS || change == AudioManager.AUDIOFOCUS_LOSS_TRANSIENT)
            ) {
                finish(failed = false)
            }
        }
        focusListener = listener
        val result = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val request = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT)
                .setAudioAttributes(audio)
                .setOnAudioFocusChangeListener(listener, main)
                .build()
            audioFocus = request
            manager.requestAudioFocus(request)
        } else {
            @Suppress("DEPRECATION")
            manager.requestAudioFocus(listener, AudioManager.STREAM_ALARM, AudioManager.AUDIOFOCUS_GAIN_TRANSIENT)
        }
        hasFocus = result == AudioManager.AUDIOFOCUS_REQUEST_GRANTED
        return hasFocus
    }

    private fun releasePlayback() {
        main.removeCallbacks(timeout)
        player?.release()
        player = null
        speech?.stop()
        speech?.shutdown()
        speech = null
        wakeLock?.let { if (it.isHeld) it.release() }
        wakeLock = null
        if (hasFocus) {
            val manager = getSystemService(AudioManager::class.java)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                audioFocus?.let { manager.abandonAudioFocusRequest(it) }
            } else {
                @Suppress("DEPRECATION")
                focusListener?.let { manager.abandonAudioFocus(it) }
            }
        }
        hasFocus = false
        audioFocus = null
        focusListener = null
    }

    private fun finish(failed: Boolean) {
        val reminder = current ?: return
        current = null
        releasePlayback()
        alarms.audioFile(reminder)?.delete()
        if (failed) alarms.notify(reminder)
        playNext()
    }

    private fun stop(id: String, atMillis: Long?) {
        val matches: (ScheduledReminder) -> Boolean = { it.id == id && (atMillis == null || it.atMillis == atMillis) }
        queued.filter(matches).forEach { alarms.audioFile(it)?.delete() }
        queued.removeAll(matches)
        if (current?.let(matches) == true) finish(failed = false)
    }

    override fun onDestroy() {
        releasePlayback()
        current?.let { alarms.audioFile(it)?.delete() }
        current = null
        queued.forEach { alarms.audioFile(it)?.delete() }
        queued.clear()
        if (instance === this) instance = null
        super.onDestroy()
    }

    companion object {
        private var instance: ReminderPlaybackService? = null
        internal fun stopReminder(id: String, atMillis: Long? = null) {
            instance?.stop(id, atMillis)
        }
    }
}
