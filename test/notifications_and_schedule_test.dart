import 'dart:convert';

import 'package:cirrus_app/screens/notifications_screen.dart';
import 'package:cirrus_app/screens/technician_schedule_screen.dart';
import 'package:cirrus_app/services/language_service.dart';
import 'package:cirrus_app/services/notification_history_store.dart';
import 'package:cirrus_app/services/technician_service.dart';
import 'package:cirrus_app/services/theme_service.dart';
import 'package:cirrus_app/theme/app_theme.dart';
import 'package:cirrus_app/widgets/dynamic_island_toast.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    NotificationHistoryStore.unreadCountNotifier.value = 0;
  });

  Widget wrapScreen(Widget child) => MaterialApp(
        theme: AppTheme.forMode(ThemeService.currentMode, language: AppLanguage.en),
        home: child,
      );

  test(
    'NotificationHistoryStore deduplicates, tracks unread, marks read, clears, and isolates by user',
    () async {
      SharedPreferences.setMockInitialValues({});

      await NotificationHistoryStore.syncFromTechnicianData(
        userId: 'u1',
        jobs: const [
          TechnicianJob(
            id: 'j1',
            jobCode: 'WO-000018',
            title: 'Main Engine Service',
            vesselName: 'Wind of Change',
            isMine: true,
          ),
          TechnicianJob(
            id: 'j2',
            jobCode: 'WO-000019',
            title: 'Other Crew Job',
            isMine: false,
          ),
        ],
        returnedReports: const [
          {
            'id': 'rep-1',
            'jobCode': 'WO-000018',
            'updatedAt': '2026-12-02T03:00:00Z',
          },
        ],
      );

      // Only u1's own job + 1 returned report should be added
      var items = await NotificationHistoryStore.load('u1');
      expect(items.length, 2);
      expect(NotificationHistoryStore.unreadCountNotifier.value, 2);

      // Re-syncing identical items must not duplicate
      await NotificationHistoryStore.syncFromTechnicianData(
        userId: 'u1',
        jobs: const [
          TechnicianJob(
            id: 'j1',
            jobCode: 'WO-000018',
            title: 'Main Engine Service',
            isMine: true,
          ),
        ],
      );
      items = await NotificationHistoryStore.load('u1');
      expect(items.length, 2);

      // User u2 has isolated storage
      expect(await NotificationHistoryStore.load('u2'), isEmpty);

      await NotificationHistoryStore.markAllRead('u1');
      expect(NotificationHistoryStore.unreadCountNotifier.value, 0);

      await NotificationHistoryStore.clear('u1');
      expect(await NotificationHistoryStore.load('u1'), isEmpty);
    },
  );

  testWidgets(
    'NotificationsScreen displays items, marks all read, and clears all',
    (tester) async {
      SharedPreferences.setMockInitialValues({
        'ems.user': jsonEncode({'id': 'u1', 'name': 'Touch'}),
      });
      await LanguageService.setLanguage(AppLanguage.en);

      await NotificationHistoryStore.addIfNew(
        'u1',
        const AppNotificationItem(
          id: 'job:1',
          type: 'new_job',
          title: 'WO-000018',
          subtitle: 'Generator Inspection · M/Y Andaman',
          timestampIso: '2026-12-02T04:00:00Z',
        ),
      );

      await tester.pumpWidget(wrapScreen(const NotificationsScreen()));
      await tester.pumpAndSettle();

      expect(find.text('WO-000018'), findsOneWidget);
      expect(find.text('Generator Inspection · M/Y Andaman'), findsOneWidget);
      expect(NotificationHistoryStore.unreadCountNotifier.value, 1);

      await tester.tap(find.byKey(const Key('notifications-mark-all-read')));
      await tester.pumpAndSettle();
      expect(NotificationHistoryStore.unreadCountNotifier.value, 0);

      await tester.tap(find.byKey(const Key('notifications-clear-all')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('notifications-clear-confirm-dialog')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const Key('notifications-clear-confirm-button')));
      await tester.pumpAndSettle();
      expect(find.text('No notifications yet'), findsOneWidget);
    },
  );

  testWidgets(
    'TechnicianScheduleScreen renders Mon-Sun strip, day slots, and toggles Week view',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      await LanguageService.setLanguage(AppLanguage.en);

      final wed = DateTime(2026, 12, 2); // Wednesday
      await tester.pumpWidget(
        wrapScreen(
          TechnicianScheduleScreen(
            initialDate: wed,
            jobs: const [
              TechnicianJob(
                id: 'sched-1',
                jobCode: 'WO-000018',
                title: 'Hull Inspection',
                vesselName: 'Wind of Change',
                status: 'scheduled',
                scheduleStart: '2026-12-02T09:00:00+07:00',
                scheduleEnd: '2026-12-02T12:00:00+07:00',
                isMine: true,
              ),
              TechnicianJob(
                id: 'open-1',
                jobCode: 'WO-000021',
                title: 'Ongoing Overhaul',
                status: 'in_progress',
                isMine: true,
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Mon-Sun strip headers
      expect(find.text('Mon'), findsOneWidget);
      expect(find.text('Sun'), findsOneWidget);
      // Scheduled job on Wednesday + Unscheduled ongoing job
      expect(find.text('WO-000018'), findsOneWidget);
      expect(find.text('09:00\n12:00'), findsOneWidget);
      expect(find.text('WO-000021'), findsOneWidget);

      // Toggle to Week view
      await tester.tap(find.text('Week'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('schedule-week-list')), findsOneWidget);
      expect(find.textContaining('09:00–12:00'), findsOneWidget);
    },
  );

  testWidgets(
    'TechnicianScheduleScreen excludes closed jobs, handles date-only & multi-day spans, and filters Mine vs All',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      await LanguageService.setLanguage(AppLanguage.en);

      final wed = DateTime(2026, 12, 2); // Wednesday
      await tester.pumpWidget(
        wrapScreen(
          TechnicianScheduleScreen(
            initialDate: wed,
            jobs: const [
              TechnicianJob(
                id: 'all-day-1',
                jobCode: 'WO-100',
                title: 'Date Only Task',
                status: 'scheduled',
                scheduleStart: '2026-12-02',
                isMine: true,
              ),
              TechnicianJob(
                id: 'multi-1',
                jobCode: 'WO-101',
                title: 'Multi-day Refit',
                status: 'in_progress',
                scheduleStart: '2026-12-01T08:00:00+07:00',
                scheduleEnd: '2026-12-03T17:00:00+07:00',
                isMine: true,
              ),
              TechnicianJob(
                id: 'closed-1',
                jobCode: 'WO-999',
                title: 'Already Done',
                status: 'completed',
                scheduleStart: '2026-12-02T10:00:00+07:00',
                isMine: true,
              ),
              TechnicianJob(
                id: 'team-1',
                jobCode: 'WO-202',
                title: 'Other Crew Job',
                status: 'scheduled',
                scheduleStart: '2026-12-02T13:00:00+07:00',
                isMine: false,
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Mine only by default: WO-100 (All day) + WO-101 (middle day = All day) shown;
      // closed WO-999 and team WO-202 hidden.
      expect(find.text('WO-100'), findsOneWidget);
      expect(find.text('WO-101'), findsOneWidget);
      expect(find.text('All day'), findsNWidgets(2));
      expect(find.text('WO-999'), findsNothing);
      expect(find.text('WO-202'), findsNothing);

      // Switch to All Team -> WO-202 appears, closed WO-999 stays hidden.
      await tester.tap(find.byKey(const Key('schedule-filter-all')));
      await tester.pumpAndSettle();
      expect(find.text('WO-202'), findsOneWidget);
      expect(find.text('WO-999'), findsNothing);
    },
  );

  testWidgets(
    'DynamicIslandToast renders badge, title, subtitle, triggers action, and dismisses',
    (tester) async {
      await LanguageService.setLanguage(AppLanguage.en);
      var tapped = false;

      await tester.pumpWidget(
        wrapScreen(
          Builder(
            builder: (ctx) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  key: const Key('trigger-island-toast'),
                  onPressed: () => DynamicIslandToast.show(
                    ctx,
                    badge: 'NEW JOB',
                    title: 'WO-000018',
                    subtitle: 'Main Engine Service · Wind of Change',
                    actionLabel: 'View',
                    onAction: () => tapped = true,
                  ),
                  child: const Text('Trigger'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('trigger-island-toast')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('dynamic-island-toast')), findsOneWidget);
      expect(find.text('NEW JOB'), findsOneWidget);
      expect(find.text('WO-000018'), findsOneWidget);
      expect(find.text('Main Engine Service · Wind of Change'), findsOneWidget);

      await tester.tap(find.byKey(const Key('dynamic-island-toast-action')));
      await tester.pumpAndSettle();

      expect(tapped, isTrue);
      expect(find.byKey(const Key('dynamic-island-toast')), findsNothing);
    },
  );
}
