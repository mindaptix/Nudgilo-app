package com.nudgilo.nudgilo

import android.Manifest
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.content.pm.ServiceInfo
import android.media.AudioFormat
import android.media.AudioRecord
import android.media.MediaCodec
import android.media.MediaCodecInfo
import android.media.MediaFormat
import android.media.MediaMuxer
import android.media.MediaRecorder
import android.os.Build
import android.os.IBinder
import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener
import android.util.Log
import androidx.core.content.ContextCompat
import org.json.JSONArray
import org.json.JSONObject
import java.io.ByteArrayOutputStream
import java.io.File
import java.net.HttpURLConnection
import java.net.URL
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Date
import java.util.Locale
import java.util.TimeZone
import java.util.UUID
import java.util.concurrent.Executors
import kotlin.math.sqrt

internal class VoiceWakeService : Service() {
    companion object {
        const val ACTION_START = "com.nudgilo.nudgilo.VOICE_WAKE_START"
        const val ACTION_STOP = "com.nudgilo.nudgilo.VOICE_WAKE_STOP"
        const val ACTION_PAUSE = "com.nudgilo.nudgilo.VOICE_WAKE_PAUSE"
        const val ACTION_RESUME = "com.nudgilo.nudgilo.VOICE_WAKE_RESUME"
        const val ACTION_REMINDER_CREATED = "com.nudgilo.nudgilo.VOICE_REMINDER_CREATED"
        const val ACTION_DEBUG_LOG = "com.nudgilo.nudgilo.VOICE_DEBUG_LOG"
        const val EXTRA_DEBUG_MESSAGE = "message"

        private const val TAG = "NudgiloVoiceWake"
        private const val CHANNEL_ID = "voice_wake"
        private const val CONFIRM_CHANNEL_ID = "voice_wake_confirm"
        private const val NOTIFICATION_ID = 42
        private const val CONFIRM_NOTIFICATION_ID = 43
        private const val PREFS_NAME = "FlutterSharedPreferences"
        private const val ENABLED_KEY = "flutter.backgroundVoiceEnabled"
        private const val INSTALL_ID_KEY = "flutter.installation_id"
        private const val TRANSCRIBE_URL = "https://clock.mindaptix.com/api/v1/voice/transcribe"
        private const val PARSE_URL = "https://clock.mindaptix.com/api/v1/voice/parse"

        private const val SAMPLE_RATE = 16000
        private const val FRAME_SAMPLES = 320 // 20ms at 16kHz
        private const val PRE_ROLL_FRAMES = 30 // 600ms
        private const val SPEECH_RMS_THRESHOLD = 1100.0
        private const val SPEECH_TRIGGER_FRAMES = 4 // 80ms sustained speech
        private const val SILENCE_HANGOVER_FRAMES = 90 // 1.8s
        private const val MIN_SPEECH_FRAMES = 30 // 600ms
        private const val MAX_UTTERANCE_FRAMES = 500 // 10s

        @Volatile
        var isRunning: Boolean = false
            private set

        private val WAKE_REGEX = Regex(
            """^\s*(?:hey|hej|he|ey|ok|okay|hi|a)[\s,.:;!?-]+(?:n[aeiouy]*[dgjz]+(?:[\s-]*[aeiouy]*l[a-z]*)|nudgilo's)\b[\s,.:;!?-]*""",
            RegexOption.IGNORE_CASE,
        )

        private val WAKE_ANYWHERE_REGEX = Regex(
            """(?:^|\b)(?:(?:hey|hej|he|ey|ok|okay|hi|a)[\s,.:;!?-]+(?:n[aeiouy]*[dgjz]+(?:[\s-]*[aeiouy]*l[a-z]*)|nudgilo's)|n[aeiouy]*[dgjz]+[aeiouy]+l[aeiouy]+|nudgilo|nudgelo|nudjilo|nujilo|najilo|nazilo)\b[\s,.:;!?-]*""",
            RegexOption.IGNORE_CASE,
        )

        fun isEnabled(context: Context): Boolean =
            context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                .getBoolean(ENABLED_KEY, false)

        fun setEnabled(context: Context, enabled: Boolean) {
            context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                .edit()
                .putBoolean(ENABLED_KEY, enabled)
                .apply()
        }

        fun hasMicPermission(context: Context): Boolean =
            ContextCompat.checkSelfPermission(context, Manifest.permission.RECORD_AUDIO) ==
                PackageManager.PERMISSION_GRANTED

        fun start(context: Context) {
            if (!hasMicPermission(context)) return
            setEnabled(context, true)
            val intent = Intent(context, VoiceWakeService::class.java).setAction(ACTION_START)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                context.startForegroundService(intent)
            } else {
                context.startService(intent)
            }
        }

        fun stop(context: Context) {
            setEnabled(context, false)
            context.stopService(Intent(context, VoiceWakeService::class.java))
        }

        fun pause(context: Context) {
            if (!isRunning) return
            context.startService(Intent(context, VoiceWakeService::class.java).setAction(ACTION_PAUSE))
        }

        fun resume(context: Context) {
            if (!isRunning || !isEnabled(context)) return
            context.startService(Intent(context, VoiceWakeService::class.java).setAction(ACTION_RESUME))
        }
    }

    private val apiExecutor = Executors.newSingleThreadExecutor()
    private var captureThread: Thread? = null
    private var audioRecord: AudioRecord? = null
    private var tts: TextToSpeech? = null
    private var ttsReady = false

    @Volatile
    private var paused = false

    @Volatile
    private var speaking = false

    @Volatile
    private var destroyed = false

    @Volatile
    private var awaitingCommand = false

    @Volatile
    private var awaitingDeadlineMs = 0L

    override fun onCreate() {
        super.onCreate()
        isRunning = true
        ensureChannels()
        initTts()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_STOP -> {
                setEnabled(this, false)
                stopSelf()
                return START_NOT_STICKY
            }
            ACTION_PAUSE -> {
                paused = true
                stopCapture()
                return START_STICKY
            }
            ACTION_RESUME -> {
                paused = false
                startCapture()
                return START_STICKY
            }
        }

        if (!hasMicPermission(this)) {
            Log.w(TAG, "Cannot start VoiceWakeService: missing mic permission")
            setEnabled(this, false)
            stopSelf()
            return START_NOT_STICKY
        }

        val notification = buildNotification("Say \"Hey Nudgilo\" to set a reminder")
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            startForeground(
                NOTIFICATION_ID,
                notification,
                ServiceInfo.FOREGROUND_SERVICE_TYPE_MICROPHONE,
            )
        } else {
            startForeground(NOTIFICATION_ID, notification)
        }

        paused = false
        startCapture()
        return START_STICKY
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onDestroy() {
        destroyed = true
        isRunning = false
        stopCapture()
        tts?.stop()
        tts?.shutdown()
        tts = null
        apiExecutor.shutdownNow()
        super.onDestroy()
    }

    private fun initTts() {
        tts = TextToSpeech(this) { status ->
            ttsReady = status == TextToSpeech.SUCCESS
            if (ttsReady) {
                tts?.setOnUtteranceProgressListener(object : UtteranceProgressListener() {
                    override fun onStart(utteranceId: String?) {
                        speaking = true
                    }

                    override fun onDone(utteranceId: String?) {
                        speaking = false
                    }

                    @Deprecated("Deprecated in Java")
                    override fun onError(utteranceId: String?) {
                        speaking = false
                    }
                })
            }
        }
    }

    private fun speak(text: String) {
        if (!ttsReady) return
        speaking = true
        tts?.speak(text, TextToSpeech.QUEUE_FLUSH, null, UUID.randomUUID().toString())
    }

    @Synchronized
    private fun startCapture() {
        if (destroyed || paused || captureThread != null || !hasMicPermission(this)) return

        val minBuf = AudioRecord.getMinBufferSize(
            SAMPLE_RATE,
            AudioFormat.CHANNEL_IN_MONO,
            AudioFormat.ENCODING_PCM_16BIT,
        )
        val bufferBytes = maxOf(minBuf, FRAME_SAMPLES * 2 * 16)
        val record = AudioRecord(
            MediaRecorder.AudioSource.VOICE_RECOGNITION,
            SAMPLE_RATE,
            AudioFormat.CHANNEL_IN_MONO,
            AudioFormat.ENCODING_PCM_16BIT,
            bufferBytes,
        )
        if (record.state != AudioRecord.STATE_INITIALIZED) {
            record.release()
            Log.w(TAG, "AudioRecord failed to initialize")
            return
        }

        audioRecord = record
        record.startRecording()

        captureThread = Thread({
            runCatching { captureLoop(record) }
                .onFailure { Log.w(TAG, "Audio capture loop ended", it) }
        }, "NudgiloVoiceCapture").apply { start() }
    }

    @Synchronized
    private fun stopCapture() {
        val thread = captureThread
        captureThread = null
        runCatching { audioRecord?.stop() }
        runCatching { audioRecord?.release() }
        audioRecord = null
        thread?.interrupt()
    }

    private fun captureLoop(record: AudioRecord) {
        val frame = ShortArray(FRAME_SAMPLES)
        val preRoll = ArrayDeque<ByteArray>(PRE_ROLL_FRAMES)
        var capturing = false
        var triggerFrames = 0
        var speechFrames = 0
        var silenceFrames = 0
        var utteranceStream: ByteArrayOutputStream? = null

        while (!destroyed && !paused && !Thread.currentThread().isInterrupted) {
            val read = record.read(frame, 0, frame.size)
            if (read <= 0) continue

            if (speaking) {
                capturing = false
                triggerFrames = 0
                utteranceStream = null
                preRoll.clear()
                continue
            }

            if (awaitingCommand && System.currentTimeMillis() > awaitingDeadlineMs) {
                awaitingCommand = false
                updateNotification("Say \"Hey Nudgilo\" to set a reminder")
            }

            val rms = computeRms(frame, read)
            val pcmBytes = shortsToBytes(frame, read)

            if (!capturing) {
                if (preRoll.size >= PRE_ROLL_FRAMES) preRoll.removeFirst()
                preRoll.addLast(pcmBytes)

                if (rms >= SPEECH_RMS_THRESHOLD) {
                    triggerFrames++
                    if (triggerFrames >= SPEECH_TRIGGER_FRAMES) {
                        capturing = true
                        triggerFrames = 0
                        speechFrames = SPEECH_TRIGGER_FRAMES
                        silenceFrames = 0
                        val stream = ByteArrayOutputStream()
                        preRoll.forEach { stream.write(it) }
                        utteranceStream = stream
                    }
                } else {
                    triggerFrames = 0
                }
            } else {
                utteranceStream?.write(pcmBytes)
                speechFrames++
                if (rms >= SPEECH_RMS_THRESHOLD) {
                    silenceFrames = 0
                } else {
                    silenceFrames++
                }

                if (silenceFrames >= SILENCE_HANGOVER_FRAMES || speechFrames >= MAX_UTTERANCE_FRAMES) {
                    val captured = utteranceStream?.toByteArray()
                    capturing = false
                    utteranceStream = null
                    preRoll.clear()
                    if (captured != null && speechFrames >= MIN_SPEECH_FRAMES) {
                        submitUtterance(captured)
                    }
                }
            }
        }
    }

    private fun computeRms(samples: ShortArray, count: Int): Double {
        var sum = 0.0
        for (i in 0 until count) {
            val v = samples[i].toDouble()
            sum += v * v
        }
        return sqrt(sum / count.coerceAtLeast(1))
    }

    private fun shortsToBytes(samples: ShortArray, count: Int): ByteArray {
        val buf = ByteBuffer.allocate(count * 2).order(ByteOrder.LITTLE_ENDIAN)
        for (i in 0 until count) {
            buf.putShort(samples[i])
        }
        return buf.array()
    }

    private fun debugLog(message: String) {
        Log.i(TAG, message)
        sendBroadcast(
            Intent(ACTION_DEBUG_LOG)
                .setPackage(packageName)
                .putExtra(EXTRA_DEBUG_MESSAGE, message),
        )
    }

    private fun submitUtterance(pcmBytes: ByteArray) {
        apiExecutor.execute {
            runCatching {
                val mp4Bytes = encodePcmToMp4(pcmBytes)
                if (mp4Bytes.isEmpty()) return@execute
                debugLog("Speech captured (${mp4Bytes.size} bytes), transcribing...")
                val transcript = transcribeMp4(mp4Bytes).trim()
                if (transcript.isNotEmpty() && !(transcript.startsWith("[") && transcript.endsWith("]"))) {
                    debugLog("Transcript: $transcript")
                    handleTranscript(transcript)
                }
            }.onFailure {
                debugLog("Transcribe/process failed: ${it.message}")
                Log.w(TAG, "Failed to transcribe utterance", it)
            }
        }
    }

    private fun handleTranscript(raw: String) {
        val now = System.currentTimeMillis()
        if (awaitingCommand && now <= awaitingDeadlineMs) {
            awaitingCommand = false
            val stripped = WAKE_REGEX.replaceFirst(raw, "").trim()
            val command = if (stripped.isNotEmpty()) stripped else raw
            updateNotification("Say \"Hey Nudgilo\" to set a reminder")
            processVoiceCommand(command)
            return
        }

        val match = WAKE_ANYWHERE_REGEX.find(raw)
        if (match == null) {
            debugLog("Wake word not matched in: \"$raw\"")
            return
        }
        val command = raw.substring(match.range.last + 1).trim()
        if (command.isEmpty()) {
            debugLog("Wake word matched! Waiting for follow-up command...")
            awaitingCommand = true
            awaitingDeadlineMs = now + 12_000L
            updateNotification("Listening for your reminder...")
            speak("I'm listening.")
            return
        }
        debugLog("Wake word matched! Command: \"$command\"")
        processVoiceCommand(command)
    }

    private fun processVoiceCommand(command: String) {
        Log.i(TAG, "Processing wake command: $command")
        updateNotification("Setting reminder...")
        val parsed = postJson(
            PARSE_URL,
            JSONObject()
                .put("command", command)
                .put("timeZone", TimeZone.getDefault().id)
                .put("supportsRepeat", true),
        )
        Log.i(TAG, "Parse response: $parsed")
        debugLog("Parse response: $parsed")
        val clarification = if (parsed.isNull("clarification")) {
            ""
        } else {
            parsed.optString("clarification", "").trim()
        }
        val items = parsed.optJSONArray("reminders")
        if (clarification.isNotEmpty() || items == null || items.length() == 0) {
            val msg = clarification.ifEmpty { "Please say the task and time again." }
            showConfirmationNotification("Nudgilo needs a bit more detail", msg)
            awaitingCommand = true
            awaitingDeadlineMs = System.currentTimeMillis() + 12_000L
            speak(msg)
            updateNotification("Listening for your reminder...")
            return
        }

        val savedTitles = saveLocallyAndSchedule(items)
        val summary = savedTitles.joinToString(", ")
        debugLog("Saved reminder(s): $summary")
        sendBroadcast(Intent(ACTION_REMINDER_CREATED).setPackage(packageName))
        showConfirmationNotification("Reminder set", summary)
        speak("Got it. I've set $summary.")
        updateNotification("Say \"Hey Nudgilo\" to set a reminder")
    }

    private fun encodePcmToMp4(pcmBytes: ByteArray): ByteArray {
        val tempFile = File.createTempFile("nudgilo_wake_", ".m4a", cacheDir)
        var codec: MediaCodec? = null
        var muxer: MediaMuxer? = null
        var muxerStarted = false
        try {
            val format = MediaFormat.createAudioFormat(MediaFormat.MIMETYPE_AUDIO_AAC, SAMPLE_RATE, 1).apply {
                setInteger(MediaFormat.KEY_AAC_PROFILE, MediaCodecInfo.CodecProfileLevel.AACObjectLC)
                setInteger(MediaFormat.KEY_BIT_RATE, 64_000)
                setInteger(MediaFormat.KEY_MAX_INPUT_SIZE, 16_384)
            }
            codec = MediaCodec.createEncoderByType(MediaFormat.MIMETYPE_AUDIO_AAC).apply {
                configure(format, null, null, MediaCodec.CONFIGURE_FLAG_ENCODE)
                start()
            }
            muxer = MediaMuxer(tempFile.absolutePath, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)

            val bufferInfo = MediaCodec.BufferInfo()
            var inputOffset = 0
            var totalSamples = 0L
            var inputDone = false
            var outputDone = false
            var trackIndex = -1

            while (!outputDone) {
                if (!inputDone) {
                    val inIdx = codec.dequeueInputBuffer(10_000)
                    if (inIdx >= 0) {
                        val inBuf = codec.getInputBuffer(inIdx)!!
                        inBuf.clear()
                        if (inputOffset >= pcmBytes.size) {
                            codec.queueInputBuffer(
                                inIdx,
                                0,
                                0,
                                totalSamples * 1_000_000L / SAMPLE_RATE,
                                MediaCodec.BUFFER_FLAG_END_OF_STREAM,
                            )
                            inputDone = true
                        } else {
                            val chunkSize = minOf(inBuf.remaining(), pcmBytes.size - inputOffset)
                            inBuf.put(pcmBytes, inputOffset, chunkSize)
                            val pts = totalSamples * 1_000_000L / SAMPLE_RATE
                            codec.queueInputBuffer(inIdx, 0, chunkSize, pts, 0)
                            inputOffset += chunkSize
                            totalSamples += chunkSize / 2
                        }
                    }
                }

                val outIdx = codec.dequeueOutputBuffer(bufferInfo, 10_000)
                when {
                    outIdx == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED -> {
                        trackIndex = muxer.addTrack(codec.outputFormat)
                        muxer.start()
                        muxerStarted = true
                    }
                    outIdx >= 0 -> {
                        val outBuf = codec.getOutputBuffer(outIdx)!!
                        if ((bufferInfo.flags and MediaCodec.BUFFER_FLAG_CODEC_CONFIG) == 0 &&
                            bufferInfo.size > 0 && muxerStarted
                        ) {
                            outBuf.position(bufferInfo.offset)
                            outBuf.limit(bufferInfo.offset + bufferInfo.size)
                            muxer.writeSampleData(trackIndex, outBuf, bufferInfo)
                        }
                        codec.releaseOutputBuffer(outIdx, false)
                        if ((bufferInfo.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM) != 0) {
                            outputDone = true
                        }
                    }
                }
            }
            if (muxerStarted) muxer.stop()
            return tempFile.readBytes()
        } finally {
            runCatching { codec?.stop() }
            runCatching { codec?.release() }
            runCatching { muxer?.release() }
            runCatching { tempFile.delete() }
        }
    }

    private fun transcribeMp4(mp4Bytes: ByteArray): String {
        val connection = (URL(TRANSCRIBE_URL).openConnection() as HttpURLConnection).apply {
            requestMethod = "POST"
            connectTimeout = 15_000
            readTimeout = 30_000
            doOutput = true
            setRequestProperty("Content-Type", "audio/mp4")
        }
        connection.outputStream.use { it.write(mp4Bytes) }
        val code = connection.responseCode
        val stream = if (code >= 400) connection.errorStream else connection.inputStream
        val text = stream.bufferedReader(Charsets.UTF_8).use { it.readText() }
        connection.disconnect()
        if (code >= 400) throw IllegalStateException("HTTP $code: $text")
        return JSONObject(text).optString("transcript", "")
    }

    private fun ensureChannels() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val manager = getSystemService(NotificationManager::class.java)
        manager.createNotificationChannel(
            NotificationChannel(
                CHANNEL_ID,
                "Hey Nudgilo listening",
                NotificationManager.IMPORTANCE_LOW,
            ).apply {
                description = "Keeps Nudgilo ready for hands-free voice reminders"
                setShowBadge(false)
            },
        )
        manager.createNotificationChannel(
            NotificationChannel(
                CONFIRM_CHANNEL_ID,
                "Voice reminder confirmations",
                NotificationManager.IMPORTANCE_DEFAULT,
            ).apply {
                description = "Confirms reminders created with Hey Nudgilo"
            },
        )
    }

    private fun buildNotification(statusText: String): Notification {
        val launchIntent = packageManager.getLaunchIntentForPackage(packageName)?.apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
        }
        val contentPending = PendingIntent.getActivity(
            this,
            0,
            launchIntent ?: Intent(this, MainActivity::class.java),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        val stopIntent = Intent(this, VoiceWakeService::class.java).setAction(ACTION_STOP)
        val stopPending = PendingIntent.getService(
            this,
            1,
            stopIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this)
        }
        return builder
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle("Nudgilo is listening")
            .setContentText(statusText)
            .setOngoing(true)
            .setContentIntent(contentPending)
            .addAction(
                Notification.Action.Builder(null, "Stop", stopPending).build(),
            )
            .build()
    }

    private fun updateNotification(statusText: String) {
        getSystemService(NotificationManager::class.java)
            .notify(NOTIFICATION_ID, buildNotification(statusText))
    }

    private fun showConfirmationNotification(title: String, body: String) {
        val launchIntent = packageManager.getLaunchIntentForPackage(packageName)?.apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
        }
        val contentPending = PendingIntent.getActivity(
            this,
            2,
            launchIntent ?: Intent(this, MainActivity::class.java),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, CONFIRM_CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this)
        }
        val notification = builder
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle(title)
            .setContentText(body)
            .setAutoCancel(true)
            .setContentIntent(contentPending)
            .build()
        getSystemService(NotificationManager::class.java)
            .notify(CONFIRM_NOTIFICATION_ID, notification)
    }

    private fun saveLocallyAndSchedule(parsedReminders: JSONArray): List<String> {
        val prefs = getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val installId = prefs.getString(INSTALL_ID_KEY, null)?.takeIf { it.isNotBlank() }
            ?: UUID.randomUUID().toString().also {
                prefs.edit().putString(INSTALL_ID_KEY, it).apply()
            }
        val storageKey = "flutter.reminders:$installId"
        val existingRaw = prefs.getString(storageKey, null)
        val existingArray = if (existingRaw != null) JSONArray(existingRaw) else JSONArray()

        val alarms = ReminderAlarms(this)
        val titles = mutableListOf<String>()
        val newEntries = mutableListOf<JSONObject>()

        for (i in 0 until parsedReminders.length()) {
            val entry = parsedReminders.getJSONObject(i)
            val id = UUID.randomUUID().toString()
            val title = entry.getString("title")
            val eventAtIso = entry.getString("eventAt")
            val leadMinutes = entry.optInt("leadMinutes", 10)
            val schedule = if (entry.isNull("schedule")) "once" else entry.optString("schedule", "once")
            val daysOfWeek = entry.optJSONArray("daysOfWeek").toIntList()
            val rawSpoken = if (entry.isNull("spokenText")) "" else entry.optString("spokenText", "")
            val spokenText = rawSpoken.ifBlank { title }

            val itemObjects = JSONArray()
            val rawItems = entry.optJSONArray("items") ?: JSONArray()
            for (j in 0 until rawItems.length()) {
                val label = rawItems.optString(j, "")
                if (label.isNotBlank()) {
                    itemObjects.put(JSONObject().put("label", label).put("checked", false))
                }
            }

            val stored = JSONObject()
                .put("id", id)
                .put("title", title)
                .put("category", if (entry.isNull("category")) "personal" else entry.optString("category", "personal"))
                .put("eventAt", eventAtIso)
                .put("leadMinutes", leadMinutes)
                .put("alertStyle", "voiceAlarm")
                .put("schedule", schedule)
                .put("daysOfWeek", JSONArray(daysOfWeek))
                .put("source", "voice")
                .put("status", "upcoming")
                .put("spokenText", spokenText)
                .put("leaveTrigger", false)
                .put("syncTo", JSONArray())
                .put("items", itemObjects)
            newEntries.add(stored)
            titles.add(title)

            val eventMillis = parseIsoUtcMillis(eventAtIso)
            val nudgeMillis = eventMillis - leadMinutes * 60_000L
            if (nudgeMillis > System.currentTimeMillis()) {
                val cal = Calendar.getInstance().apply { timeInMillis = nudgeMillis }
                val eventDay = Calendar.getInstance().apply { timeInMillis = eventMillis }
                // An alert before midnight belongs to the day before its event.
                val crossesMidnight =
                    cal.get(Calendar.DAY_OF_YEAR) != eventDay.get(Calendar.DAY_OF_YEAR)
                alarms.schedule(
                    ScheduledReminder(
                        id = id,
                        atMillis = nudgeMillis,
                        title = title,
                        spokenText = spokenText,
                        voice = true,
                        schedule = if (crossesMidnight && daysOfWeek.isNotEmpty()) "custom" else schedule,
                        nudgeHour = cal.get(Calendar.HOUR_OF_DAY),
                        nudgeMinute = cal.get(Calendar.MINUTE),
                        daysOfWeek = if (crossesMidnight) {
                            daysOfWeek.map { if (it == 1) 7 else it - 1 }
                        } else {
                            daysOfWeek
                        },
                    ),
                )
            }
        }

        val updated = JSONArray()
        newEntries.forEach { updated.put(it) }
        for (i in 0 until existingArray.length()) {
            updated.put(existingArray.get(i))
        }
        prefs.edit().putString(storageKey, updated.toString()).commit()
        return titles
    }

    private fun parseIsoUtcMillis(iso: String): Long {
        val formats = listOf(
            "yyyy-MM-dd'T'HH:mm:ss.SSS'Z'",
            "yyyy-MM-dd'T'HH:mm:ss'Z'",
            "yyyy-MM-dd'T'HH:mm:ssXXX",
            "yyyy-MM-dd'T'HH:mm:ss.SSSXXX",
        )
        for (pattern in formats) {
            runCatching {
                val sdf = SimpleDateFormat(pattern, Locale.US)
                sdf.timeZone = TimeZone.getTimeZone("UTC")
                val date: Date? = sdf.parse(iso)
                if (date != null) return date.time
            }
        }
        return System.currentTimeMillis() + 60_000L
    }

    private fun postJson(urlString: String, body: JSONObject): JSONObject {
        val connection = (URL(urlString).openConnection() as HttpURLConnection).apply {
            requestMethod = "POST"
            connectTimeout = 15_000
            readTimeout = 30_000
            doOutput = true
            setRequestProperty("Content-Type", "application/json")
        }
        connection.outputStream.use { it.write(body.toString().toByteArray(Charsets.UTF_8)) }
        val code = connection.responseCode
        val stream = if (code >= 400) connection.errorStream else connection.inputStream
        val text = stream.bufferedReader(Charsets.UTF_8).use { it.readText() }
        connection.disconnect()
        if (code >= 400) throw IllegalStateException("HTTP $code: $text")
        return JSONObject(text)
    }
}
