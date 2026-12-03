import 'package:cirrus_app/services/work_timer_notification_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('reportReminderOffsetMinutes fires 3 times in first 2h, then every 30m', () {
    expect(WorkTimerNotificationService.reportReminderOffsetMinutes(1), 40);
    expect(WorkTimerNotificationService.reportReminderOffsetMinutes(2), 80);
    expect(WorkTimerNotificationService.reportReminderOffsetMinutes(3), 120);

    expect(WorkTimerNotificationService.reportReminderOffsetMinutes(4), 150);
    expect(WorkTimerNotificationService.reportReminderOffsetMinutes(5), 180);
    expect(WorkTimerNotificationService.reportReminderOffsetMinutes(6), 210);
  });

  test('nextPendingReportReminder selects the next future step and stops at 24h cap', () {
    const base = 1_700_000_000_000;
    const minMs = 60_000;

    final first = WorkTimerNotificationService.nextPendingReportReminder(
      baseEpochMillis: base,
      nowEpochMillis: base + 10 * minMs,
    );
    expect(first?.step, 1);
    expect(first?.triggerAtMillis, base + 40 * minMs);

    final third = WorkTimerNotificationService.nextPendingReportReminder(
      baseEpochMillis: base,
      nowEpochMillis: base + 85 * minMs,
    );
    expect(third?.step, 3);
    expect(third?.triggerAtMillis, base + 120 * minMs);

    final afterTwoHours = WorkTimerNotificationService.nextPendingReportReminder(
      baseEpochMillis: base,
      nowEpochMillis: base + 125 * minMs,
    );
    expect(afterTwoHours?.step, 4);
    expect(afterTwoHours?.triggerAtMillis, base + 150 * minMs);

    final pastCap = WorkTimerNotificationService.nextPendingReportReminder(
      baseEpochMillis: base,
      nowEpochMillis: base + 1445 * minMs,
    );
    expect(pastCap, isNull);
  });
}
