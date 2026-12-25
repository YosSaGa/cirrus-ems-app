import 'dart:convert';

import 'package:cirrus_app/services/app_preferences_service.dart';
import 'package:cirrus_app/services/attendance_service.dart';
import 'package:cirrus_app/services/auth_service.dart';
import 'package:cirrus_app/services/language_service.dart';
import 'package:cirrus_app/services/new_job_tracker.dart';
import 'package:cirrus_app/services/technician_service.dart';
import 'package:cirrus_app/screens/attendance_screen.dart';
import 'package:cirrus_app/screens/main_shell.dart';
import 'package:cirrus_app/theme/app_theme.dart';
import 'package:cirrus_app/widgets/new_job_popup_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    dotenv.loadFromString(envString: '', isOptional: true);
    NewJobTracker.debugReset();
    AppPreferencesService.debugReset();
  });

  tearDown(() {
    AuthService.debugResetClient();
    AttendanceService.debugResetClient();
    TechnicianService.debugResetClient();
    TechnicianService.getMyJobsOverride = null;
    TechnicianService.clearCachedDashboard();
    NewJobTracker.debugReset();
    AppPreferencesService.debugReset();
  });

  group('NewJobTracker', () {
    test('sets baseline on first run and detects isMine: false -> true', () async {
      SharedPreferences.setMockInitialValues({});

      const jobAUnassigned = TechnicianJob(
        id: 'job-a',
        jobCode: 'WO-101',
        title: 'Chiller Inspection',
        isMine: false,
      );
      const jobAMine = TechnicianJob(
        id: 'job-a',
        jobCode: 'WO-101',
        title: 'Chiller Inspection',
        isMine: true,
      );

      final first = await NewJobTracker.detectAndRecord(
        userId: 'tech-1',
        jobs: const [jobAUnassigned],
      );
      expect(first, isEmpty);

      final second = await NewJobTracker.detectAndRecord(
        userId: 'tech-1',
        jobs: const [jobAMine],
      );
      expect(second.map((j) => j.id), ['job-a']);

      // Re-running with the same jobs should not re-alert.
      final third = await NewJobTracker.detectAndRecord(
        userId: 'tech-1',
        jobs: const [jobAMine],
      );
      expect(third, isEmpty);
    });

    test('ignores closed/submitted jobs and persists baseline across memory clear', () async {
      SharedPreferences.setMockInitialValues({});

      const openJob = TechnicianJob(
        id: 'job-1',
        jobCode: 'WO-201',
        title: 'Open Job',
        isMine: true,
      );
      const closedJob = TechnicianJob(
        id: 'job-2',
        jobCode: 'WO-202',
        title: 'Closed Job',
        status: 'completed',
        isMine: true,
      );
      const submittedJob = TechnicianJob(
        id: 'job-3',
        jobCode: 'WO-203',
        title: 'Submitted Job',
        reportSubmitted: true,
        isMine: true,
      );

      await NewJobTracker.detectAndRecord(
        userId: 'tech-1',
        jobs: const [openJob, closedJob, submittedJob],
      );

      // Simulate app restart (in-memory cleared, SharedPreferences preserved).
      NewJobTracker.clearInMemory();

      const newAssigned = TechnicianJob(
        id: 'job-4',
        jobCode: 'WO-204',
        title: 'Compressor Repair',
        isMine: true,
      );
      final detected = await NewJobTracker.detectAndRecord(
        userId: 'tech-1',
        jobs: const [openJob, closedJob, submittedJob, newAssigned],
      );
      expect(detected.map((j) => j.id), ['job-4']);
    });
  });

  group('showNewJobPopupDialog', () {
    testWidgets('shows job details, attendance warning, and handles View/Later', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      await LanguageService.setLanguage(AppLanguage.en);

      TechnicianJob? result;
      const jobs = [
        TechnicianJob(
          id: 'j-1',
          jobCode: 'WO-888',
          title: 'Freezer Overhaul',
          vesselName: 'MV Andaman',
          isMine: true,
        ),
        TechnicianJob(
          id: 'j-2',
          jobCode: 'WO-889',
          title: 'Condenser Flush',
          isMine: true,
        ),
      ];

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: Builder(
            builder: (context) => Scaffold(
              body: ElevatedButton(
                onPressed: () async {
                  result = await showNewJobPopupDialog(
                    context,
                    jobs: jobs,
                    hasScannedAttendanceToday: false,
                  );
                },
                child: const Text('Trigger'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Trigger'));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('new-job-popup-dialog')), findsOneWidget);
      expect(find.text('WO-888'), findsOneWidget);
      expect(find.text('Freezer Overhaul'), findsOneWidget);
      expect(find.text('MV Andaman'), findsOneWidget);
      expect(find.text('WO-889'), findsOneWidget);
      expect(find.text('Please scan attendance first'), findsOneWidget);

      expect(find.text('View Job'), findsOneWidget);
      expect(find.text('Acknowledge'), findsOneWidget);
      expect(find.text('Later'), findsOneWidget);

      await tester.tap(find.byKey(const Key('new-job-popup-view')));
      await tester.pumpAndSettle();
      expect(result?.id, 'j-1');

      // Acknowledge returns null.
      await tester.tap(find.text('Trigger'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('new-job-popup-acknowledge')));
      await tester.pumpAndSettle();
      expect(result, isNull);

      // Later dismiss returns null.
      await tester.tap(find.text('Trigger'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('new-job-popup-dismiss')));
      await tester.pumpAndSettle();
      expect(result, isNull);
    });
  });

  group('AttendanceScreen new job popup integration', () {
    void stubAttendance({required bool jobAlertsEnabled}) {
      SharedPreferences.setMockInitialValues({
        'ems.user': jsonEncode({
          'id': 'tech-1',
          'username': 'tech1',
          'name': 'Tech One',
        }),
        'ems.roles': jsonEncode(['Technician']),
        'ems.permissions': jsonEncode(<String>[]),
        'ems.pref.jobAlertsEnabled': jobAlertsEnabled,
      });

      final mockHttp = MockClient((req) async {
        final path = req.url.path;
        if (path.endsWith('/app-attendance/status')) {
          return http.Response(
            jsonEncode({
              'currentWorkDate': '2026-12-03',
              'latestEvent': {'windowCode': 'morning_in'},
            }),
            200,
          );
        }
        if (path.endsWith('/app-attendance/my-scans')) {
          return http.Response(
            jsonEncode({
              'scans': [
                {'windowCode': 'morning_in', 'workDate': '2026-12-03'},
              ],
            }),
            200,
          );
        }
        if (path.endsWith('/app-attendance/windows')) {
          return http.Response(jsonEncode({'windows': []}), 200);
        }
        if (path.endsWith('/app-attendance/pending-requests')) {
          return http.Response(jsonEncode({'requests': []}), 200);
        }
        return http.Response('{}', 200);
      });
      AttendanceService.debugOverrideClient(mockHttp);
    }

    testWidgets('dismissed assigned job does not reappear on resume until a new job arrives', (tester) async {
      stubAttendance(jobAlertsEnabled: true);
      await AppPreferencesService.init();
      await LanguageService.setLanguage(AppLanguage.en);
      TechnicianService.debugOverrideClient(MockClient((_) async => http.Response('[]', 200)));
      var includeSecondJob = false;
      TechnicianService.getMyJobsOverride = () async => TechnicianDashboardData(
        workDate: '2026-12-03',
        jobs: [
          const TechnicianJob(id: 'assigned', jobCode: 'WO-101', title: 'Pump', isMine: true),
          if (includeSecondJob)
            const TechnicianJob(id: 'assigned-2', jobCode: 'WO-102', title: 'Valve', isMine: true),
          const TechnicianJob(id: 'other', jobCode: 'WO-999', title: 'Other', isMine: false),
          const TechnicianJob(id: 'closed', jobCode: 'WO-000', title: 'Closed', status: 'completed'),
        ],
        todaySessions: const [],
        completedWindows: const {},
      );
      await tester.pumpWidget(MaterialApp(theme: AppTheme.light(), home: const MainShell()));
      await tester.pumpAndSettle();
      expect(find.text('You have 1 job to review'), findsOneWidget);
      expect(find.text('WO-101'), findsWidgets);
      expect(find.text('WO-999'), findsNothing);

      // Tapping Later reminds again on next resume.
      await tester.tap(find.byKey(const Key('new-job-popup-dismiss')));
      await tester.pumpAndSettle();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(find.text('You have 1 job to review'), findsOneWidget);

      // Tapping Acknowledge silences this job permanently on resume.
      await tester.tap(find.byKey(const Key('new-job-popup-acknowledge')));
      await tester.pumpAndSettle();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(find.text('You have 1 job to review'), findsNothing);

      // A brand-new assigned job MUST still trigger the pop-up.
      includeSecondJob = true;
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(find.text('You have 1 job to review'), findsOneWidget);
      expect(find.text('WO-102'), findsWidgets);
      await tester.tap(find.byKey(const Key('new-job-popup-acknowledge')));
      await tester.pumpAndSettle();
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('suppresses jobs-to-review popup when technician already has an active session', (tester) async {
      stubAttendance(jobAlertsEnabled: true);
      await AppPreferencesService.init();
      await LanguageService.setLanguage(AppLanguage.en);
      TechnicianService.debugOverrideClient(MockClient((_) async => http.Response('[]', 200)));
      final active = TechnicianWorkSession(
        id: 'sess-1',
        jobId: 'wo-active',
        jobCode: 'WO-000028-A-CU41',
        jobTitle: 'Active Job',
        status: 'active',
        checkInAt: DateTime.now().toUtc().toIso8601String(),
      );
      TechnicianService.getMyJobsOverride = () async => TechnicianDashboardData(
        workDate: '2026-12-25',
        activeSession: active,
        activeSessions: [active],
        jobs: const [
          TechnicianJob(id: 'wo-active', jobCode: 'WO-000028-A-CU41', title: 'Active Job', isMine: true),
          TechnicianJob(id: 'wo-waiting', jobCode: 'WO-000028-A-FBBZ', title: 'Waiting Job', isMine: true),
        ],
        todaySessions: [active],
        completedWindows: const {'morning_in'},
      );
      await tester.pumpWidget(MaterialApp(theme: AppTheme.light(), home: const MainShell()));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('new-job-popup-dialog')), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('shows pop-up when unassigned job becomes mine on reload and selects it on View Job', (
      tester,
    ) async {
      stubAttendance(jobAlertsEnabled: true);
      await AppPreferencesService.init();
      await LanguageService.setLanguage(AppLanguage.en);

      var phase = 0;
      TechnicianService.getMyJobsOverride = () async {
        return TechnicianDashboardData(
          workDate: '2026-12-03',
          jobs: [
            TechnicianJob(
              id: 'wo-99',
              jobCode: 'WO-99',
              title: 'Marine Freezer Repair',
              vesselName: 'MV Coral',
              isMine: phase >= 1,
            ),
          ],
          todaySessions: const [],
          completedWindows: const {'morning_in'},
        );
      };

      await tester.pumpWidget(
        MaterialApp(theme: AppTheme.light(), home: const AttendanceScreen()),
      );
      await tester.pumpAndSettle();

      // First load sets baseline only -> no popup yet.
      expect(find.byKey(const Key('new-job-popup-dialog')), findsNothing);

      // Reassign WO-99 to current technician and trigger refresh.
      phase = 1;
      await tester.tap(find.byTooltip('Refresh'));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('new-job-popup-dialog')), findsOneWidget);
      expect(find.text('WO-99'), findsWidgets);

      await tester.tap(find.byKey(const Key('new-job-popup-view')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('new-job-popup-dialog')), findsNothing);
      expect(find.text('WO-99'), findsWidgets);
      expect(find.text('Marine Freezer Repair'), findsWidgets);
    });

    testWidgets('does not show pop-up when jobAlertsEnabled is false', (
      tester,
    ) async {
      stubAttendance(jobAlertsEnabled: false);
      await AppPreferencesService.init();
      await LanguageService.setLanguage(AppLanguage.en);

      var phase = 0;
      TechnicianService.getMyJobsOverride = () async {
        return TechnicianDashboardData(
          workDate: '2026-12-03',
          jobs: [
            TechnicianJob(
              id: 'wo-77',
              jobCode: 'WO-77',
              title: 'Pump Service',
              isMine: phase >= 1,
            ),
          ],
          todaySessions: const [],
          completedWindows: const {'morning_in'},
        );
      };

      await tester.pumpWidget(
        MaterialApp(theme: AppTheme.light(), home: const AttendanceScreen()),
      );
      await tester.pumpAndSettle();

      phase = 1;
      await tester.tap(find.byTooltip('Refresh'));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('new-job-popup-dialog')), findsNothing);
    });
  });
}
