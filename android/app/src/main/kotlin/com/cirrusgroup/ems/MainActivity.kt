package com.cirrusgroup.ems

import android.Manifest
import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Environment
import android.provider.MediaStore
import android.provider.Settings
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileOutputStream
import java.util.Calendar

class MainActivity : FlutterFragmentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableHighRefreshRate()
    }

    override fun onResume() {
        super.onResume()
        enableHighRefreshRate()
    }

    private fun enableHighRefreshRate() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return
        try {
            val activeDisplay = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                display
            } else {
                @Suppress("DEPRECATION")
                windowManager.defaultDisplay
            } ?: return
            val currentMode = activeDisplay.mode
            val bestMode = activeDisplay.supportedModes
                .filter {
                    it.physicalWidth == currentMode.physicalWidth &&
                        it.physicalHeight == currentMode.physicalHeight
                }
                .maxByOrNull { it.refreshRate } ?: return
            if (bestMode.refreshRate > 60f || bestMode.modeId != currentMode.modeId) {
                val params = window.attributes
                params.preferredDisplayModeId = bestMode.modeId
                params.preferredRefreshRate = bestMode.refreshRate
                window.attributes = params
            }
        } catch (_: Throwable) {
            // Safe no-op on devices/ROMs restricting display mode switching.
        }
    }
    private val CHANNEL = "com.cirrusgroup.ems/downloader"
    private val TIMER_CHANNEL = "com.cirrusgroup.ems/work_timer"
    private val TIMER_CHANNEL_ID = "cirrus_work_timer"
    private val TIMER_NOTIFICATION_ID = 4101
    private val REQ_POST_NOTIFICATIONS = 4102

    private var pendingTimer: Triple<String, String, Long>? = null
    private var pendingJobAlert: Triple<String, String, Boolean>? = null
    private var pendingReturnedAlert: Triple<String, String, Boolean>? = null
    private var askedNotificationPermissionThisSession = false

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.cirrusgroup.ems/app_lifecycle")
            .setMethodCallHandler { call, result ->
                if (call.method == "exitApp") {
                    finishAndRemoveTask()
                    result.success(null)
                } else {
                    result.notImplemented()
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            if (call.method == "saveToDownloads") {
                val bytes = call.argument<ByteArray>("bytes")
                val filename = call.argument<String>("filename")
                if (bytes == null || filename == null) {
                    result.error("INVALID_ARGS", "bytes or filename is null", null)
                    return@setMethodCallHandler
                }
                try {
                    val savedPath = saveFileToDownloads(filename, bytes)
                    result.success(savedPath)
                } catch (e: Exception) {
                    result.error("SAVE_FAILED", e.message, null)
                }
            } else {
                result.notImplemented()
            }
        }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, TIMER_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "showWorkTimer" -> {
                    val title = call.argument<String>("title") ?: "ON SITE"
                    val body = call.argument<String>("body") ?: ""
                    val startMillis = call.argument<Number>("startEpochMillis")?.toLong()
                        ?: System.currentTimeMillis()
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
                        checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED
                    ) {
                        pendingTimer = Triple(title, body, startMillis)
                        requestPermissions(
                            arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                            REQ_POST_NOTIFICATIONS
                        )
                        result.success(false)
                        return@setMethodCallHandler
                    }
                    postWorkTimerNotification(title, body, startMillis)
                    result.success(true)
                }
                "cancelWorkTimer" -> {
                    pendingTimer = null
                    val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
                    nm.cancel(TIMER_NOTIFICATION_ID)
                    result.success(true)
                }
                "showNewJobAlert" -> {
                    val title = call.argument<String>("title") ?: "New Job Code"
                    val body = call.argument<String>("body") ?: ""
                    val vibrate = call.argument<Boolean>("vibrate") ?: true
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
                        checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED
                    ) {
                        pendingJobAlert = Triple(title, body, vibrate)
                        requestPermissions(
                            arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                            REQ_POST_NOTIFICATIONS
                        )
                        result.success(false)
                        return@setMethodCallHandler
                    }
                    NewJobPollReceiver.postNewJobNotification(this, title, body, vibrate)
                    result.success(true)
                }
                "showReturnedReportAlert" -> {
                    val title = call.argument<String>("title") ?: "Report Returned"
                    val body = call.argument<String>("body") ?: ""
                    val vibrate = call.argument<Boolean>("vibrate") ?: true
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
                        checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED
                    ) {
                        pendingReturnedAlert = Triple(title, body, vibrate)
                        requestPermissions(
                            arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                            REQ_POST_NOTIFICATIONS
                        )
                        result.success(false)
                        return@setMethodCallHandler
                    }
                    NewJobPollReceiver.postReturnedReportNotification(this, title, body, vibrate)
                    result.success(true)
                }
                "syncReturnedReportMarkers" -> {
                    val markers = call.argument<List<String>>("markers") ?: emptyList()
                    NewJobPollReceiver.updateKnownRevisions(this, markers)
                    result.success(true)
                }
                "syncNewJobMonitor" -> {
                    val enabled = call.argument<Boolean>("enabled") ?: false
                    if (!enabled) {
                        NewJobPollReceiver.cancel(this)
                        result.success(true)
                        return@setMethodCallHandler
                    }
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
                        checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED &&
                        !askedNotificationPermissionThisSession
                    ) {
                        askedNotificationPermissionThisSession = true
                        requestPermissions(
                            arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                            REQ_POST_NOTIFICATIONS
                        )
                    }
                    val baseUrl = call.argument<String>("baseUrl") ?: ""
                    val userId = call.argument<String>("userId") ?: ""
                    val authToken = call.argument<String>("authToken") ?: ""
                    val knownJobIds = call.argument<List<String>>("knownJobIds") ?: emptyList()
                    val knownRevisionMarkers = call.argument<List<String>>("knownRevisionMarkers")
                    val lang = call.argument<String>("lang") ?: "en"
                    val vibrate = call.argument<Boolean>("vibrate") ?: true
                    NewJobPollReceiver.configure(
                        this,
                        baseUrl,
                        userId,
                        authToken,
                        knownJobIds,
                        lang,
                        vibrate,
                        knownRevisionMarkers
                    )
                    result.success(true)
                }
                "cancelNewJobMonitor" -> {
                    NewJobPollReceiver.cancel(this)
                    result.success(true)
                }
                "scheduleShiftReminders" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
                        checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED
                    ) {
                        requestPermissions(
                            arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                            REQ_POST_NOTIFICATIONS
                        )
                    }
                    scheduleDailyShiftReminders()
                    result.success(true)
                }
                "cancelShiftReminders" -> {
                    cancelDailyShiftReminders()
                    result.success(true)
                }
                "schedulePendingReportReminder" -> {
                    val sessionId = call.argument<String>("sessionId") ?: ""
                    val jobCode = call.argument<String>("jobCode") ?: ""
                    val title = call.argument<String>("title") ?: "Pending Work Report"
                    val body = call.argument<String>("body") ?: ""
                    val baseMillis = call.argument<Number>("baseEpochMillis")?.toLong()
                        ?: System.currentTimeMillis()
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
                        checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED
                    ) {
                        requestPermissions(
                            arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                            REQ_POST_NOTIFICATIONS
                        )
                    }
                    if (sessionId.isNotEmpty()) {
                        ReportReminderReceiver.scheduleForSession(
                            this,
                            sessionId,
                            jobCode,
                            title,
                            body,
                            baseMillis
                        )
                    }
                    result.success(true)
                }
                "cancelPendingReportReminder" -> {
                    ReportReminderReceiver.cancel(this)
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.cirrusgroup.ems/app_update")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getSupportedAbis" -> {
                        result.success(Build.SUPPORTED_ABIS.toList())
                    }
                    "canRequestPackageInstalls" -> {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                            result.success(packageManager.canRequestPackageInstalls())
                        } else {
                            result.success(true)
                        }
                    }
                    "openInstallPermissionSettings" -> {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                            try {
                                val intent = Intent(
                                    Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                                    Uri.parse("package:$packageName")
                                ).apply {
                                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                                }
                                startActivity(intent)
                                result.success(true)
                            } catch (t: Throwable) {
                                result.error(
                                    "SETTINGS_ERROR",
                                    t.message ?: "Failed to open install settings",
                                    null
                                )
                            }
                        } else {
                            result.success(true)
                        }
                    }
                    "installApk" -> {
                        val path = call.argument<String>("path")
                        if (path.isNullOrBlank()) {
                            result.error("INVALID_PATH", "APK path is empty", null)
                            return@setMethodCallHandler
                        }
                        try {
                            val file = File(path)
                            val uri = FileProvider.getUriForFile(
                                this,
                                "$packageName.fileprovider",
                                file
                            )
                            val intent = Intent(Intent.ACTION_VIEW).apply {
                                setDataAndType(uri, "application/vnd.android.package-archive")
                                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            }
                            startActivity(intent)
                            result.success(true)
                        } catch (t: Throwable) {
                            result.error("INSTALL_ERROR", t.message ?: "Failed to launch installer", null)
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == REQ_POST_NOTIFICATIONS &&
            grantResults.isNotEmpty() &&
            grantResults[0] == PackageManager.PERMISSION_GRANTED
        ) {
            val pending = pendingTimer
            pendingTimer = null
            if (pending != null) {
                postWorkTimerNotification(pending.first, pending.second, pending.third)
            }
            val pendingAlert = pendingJobAlert
            pendingJobAlert = null
            if (pendingAlert != null) {
                NewJobPollReceiver.postNewJobNotification(
                    this,
                    pendingAlert.first,
                    pendingAlert.second,
                    pendingAlert.third
                )
            }
            val pendingReturned = pendingReturnedAlert
            pendingReturnedAlert = null
            if (pendingReturned != null) {
                NewJobPollReceiver.postReturnedReportNotification(
                    this,
                    pendingReturned.first,
                    pendingReturned.second,
                    pendingReturned.third
                )
            }
        }
    }

    private fun postWorkTimerNotification(title: String, body: String, startEpochMillis: Long) {
        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                TIMER_CHANNEL_ID,
                "Active Job Timer",
                NotificationManager.IMPORTANCE_LOW
            ).apply {
                description = "Shows live elapsed time while working on a job"
                setShowBadge(false)
            }
            nm.createNotificationChannel(channel)
        }

        val launchIntent = Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val piFlags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        } else {
            PendingIntent.FLAG_UPDATE_CURRENT
        }
        val contentIntent = PendingIntent.getActivity(this, 0, launchIntent, piFlags)

        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, TIMER_CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this)
        }

        builder
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle(title)
            .setContentText(body)
            .setWhen(startEpochMillis)
            .setShowWhen(true)
            .setUsesChronometer(true)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setCategory(Notification.CATEGORY_PROGRESS)
            .setContentIntent(contentIntent)

        nm.notify(TIMER_NOTIFICATION_ID, builder.build())
    }

    private fun saveFileToDownloads(filename: String, bytes: ByteArray): String {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            val values = ContentValues().apply {
                put(MediaStore.Downloads.DISPLAY_NAME, filename)
                put(MediaStore.Downloads.MIME_TYPE, "application/pdf")
                put(MediaStore.Downloads.RELATIVE_PATH, Environment.DIRECTORY_DOWNLOADS)
            }
            val uri = contentResolver.insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, values)
                ?: throw IllegalStateException("Could not create MediaStore entry")
            contentResolver.openOutputStream(uri)?.use { stream ->
                stream.write(bytes)
            } ?: throw IllegalStateException("Could not open output stream")
            "Downloads/$filename"
        } else {
            val dir = Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_DOWNLOADS)
            if (!dir.exists()) dir.mkdirs()
            val file = File(dir, filename)
            FileOutputStream(file).use { stream ->
                stream.write(bytes)
            }
            file.absolutePath
        }
    }

    private fun scheduleDailyShiftReminders() {
        val am = getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val slots = listOf(
            Triple(4201, 7 to 55, "Morning Check-In (07:55)"),
            Triple(4202, 12 to 0, "Lunch Break Scan (12:00)"),
            Triple(4203, 13 to 0, "Afternoon Check-In (13:00)"),
            Triple(4204, 17 to 0, "Evening Check-Out (17:00)")
        )
        val now = Calendar.getInstance()
        for ((reqCode, hm, label) in slots) {
            val cal = Calendar.getInstance().apply {
                set(Calendar.HOUR_OF_DAY, hm.first)
                set(Calendar.MINUTE, hm.second)
                set(Calendar.SECOND, 0)
                set(Calendar.MILLISECOND, 0)
                if (before(now)) add(Calendar.DAY_OF_YEAR, 1)
            }
            val intent = Intent(this, ShiftReminderReceiver::class.java).apply {
                putExtra("id", reqCode)
                putExtra("title", "Cirrus EMS Reminder")
                putExtra("body", label)
            }
            val pi = PendingIntent.getBroadcast(
                this,
                reqCode,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            am.setInexactRepeating(
                AlarmManager.RTC_WAKEUP,
                cal.timeInMillis,
                AlarmManager.INTERVAL_DAY,
                pi
            )
        }
    }

    private fun cancelDailyShiftReminders() {
        val am = getSystemService(Context.ALARM_SERVICE) as AlarmManager
        for (reqCode in 4201..4204) {
            val intent = Intent(this, ShiftReminderReceiver::class.java)
            val pi = PendingIntent.getBroadcast(
                this,
                reqCode,
                intent,
                PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE
            )
            if (pi != null) {
                am.cancel(pi)
                pi.cancel()
            }
        }
    }
}
