package com.nudgilo.nudgilo

import android.Manifest
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import android.util.Log
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private lateinit var alarms: ReminderAlarms
    private var alarmChannel: MethodChannel? = null
    private var voiceWakeChannel: MethodChannel? = null
    private var adsChannel: MethodChannel? = null
    private var voiceReminderReceiver: BroadcastReceiver? = null
    private var notificationPermissionRequested = false
    private var pendingPermissionResult: MethodChannel.Result? = null
    private var pendingPermissionKey: String? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        alarms = ReminderAlarms(this)
        alarms.restoreFuture()
        alarmChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "nudgilo/alarms")
            .apply { setMethodCallHandler(::handleAlarmMethod) }
        voiceWakeChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "nudgilo/voice_wake")
            .apply { setMethodCallHandler(::handleVoiceWakeMethod) }
        val ads = InterstitialAds(this)
        adsChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "nudgilo/ads").apply {
            setMethodCallHandler { call, result ->
                when (call.method) {
                    "prepare" -> {
                        ads.prepare(testAds = call.argument<Boolean>("testAds") ?: true)
                        result.success(null)
                    }
                    "showInterstitial" -> result.success(ads.show())
                    else -> result.notImplemented()
                }
            }
        }
        val receiver = object : BroadcastReceiver() {
            override fun onReceive(context: Context?, intent: Intent?) {
                when (intent?.action) {
                    VoiceWakeService.ACTION_REMINDER_CREATED -> {
                        voiceWakeChannel?.invokeMethod("onVoiceReminderCreated", null)
                    }
                    VoiceWakeService.ACTION_DEBUG_LOG -> {
                        val msg = intent.getStringExtra(VoiceWakeService.EXTRA_DEBUG_MESSAGE)
                        if (!msg.isNullOrEmpty()) {
                            voiceWakeChannel?.invokeMethod("onVoiceWakeDebug", msg)
                        }
                    }
                }
            }
        }
        voiceReminderReceiver = receiver
        val filter = IntentFilter().apply {
            addAction(VoiceWakeService.ACTION_REMINDER_CREATED)
            addAction(VoiceWakeService.ACTION_DEBUG_LOG)
        }
        ContextCompat.registerReceiver(
            this,
            receiver,
            filter,
            ContextCompat.RECEIVER_NOT_EXPORTED,
        )
        if (VoiceWakeService.isEnabled(this) && VoiceWakeService.hasMicPermission(this)) {
            runCatching { VoiceWakeService.start(this) }
        }
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        voiceReminderReceiver?.let { runCatching { unregisterReceiver(it) } }
        voiceReminderReceiver = null
        alarmChannel?.setMethodCallHandler(null)
        alarmChannel = null
        voiceWakeChannel?.setMethodCallHandler(null)
        voiceWakeChannel = null
        adsChannel?.setMethodCallHandler(null)
        adsChannel = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    private fun handleVoiceWakeMethod(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "start" -> {
                if (!VoiceWakeService.hasMicPermission(this)) {
                    result.success(false)
                    return
                }
                runCatching { VoiceWakeService.start(this) }
                    .onSuccess { result.success(true) }
                    .onFailure { result.error("voice_wake_unavailable", it.message, null) }
            }
            "stop" -> {
                VoiceWakeService.stop(this)
                result.success(true)
            }
            "pause" -> {
                VoiceWakeService.pause(this)
                result.success(true)
            }
            "resume" -> {
                VoiceWakeService.resume(this)
                result.success(true)
            }
            "isRunning" -> result.success(VoiceWakeService.isRunning)
            else -> result.notImplemented()
        }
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
        if (call.method == "getPermissions") {
            result.success(currentPermissionsMap())
            return
        }
        if (call.method == "openAppSettings") {
            try {
                val permission = call.argument<String>("permission")
                val intent = when {
                    permission == "notifications" && Build.VERSION.SDK_INT >= Build.VERSION_CODES.O ->
                        Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                            .putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
                    permission == "exactAlarms" && Build.VERSION.SDK_INT >= Build.VERSION_CODES.S ->
                        Intent(Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM, Uri.parse("package:$packageName"))
                    else -> Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$packageName"))
                }
                startActivity(intent)
                result.success(null)
            } catch (error: RuntimeException) {
                result.error("permission_settings_unavailable", "Could not open permission settings.", null)
            }
            return
        }
        if (call.method == "requestPermission") {
            val permission = call.argument<String>("permission")
            if (permission == null) {
                result.error("invalid_permission", "Permission key is required.", null)
                return
            }
            handleRequestSinglePermission(permission, result)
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
            val schedule = call.argument<String>("schedule") ?: "once"
            val nudgeHour = call.argument<Number>("nudgeHour")?.toInt() ?: -1
            val nudgeMinute = call.argument<Number>("nudgeMinute")?.toInt() ?: -1
            if (atMillis == null || atMillis <= System.currentTimeMillis() || title == null || spokenText == null) {
                result.error("invalid_alarm", "Choose a future time and include reminder text.", null)
                return
            }

            val scheduledExactly = alarms.schedule(
                ScheduledReminder(
                    id = id,
                    atMillis = atMillis,
                    title = title,
                    spokenText = spokenText,
                    voice = voice,
                    schedule = schedule,
                    nudgeHour = nudgeHour,
                    nudgeMinute = nudgeMinute,
                    daysOfWeek = call.argument<List<Number>>("daysOfWeek").orEmpty().map { it.toInt() },
                ),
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

    private fun currentPermissionsMap(): Map<String, Boolean> {
        val micGranted = checkSelfPermission(Manifest.permission.RECORD_AUDIO) ==
            PackageManager.PERMISSION_GRANTED
        val locationGranted =
            checkSelfPermission(Manifest.permission.ACCESS_FINE_LOCATION) ==
                PackageManager.PERMISSION_GRANTED ||
                checkSelfPermission(Manifest.permission.ACCESS_COARSE_LOCATION) ==
                PackageManager.PERMISSION_GRANTED
        val backgroundVoiceEnabled = micGranted && VoiceWakeService.isEnabled(this)
        return mapOf(
            "notifications" to alarms.notificationsEnabled(),
            "exactAlarms" to alarms.canScheduleExactly(),
            "microphone" to micGranted,
            "backgroundVoice" to backgroundVoiceEnabled,
            "location" to locationGranted,
        )
    }

    private fun openAppDetailsSettings() {
        val intent = Intent(
            Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
            Uri.parse("package:$packageName"),
        )
        runCatching { startActivity(intent) }
    }

    private fun handleRequestSinglePermission(
        key: String,
        result: MethodChannel.Result,
    ) {
        val current = currentPermissionsMap()[key] ?: false
        if (current) {
            result.success(true)
            return
        }
        if (pendingPermissionResult != null) {
            result.success(false)
            return
        }
        when (key) {
            "notifications" -> {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                    pendingPermissionResult = result
                    pendingPermissionKey = key
                    requestPermissions(
                        arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                        SINGLE_PERMISSION_REQUEST,
                    )
                } else {
                    openAppDetailsSettings()
                    result.success(alarms.notificationsEnabled())
                }
            }
            "exactAlarms" -> {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                    val settings = Intent(
                        Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM,
                        Uri.parse("package:$packageName"),
                    )
                    try {
                        pendingPermissionResult = result
                        pendingPermissionKey = key
                        @Suppress("DEPRECATION")
                        startActivityForResult(settings, SINGLE_EXACT_ALARM_REQUEST)
                    } catch (error: RuntimeException) {
                        pendingPermissionResult = null
                        pendingPermissionKey = null
                        result.success(alarms.canScheduleExactly())
                    }
                } else {
                    result.success(true)
                }
            }
            "microphone" -> {
                pendingPermissionResult = result
                pendingPermissionKey = key
                requestPermissions(
                    arrayOf(Manifest.permission.RECORD_AUDIO),
                    SINGLE_PERMISSION_REQUEST,
                )
            }
            "backgroundVoice" -> {
                val needed = mutableListOf<String>()
                if (!VoiceWakeService.hasMicPermission(this)) {
                    needed.add(Manifest.permission.RECORD_AUDIO)
                }
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU && !alarms.notificationsEnabled()) {
                    needed.add(Manifest.permission.POST_NOTIFICATIONS)
                }
                if (needed.isEmpty()) {
                    runCatching { VoiceWakeService.start(this) }
                    result.success(VoiceWakeService.isEnabled(this))
                } else {
                    pendingPermissionResult = result
                    pendingPermissionKey = key
                    requestPermissions(needed.toTypedArray(), SINGLE_PERMISSION_REQUEST)
                }
            }
            "location" -> {
                pendingPermissionResult = result
                pendingPermissionKey = key
                requestPermissions(
                    arrayOf(
                        Manifest.permission.ACCESS_FINE_LOCATION,
                        Manifest.permission.ACCESS_COARSE_LOCATION,
                    ),
                    SINGLE_PERMISSION_REQUEST,
                )
            }
            else -> result.success(false)
        }
    }

    @Deprecated("Uses the activity result for platform settings")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        @Suppress("DEPRECATION")
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == EXACT_ALARM_REQUEST) {
            alarms.restoreFuture()
            requestNotificationPermission()
        } else if (requestCode == SINGLE_EXACT_ALARM_REQUEST) {
            alarms.restoreFuture()
            val res = pendingPermissionResult
            pendingPermissionResult = null
            pendingPermissionKey = null
            res?.success(alarms.canScheduleExactly())
        }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == SINGLE_PERMISSION_REQUEST) {
            val res = pendingPermissionResult
            val key = pendingPermissionKey
            pendingPermissionResult = null
            pendingPermissionKey = null
            if (key == "backgroundVoice" && VoiceWakeService.hasMicPermission(this)) {
                runCatching { VoiceWakeService.start(this) }
            }
            val granted = if (key != null) currentPermissionsMap()[key] ?: false else false
            if (!granted && permissions.isNotEmpty() && !shouldShowRequestPermissionRationale(permissions[0])) {
                if (key == "notifications" && Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    val intent = Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                        .putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
                    runCatching { startActivity(intent) }
                } else {
                    openAppDetailsSettings()
                }
            }
            res?.success(granted)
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
        private const val SINGLE_PERMISSION_REQUEST = 2312
        private const val SINGLE_EXACT_ALARM_REQUEST = 2313
    }
}
