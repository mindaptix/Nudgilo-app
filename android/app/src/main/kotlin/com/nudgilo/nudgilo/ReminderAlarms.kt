package com.nudgilo.nudgilo

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.media.AudioAttributes
import android.media.RingtoneManager
import android.net.Uri
import android.os.Build
import android.util.AtomicFile
import android.util.Log
import org.json.JSONObject
import java.io.File
import java.security.MessageDigest
import java.util.UUID

internal const val PLAY_ALARM = "com.nudgilo.nudgilo.PLAY_ALARM"
internal const val STOP_ALARM = "com.nudgilo.nudgilo.STOP_ALARM"
private const val ALERT_CHANNEL = "reminder_alerts"
private const val PLAYBACK_CHANNEL = "spoken_reminders"
private const val ALERT_NOTIFICATION = 20
internal const val PLAYBACK_NOTIFICATION = 21

internal data class ScheduledReminder(
    val id: String,
    val atMillis: Long,
    val title: String,
    val spokenText: String,
    val voice: Boolean,
    val audioName: String? = null,
) {
    fun encode() = JSONObject()
        .put("id", id)
        .put("atMillis", atMillis)
        .put("title", title)
        .put("spokenText", spokenText)
        .put("voice", voice)
        .put("audioName", audioName)
        .toString()

    companion object {
        fun decode(value: String): ScheduledReminder? = runCatching {
            val data = JSONObject(value)
            ScheduledReminder(
                data.getString("id"),
                data.getLong("atMillis"),
                data.getString("title"),
                data.getString("spokenText"),
                data.getBoolean("voice"),
                if (data.isNull("audioName")) null else data.getString("audioName"),
            )
        }.getOrNull()
    }
}

internal class ReminderAlarms(private val context: Context) {
    private val manager = context.getSystemService(AlarmManager::class.java)
    private val directory = File(context.noBackupFilesDir, "reminder-alarms")

    fun canScheduleExactly(): Boolean =
        Build.VERSION.SDK_INT < Build.VERSION_CODES.S || manager.canScheduleExactAlarms()

    fun audioFile(reminder: ScheduledReminder): File? =
        reminder.audioName?.let { File(directory, it) }

    private fun dataFile(id: String): AtomicFile {
        val key = MessageDigest.getInstance("SHA-256")
            .digest(id.toByteArray(Charsets.UTF_8))
            .joinToString("") { "%02x".format(it) }
        return AtomicFile(File(directory, "$key.json"))
    }

    fun read(id: String): ScheduledReminder? = read(dataFile(id))

    private fun read(file: AtomicFile): ScheduledReminder? =
        runCatching { ScheduledReminder.decode(file.readFully().toString(Charsets.UTF_8)) }.getOrNull()

    fun schedule(reminder: ScheduledReminder, audio: ByteArray?): Boolean {
        val prior = read(reminder.id)
        val existingAudio = prior?.let(::audioFile)?.takeIf(File::isFile)
        val saved = when {
            !reminder.voice -> reminder
            !audio.isNullOrEmptyBytes() -> reminder.copy(audioName = "${UUID.randomUUID()}.mp3")
            prior?.spokenText == reminder.spokenText && existingAudio != null ->
                reminder.copy(audioName = prior.audioName)
            else -> reminder
        }
        val nextAudio = audioFile(saved)
        val newAudio = nextAudio?.takeIf { it != existingAudio }
        try {
            if (audio != null && newAudio != null) write(AtomicFile(newAudio), audio)
            write(dataFile(saved.id), saved.encode().toByteArray())
        } catch (error: Exception) {
            newAudio?.delete()
            throw error
        }

        val exact = try {
            arm(saved)
        } catch (error: RuntimeException) {
            runCatching {
                if (prior != null) {
                    write(dataFile(prior.id), prior.encode().toByteArray())
                    arm(prior)
                } else {
                    forget(saved)
                    disarm(saved.id)
                }
            }.onFailure(error::addSuppressed)
            newAudio?.delete()
            throw error
        }
        if (existingAudio != nextAudio) existingAudio?.delete()
        return exact && (saved.voice || notificationsEnabled())
    }

    private fun arm(reminder: ScheduledReminder): Boolean {
        if (canScheduleExactly()) {
            val operation = operation(reminder.id, reminder.atMillis, exact = true)!!
            try {
                manager.setAlarmClock(
                    AlarmManager.AlarmClockInfo(reminder.atMillis, openApp()), operation,
                )
                return true
            } catch (error: SecurityException) {
                // Permission can change between the check and the system call.
                Log.i("NudgiloAlarm", "Exact alarm access changed", error)
            }
        }
        val operation = operation(reminder.id, reminder.atMillis, exact = false)!!
        manager.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, reminder.atMillis, operation)
        return false
    }

    private fun write(file: AtomicFile, bytes: ByteArray) {
        val stream = file.startWrite()
        try {
            stream.write(bytes)
            file.finishWrite(stream)
        } catch (error: Exception) {
            file.failWrite(stream)
            throw error
        }
    }

    private fun disarm(id: String) {
        operation(id, 0, exact = false, noCreate = true)?.let {
            manager.cancel(it)
            it.cancel()
        }
    }

    fun cancel(id: String) {
        disarm(id)
        read(id)?.let { reminder ->
            forget(reminder)
            audioFile(reminder)?.delete()
        }
        notificationManager().cancel(id, ALERT_NOTIFICATION)
        ReminderPlaybackService.stopReminder(id)
    }

    fun forget(reminder: ScheduledReminder) {
        dataFile(reminder.id).delete()
    }

    fun restoreFuture() {
        val now = System.currentTimeMillis()
        val retained = mutableSetOf<String>()
        directory.listFiles { file -> file.extension == "json" }.orEmpty().forEach { file ->
            val reminder = read(AtomicFile(file)) ?: return@forEach
            if (reminder.atMillis <= now) {
                // Leave queued deliveries intact when the application is opened at the due time.
                if (now - reminder.atMillis > 86_400_000L) {
                    forget(reminder)
                    audioFile(reminder)?.delete()
                } else {
                    reminder.audioName?.let(retained::add)
                }
                return@forEach
            }
            reminder.audioName?.let(retained::add)
            runCatching { arm(reminder) }
                .onFailure { Log.w("NudgiloAlarm", "Could not restore a reminder", it) }
        }
        directory.listFiles { file ->
            file.extension == "mp3" && file.name !in retained && now - file.lastModified() > 86_400_000L
        }.orEmpty().forEach { it.delete() }
    }

    private fun operation(
        id: String,
        atMillis: Long,
        exact: Boolean,
        noCreate: Boolean = false,
    ): PendingIntent? {
        val intent = Intent(context, ReminderAlarmReceiver::class.java)
            .setAction(PLAY_ALARM)
            .setData(reminderUri("alarm", id))
            .putExtra("atMillis", atMillis)
            .putExtra("exact", exact)
        val flags = PendingIntent.FLAG_IMMUTABLE or
            if (noCreate) PendingIntent.FLAG_NO_CREATE else PendingIntent.FLAG_UPDATE_CURRENT
        return PendingIntent.getBroadcast(context, 0, intent, flags)
    }

    private fun openApp(): PendingIntent = PendingIntent.getActivity(
        context,
        0,
        Intent(context, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP),
        PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
    )

    private fun notificationManager(): NotificationManager =
        context.getSystemService(NotificationManager::class.java)

    fun notificationsEnabled(): Boolean = notificationManager().areNotificationsEnabled()

    fun notify(reminder: ScheduledReminder) {
        if (!notificationsEnabled()) return
        runCatching {
            notificationManager().notify(
                reminder.id, ALERT_NOTIFICATION, notification(reminder, playing = false),
            )
        }.onFailure { Log.w("NudgiloAlarm", "Could not show alarm notification", it) }
    }

    fun notification(reminder: ScheduledReminder, playing: Boolean): Notification {
        val channel = if (playing) PLAYBACK_CHANNEL else ALERT_CHANNEL
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val settings = NotificationChannel(
                channel,
                if (playing) "Spoken alarms" else "Reminder alerts",
                if (playing) NotificationManager.IMPORTANCE_LOW else NotificationManager.IMPORTANCE_HIGH,
            )
            if (playing) settings.setSound(null, null)
            else settings.setSound(RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM), alarmAudioAttributes())
            notificationManager().createNotificationChannel(settings)
            Notification.Builder(context, channel)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(context).apply {
                if (!playing) {
                    @Suppress("DEPRECATION")
                    setPriority(Notification.PRIORITY_HIGH)
                    @Suppress("DEPRECATION")
                    setSound(RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM))
                }
            }
        }
        builder.setSmallIcon(android.R.drawable.ic_lock_idle_alarm)
            .setContentTitle(reminder.title)
            .setContentText(reminder.spokenText)
            .setStyle(Notification.BigTextStyle().bigText(reminder.spokenText))
            .setContentIntent(openApp())
            .setCategory(Notification.CATEGORY_ALARM)
            .setVisibility(Notification.VISIBILITY_PRIVATE)
            .setAutoCancel(!playing)
            .setOngoing(playing)
        if (playing) {
            val stop = Intent(context, ReminderAlarmReceiver::class.java)
                .setAction(STOP_ALARM)
                .setData(reminderUri("stop", reminder.id))
                .putExtra("atMillis", reminder.atMillis)
            builder.addAction(
                Notification.Action.Builder(
                    null,
                    "Stop",
                    PendingIntent.getBroadcast(
                        context, 0, stop, PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
                    ),
                ).build(),
            )
        }
        return builder.build()
    }
}

private fun ByteArray?.isNullOrEmptyBytes() = this == null || isEmpty()

private fun reminderUri(action: String, id: String): Uri =
    Uri.Builder().scheme("nudgilo").authority(action).appendPath(id).build()

internal fun alarmAudioAttributes(): AudioAttributes = AudioAttributes.Builder()
    .setUsage(AudioAttributes.USAGE_ALARM)
    .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
    .build()

class ReminderAlarmReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val id = intent.data?.lastPathSegment ?: return
        val atMillis = intent.getLongExtra("atMillis", 0)
        if (intent.action == STOP_ALARM) {
            ReminderPlaybackService.stopReminder(id, atMillis)
            return
        }
        if (intent.action != PLAY_ALARM) return

        val alarms = ReminderAlarms(context)
        val reminder = alarms.read(id)?.takeIf { it.atMillis == atMillis } ?: return
        if (reminder.voice && intent.getBooleanExtra("exact", false)) {
            val playback = Intent(context, ReminderPlaybackService::class.java)
                .putExtra("reminder", reminder.encode())
            try {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) context.startForegroundService(playback)
                else context.startService(playback)
                alarms.forget(reminder)
                return
            } catch (error: RuntimeException) {
                Log.w("NudgiloAlarm", "Spoken playback could not start", error)
            }
        }
        alarms.forget(reminder)
        alarms.audioFile(reminder)?.delete()
        alarms.notify(reminder)
    }
}

class RestoreReminderAlarmsReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action == Intent.ACTION_BOOT_COMPLETED ||
            intent.action == Intent.ACTION_MY_PACKAGE_REPLACED ||
            intent.action == AlarmManager.ACTION_SCHEDULE_EXACT_ALARM_PERMISSION_STATE_CHANGED
        ) {
            ReminderAlarms(context).restoreFuture()
        }
    }
}
