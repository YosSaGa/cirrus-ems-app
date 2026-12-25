import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../l10n/app_strings.dart';
import 'app_preferences_service.dart';
import 'auth_service.dart';
import 'language_service.dart';
import 'technician_service.dart';

/// Displays an ongoing Android status-bar / notification-shade chronometer
/// while a Technician has an active ON SITE work session.
class WorkTimerNotificationService {
  WorkTimerNotificationService._();

  static const MethodChannel _channel = MethodChannel(
    'com.cirrusgroup.ems/work_timer',
  );

  static String? _lastKey;
  static String? _lastPendingReportKey;
  static String? _lastJobMonitorKey;
  static String? _lastReturnedMarkersKey;

  /// Returns the delay in minutes after checkout for reminder [step]:
  /// - Steps 1..3 (first 2 hours): 40m, 80m, 120m (3 reminders in 2h)
  /// - Step >= 4 (after 2 hours): +30m per step (150m, 180m, 210m, ...)
  static int reportReminderOffsetMinutes(int step) {
    if (step <= 1) return 40;
    if (step == 2) return 80;
    if (step == 3) return 120;
    return 120 + (step - 3) * 30;
  }

  /// Computes the next future reminder `(step, triggerAtMillis)` for a pending
  /// report starting at [baseEpochMillis], or `null` once [maxOffsetMinutes]
  /// is exceeded.
  static ({int step, int triggerAtMillis})? nextPendingReportReminder({
    required int baseEpochMillis,
    required int nowEpochMillis,
    int maxOffsetMinutes = 1440,
  }) {
    var step = 1;
    while (true) {
      final offset = reportReminderOffsetMinutes(step);
      if (offset > maxOffsetMinutes) return null;
      final triggerAt = baseEpochMillis + offset * 60000;
      if (triggerAt > nowEpochMillis) {
        return (step: step, triggerAtMillis: triggerAt);
      }
      step++;
    }
  }

  static bool get _isSupported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  /// Shows or updates the live counting notification when [session] is active,
  /// or clears it when [session] is null.
  static Future<void> syncForActiveSession(
    TechnicianWorkSession? session,
  ) async {
    if (!_isSupported) return;
    if (session == null) {
      await cancel();
      return;
    }

    final title = AppStrings.t(
      'ON SITE · ${session.jobCode}',
      'กำลังทำงาน · ${session.jobCode}',
      'DI TAPAK · ${session.jobCode}',
    );
    final details = <String>[
      if (session.jobTitle.trim().isNotEmpty) session.jobTitle.trim(),
      if (session.vesselName != null && session.vesselName!.trim().isNotEmpty)
        session.vesselName!.trim(),
    ];
    final elapsedLabel = AppStrings.t(
      'Time since check-in (includes breaks)',
      'เวลาตั้งแต่เช็กอิน (รวมเวลาพัก)',
      'Masa sejak daftar masuk (termasuk rehat)',
    );
    final body = [...details, elapsedLabel].join(' · ');

    final startMillis =
        DateTime.tryParse(session.checkInAt)?.millisecondsSinceEpoch ??
        DateTime.now().millisecondsSinceEpoch;

    final key = '${session.id}|$startMillis|$title|$body';
    if (_lastKey == key) return;

    try {
      final shown = await _channel.invokeMethod<bool>(
        'showWorkTimer',
        <String, dynamic>{
          'title': title,
          'body': body,
          'startEpochMillis': startMillis,
        },
      );
      if (shown == true) {
        _lastKey = key;
      }
    } on MissingPluginException {
      // Ignored in widget tests or platforms without the native channel.
    } on PlatformException {
      // Non-fatal: notification permission denied or OS restriction.
    }
  }

  /// Shows a high-priority heads-up notification with vibration when a new
  /// Job Code arrives (visible even when the app is backgrounded or locked).
  static Future<void> showNewJobAlert({
    required String title,
    required String body,
    bool vibrate = true,
  }) async {
    if (!_isSupported) return;
    try {
      await _channel.invokeMethod<bool>('showNewJobAlert', <String, dynamic>{
        'title': title,
        'body': body,
        'vibrate': vibrate,
      });
    } on MissingPluginException {
      // Ignored in widget tests or unsupported platforms.
    } on PlatformException {
      // Non-fatal.
    }
  }

  /// Shows a high-priority heads-up notification with vibration when a
  /// submitted work report is returned for revision (visible outside the app).
  static Future<void> showReturnedReportAlert({
    required String title,
    required String body,
    bool vibrate = true,
  }) async {
    if (!_isSupported) return;
    try {
      await _channel.invokeMethod<bool>(
        'showReturnedReportAlert',
        <String, dynamic>{
          'title': title,
          'body': body,
          'vibrate': vibrate,
        },
      );
    } on MissingPluginException {
      // Ignored in widget tests or unsupported platforms.
    } on PlatformException {
      // Non-fatal.
    }
  }

  /// Keeps the native background poller's known returned-report markers in sync
  /// so resubmitted reports do not linger and future returns alert immediately.
  static Future<void> syncReturnedReportMarkers(List<String> markers) async {
    if (!_isSupported) return;
    final sorted = markers
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toSet()
        .toList()
      ..sort();
    final key = sorted.join('|');
    if (_lastReturnedMarkersKey == key) return;
    try {
      final ok = await _channel.invokeMethod<bool>(
        'syncReturnedReportMarkers',
        <String, dynamic>{'markers': sorted},
      );
      if (ok == true) {
        _lastReturnedMarkersKey = key;
      }
    } on MissingPluginException {
      // Ignored in widget tests or unsupported platforms.
    } on PlatformException {
      // Non-fatal.
    }
  }

  /// Clears any ongoing work-timer notification.
  static Future<void> cancel() async {
    if (!_isSupported) return;
    if (_lastKey == null) {
      // Still invoke cancel once if needed? No-op if already cancelled,
      // unless called explicitly on sign-out/checkout where we always clear.
    }
    _lastKey = null;
    try {
      await _channel.invokeMethod<bool>('cancelWorkTimer');
    } on MissingPluginException {
      // Ignored in widget tests or platforms without the native channel.
    } on PlatformException {
      // Non-fatal.
    }
  }

  /// Schedules or cancels heads-up Android reminders when a Technician has a
  /// pending work report (`3` alerts in the first 2h, then every `30m`).
  static Future<void> syncForPendingReport(
    TechnicianWorkSession? session,
  ) async {
    if (!_isSupported) return;
    if (session == null) {
      await cancelPendingReportReminder();
      return;
    }

    final title = AppStrings.t(
      'Pending Work Report · ${session.jobCode}',
      'ลืมส่งรายงานการทำงาน · ${session.jobCode}',
      'Laporan Kerja Tertunda · ${session.jobCode}',
    );
    final body = AppStrings.t(
      'You checked out of ${session.jobCode}. Please submit your work report now.',
      'คุณเช็คเอาท์งาน ${session.jobCode} แล้ว กรุณากดเพื่อส่งรายงานการทำงาน',
      'Anda telah daftar keluar dari ${session.jobCode}. Sila hantar laporan kerja.',
    );
    final baseMillis =
        DateTime.tryParse(session.checkOutAt ?? '')?.millisecondsSinceEpoch ??
        DateTime.tryParse(session.checkInAt)?.millisecondsSinceEpoch ??
        DateTime.now().millisecondsSinceEpoch;

    final key = '${session.id}|$baseMillis|$title|$body';
    if (_lastPendingReportKey == key) return;

    try {
      await _channel.invokeMethod<bool>(
        'schedulePendingReportReminder',
        <String, dynamic>{
          'sessionId': session.id,
          'jobCode': session.jobCode,
          'title': title,
          'body': body,
          'baseEpochMillis': baseMillis,
        },
      );
      _lastPendingReportKey = key;
    } on MissingPluginException {
      // Ignored in widget tests or unsupported platforms.
    } on PlatformException {
      // Non-fatal.
    }
  }

  /// Cancels any scheduled pending-report reminder alarms & notification.
  static Future<void> cancelPendingReportReminder() async {
    if (!_isSupported) return;
    _lastPendingReportKey = null;
    try {
      await _channel.invokeMethod<bool>('cancelPendingReportReminder');
    } on MissingPluginException {
      // Ignored in widget tests or platforms without the native channel.
    } on PlatformException {
      // Non-fatal.
    }
  }

  /// Configures or cancels the Android background new-job poller so new job
  /// notifications arrive even when the app is backgrounded or closed.
  static Future<void> syncNewJobBackgroundMonitor({
    required bool enabled,
    required List<String> knownJobIds,
  }) async {
    if (!_isSupported) return;
    if (!enabled) {
      await cancelNewJobBackgroundMonitor();
      return;
    }

    final user = await AuthService.getSavedUser();
    final userId = user?['id']?.toString().trim() ?? '';
    final token = (await AuthService.getToken())?.trim() ?? '';
    final baseUrl = AuthService.baseUrl.trim();
    if (userId.isEmpty || token.isEmpty || baseUrl.isEmpty) {
      await cancelNewJobBackgroundMonitor();
      return;
    }

    final sortedIds = knownJobIds
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toSet()
        .toList()
      ..sort();
    final lang = LanguageService.currentLanguage.code;
    final vibrate = AppPreferencesService.hapticsEnabled;
    final key = '$baseUrl|$userId|$token|$lang|$vibrate|${sortedIds.join(",")}';
    if (_lastJobMonitorKey == key) return;

    try {
      final ok = await _channel.invokeMethod<bool>(
        'syncNewJobMonitor',
        <String, dynamic>{
          'enabled': true,
          'baseUrl': baseUrl,
          'userId': userId,
          'authToken': token,
          'knownJobIds': sortedIds,
          'lang': lang,
          'vibrate': vibrate,
        },
      );
      if (ok == true) {
        _lastJobMonitorKey = key;
      }
    } on MissingPluginException {
      // Ignored in widget tests or unsupported platforms.
    } on PlatformException {
      // Non-fatal.
    }
  }

  /// Cancels the Android background new-job poller and clears its credentials.
  static Future<void> cancelNewJobBackgroundMonitor() async {
    if (!_isSupported) return;
    _lastJobMonitorKey = null;
    _lastReturnedMarkersKey = null;
    try {
      await _channel.invokeMethod<bool>('cancelNewJobMonitor');
    } on MissingPluginException {
      // Ignored in widget tests or unsupported platforms.
    } on PlatformException {
      // Non-fatal.
    }
  }
}
