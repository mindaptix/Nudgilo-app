package com.nudgilo.nudgilo

import android.Manifest
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import android.util.Log
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private lateinit var alarms: ReminderAlarms
    private var alarmChannel: MethodChannel? = null
    private var notificationPermissionRequested = false

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        alarms = ReminderAlarms(this)
        alarms.restoreFuture()
        alarmChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "nudgilo/alarms")
            .apply { setMethodCallHandler(::handleAlarmMethod) }
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        alarmChannel?.setMethodCallHandler(null)
        alarmChannel = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    private fun handleAlarmMethod(call: MethodCall, result: MethodChannel.Result) {
        if (call.method == "openAlertSoundSettings") {
            try {
                alarms.openAlertSoundSettings()
                result.success(null)
            } catch (error: RuntimeException) {
                result.error("sound_settings_unavailable", "Could not open sound settings.", null)
            }
            return
        }
        if (call.method != "schedule" && call.method != "cancel") {
            result.notImplemented()
            return
        }
        val id = call.argument<String>("id")?.takeIf { it.isNotBlank() && it.length <= 128 }
        if (id == null) {
            result.error("invalid_alarm", "A valid reminder ID is required.", null)
            return
        }
        try {
            if (call.method == "cancel") {
                alarms.cancel(id)
                result.success(null)
                return
            }

            val atMillis = call.argument<Number>("atMillis")?.toLong()
            val title = call.argument<String>("title")?.trim()?.takeIf { it.isNotEmpty() && it.length <= 160 }
            val spokenText = call.argument<String>("spokenText")?.trim()
                ?.takeIf { it.isNotEmpty() && it.length <= 4000 }
            val voice = call.argument<Boolean>("voice") ?: true
            if (atMillis == null || atMillis <= System.currentTimeMillis() || title == null || spokenText == null) {
                result.error("invalid_alarm", "Choose a future time and include reminder text.", null)
                return
            }

            val scheduledExactly = alarms.schedule(
                ScheduledReminder(id, atMillis, title, spokenText, voice),
            )
            if (call.argument<Boolean>("requestPermissions") == true) {
                runCatching(::requestAlarmPermissions)
                    .onFailure { Log.w("NudgiloAlarm", "Could not request alarm permissions", it) }
            }
            result.success(scheduledExactly)
        } catch (error: Exception) {
            Log.w("NudgiloAlarm", "Could not update the alarm", error)
            result.error("alarm_unavailable", "Could not update the Android alarm.", null)
        }
    }

    private fun requestAlarmPermissions() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S && !alarms.canScheduleExactly()) {
            val settings = Intent(
                Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM,
                Uri.parse("package:$packageName"),
            )
            try {
                @Suppress("DEPRECATION")
                startActivityForResult(settings, EXACT_ALARM_REQUEST)
                return
            } catch (error: RuntimeException) {
                Log.w("NudgiloAlarm", "Could not open Alarms & reminders settings", error)
            }
        }
        requestNotificationPermission()
    }

    @Deprecated("Uses the activity result for platform settings")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        @Suppress("DEPRECATION")
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == EXACT_ALARM_REQUEST) {
            alarms.restoreFuture()
            requestNotificationPermission()
        }
    }

    private fun requestNotificationPermission() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
            !alarms.notificationsEnabled() && !notificationPermissionRequested
        ) {
            notificationPermissionRequested = true
            requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), NOTIFICATION_REQUEST)
        }
    }

    companion object {
        private const val EXACT_ALARM_REQUEST = 2310
        private const val NOTIFICATION_REQUEST = 2311
    }
}
