package com.cirrusgroup.ems

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build

/**
 * Schedules and posts heads-up Android notifications when a Technician forgets
 * to submit a pending work report:
 * - First 2 hours: 3 reminders at +40m, +80m, +120m after checkout.
 * - After 2 hours: 1 reminder every 30 minutes (+150m, +180m, ...) up to 24h.
 */
class ReportReminderReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) = synchronized(lock) {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val activeSessionId = prefs.getString(KEY_SESSION_ID, null)
        if (intent.action == Intent.ACTION_BOOT_COMPLETED) {
            if (!activeSessionId.isNullOrEmpty()) {
                scheduleNext(context, activeSessionId, prefs.getLong(KEY_BASE_EPOCH_MILLIS, 0L))
            }
            return
        }
        val intentSessionId = intent.getStringExtra(EXTRA_SESSION_ID)
        if (activeSessionId.isNullOrEmpty() || activeSessionId != intentSessionId) {
            return
        }

        val step = intent.getIntExtra(EXTRA_STEP, 1)
        val title = prefs.getString(KEY_TITLE, "Pending Work Report") ?: "Pending Work Report"
        val baseBody = prefs.getString(KEY_BODY, "Please submit your work report.") ?: "Please submit your work report."
        val baseEpochMillis = prefs.getLong(KEY_BASE_EPOCH_MILLIS, System.currentTimeMillis())

        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
            nm.getNotificationChannel(CHANNEL_ID) == null
        ) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                "Pending Report Reminders",
                NotificationManager.IMPORTANCE_HIGH
            ).apply {
                description = "Heads-up reminders when a technician work report is overdue"
                enableVibration(true)
                vibrationPattern = longArrayOf(0, 260, 120, 260)
                setShowBadge(true)
            }
            nm.createNotificationChannel(channel)
        }

        val launchIntent = context.packageManager
            .getLaunchIntentForPackage(context.packageName)
            ?.apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
            }
        val contentIntent = launchIntent?.let {
            PendingIntent.getActivity(
                context,
                REQUEST_CODE,
                it,
                piFlags()
            )
        }

        val fullBody = "$baseBody (#$step)"
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(context, CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(context)
        }
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle(title)
            .setContentText(fullBody)
            .setStyle(Notification.BigTextStyle().bigText(fullBody))
            .setAutoCancel(true)
            .setCategory(Notification.CATEGORY_REMINDER)

        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) {
            @Suppress("DEPRECATION")
            builder.setPriority(Notification.PRIORITY_HIGH)
            @Suppress("DEPRECATION")
            builder.setDefaults(Notification.DEFAULT_ALL)
        }
        if (contentIntent != null) {
            builder.setContentIntent(contentIntent)
        }

        try {
            nm.notify(NOTIFICATION_ID, builder.build())
        } catch (_: SecurityException) {
            // Keep scheduling so a later notification permission grant takes effect.
        }
        scheduleNext(context, activeSessionId, baseEpochMillis)
    }

    companion object {
        private val lock = Any()
        const val PREFS_NAME = "cirrus_report_reminder"
        const val CHANNEL_ID = "cirrus_report_reminders"
        const val NOTIFICATION_ID = 4301
        const val REQUEST_CODE = 4301
        const val MAX_OFFSET_MINUTES = 1440

        private const val KEY_SESSION_ID = "session_id"
        private const val KEY_JOB_CODE = "job_code"
        private const val KEY_TITLE = "title"
        private const val KEY_BODY = "body"
        private const val KEY_BASE_EPOCH_MILLIS = "base_epoch_millis"

        private const val EXTRA_SESSION_ID = "session_id"
        private const val EXTRA_STEP = "step"

        fun offsetMinutesForStep(step: Int): Int {
            return when {
                step <= 1 -> 40
                step == 2 -> 80
                step == 3 -> 120
                else -> 120 + (step - 3) * 30
            }
        }

        fun scheduleForSession(
            context: Context,
            sessionId: String,
            jobCode: String,
            title: String,
            body: String,
            baseEpochMillis: Long
        ) = synchronized(lock) {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            prefs.edit()
                .putString(KEY_SESSION_ID, sessionId)
                .putString(KEY_JOB_CODE, jobCode)
                .putString(KEY_TITLE, title)
                .putString(KEY_BODY, body)
                .putLong(KEY_BASE_EPOCH_MILLIS, baseEpochMillis)
                .apply()

            scheduleNext(context, sessionId, baseEpochMillis)
        }

        private fun scheduleNext(context: Context, sessionId: String, baseEpochMillis: Long) {
            val now = System.currentTimeMillis()
            var step = 1
            while (offsetMinutesForStep(step) <= MAX_OFFSET_MINUTES) {
                val triggerAt = baseEpochMillis + offsetMinutesForStep(step) * 60_000L
                if (triggerAt > now) {
                    scheduleStep(context, sessionId, step, triggerAt)
                    return
                }
                step++
            }
        }

        fun cancel(context: Context) = synchronized(lock) {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            prefs.edit().clear().apply()

            val am = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            val intent = Intent(context, ReportReminderReceiver::class.java)
            val pi = PendingIntent.getBroadcast(
                context,
                REQUEST_CODE,
                intent,
                piFlags()
            )
            am.cancel(pi)
            pi.cancel()

            val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            nm.cancel(NOTIFICATION_ID)
        }

        private fun scheduleStep(
            context: Context,
            sessionId: String,
            step: Int,
            triggerAtMillis: Long
        ) {
            val am = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            val intent = Intent(context, ReportReminderReceiver::class.java).apply {
                putExtra(EXTRA_SESSION_ID, sessionId)
                putExtra(EXTRA_STEP, step)
            }
            val pi = PendingIntent.getBroadcast(
                context,
                REQUEST_CODE,
                intent,
                piFlags()
            )
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAtMillis, pi)
            } else {
                am.set(AlarmManager.RTC_WAKEUP, triggerAtMillis, pi)
            }
        }

        private fun piFlags(): Int {
            return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            } else {
                PendingIntent.FLAG_UPDATE_CURRENT
            }
        }
    }
}
