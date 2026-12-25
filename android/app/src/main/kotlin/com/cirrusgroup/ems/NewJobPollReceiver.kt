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

    private data class ReturnedReportSummary(
        val marker: String,
        val jobCode: String,
        val reason: String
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

                // Also check returned work reports so technicians get heads-up
                // alerts outside the app even when the app is closed.
                val revResult = fetchReturnedReports(baseUrl, userId, token)
                if (revResult.unauthorized) {
                    prefs.edit().remove(KEY_AUTH_TOKEN).putBoolean(KEY_ENABLED, false).apply()
                    return@Thread
                }
                val fetchedRevs = revResult.reports ?: return@Thread
                val fetchedMarkers = fetchedRevs.map { it.marker }.toSet()
                val hasRevBaseline: Boolean
                val knownRevs: Set<String>
                synchronized(lock) {
                    hasRevBaseline = prefs.getBoolean(KEY_HAS_REVISION_BASELINE, false)
                    knownRevs = prefs.getStringSet(KEY_KNOWN_REVISIONS, emptySet())?.toSet() ?: emptySet()
                    prefs.edit()
                        .putStringSet(KEY_KNOWN_REVISIONS, fetchedMarkers)
                        .putBoolean(KEY_HAS_REVISION_BASELINE, true)
                        .apply()
                }
                if (hasRevBaseline) {
                    val newRevs = fetchedRevs.filter { !knownRevs.contains(it.marker) }
                    if (newRevs.isNotEmpty()) {
                        val primary = newRevs.first()
                        val title = buildReturnedReportTitle(lang, newRevs.size, primary.jobCode)
                        val body = buildReturnedReportBody(lang, primary, newRevs.size)
                        postReturnedReportNotification(context, title, body, vibrate)
                    }
                }

                // Background 05:00 AM (Bangkok UTC+7) overnight auto check-out:
                // closes forgotten active sessions even when the app is closed.
                checkAndAutoCloseOvernightSessions(context, baseUrl, userId, token, lang, vibrate)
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

    private data class ReturnedFetchResult(
        val reports: List<ReturnedReportSummary>? = null,
        val unauthorized: Boolean = false
    )

    private fun fetchReturnedReports(baseUrl: String, userId: String, token: String): ReturnedFetchResult {
        val cleanBase = baseUrl.trimEnd('/')
        val res = httpGet("$cleanBase/technician-reports", token)
        if (res.status == 401) {
            return ReturnedFetchResult(unauthorized = true)
        }
        if (res.status !in 200..299 || res.body == null) {
            return ReturnedFetchResult()
        }
        val arr = extractJsonArray(res.body)
        val result = mutableListOf<ReturnedReportSummary>()
        for (i in 0 until arr.length()) {
            val obj = arr.optJSONObject(i) ?: continue
            val owner = pickStr(obj, "technicianId", "technician_id") ?: continue
            if (owner != userId) continue
            val status = (pickStr(obj, "status") ?: "").lowercase()
            if (status != "draft") continue
            val desc = pickStr(obj, "workDescription", "work_description") ?: continue
            if (!desc.contains(REVISION_MARKER)) continue
            val id = pickStr(obj, "id") ?: continue
            val updatedAt = pickStr(obj, "updatedAt", "updated_at") ?: continue
            val jobCode = pickStr(obj, "jobCode", "displayJobCode", "job_code") ?: ""
            val feedbackLine = desc.split("\n").lastOrNull { it.contains(REVISION_MARKER) }
            val reason = feedbackLine?.substringAfter(REVISION_MARKER)?.trim().orEmpty()
            result.add(ReturnedReportSummary(marker = "$id:$updatedAt", jobCode = jobCode, reason = reason))
        }
        return ReturnedFetchResult(reports = result)
    }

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
            "workAssignments", "work_assignments", "reports", "rows", "results"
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

    private fun checkAndAutoCloseOvernightSessions(
        context: Context,
        baseUrl: String,
        userId: String,
        token: String,
        lang: String,
        vibrate: Boolean
    ) {
        val cleanBase = baseUrl.trimEnd('/')
        val encodedUid = URLEncoder.encode(userId, "UTF-8")
        val res = httpGet("$cleanBase/work-sessions/active?userId=$encodedUid", token)
        if (res.status !in 200..299 || res.body == null) return

        val sessions = mutableListOf<JSONObject>()
        try {
            val trimmed = res.body.trim()
            if (trimmed.startsWith("[")) {
                val arr = JSONArray(trimmed)
                for (i in 0 until arr.length()) {
                    arr.optJSONObject(i)?.let { sessions.add(it) }
                }
            } else {
                val obj = JSONObject(trimmed)
                val arr = obj.optJSONArray("activeSessions") ?: obj.optJSONArray("data")
                if (arr != null) {
                    for (i in 0 until arr.length()) {
                        arr.optJSONObject(i)?.let { sessions.add(it) }
                    }
                }
                val single = obj.optJSONObject("activeSession")
                if (single != null) {
                    val sid = pickStr(single, "id")
                    if (sid != null && sessions.none { pickStr(it, "id") == sid }) {
                        sessions.add(single)
                    }
                }
            }
        } catch (_: Throwable) {
            return
        }

        if (sessions.isEmpty()) return
        val nowMs = System.currentTimeMillis()
        var closedCount = 0
        var overdueReportCount = 0
        var firstJobCode = ""
        val payload = JSONObject().apply {
            put("jobStatus", "in_progress")
            put("notes", "Auto check-out at 05:00 next day cutoff")
        }.toString()

        for (s in sessions) {
            val sid = pickStr(s, "id") ?: continue
            val checkInIso = pickStr(s, "checkInAt", "check_in_at", "createdAt") ?: continue
            if (!isPastFiveAmBangkokCutoff(checkInIso, nowMs)) continue

            val encSid = URLEncoder.encode(sid, "UTF-8")
            val postRes = httpJsonRequest("POST", "$cleanBase/work-sessions/$encSid/check-out", token, payload)
            val closed = postRes in 200..299 || if (postRes == 404 || postRes == 405) {
                val patchBody = JSONObject().apply {
                    put("status", "completed")
                    put("jobStatusAtCheckout", "in_progress")
                    put("notes", "Auto check-out at 05:00 next day cutoff")
                }.toString()
                httpJsonRequest("PATCH", "$cleanBase/work-sessions/$encSid", token, patchBody) in 200..299
            } else {
                false
            }
            if (closed) {
                closedCount++
                if (firstJobCode.isEmpty()) {
                    firstJobCode = pickStr(s, "jobCode", "job_code", "workOrderNumber", "number") ?: ""
                }
                if (isPastSevenAmBangkokCutoff(checkInIso, nowMs)) {
                    val reportJson = JSONObject().apply {
                        put("workSessionId", sid)
                        val scheduledId = pickStr(s, "scheduledJobId", "scheduled_job_id")
                        val workOrderId = pickStr(s, "workOrderId", "work_order_id", "jobId")
                        if (scheduledId != null) {
                            put("scheduledJobId", scheduledId)
                        } else if (workOrderId != null) {
                            put("workOrderId", workOrderId)
                        }
                        put("workType", "other")
                        put(
                            "workDescription",
                            "[ตัดจบอัตโนมัติ / Auto-Closed: เกินกำหนดส่งรายงาน 07:00 น. ของวันถัดไป — ไม่สามารถส่งรายงานย้อนหลังได้]"
                        )
                    }.toString()
                    val repRes = httpJsonRequest("POST", "$cleanBase/technician-reports", token, reportJson)
                    if (repRes in 200..299 || repRes == 409) {
                        overdueReportCount++
                    }
                }
            }
        }

        if (closedCount > 0) {
            if (closedCount >= sessions.size) {
                val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
                nm.cancel(4101)
            }
            val title: String
            val body: String
            if (overdueReportCount > 0) {
                title = when (lang) {
                    "th" -> "โดนตัดจบงาน/รายงานอัตโนมัติ${if (firstJobCode.isNotEmpty()) ": $firstJobCode" else ""}"
                    "ms" -> "Kerja & laporan tamat auto"
                    else -> "Job & report auto-closed${if (firstJobCode.isNotEmpty()) ": $firstJobCode" else ""}"
                }
                body = when (lang) {
                    "th" -> "เหตุผล: เกินกำหนดส่งรายงาน 07:00 น. วันถัดไป — ไม่สามารถส่งรายงานย้อนหลังได้"
                    "ms" -> "Sebab: Melepasi had masa laporan 07:00 pagi esok."
                    else -> "Reason: Past 07:00 AM next-day report deadline."
                }
            } else {
                title = when (lang) {
                    "th" -> if (closedCount == 1) "ตัดจบงานอัตโนมัติ 05:00 น.${if (firstJobCode.isNotEmpty()) ": $firstJobCode" else ""}" else "ตัดจบงานอัตโนมัติ $closedCount งาน (05:00 น.)"
                    "ms" -> if (closedCount == 1) "Kerja tamat auto 05:00" else "$closedCount kerja tamat auto 05:00"
                    else -> if (closedCount == 1) "Auto check-out 05:00${if (firstJobCode.isNotEmpty()) ": $firstJobCode" else ""}" else "$closedCount jobs auto checked out (05:00)"
                }
                body = when (lang) {
                    "th" -> "บันทึกเป็น In Progress แล้ว กรุณาเปิดแอปเพื่อเขียนและส่งรายงานก่อน 07:00 น."
                    "ms" -> "Disimpan sebagai In Progress. Sila buka aplikasi untuk hantar laporan sebelum 07:00."
                    else -> "Saved as In Progress. Open the app to submit your Work Report before 07:00."
                }
            }
            postAutoCheckoutNotification(context, title, body, vibrate)
        }
    }

    private fun isPastFiveAmBangkokCutoff(checkInIso: String, nowEpochMs: Long): Boolean =
        isPastNextDayBangkokHour(checkInIso, nowEpochMs, 5L)

    private fun isPastSevenAmBangkokCutoff(checkInIso: String, nowEpochMs: Long): Boolean =
        isPastNextDayBangkokHour(checkInIso, nowEpochMs, 7L)

    private fun isPastNextDayBangkokHour(checkInIso: String, nowEpochMs: Long, hourBkk: Long): Boolean {
        val checkInMs = parseIsoToEpochMs(checkInIso) ?: return false
        val bkkOffsetMs = 7L * 3600_000L
        val dayMs = 86_400_000L
        val checkInBkkMs = checkInMs + bkkOffsetMs
        val startOfNextBkkDayMs = ((checkInBkkMs / dayMs) + 1L) * dayMs
        val cutoffUtcMs = (startOfNextBkkDayMs + hourBkk * 3600_000L) - bkkOffsetMs
        return nowEpochMs >= cutoffUtcMs
    }

    private fun parseIsoToEpochMs(iso: String): Long? {
        val clean = iso.trim()
        if (clean.isEmpty()) return null
        val patterns = listOf(
            "yyyy-MM-dd'T'HH:mm:ss.SSSXXX",
            "yyyy-MM-dd'T'HH:mm:ssXXX",
            "yyyy-MM-dd'T'HH:mm:ss.SSS'Z'",
            "yyyy-MM-dd'T'HH:mm:ss'Z'",
            "yyyy-MM-dd'T'HH:mm:ss"
        )
        for (p in patterns) {
            try {
                val sdf = java.text.SimpleDateFormat(p, java.util.Locale.US)
                sdf.timeZone = java.util.TimeZone.getTimeZone("UTC")
                val d = sdf.parse(clean)
                if (d != null) return d.time
            } catch (_: Throwable) {}
        }
        return null
    }

    private fun httpJsonRequest(method: String, urlStr: String, token: String, jsonBody: String): Int {
        var conn: HttpURLConnection? = null
        return try {
            conn = (URL(urlStr).openConnection() as HttpURLConnection).apply {
                requestMethod = method
                connectTimeout = 8_000
                readTimeout = 8_000
                doOutput = true
                setRequestProperty("Authorization", "Bearer $token")
                setRequestProperty("Content-Type", "application/json")
                setRequestProperty("Accept", "application/json")
            }
            conn.outputStream.use { os ->
                os.write(jsonBody.toByteArray(Charsets.UTF_8))
                os.flush()
            }
            conn.responseCode
        } catch (_: Throwable) {
            -1
        } finally {
            conn?.disconnect()
        }
    }

    private fun buildReturnedReportTitle(lang: String, count: Int, primaryJobCode: String): String {
        val codeSuffix = if (primaryJobCode.isNotEmpty()) ": $primaryJobCode" else ""
        return when (lang) {
            "th" -> if (count == 1) "รายงานถูกตีกลับ$codeSuffix" else "รายงานถูกตีกลับ $count งาน"
            "ms" -> if (count == 1) "Laporan dipulangkan$codeSuffix" else "$count laporan dipulangkan"
            else -> if (count == 1) "Report returned$codeSuffix" else "$count reports returned"
        }
    }

    private fun buildReturnedReportBody(lang: String, primary: ReturnedReportSummary, count: Int): String {
        val base = if (primary.reason.isNotEmpty()) {
            primary.reason
        } else {
            when (lang) {
                "th" -> "ผู้ตรวจขอให้แก้ไขรายงาน แตะเพื่อเปิดแก้ไขและส่งอีกครั้ง"
                "ms" -> "Sila semak maklum balas dan kemas kini laporan."
                else -> "Reviewer requested edits. Tap to revise and resubmit."
            }
        }
        if (count <= 1) return base
        val extra = count - 1
        val more = when (lang) {
            "th" -> "และอีก $extra รายงาน"
            "ms" -> "dan $extra lagi"
            else -> "+$extra more"
        }
        return "$base · $more"
    }

    companion object {
        private val lock = Any()
        private val CLOSED_STATUSES = setOf("completed", "closed", "cancelled", "canceled")
        private const val REVISION_MARKER = "[ขอแก้ไข / Revision Required]"

        const val PREFS_NAME = "cirrus_new_job_monitor"
        const val CHANNEL_ID = "cirrus_new_jobs_v2"
        const val RETURNED_CHANNEL_ID = "cirrus_returned_reports_v1"
        const val AUTO_CHECKOUT_CHANNEL_ID = "cirrus_auto_checkout_v1"
        const val NOTIFICATION_ID = 4103
        const val RETURNED_NOTIFICATION_ID = 4104
        const val AUTO_CHECKOUT_NOTIFICATION_ID = 4105
        const val REQUEST_CODE = 4401
        const val POLL_INTERVAL_MS = 120_000L

        private const val KEY_ENABLED = "enabled"
        private const val KEY_BASE_URL = "base_url"
        private const val KEY_USER_ID = "user_id"
        private const val KEY_AUTH_TOKEN = "auth_token"
        private const val KEY_KNOWN_IDS = "known_job_ids"
        private const val KEY_HAS_BASELINE = "has_baseline"
        private const val KEY_KNOWN_REVISIONS = "known_revision_markers"
        private const val KEY_HAS_REVISION_BASELINE = "has_revision_baseline"
        private const val KEY_LANG = "lang"
        private const val KEY_VIBRATE = "vibrate"

        fun configure(
            context: Context,
            baseUrl: String,
            userId: String,
            authToken: String,
            knownJobIds: List<String>,
            lang: String,
            vibrate: Boolean,
            knownRevisionMarkers: List<String>? = null
        ) = synchronized(lock) {
            if (baseUrl.isBlank() || userId.isBlank() || authToken.isBlank()) {
                cancel(context)
                return@synchronized
            }
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            val editor = prefs.edit()
                .putBoolean(KEY_ENABLED, true)
                .putString(KEY_BASE_URL, baseUrl.trim())
                .putString(KEY_USER_ID, userId.trim())
                .putString(KEY_AUTH_TOKEN, authToken.trim())
                .putStringSet(KEY_KNOWN_IDS, knownJobIds.filter { it.isNotBlank() }.toSet())
                .putBoolean(KEY_HAS_BASELINE, true)
                .putString(KEY_LANG, lang)
                .putBoolean(KEY_VIBRATE, vibrate)
            if (knownRevisionMarkers != null) {
                editor
                    .putStringSet(KEY_KNOWN_REVISIONS, knownRevisionMarkers.filter { it.isNotBlank() }.toSet())
                    .putBoolean(KEY_HAS_REVISION_BASELINE, true)
            }
            editor.apply()

            scheduleNext(context)
        }

        fun updateKnownRevisions(context: Context, markers: List<String>) = synchronized(lock) {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            prefs.edit()
                .putStringSet(KEY_KNOWN_REVISIONS, markers.filter { it.isNotBlank() }.toSet())
                .putBoolean(KEY_HAS_REVISION_BASELINE, true)
                .apply()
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

        fun postReturnedReportNotification(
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
                    RETURNED_CHANNEL_ID,
                    "Returned Work Reports",
                    NotificationManager.IMPORTANCE_HIGH
                ).apply {
                    description = "Heads-up alerts when a submitted work report is returned for revision"
                    enableVibration(true)
                    vibrationPattern = longArrayOf(0, 320, 140, 320)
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
            val contentIntent = PendingIntent.getActivity(context, 2, launchIntent, piFlags())

            val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                Notification.Builder(context, RETURNED_CHANNEL_ID)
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
                nm.notify(RETURNED_NOTIFICATION_ID, builder.build())
            } catch (_: SecurityException) {
                // Non-fatal when POST_NOTIFICATIONS permission is not granted yet.
            }
        }

        fun postAutoCheckoutNotification(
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
                    AUTO_CHECKOUT_CHANNEL_ID,
                    "Overnight Auto Check-out",
                    NotificationManager.IMPORTANCE_HIGH
                ).apply {
                    description = "Alerts when a forgotten job session is auto-closed at 05:00 AM"
                    enableVibration(true)
                    vibrationPattern = longArrayOf(0, 320, 140, 320)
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
            val contentIntent = PendingIntent.getActivity(context, 3, launchIntent, piFlags())

            val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                Notification.Builder(context, AUTO_CHECKOUT_CHANNEL_ID)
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
                .setCategory(Notification.CATEGORY_ALARM)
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
                nm.notify(AUTO_CHECKOUT_NOTIFICATION_ID, builder.build())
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
