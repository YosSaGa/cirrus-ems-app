package com.cirrusgroup.ems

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
import android.os.Build
import org.json.JSONArray
import org.json.JSONObject
import java.net.HttpURLConnection
import java.net.URL
import java.net.URLEncoder

/**
 * Polls the EMS backend in the background via AlarmManager while the app is
 * backgrounded or closed, and posts heads-up Android notifications when new
 * selectable jobs are assigned to the logged-in Technician.
 */
class NewJobPollReceiver : BroadcastReceiver() {

    private data class JobSummary(
        val id: String,
        val jobCode: String,
        val title: String,
        val vesselName: String
    )

    override fun onReceive(context: Context, intent: Intent) {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val enabled = prefs.getBoolean(KEY_ENABLED, false)
        val token = prefs.getString(KEY_AUTH_TOKEN, null)?.trim().orEmpty()
        if (intent.action == Intent.ACTION_BOOT_COMPLETED) {
            if (enabled && token.isNotEmpty()) {
                scheduleNext(context)
            }
            return
        }
        if (!enabled || token.isEmpty()) {
            return
        }

        val pending = goAsync()
        Thread {
            try {
                val baseUrl = prefs.getString(KEY_BASE_URL, null)?.trim().orEmpty()
                val userId = prefs.getString(KEY_USER_ID, null)?.trim().orEmpty()
                val lang = prefs.getString(KEY_LANG, "en") ?: "en"
                val vibrate = prefs.getBoolean(KEY_VIBRATE, true)
                val hasBaseline = prefs.getBoolean(KEY_HAS_BASELINE, false)
                val knownIds = prefs.getStringSet(KEY_KNOWN_IDS, emptySet())?.toSet() ?: emptySet()

                if (baseUrl.isEmpty() || userId.isEmpty()) {
                    return@Thread
                }

                val fetchResult = fetchSelectableJobs(baseUrl, userId, token)
                if (fetchResult.unauthorized) {
                    prefs.edit().remove(KEY_AUTH_TOKEN).putBoolean(KEY_ENABLED, false).apply()
                    return@Thread
                }
                val fetchedJobs = fetchResult.jobs ?: return@Thread
                val fetchedIds = fetchedJobs.map { it.id }.toSet()

                if (!hasBaseline) {
                    prefs.edit()
                        .putStringSet(KEY_KNOWN_IDS, fetchedIds)
                        .putBoolean(KEY_HAS_BASELINE, true)
                        .apply()
                    return@Thread
                }

                val newJobs = fetchedJobs.filter { !knownIds.contains(it.id) }
                prefs.edit()
                    .putStringSet(KEY_KNOWN_IDS, fetchedIds)
                    .putBoolean(KEY_HAS_BASELINE, true)
                    .apply()

                if (newJobs.isNotEmpty()) {
                    val primary = newJobs.first()
                    val title = buildNotificationTitle(lang, newJobs.size, primary.jobCode)
                    val body = buildNotificationBody(lang, primary, newJobs.size)
                    postNewJobNotification(context, title, body, vibrate)
                }
            } catch (_: Throwable) {
                // Transient network / parse errors are retried on the next scheduled poll.
            } finally {
                val stillEnabled = prefs.getBoolean(KEY_ENABLED, false)
                val stillHasToken = !prefs.getString(KEY_AUTH_TOKEN, null).isNullOrEmpty()
                if (stillEnabled && stillHasToken) {
                    scheduleNext(context)
                }
                pending.finish()
            }
        }.apply {
            isDaemon = true
            start()
        }
    }

    private data class FetchResult(
        val jobs: List<JobSummary>? = null,
        val unauthorized: Boolean = false
    )

    private fun fetchSelectableJobs(baseUrl: String, userId: String, token: String): FetchResult {
        val cleanBase = baseUrl.trimEnd('/')
        val direct = httpGet("$cleanBase/technician/my-jobs", token)
        if (direct.status == 401) {
            return FetchResult(unauthorized = true)
        }
        if (direct.status in 200..299 && direct.body != null) {
            return FetchResult(jobs = parseDirectMyJobs(direct.body))
        }
        if (direct.status != 404) {
            return FetchResult()
        }

        val encodedUid = URLEncoder.encode(userId, "UTF-8")
        val assignmentsRes = httpGet("$cleanBase/work-assignments?teamMemberId=$encodedUid&limit=100", token)
        if (assignmentsRes.status == 401) {
            return FetchResult(unauthorized = true)
        }
        val ordersRes = httpGet("$cleanBase/work-orders?limit=100", token)
        if (ordersRes.status == 401) {
            return FetchResult(unauthorized = true)
        }
        if (ordersRes.status !in 200..299 || ordersRes.body == null) {
            return FetchResult()
        }

        val assignedOrderIds = mutableSetOf<String>()
        if (assignmentsRes.status in 200..299 && assignmentsRes.body != null) {
            val assignments = extractJsonArray(assignmentsRes.body)
            for (i in 0 until assignments.length()) {
                val obj = assignments.optJSONObject(i) ?: continue
                val woId = pickStr(obj, "workOrderId", "work_order_id", "jobId") ?: continue
                val empObj = obj.optJSONObject("user")
                    ?: obj.optJSONObject("employee")
                    ?: obj.optJSONObject("technician")
                    ?: obj.optJSONObject("assignee")
                val empId = pickStr(
                    obj,
                    "userId", "user_id", "teamMemberId", "team_member_id",
                    "employeeId", "employee_id", "technicianId", "technician_id"
                ) ?: empObj?.let { pickStr(it, "id") }
                if (empId == null || empId == userId) {
                    assignedOrderIds.add(woId)
                }
            }
        }

        val orders = extractJsonArray(ordersRes.body)
        val result = mutableListOf<JobSummary>()
        for (i in 0 until orders.length()) {
            val wo = orders.optJSONObject(i) ?: continue
            val id = pickStr(wo, "id") ?: continue
            val status = (pickStr(wo, "status") ?: "open").lowercase()
            if (CLOSED_STATUSES.contains(status)) continue

            val isMineFromOrder = assignedOrderIds.contains(id) || hasTechnicianId(wo, userId)
            if (!isMineFromOrder) continue

            val jobCode = pickStr(wo, "jobCode", "job_code", "workOrderNumber", "work_order_number", "code") ?: "JOB"
            val title = pickStr(wo, "title", "name", "description") ?: ""
            val vesselObj = wo.optJSONObject("vessel")
            val vesselName = pickStr(wo, "vesselName", "vessel_name")
                ?: vesselObj?.let { pickStr(it, "name", "vesselName", "title") }
                ?: ""

            result.add(JobSummary(id = id, jobCode = jobCode, title = title, vesselName = vesselName))
        }
        return FetchResult(jobs = result)
    }

    private fun parseDirectMyJobs(body: String): List<JobSummary> {
        val root = try {
            JSONObject(body)
        } catch (_: Throwable) {
            return emptyList()
        }
        val arr = root.optJSONArray("jobs") ?: return emptyList()
        val result = mutableListOf<JobSummary>()
        for (i in 0 until arr.length()) {
            val obj = arr.optJSONObject(i) ?: continue
            val id = pickStr(obj, "id") ?: continue
            val isMine = if (obj.has("isMine")) obj.optBoolean("isMine", true) else true
            if (!isMine) continue
            val status = (pickStr(obj, "status") ?: "open").lowercase()
            if (CLOSED_STATUSES.contains(status)) continue
            val reportSubmitted = obj.optBoolean("reportSubmitted", false)
            val lastCheckoutStatus = pickStr(obj, "lastCheckoutStatus")
            if (reportSubmitted && lastCheckoutStatus != "in_progress") continue

            val jobCode = pickStr(obj, "jobCode", "job_code") ?: "JOB"
            val title = pickStr(obj, "title") ?: ""
            val vesselName = pickStr(obj, "vesselName", "vessel_name") ?: ""
            result.add(JobSummary(id = id, jobCode = jobCode, title = title, vesselName = vesselName))
        }
        return result
    }

    private fun hasTechnicianId(wo: JSONObject, userId: String): Boolean {
        for (key in arrayOf("technicians", "assignedTechnicians", "assigned_technicians", "assignees")) {
            val list = wo.optJSONArray(key) ?: continue
            for (i in 0 until list.length()) {
                val item = list.opt(i)
                if (item is JSONObject) {
                    val nested = item.optJSONObject("user") ?: item.optJSONObject("employee")
                    val id = pickStr(item, "userId", "user_id", "id")
                        ?: nested?.let { pickStr(it, "id") }
                    if (id == userId) return true
                } else if (item != null && item.toString().trim() == userId) {
                    return true
                }
            }
        }
        return false
    }

    private fun extractJsonArray(body: String): JSONArray {
        val trimmed = body.trim()
        if (trimmed.startsWith("[")) {
            return try {
                JSONArray(trimmed)
            } catch (_: Throwable) {
                JSONArray()
            }
        }
        val obj = try {
            JSONObject(trimmed)
        } catch (_: Throwable) {
            return JSONArray()
        }
        for (key in arrayOf(
            "data", "items", "workOrders", "work_orders",
            "workAssignments", "work_assignments", "rows", "results"
        )) {
            val direct = obj.optJSONArray(key)
            if (direct != null) return direct
            val nested = obj.optJSONObject(key)
            if (nested != null) {
                for (nk in arrayOf("items", "data", "rows")) {
                    val inner = nested.optJSONArray(nk)
                    if (inner != null) return inner
                }
            }
        }
        return JSONArray()
    }

    private fun pickStr(obj: JSONObject, vararg keys: String): String? {
        for (k in keys) {
            if (!obj.has(k) || obj.isNull(k)) continue
            val v = obj.opt(k)?.toString()?.trim()
            if (!v.isNullOrEmpty() && v != "null") return v
        }
        return null
    }

    private data class HttpResponse(val status: Int, val body: String?)

    private fun httpGet(urlStr: String, token: String): HttpResponse {
        var conn: HttpURLConnection? = null
        return try {
            conn = (URL(urlStr).openConnection() as HttpURLConnection).apply {
                requestMethod = "GET"
                connectTimeout = 5000
                readTimeout = 6000
                setRequestProperty("Accept", "application/json")
                setRequestProperty("Authorization", "Bearer $token")
            }
            val code = conn.responseCode
            val stream = if (code in 200..299) conn.inputStream else conn.errorStream
            val body = stream?.bufferedReader()?.use { it.readText() }
            HttpResponse(code, body)
        } finally {
            conn?.disconnect()
        }
    }

    private fun buildNotificationTitle(lang: String, count: Int, primaryJobCode: String): String {
        return when (lang) {
            "th" -> if (count == 1) "มีงานใหม่เข้า: $primaryJobCode" else "มีงานใหม่เข้า $count งาน"
            "ms" -> if (count == 1) "Kerja Baharu: $primaryJobCode" else "$count Kerja Baharu"
            else -> if (count == 1) "New Job: $primaryJobCode" else "$count New Jobs Assigned"
        }
    }

    private fun buildNotificationBody(lang: String, primary: JobSummary, count: Int): String {
        val parts = mutableListOf<String>()
        if (primary.title.isNotEmpty()) parts.add(primary.title)
        if (primary.vesselName.isNotEmpty()) parts.add(primary.vesselName)
        if (count > 1) {
            val extra = count - 1
            parts.add(
                when (lang) {
                    "th" -> "และอีก $extra งาน"
                    "ms" -> "dan $extra lagi"
                    else -> "+$extra more"
                }
            )
        }
        if (parts.isEmpty()) {
            return when (lang) {
                "th" -> "แตะเพื่อเปิดดูรายละเอียดงาน ${primary.jobCode}"
                "ms" -> "Ketik untuk lihat kerja ${primary.jobCode}"
                else -> "Tap to view job ${primary.jobCode}"
            }
        }
        return parts.joinToString(" · ")
    }

    companion object {
        private val lock = Any()
        private val CLOSED_STATUSES = setOf("completed", "closed", "cancelled", "canceled")

        const val PREFS_NAME = "cirrus_new_job_monitor"
        const val CHANNEL_ID = "cirrus_new_jobs_v2"
        const val NOTIFICATION_ID = 4103
        const val REQUEST_CODE = 4401
        const val POLL_INTERVAL_MS = 120_000L

        private const val KEY_ENABLED = "enabled"
        private const val KEY_BASE_URL = "base_url"
        private const val KEY_USER_ID = "user_id"
        private const val KEY_AUTH_TOKEN = "auth_token"
        private const val KEY_KNOWN_IDS = "known_job_ids"
        private const val KEY_HAS_BASELINE = "has_baseline"
        private const val KEY_LANG = "lang"
        private const val KEY_VIBRATE = "vibrate"

        fun configure(
            context: Context,
            baseUrl: String,
            userId: String,
            authToken: String,
            knownJobIds: List<String>,
            lang: String,
            vibrate: Boolean
        ) = synchronized(lock) {
            if (baseUrl.isBlank() || userId.isBlank() || authToken.isBlank()) {
                cancel(context)
                return@synchronized
            }
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            prefs.edit()
                .putBoolean(KEY_ENABLED, true)
                .putString(KEY_BASE_URL, baseUrl.trim())
                .putString(KEY_USER_ID, userId.trim())
                .putString(KEY_AUTH_TOKEN, authToken.trim())
                .putStringSet(KEY_KNOWN_IDS, knownJobIds.filter { it.isNotBlank() }.toSet())
                .putBoolean(KEY_HAS_BASELINE, true)
                .putString(KEY_LANG, lang)
                .putBoolean(KEY_VIBRATE, vibrate)
                .apply()

            scheduleNext(context)
        }

        fun cancel(context: Context) = synchronized(lock) {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            prefs.edit().clear().apply()

            val am = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            val intent = Intent(context, NewJobPollReceiver::class.java)
            val pi = PendingIntent.getBroadcast(
                context,
                REQUEST_CODE,
                intent,
                piFlags()
            )
            am.cancel(pi)
            pi.cancel()
        }

        fun postNewJobNotification(
            context: Context,
            title: String,
            body: String,
            vibrate: Boolean
        ) {
            val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                val soundUri = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
                val audioAttrs = AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_NOTIFICATION)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                    .build()
                val channel = NotificationChannel(
                    CHANNEL_ID,
                    "New Job Assignments",
                    NotificationManager.IMPORTANCE_HIGH
                ).apply {
                    description = "Heads-up alerts when a new Job Code is assigned to you"
                    enableVibration(true)
                    vibrationPattern = longArrayOf(0, 280, 140, 280)
                    enableLights(true)
                    lockscreenVisibility = Notification.VISIBILITY_PUBLIC
                    setShowBadge(true)
                    setSound(soundUri, audioAttrs)
                }
                nm.createNotificationChannel(channel)
            }

            val launchIntent = Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or
                    Intent.FLAG_ACTIVITY_SINGLE_TOP or
                    Intent.FLAG_ACTIVITY_CLEAR_TOP
            }
            val contentIntent = PendingIntent.getActivity(context, 1, launchIntent, piFlags())

            val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                Notification.Builder(context, CHANNEL_ID)
            } else {
                @Suppress("DEPRECATION")
                Notification.Builder(context)
            }

            builder
                .setSmallIcon(R.mipmap.ic_launcher)
                .setContentTitle(title)
                .setContentText(body)
                .setStyle(Notification.BigTextStyle().bigText(body))
                .setAutoCancel(true)
                .setCategory(Notification.CATEGORY_MESSAGE)
                .setVisibility(Notification.VISIBILITY_PUBLIC)
                .setContentIntent(contentIntent)

            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) {
                @Suppress("DEPRECATION")
                builder.setPriority(Notification.PRIORITY_HIGH)
                @Suppress("DEPRECATION")
                builder.setDefaults(
                    if (vibrate) Notification.DEFAULT_ALL else Notification.DEFAULT_SOUND
                )
            }

            try {
                nm.notify(NOTIFICATION_ID, builder.build())
            } catch (_: SecurityException) {
                // Non-fatal when POST_NOTIFICATIONS permission is not granted yet.
            }
        }

        private fun scheduleNext(context: Context) {
            val am = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            val triggerAt = System.currentTimeMillis() + POLL_INTERVAL_MS
            val intent = Intent(context, NewJobPollReceiver::class.java)
            val pi = PendingIntent.getBroadcast(
                context,
                REQUEST_CODE,
                intent,
                piFlags()
            )
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAt, pi)
            } else {
                am.set(AlarmManager.RTC_WAKEUP, triggerAt, pi)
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
