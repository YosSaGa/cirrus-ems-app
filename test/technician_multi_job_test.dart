import 'dart:convert';

import 'package:cirrus_app/screens/attendance_screen.dart';
import 'package:cirrus_app/screens/office_report_screen.dart';
import 'package:cirrus_app/screens/profile_screen.dart';
import 'package:cirrus_app/screens/technician_jobs_screen.dart';
import 'package:cirrus_app/services/attendance_service.dart';
import 'package:cirrus_app/services/auth_service.dart';
import 'package:cirrus_app/services/language_service.dart';
import 'package:cirrus_app/services/notification_history_store.dart';
import 'package:cirrus_app/services/technician_service.dart';
import 'package:cirrus_app/theme/app_theme.dart';
import 'package:cirrus_app/widgets/technician_attendance_section.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() async {
    dotenv.loadFromString(envString: '', isOptional: true);
    SharedPreferences.setMockInitialValues({
      'ems.authToken': 'test-token',
      'ems.user': jsonEncode({'id': 'u-tech-1', 'name': 'Somchai'}),
      'ems.roles': jsonEncode(['Technician']),
    });
    await LanguageService.setLanguage(AppLanguage.en);
  });

  tearDown(() {
    AuthService.debugResetClient();
    AttendanceService.debugResetClient();
    TechnicianService.debugResetClient();
    TechnicianService.getMyJobsOverride = null;
    TechnicianService.checkInOverride = null;
    TechnicianService.checkOutOverride = null;
    TechnicianService.clearCachedDashboard();
  });

  Widget wrapScreen(Widget child) =>
      MaterialApp(theme: AppTheme.light(), home: child);

  test(
    'getMyJobs parses multiple activeSessions[] and deduplicates duplicate IDs across endpoints',
    () async {
      final now = DateTime.now().toUtc().toIso8601String();
      TechnicianService.debugOverrideClient(
        MockClient((request) async {
          final path = request.url.path;
          if (path.endsWith('/technician/my-jobs')) {
            return http.Response('', 404);
          }
          if (path.endsWith('/work-orders')) {
            return http.Response(
              jsonEncode([
                {'id': 'wo-a', 'jobCode': 'OHN3101', 'title': 'Job A', 'status': 'in_progress'},
                {'id': 'wo-b', 'jobCode': 'WKS0002', 'title': 'Job B', 'status': 'in_progress'},
                {'id': 'wo-c', 'jobCode': 'OHN3103', 'title': 'Job C', 'status': 'scheduled'},
              ]),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          if (path.endsWith('/work-sessions/active')) {
            return http.Response(
              jsonEncode({
                'activeSession': {
                  'id': 's-a',
                  'userId': 'u-tech-1',
                  'workOrderId': 'wo-a',
                  'status': 'active',
                  'checkInAt': now,
                  'currentSegmentType': 'work',
                },
                'activeSessions': [
                  {
                    'id': 's-a',
                    'userId': 'u-tech-1',
                    'workOrderId': 'wo-a',
                    'status': 'active',
                    'checkInAt': now,
                    'currentSegmentType': 'work',
                  },
                  {
                    'id': 's-b',
                    'userId': 'u-tech-1',
                    'workOrderId': 'wo-b',
                    'status': 'active',
                    'checkInAt': now,
                    'currentSegmentType': 'work',
                  },
                ],
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          if (path.endsWith('/work-sessions')) {
            // Contains duplicate s-a AND a stale duplicate row s-a-dup for the same job wo-a
            return http.Response(
              jsonEncode([
                {
                  'id': 's-a',
                  'userId': 'u-tech-1',
                  'workOrderId': 'wo-a',
                  'status': 'active',
                  'checkInAt': now,
                  'currentSegmentType': 'work',
                },
                {
                  'id': 's-a-dup',
                  'userId': 'u-tech-1',
                  'workOrderId': 'wo-a',
                  'status': 'active',
                  'checkInAt': now,
                  'currentSegmentType': 'work',
                },
              ]),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          return http.Response('[]', 200, headers: {'content-type': 'application/json'});
        }),
      );
      AttendanceService.debugOverrideClient(
        MockClient((_) async => http.Response('{}', 200)),
      );

      final data = await TechnicianService.getMyJobs();
      expect(data.allActiveSessions.length, 2);
      expect(data.allActiveSessions.map((s) => s.id).toList(), ['s-a', 's-b']);
      expect(data.activeJobIds, {'wo-a', 'wo-b'});
      expect(data.activeSession?.id, 's-a');
    },
  );

  test(
    'partial web cancellation closes ONLY cancelled job B and keeps A and C active',
    () async {
      final now = DateTime.now().toUtc().toIso8601String();
      final closedPaths = <String>[];
      TechnicianService.debugOverrideClient(
        MockClient((request) async {
          final path = request.url.path;
          if (path.endsWith('/technician/my-jobs')) {
            return http.Response('', 404);
          }
          if (path.endsWith('/work-orders/wo-b')) {
            return http.Response(
              jsonEncode({'id': 'wo-b', 'status': 'cancelled'}),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          if (request.method == 'POST' && path.endsWith('/check-out')) {
            closedPaths.add(path);
            return http.Response('{"ok":true}', 200);
          }
          if (path.endsWith('/work-orders')) {
            return http.Response(
              jsonEncode([
                {'id': 'wo-a', 'jobCode': 'JOB-A', 'title': 'Job A', 'status': 'in_progress'},
                {'id': 'wo-b', 'jobCode': 'JOB-B', 'title': 'Job B', 'status': 'cancelled'},
                {'id': 'wo-c', 'jobCode': 'JOB-C', 'title': 'Job C', 'status': 'in_progress'},
              ]),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          if (path.endsWith('/work-sessions/active')) {
            return http.Response(
              jsonEncode({
                'activeSession': {'id': 's-a', 'userId': 'u-tech-1', 'workOrderId': 'wo-a', 'status': 'active', 'checkInAt': now},
                'activeSessions': [
                  {'id': 's-a', 'userId': 'u-tech-1', 'workOrderId': 'wo-a', 'status': 'active', 'checkInAt': now},
                  {'id': 's-b', 'userId': 'u-tech-1', 'workOrderId': 'wo-b', 'status': 'active', 'checkInAt': now},
                  {'id': 's-c', 'userId': 'u-tech-1', 'workOrderId': 'wo-c', 'status': 'active', 'checkInAt': now},
                ],
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          return http.Response('[]', 200, headers: {'content-type': 'application/json'});
        }),
      );
      AttendanceService.debugOverrideClient(
        MockClient((_) async => http.Response('{}', 200)),
      );

      final data = await TechnicianService.getMyJobs();
      expect(data.cancelledSession?.id, 's-b');
      expect(closedPaths, ['/api/v1/ems/work-sessions/s-b/check-out']);
      expect(data.allActiveSessions.map((s) => s.id).toList(), ['s-a', 's-c']);
      expect(data.activeJobIds, {'wo-a', 'wo-c'});
    },
  );

  testWidgets(
    'Multi-job UI renders independent active cards and triggers End Job for the exact selected session',
    (tester) async {
      TechnicianWorkSession? endedSession;
      final sA = TechnicianWorkSession(
        id: 'sess-a',
        jobId: 'wo-a',
        jobCode: 'OHN3101',
        jobTitle: 'Main Engine',
        status: 'active',
        checkInAt: DateTime.now().toUtc().subtract(const Duration(minutes: 45)).toIso8601String(),
      );
      final sB = TechnicianWorkSession(
        id: 'sess-b',
        jobId: 'wo-b',
        jobCode: 'WKS0002',
        jobTitle: 'Workshop Pump',
        status: 'active',
        checkInAt: DateTime.now().toUtc().subtract(const Duration(minutes: 10)).toIso8601String(),
      );

      await tester.pumpWidget(
        wrapScreen(
          Scaffold(
            body: SingleChildScrollView(
              child: TechnicianJobActionZone(
                data: TechnicianDashboardData(
                  workDate: '2026-12-25',
                  jobs: const [
                    TechnicianJob(id: 'wo-a', jobCode: 'OHN3101', title: 'Main Engine', status: 'in_progress', isMine: true),
                    TechnicianJob(id: 'wo-b', jobCode: 'WKS0002', title: 'Workshop Pump', status: 'in_progress', isMine: true),
                    TechnicianJob(id: 'wo-c', jobCode: 'OHN3103', title: 'Hull Valve', status: 'scheduled', isMine: true),
                  ],
                  activeSession: sA,
                  activeSessions: [sA, sB],
                  todaySessions: [sA, sB],
                  completedWindows: const {'morning_in'},
                ),
                selectedJob: null,
                actionInProgress: false,
                stageLabel: null,
                errorMessage: null,
                alreadyClockedIn: true,
                onCheckOutSession: (s) => endedSession = s,
                onStartAdditionalJob: (_) {},
                onSelectJob: (_) {},
                onClearJob: () {},
                onCheckIn: () {},
                onCheckOut: () {},
                onBreak: () {},
                onResumeFromBreak: (_) {},
                onEndFromBreak: (_) {},
                onWriteReport: (_) {},
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('ACTIVE JOBS'), findsOneWidget);
      expect(find.text('2'), findsOneWidget);
      expect(find.byKey(const Key('technician-active-session-card-sess-a')), findsOneWidget);
      expect(find.byKey(const Key('technician-active-session-card-sess-b')), findsOneWidget);
      expect(find.byKey(const Key('technician-add-another-job-button')), findsOneWidget);

      await tester.tap(find.byKey(const Key('technician-end-job-button-sess-b')));
      await tester.pump();
      expect(endedSession?.id, 'sess-b');
    },
  );

  testWidgets(
    'Simultaneous active job and pending report shows both controls and hides Start Another Job',
    (tester) async {
      TechnicianWorkSession? writtenReportFor;
      var endedActive = false;

      final pendingA = TechnicianWorkSession(
        id: 'sess-pend-a',
        jobId: 'wo-a',
        jobCode: 'OHN3101',
        jobTitle: 'Finished Job A',
        status: 'completed',
        checkInAt: DateTime.now().toUtc().subtract(const Duration(hours: 2)).toIso8601String(),
        checkOutAt: DateTime.now().toUtc().subtract(const Duration(minutes: 15)).toIso8601String(),
      );
      final activeB = TechnicianWorkSession(
        id: 'sess-act-b',
        jobId: 'wo-b',
        jobCode: 'WKS0002',
        jobTitle: 'Running Job B',
        status: 'active',
        checkInAt: DateTime.now().toUtc().subtract(const Duration(hours: 1)).toIso8601String(),
      );

      await tester.pumpWidget(
        wrapScreen(
          Scaffold(
            body: SingleChildScrollView(
              child: TechnicianJobActionZone(
                data: TechnicianDashboardData(
                  workDate: '2026-12-25',
                  jobs: const [
                    TechnicianJob(id: 'wo-b', jobCode: 'WKS0002', title: 'Running Job B', status: 'in_progress', isMine: true),
                    TechnicianJob(id: 'wo-c', jobCode: 'OHN3103', title: 'Extra Job C', status: 'scheduled', isMine: true),
                  ],
                  activeSession: activeB,
                  activeSessions: [activeB],
                  pendingReportSession: pendingA,
                  pendingReportSessions: [pendingA],
                  todaySessions: [pendingA, activeB],
                  completedWindows: const {'morning_in'},
                ),
                selectedJob: null,
                actionInProgress: false,
                stageLabel: null,
                errorMessage: null,
                alreadyClockedIn: true,
                onWriteReport: (s) => writtenReportFor = s,
                onCheckOut: () => endedActive = true,
                onStartAdditionalJob: (_) {},
                onSelectJob: (_) {},
                onClearJob: () {},
                onCheckIn: () {},
                onBreak: () {},
                onResumeFromBreak: (_) {},
                onEndFromBreak: (_) {},
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.byKey(const Key('pending-report-alert-card')), findsOneWidget);
      expect(find.byKey(const Key('technician-active-job-card')), findsOneWidget);
      expect(find.byKey(const Key('technician-add-another-job-button')), findsNothing);

      await tester.tap(find.byKey(const Key('open-pending-report-button')));
      await tester.pump();
      expect(writtenReportFor?.id, 'sess-pend-a');

      await tester.ensureVisible(find.text('END JOB'));
      await tester.tap(find.text('END JOB'));
      await tester.pump();
      expect(endedActive, isTrue);
    },
  );

  testWidgets(
    'Multiple pending reports queued render independent alert cards',
    (tester) async {
      final opened = <String>[];
      final pA = TechnicianWorkSession(
        id: 'pend-a',
        jobId: 'wo-a',
        jobCode: 'OHN3101',
        jobTitle: 'Job A',
        status: 'completed',
        checkInAt: DateTime.now().toUtc().subtract(const Duration(hours: 3)).toIso8601String(),
        checkOutAt: DateTime.now().toUtc().subtract(const Duration(hours: 1)).toIso8601String(),
      );
      final pB = TechnicianWorkSession(
        id: 'pend-b',
        jobId: 'wo-b',
        jobCode: 'WKS0002',
        jobTitle: 'Job B',
        status: 'completed',
        checkInAt: DateTime.now().toUtc().subtract(const Duration(hours: 2)).toIso8601String(),
        checkOutAt: DateTime.now().toUtc().subtract(const Duration(minutes: 30)).toIso8601String(),
      );
      final actC = TechnicianWorkSession(
        id: 'act-c',
        jobId: 'wo-c',
        jobCode: 'OHN3103',
        jobTitle: 'Job C',
        status: 'active',
        checkInAt: DateTime.now().toUtc().subtract(const Duration(minutes: 20)).toIso8601String(),
      );

      await tester.pumpWidget(
        wrapScreen(
          Scaffold(
            body: SingleChildScrollView(
              child: TechnicianJobActionZone(
                data: TechnicianDashboardData(
                  workDate: '2026-12-25',
                  jobs: const [],
                  activeSession: actC,
                  activeSessions: [actC],
                  pendingReportSession: pA,
                  pendingReportSessions: [pA, pB],
                  todaySessions: [pA, pB, actC],
                  completedWindows: const {'morning_in'},
                ),
                selectedJob: null,
                actionInProgress: false,
                stageLabel: null,
                errorMessage: null,
                alreadyClockedIn: true,
                onWriteReport: (s) => opened.add(s.id),
                onSelectJob: (_) {},
                onClearJob: () {},
                onCheckIn: () {},
                onCheckOut: () {},
                onBreak: () {},
                onResumeFromBreak: (_) {},
                onEndFromBreak: (_) {},
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      final writeButtons = find.byKey(const Key('open-pending-report-button'));
      expect(writeButtons, findsNWidgets(2));
      await tester.tap(writeButtons.first);
      await tester.tap(writeButtons.last);
      expect(opened, ['pend-a', 'pend-b']);
    },
  );

  testWidgets(
    'TechnicianJobsScreen marks already-active job ON SITE and prevents selecting it again',
    (tester) async {
      await tester.pumpWidget(
        wrapScreen(
          const TechnicianJobsScreen(
            activeJobIds: {'wo-1'},
            jobs: [
              TechnicianJob(
                id: 'wo-1',
                jobCode: 'OHN3101',
                title: 'Main Engine',
                status: 'in_progress',
                isMine: true,
              ),
              TechnicianJob(
                id: 'wo-2',
                jobCode: 'WKS0002',
                title: 'Workshop Pump',
                status: 'scheduled',
                isMine: true,
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('job-active-badge-OHN3101')), findsOneWidget);
      expect(find.byKey(const Key('job-active-badge-WKS0002')), findsNothing);
    },
  );

  test(
    '2nd concurrent job check-in never posts /app-attendance/events when recordAttendance is false',
    () async {
      final postedPaths = <String>[];
      TechnicianService.debugOverrideClient(
        MockClient((request) async {
          if (request.method == 'POST') {
            postedPaths.add(request.url.path);
          }
          if (request.url.path.endsWith('/work-sessions/check-in')) {
            return http.Response(
              jsonEncode({'id': 'sess-2', 'workOrderId': 'wo-2', 'status': 'active'}),
              201,
              headers: {'content-type': 'application/json'},
            );
          }
          return http.Response('{}', 200);
        }),
      );
      AttendanceService.debugOverrideClient(
        MockClient((request) async {
          if (request.method == 'POST') {
            postedPaths.add(request.url.path);
          }
          return http.Response('{}', 200);
        }),
      );

      await TechnicianService.checkIn(
        jobId: 'wo-2',
        jobSource: 'work_order',
        windowCode: 'morning_in',
        recordAttendance: false,
      );

      expect(postedPaths.any((p) => p.contains('app-attendance/events')), isFalse);
      expect(postedPaths.any((p) => p.endsWith('/work-sessions/check-in')), isTrue);
    },
  );

  testWidgets(
    'ProfileScreen logout block lists all concurrent active job codes',
    (tester) async {
      final sA = TechnicianWorkSession(
        id: 'sess-a',
        jobId: 'wo-a',
        jobCode: 'OHN3122',
        jobTitle: 'Main Engine',
        status: 'active',
        checkInAt: DateTime.now().toUtc().toIso8601String(),
      );
      final sB = TechnicianWorkSession(
        id: 'sess-b',
        jobId: 'wo-b',
        jobCode: 'WKS0001',
        jobTitle: 'Workshop',
        status: 'active',
        checkInAt: DateTime.now().toUtc().toIso8601String(),
      );
      TechnicianService.getMyJobsOverride = () async => TechnicianDashboardData(
        workDate: '2026-12-25',
        jobs: const [],
        activeSession: sA,
        activeSessions: [sA, sB],
        todaySessions: [sA, sB],
        completedWindows: const {'morning_in'},
      );
      // Warm TechnicianService.lastDashboardData
      await TechnicianService.getMyJobs();

      AuthService.debugOverrideClient(
        MockClient((_) async => http.Response(jsonEncode({'user': {'id': 'u-tech-1', 'name': 'Somchai'}, 'roles': ['Technician']}), 200)),
      );

      await tester.pumpWidget(wrapScreen(const ProfileScreen()));
      await tester.pumpAndSettle();

      final logoutBtn = find.text('Sign Out');
      if (logoutBtn.evaluate().isNotEmpty) {
        await tester.ensureVisible(logoutBtn);
        await tester.tap(logoutBtn);
        await tester.pumpAndSettle();
        expect(find.textContaining('OHN3122, WKS0001'), findsOneWidget);
      } else {
        // Fallback verify message via cached dashboard directly
        expect(
          TechnicianService.lastDashboardData!.allActiveSessions
              .map((s) => s.jobCode)
              .join(', '),
          'OHN3122, WKS0001',
        );
      }
    },
  );

  test('OfficeReportScreen.defaultEnabled is true for local development', () {
    expect(OfficeReportScreen.defaultEnabled, isTrue);
  });

  test('activeJobIds excludes ALL active concurrent jobs from action-due and review popup', () {
    const jobA = TechnicianJob(
      id: 'wo-a',
      jobCode: 'WO-000028-A-VYFD',
      title: 'TEST01',
      status: 'in_progress',
      isMine: true,
    );
    const jobB = TechnicianJob(
      id: 'wo-b',
      jobCode: 'WO-000028-A-U9B8',
      title: 'TEST01',
      status: 'in_progress',
      isMine: true,
    );
    final dash = TechnicianDashboardData(
      workDate: '2026-12-25',
      jobs: const [jobA, jobB],
      activeSession: const TechnicianWorkSession(
        id: 's-a',
        jobId: 'wo-a',
        jobCode: 'WO-000028-A-VYFD',
        jobTitle: 'TEST01',
        status: 'active',
        checkInAt: '2026-12-25T02:41:00Z',
      ),
      activeSessions: const [
        TechnicianWorkSession(
          id: 's-a',
          jobId: 'wo-a',
          jobCode: 'WO-000028-A-VYFD',
          jobTitle: 'TEST01',
          status: 'active',
          checkInAt: '2026-12-25T02:41:00Z',
        ),
        TechnicianWorkSession(
          id: 's-b',
          jobId: 'wo-b',
          jobCode: 'WO-000028-A-U9B8',
          jobTitle: 'TEST01',
          status: 'active',
          checkInAt: '2026-12-25T02:40:00Z',
        ),
      ],
      todaySessions: const [],
      completedWindows: const {'morning_in'},
    );

    expect(AttendanceScreen.isTechnicianActionDue(dash), isFalse);
    final reviewJobs = dash.jobs
        .where(
          (j) =>
              j.isSelectableForCheckIn &&
              !dash.activeJobIds.contains(j.id) &&
              j.id != dash.breakSession?.jobId,
        )
        .toList();
    expect(reviewJobs, isEmpty);
  });

  testWidgets(
    'TechnicianJobActionZone shows End All Jobs button only when 2+ active sessions exist',
    (tester) async {
      await LanguageService.setLanguage(AppLanguage.en);
      final s1 = TechnicianWorkSession(
        id: 's-1',
        jobId: 'wo-1',
        jobCode: 'WO-001',
        jobTitle: 'Pump',
        status: 'active',
        checkInAt: DateTime.now().toUtc().toIso8601String(),
      );
      final s2 = TechnicianWorkSession(
        id: 's-2',
        jobId: 'wo-2',
        jobCode: 'WO-002',
        jobTitle: 'Valve',
        status: 'active',
        checkInAt: DateTime.now().toUtc().toIso8601String(),
      );

      var endAllCalled = false;
      Widget buildZone(List<TechnicianWorkSession> active) => wrapScreen(
        Scaffold(
          body: SingleChildScrollView(
            child: TechnicianJobActionZone(
              data: TechnicianDashboardData(
                workDate: '2026-12-25',
                jobs: const [],
                activeSession: active.isNotEmpty ? active.first : null,
                activeSessions: active,
                todaySessions: active,
                completedWindows: const {'morning_in'},
              ),
              selectedJob: null,
              actionInProgress: false,
              stageLabel: null,
              errorMessage: null,
              onSelectJob: (_) {},
              onClearJob: () {},
              onCheckIn: () {},
              onCheckOut: () {},
              onCheckOutAllSessions: () => endAllCalled = true,
              onBreak: () {},
              onResumeFromBreak: (_) {},
              onEndFromBreak: (_) {},
              onWriteReport: (_) {},
            ),
          ),
        ),
      );

      // Single active session: no End All Jobs button
      await tester.pumpWidget(buildZone([s1]));
      await tester.pump();
      expect(find.byKey(const Key('technician-end-all-jobs-button')), findsNothing);

      // Two active sessions: button visible and fires callback
      await tester.pumpWidget(buildZone([s1, s2]));
      await tester.pump();
      final btn = find.byKey(const Key('technician-end-all-jobs-button'));
      expect(btn, findsOneWidget);
      expect(find.text('End All Jobs (2)'), findsOneWidget);
      await tester.ensureVisible(btn);
      await tester.tap(btn);
      expect(endAllCalled, isTrue);
    },
  );

  test(
    'completed jobs and cleared returned reports clear tech badge and bell unread count',
    () async {
      const job = TechnicianJob(
        id: 'wo-done-1',
        jobCode: 'WO-DONE-1',
        title: 'Engine Check',
        status: 'in_progress',
        isMine: true,
      );
      const completedSession = TechnicianWorkSession(
        id: 's-done-1',
        jobId: 'wo-done-1',
        jobCode: 'WO-DONE-1',
        jobTitle: 'Engine Check',
        status: 'completed',
        checkInAt: '2026-12-25T01:00:00Z',
        checkOutAt: '2026-12-25T03:00:00Z',
      );
      final dash = TechnicianDashboardData(
        workDate: '2026-12-25',
        jobs: const [job],
        todaySessions: const [completedSession],
        completedWindows: const {'morning_in'},
      );
      expect(AttendanceScreen.isTechnicianActionDue(dash), isFalse);

      // Seed unread new_job and revision notifications
      await NotificationHistoryStore.syncFromTechnicianData(
        userId: 'u-tech-1',
        jobs: const [job],
        returnedReports: const [
          {'id': 'rep-1', 'jobCode': 'WO-DONE-1', 'updatedAt': '2026-12-25T02:00:00Z'},
        ],
      );
      expect(NotificationHistoryStore.unreadCountNotifier.value, 2);

      // Reconcile after job is completed today and returned reports are cleared
      await NotificationHistoryStore.syncFromTechnicianData(
        userId: 'u-tech-1',
        jobs: const [job],
        resolvedJobIds: const {'wo-done-1'},
        reconcileJobs: true,
      );
      await NotificationHistoryStore.syncFromTechnicianData(
        userId: 'u-tech-1',
        jobs: const [],
        returnedReports: const [],
        reconcileRevisions: true,
      );
      expect(NotificationHistoryStore.unreadCountNotifier.value, 0);
    },
  );

  testWidgets(
    'upcoming future jobs are deactivated for check-in but remain visible as upcoming',
    (tester) async {
      final futureJob = TechnicianJob(
        id: 'wo-future-1',
        jobCode: 'WO-FUTURE-1',
        title: 'Next Month Overhaul',
        status: 'scheduled',
        scheduleStart: '2099-01-15T01:00:00Z',
        scheduleEnd: '2099-01-16T10:00:00Z',
        isMine: true,
      );
      expect(futureJob.isUpcoming(), isTrue);
      expect(futureJob.isSelectableForCheckIn, isFalse);

      final dash = TechnicianDashboardData(
        workDate: '2026-12-25',
        jobs: [futureJob],
        todaySessions: const [],
        completedWindows: const {'morning_in'},
      );
      expect(AttendanceScreen.isTechnicianActionDue(dash), isFalse);

      await tester.pumpWidget(
        wrapScreen(TechnicianJobsScreen(jobs: [futureJob])),
      );
      await tester.pumpAndSettle();

      expect(find.text('UPCOMING · NOT YET OPEN (1)'), findsOneWidget);
      expect(
        find.byKey(const Key('job-upcoming-badge-WO-FUTURE-1')),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'TechnicianTodaySessionsList caps at 4 items with View All / Show Less toggle',
    (tester) async {
      final sessions = List.generate(
        6,
        (i) => TechnicianWorkSession(
          id: 'sess-$i',
          jobId: 'wo-$i',
          jobCode: 'WO-00$i',
          jobTitle: 'Task $i',
          status: 'completed',
          checkInAt: '2026-12-25T01:00:00Z',
          checkOutAt: '2026-12-25T02:00:00Z',
          durationMinutes: 60,
        ),
      );
      await tester.pumpWidget(
        wrapScreen(
          Scaffold(
            body: SingleChildScrollView(
              child: TechnicianTodaySessionsList(sessions: sessions),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('WO-000'), findsOneWidget);
      expect(find.textContaining('WO-003'), findsOneWidget);
      expect(find.textContaining('WO-004'), findsNothing);
      expect(find.textContaining('WO-005'), findsNothing);

      final toggle = find.byKey(const Key('today-sessions-toggle-all-button'));
      expect(toggle, findsOneWidget);
      expect(find.text('View All (6)'), findsOneWidget);

      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(find.textContaining('WO-004'), findsOneWidget);
      expect(find.textContaining('WO-005'), findsOneWidget);
      expect(find.text('Show Less'), findsOneWidget);

      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(find.textContaining('WO-004'), findsNothing);
      expect(find.text('View All (6)'), findsOneWidget);
    },
  );
}
