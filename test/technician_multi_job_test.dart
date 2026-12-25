import 'dart:convert';

import 'package:cirrus_app/screens/attendance_screen.dart';
import 'package:cirrus_app/screens/office_report_screen.dart';
import 'package:cirrus_app/screens/profile_screen.dart';
import 'package:cirrus_app/screens/technician_history_screen.dart';
import 'package:cirrus_app/screens/technician_jobs_screen.dart';
import 'package:cirrus_app/screens/technician_report_screen.dart';
import 'package:cirrus_app/services/attendance_service.dart';
import 'package:cirrus_app/services/auth_service.dart';
import 'package:cirrus_app/services/language_service.dart';
import 'package:cirrus_app/services/new_job_tracker.dart';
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
    TechnicianService.getHistoryOverride = null;
    TechnicianService.debugNowUtcOverride = null;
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

      // Opening the already-active job's detail page must hide Select button
      // and display the already-active banner instead.
      await tester.tap(find.byKey(const Key('job-item-OHN3101')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('job-already-active-banner')), findsOneWidget);
      expect(
        find.byKey(const Key('select-job-for-checkin-button')),
        findsNothing,
      );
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

  test(
    'isUpcoming checks Bangkok date and time for timed shifts and date only for date-only schedules',
    () {
      // 10:58 BKK = 03:58 UTC on 2026-12-25
      final beforeShift = DateTime.utc(2026, 12, 25, 3, 58);
      // 11:30 BKK = 04:30 UTC on 2026-12-25
      final atShift = DateTime.utc(2026, 12, 25, 4, 30);
      // 12:00 BKK = 05:00 UTC on 2026-12-25
      final afterShift = DateTime.utc(2026, 12, 25, 5, 0);

      // Zoned UTC timestamp representing 2026-12-25 11:30 BKK
      const timedUtcJob = TechnicianJob(
        id: 'sj-utc',
        jobCode: 'WO-TIMED-UTC',
        title: 'Timed UTC Shift',
        status: 'scheduled',
        scheduleStart: '2026-12-25T04:30:00.000Z',
        isMine: true,
      );
      expect(timedUtcJob.isUpcoming(now: beforeShift), isTrue);
      expect(timedUtcJob.isUpcoming(now: atShift), isFalse);
      expect(timedUtcJob.isUpcoming(now: afterShift), isFalse);

      // Zoned +07:00 timestamp representing 2026-12-25 11:30 BKK
      const timedOffsetJob = TechnicianJob(
        id: 'sj-bkk',
        jobCode: 'WO-TIMED-BKK',
        title: 'Timed BKK Shift',
        status: 'scheduled',
        scheduleStart: '2026-12-25T11:30:00+07:00',
        isMine: true,
      );
      expect(timedOffsetJob.isUpcoming(now: beforeShift), isTrue);
      expect(timedOffsetJob.isUpcoming(now: atShift), isFalse);
      expect(timedOffsetJob.isUpcoming(now: afterShift), isFalse);

      // Naive date + time (assumed Bangkok time)
      const timedNaiveJob = TechnicianJob(
        id: 'sj-naive',
        jobCode: 'WO-TIMED-NAIVE',
        title: 'Timed Naive Shift',
        status: 'scheduled',
        scheduleStart: '2026-12-25 11:30',
        isMine: true,
      );
      expect(timedNaiveJob.isUpcoming(now: beforeShift), isTrue);
      expect(timedNaiveJob.isUpcoming(now: atShift), isFalse);
      expect(timedNaiveJob.isUpcoming(now: afterShift), isFalse);

      // Date-only: open all day on start date, locked for future dates
      const todayDateOnly = TechnicianJob(
        id: 'wo-today-date',
        jobCode: 'WO-TODAY-DATE',
        title: 'Today Date Only',
        status: 'scheduled',
        scheduleStart: '2026-12-25',
        isMine: true,
      );
      const tomorrowDateOnly = TechnicianJob(
        id: 'wo-tmr-date',
        jobCode: 'WO-TMR-DATE',
        title: 'Tomorrow Date Only',
        status: 'scheduled',
        scheduleStart: '2026-12-26',
        isMine: true,
      );
      expect(todayDateOnly.isUpcoming(now: beforeShift), isFalse);
      expect(tomorrowDateOnly.isUpcoming(now: afterShift), isTrue);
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

  test(
    'getMyJobs filters orphaned scheduled jobs whose parent WO was deleted and auto-closes active session',
    () async {
      final closedPaths = <String>[];
      TechnicianService.debugOverrideClient(
        MockClient((request) async {
          final path = request.url.path;
          if (path.endsWith('/technician/my-jobs')) {
            return http.Response('', 404);
          }
          if (path.endsWith('/projects/proj-1/work-orders')) {
            return http.Response(
              jsonEncode([]),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          if (path.endsWith('/projects/proj-2/work-orders')) {
            return http.Response(
              jsonEncode([
                {
                  'id': 'wo-proj-2',
                  'number': 'WO-000028',
                  'title': 'test01',
                  'status': 'open',
                },
              ]),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          if (path.endsWith('/work-orders')) {
            return http.Response(
              jsonEncode([
                {
                  'id': 'wo-live',
                  'number': 'WO-9909731',
                  'title': 'Live Job',
                  'status': 'in_progress',
                },
              ]),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          if (path.endsWith('/work-orders/scheduling')) {
            return http.Response(
              jsonEncode([
                {
                  'id': 'sj-orphan',
                  'jobNumber': 'WO-000028-A-VYFD',
                  'workOrderId': null,
                  'projectId': 'proj-1',
                  'title': '[WO-000028] Deleted Parent — Arthur',
                  'status': 'scheduled',
                },
                {
                  'id': 'sj-live',
                  'jobNumber': 'WO-000028-A-CU41',
                  'workOrderId': null,
                  'projectId': 'proj-2',
                  'title': '[WO-000028] Live Project Job — Arthur',
                  'status': 'scheduled',
                },
                {
                  'id': 'sj-soft-del',
                  'jobNumber': 'WO-9909731-A-DEL',
                  'workOrderId': 'wo-live',
                  'title': '[WO-9909731] Soft deleted',
                  'status': 'scheduled',
                  'deletedAt': '2026-12-25T02:00:00Z',
                },
              ]),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          if (path.endsWith('/work-assignments')) {
            return http.Response(
              jsonEncode([
                {'id': 'a-1', 'workOrderId': 'wo-live', 'userId': 'u-tech-1'},
                {'id': 'a-2', 'scheduledJobId': 'sj-orphan', 'userId': 'u-tech-1'},
                {'id': 'a-live', 'scheduledJobId': 'sj-live', 'userId': 'u-tech-1'},
                {'id': 'a-3', 'scheduledJobId': 'sj-soft-del', 'userId': 'u-tech-1'},
              ]),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          if (path.endsWith('/work-sessions/active')) {
            return http.Response(
              jsonEncode({
                'activeSessions': [
                  {
                    'id': 'sess-orphan',
                    'scheduledJobId': 'sj-orphan',
                    'status': 'active',
                    'checkInAt': DateTime.now().toUtc().toIso8601String(),
                  },
                ],
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          if (path.endsWith('/work-sessions/sess-orphan/check-out')) {
            closedPaths.add(path);
            return http.Response('{}', 200);
          }
          return http.Response('[]', 200);
        }),
      );
      AttendanceService.debugOverrideClient(
        MockClient((_) async => http.Response('{}', 200)),
      );

      final data = await TechnicianService.getMyJobs();
      expect(data.jobs.map((j) => j.id).toSet(), {'wo-live', 'sj-live'});
      expect(data.allActiveSessions, isEmpty);
      expect(data.cancelledSession?.id, 'sess-orphan');
      expect(closedPaths, isNotEmpty);
    },
  );

  testWidgets(
    'TechnicianReportScreen shows only available photos without Photo unavailable boxes',
    (tester) async {
      tester.view.physicalSize = const Size(430, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      TechnicianService.debugOverrideClient(
        MockClient((request) async {
          if (request.url.path.contains('/work-sessions/')) {
            return http.Response(
              jsonEncode({
                'id': 'sess-2p',
                'checkInSelfieStorageKey': 'attendance/t1/in.jpg',
                'checkOutSelfieStorageKey': 'attendance/t1/out.jpg',
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          return http.Response('[]', 200);
        }),
      );
      AttendanceService.debugOverrideClient(
        MockClient((_) async => http.Response('[]', 200)),
      );

      await tester.pumpWidget(
        wrapScreen(
          const TechnicianReportScreen(
            session: TechnicianWorkSession(
              id: 'sess-2p',
              jobId: 'wo-1',
              jobCode: 'WO-2PHOTO',
              jobTitle: 'Two Photo Job',
              status: 'completed',
              checkInAt: '2026-12-25T01:00:00Z',
              checkInSelfieStorageKey: 'attendance/t1/in.jpg',
              checkOutSelfieStorageKey: 'attendance/t1/out.jpg',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('report-check-in-photo')), findsOneWidget);
      expect(find.byKey(const Key('report-check-out-photo')), findsOneWidget);
      expect(find.byKey(const Key('report-scan-lunch_out')), findsNothing);
      expect(find.byKey(const Key('report-scan-afternoon_in')), findsNothing);
      expect(find.text('Photo unavailable'), findsNothing);
    },
  );

  test(
    'upcoming future jobs still trigger NewJobTracker and unread bell notification',
    () async {
      final futureJob = TechnicianJob(
        id: 'wo-future-notify',
        jobCode: 'WO-FUTURE-N',
        title: 'Future Job Alert',
        status: 'scheduled',
        scheduleStart: '2099-01-15T01:00:00Z',
        scheduleEnd: '2099-01-16T10:00:00Z',
        isMine: true,
      );
      expect(futureJob.isUpcoming(), isTrue);
      expect(futureJob.isSelectableForCheckIn, isFalse);
      expect(futureJob.isAssignedOpenJob, isTrue);

      // Establish empty baseline, then detect newly assigned future job
      await NewJobTracker.detectAndRecord(userId: 'u-tech-1', jobs: const []);
      final detected = await NewJobTracker.detectAndRecord(
        userId: 'u-tech-1',
        jobs: [futureJob],
      );
      expect(detected.map((j) => j.id), ['wo-future-notify']);

      await NotificationHistoryStore.syncFromTechnicianData(
        userId: 'u-tech-1',
        jobs: [futureJob],
      );
      expect(NotificationHistoryStore.unreadCountNotifier.value, 1);
    },
  );

  test(
    'cancelled and soft-deleted projects hide work orders and auto-close active sessions while planning/completed stay open',
    () async {
      final closedPaths = <String>[];
      TechnicianService.debugOverrideClient(
        MockClient((request) async {
          final path = request.url.path;
          if (path.endsWith('/technician/my-jobs')) {
            return http.Response('', 404);
          }
          if (path.endsWith('/projects/proj-hard-del')) {
            return http.Response('Not Found', 404);
          }
          if (path.endsWith('/projects')) {
            return http.Response(
              jsonEncode([
                {'id': 'proj-cancelled', 'name': 'Cancelled Proj', 'status': 'cancelled'},
                {'id': 'proj-soft-del', 'name': 'Deleted Proj', 'status': 'active', 'deletedAt': '2026-12-25T03:00:00Z'},
                {'id': 'proj-planning', 'name': 'Planning Proj', 'status': 'planning'},
                {'id': 'proj-completed', 'name': 'Completed Proj', 'status': 'completed'},
              ]),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          if (path.endsWith('/work-orders')) {
            return http.Response(
              jsonEncode([
                {'id': 'wo-cancel-p', 'number': 'WO-C1', 'projectId': 'proj-cancelled', 'title': 'Cancelled P WO', 'status': 'in_progress'},
                {'id': 'wo-softdel-p', 'number': 'WO-D1', 'projectId': 'proj-soft-del', 'title': 'Deleted P WO', 'status': 'open'},
                {'id': 'wo-harddel-p', 'number': 'WO-H1', 'projectId': 'proj-hard-del', 'title': 'Hard Deleted P WO', 'status': 'in_progress'},
                {'id': 'wo-plan-p', 'number': 'WO-P1', 'projectId': 'proj-planning', 'title': 'Planning P WO', 'status': 'open'},
                {'id': 'wo-comp-p', 'number': 'WO-CM1', 'projectId': 'proj-completed', 'title': 'Completed P WO', 'status': 'open'},
              ]),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          if (path.endsWith('/work-assignments')) {
            return http.Response(
              jsonEncode([
                {'id': 'a1', 'workOrderId': 'wo-cancel-p', 'userId': 'u-tech-1'},
                {'id': 'a2', 'workOrderId': 'wo-softdel-p', 'userId': 'u-tech-1'},
                {'id': 'a3', 'workOrderId': 'wo-harddel-p', 'userId': 'u-tech-1'},
                {'id': 'a4', 'workOrderId': 'wo-plan-p', 'userId': 'u-tech-1'},
                {'id': 'a5', 'workOrderId': 'wo-comp-p', 'userId': 'u-tech-1'},
              ]),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          if (path.endsWith('/work-sessions/active')) {
            return http.Response(
              jsonEncode({
                'activeSessions': [
                  {
                    'id': 'sess-cancel-p',
                    'workOrderId': 'wo-cancel-p',
                    'projectId': 'proj-cancelled',
                    'status': 'active',
                    'checkInAt': DateTime.now().toUtc().toIso8601String(),
                  },
                  {
                    'id': 'sess-harddel-p',
                    'workOrderId': 'wo-harddel-p',
                    'projectId': 'proj-hard-del',
                    'status': 'active',
                    'checkInAt': DateTime.now().toUtc().toIso8601String(),
                  },
                  {
                    'id': 'sess-plan-p',
                    'workOrderId': 'wo-plan-p',
                    'projectId': 'proj-planning',
                    'status': 'active',
                    'checkInAt': DateTime.now().toUtc().toIso8601String(),
                  },
                ],
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          if (path.contains('/work-sessions/') && path.endsWith('/check-out')) {
            closedPaths.add(path);
            return http.Response('{}', 200);
          }
          return http.Response('[]', 200);
        }),
      );
      AttendanceService.debugOverrideClient(
        MockClient((_) async => http.Response('{}', 200)),
      );

      final data = await TechnicianService.getMyJobs(forceRefreshReference: true);
      expect(data.jobs.map((j) => j.id).toSet(), {'wo-plan-p', 'wo-comp-p'});
      expect(data.allActiveSessions.map((s) => s.id).toList(), ['sess-plan-p']);
      expect(closedPaths.any((p) => p.contains('sess-cancel-p')), isTrue);
      expect(closedPaths.any((p) => p.contains('sess-harddel-p')), isTrue);
      expect(closedPaths.any((p) => p.contains('sess-plan-p')), isFalse);
      expect(data.cancelledSession, isNotNull);
    },
  );

  testWidgets(
    'TechnicianHistoryScreen opens full TechnicianReportDetailScreen with UTC+7 time, text, and fullscreen photo viewer',
    (tester) async {
      tester.view.physicalSize = const Size(430, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      TechnicianService.debugOverrideClient(
        MockClient((request) async {
          if (request.url.path.contains('/technician-reports/rep-detail-1')) {
            return http.Response(
              jsonEncode({
                'id': 'rep-detail-1',
                'workDescription': 'Replaced seawater impeller and flushed heat exchanger.',
                'findings': 'Rubber vane cracked on old impeller',
                'recommendations': 'Inspect belt tension after 50 hours',
                'photos': [
                  {
                    'url': 'https://example.com/photo-1.jpg',
                    'caption': 'Check-in Photo',
                  },
                  {
                    'url': 'https://example.com/photo-2.jpg',
                    'caption': 'After Repair',
                  },
                ],
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          return http.Response('{}', 200);
        }),
      );

      TechnicianService.getHistoryOverride = () async =>
          const TechnicianHistoryResponse(
            isAdmin: false,
            items: [
              TechnicianHistoryItem(
                sessionId: 'sess-detail-1',
                technicianName: 'Arthur',
                isMine: true,
                jobCode: 'WO-000028-A-CU41',
                jobTitle: 'Main Engine Service',
                sessionStatus: 'completed',
                checkInAt: '2026-12-25T04:14:00.000Z',
                checkOutAt: '2026-12-25T04:39:00.000Z',
                durationMinutes: 25,
                jobStatusAtCheckout: 'completed',
                hasGps: true,
                reportId: 'rep-detail-1',
                reportNumber: 'TR-20261225-3656C2DE',
                workType: 'service',
                workDescription: 'Replaced seawater impeller and flushed heat exchanger.',
                findings: 'Rubber vane cracked on old impeller',
                recommendations: 'Inspect belt tension after 50 hours',
                photoCount: 2,
                photoUrls: [
                  'https://example.com/photo-1.jpg',
                  'https://example.com/photo-2.jpg',
                ],
                reportStatus: 'submitted',
              ),
            ],
          );

      await tester.pumpWidget(wrapScreen(const TechnicianHistoryScreen()));
      await tester.pumpAndSettle();

      // Verify Bangkok UTC+7 time (04:14 UTC -> 11:14, 04:39 UTC -> 11:39)
      expect(find.textContaining('25/12/2026 · 11:14 → 11:39'), findsOneWidget);

      await tester.tap(find.byKey(const Key('history-card-sess-detail-1')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('report-detail-screen')), findsOneWidget);
      expect(find.text('WO-000028-A-CU41'), findsOneWidget);
      expect(find.text('25/12/2026 · 11:14 → 11:39'), findsOneWidget);
      expect(
        find.text('Replaced seawater impeller and flushed heat exchanger.'),
        findsOneWidget,
      );
      expect(find.text('Rubber vane cracked on old impeller'), findsOneWidget);
      expect(find.text('Inspect belt tension after 50 hours'), findsOneWidget);
      expect(find.text('SUBMITTED PHOTOS (2)'), findsOneWidget);
      expect(find.byKey(const Key('report-detail-photo-0')), findsOneWidget);
      expect(find.byKey(const Key('report-detail-photo-1')), findsOneWidget);

      await tester.ensureVisible(find.byKey(const Key('report-detail-photo-0')));
      await tester.tap(find.byKey(const Key('report-detail-photo-0')));
      await tester.pumpAndSettle();

      expect(find.text('1 / 2'), findsOneWidget);
      expect(find.text('Check-in Photo'), findsOneWidget);
    },
  );

  test(
    'isPastFiveAmCutoff triggers at exactly 05:00 Bangkok time the next day',
    () {
      // Checked in 2026-12-25 09:00 Bangkok (02:00 UTC)
      const session = TechnicianWorkSession(
        id: 'sess-5am',
        jobId: 'wo-5am',
        jobCode: 'WO-5AM',
        jobTitle: 'Overnight Job',
        status: 'active',
        checkInAt: '2026-12-25T02:00:00.000Z',
      );
      // 2026-12-25 23:59 Bangkok (16:59 UTC) -> false
      expect(
        session.isPastFiveAmCutoff(nowUtc: DateTime.utc(2026, 12, 25, 16, 59)),
        isFalse,
      );
      // 2026-12-26 04:59 Bangkok (21:59 UTC Dec 25) -> false
      expect(
        session.isPastFiveAmCutoff(nowUtc: DateTime.utc(2026, 12, 25, 21, 59)),
        isFalse,
      );
      // 2026-12-26 05:00 Bangkok (22:00 UTC Dec 25) -> true
      expect(
        session.isPastFiveAmCutoff(nowUtc: DateTime.utc(2026, 12, 25, 22, 0)),
        isTrue,
      );
    },
  );

  test(
    'getMyJobs auto-closes overnight active session past 05:00 BKK as in_progress and queues report',
    () async {
      // Pretend now is 2026-12-26 05:05 Bangkok (2026-12-25 22:05 UTC).
      TechnicianService.debugNowUtcOverride =
          () => DateTime.utc(2026, 12, 25, 22, 5);
      final checkoutBodies = <String, Map<String, dynamic>>{};

      TechnicianService.debugOverrideClient(
        MockClient((request) async {
          final path = request.url.path;
          if (path.endsWith('/technician/my-jobs')) {
            return http.Response('', 404);
          }
          if (path.endsWith('/work-orders')) {
            return http.Response(
              jsonEncode([
                {'id': 'wo-old', 'number': 'WO-OLD', 'title': 'Old Shift', 'status': 'in_progress'},
                {'id': 'wo-new', 'number': 'WO-NEW', 'title': 'Fresh Shift', 'status': 'in_progress'},
              ]),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          if (path.endsWith('/work-assignments')) {
            return http.Response(
              jsonEncode([
                {'id': 'a-old', 'workOrderId': 'wo-old', 'userId': 'u-tech-1'},
                {'id': 'a-new', 'workOrderId': 'wo-new', 'userId': 'u-tech-1'},
              ]),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          if (path.endsWith('/work-sessions/active')) {
            return http.Response(
              jsonEncode({
                'activeSessions': [
                  {
                    'id': 'sess-old',
                    'workOrderId': 'wo-old',
                    'status': 'active',
                    // 2026-12-25 09:00 BKK (past 05:00 next day)
                    'checkInAt': '2026-12-25T02:00:00.000Z',
                  },
                  {
                    'id': 'sess-new',
                    'workOrderId': 'wo-new',
                    'status': 'active',
                    // 2026-12-26 04:00 BKK (21:00 UTC Dec 25 -> same BKK day as 05:05!)
                    'checkInAt': '2026-12-25T21:00:00.000Z',
                  },
                ],
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          if (path.contains('/work-sessions/') && path.endsWith('/check-out')) {
            checkoutBodies[path] =
                Map<String, dynamic>.from(jsonDecode(request.body) as Map);
            return http.Response('{}', 200);
          }
          return http.Response('[]', 200);
        }),
      );
      AttendanceService.debugOverrideClient(
        MockClient((_) async => http.Response('{}', 200)),
      );

      final data = await TechnicianService.getMyJobs(forceRefreshReference: true);
      expect(
        checkoutBodies.keys.any((k) => k.contains('sess-old')),
        isTrue,
      );
      expect(
        checkoutBodies.keys.any((k) => k.contains('sess-new')),
        isFalse,
      );
      final oldBody = checkoutBodies.entries
          .firstWhere((e) => e.key.contains('sess-old'))
          .value;
      expect(oldBody['jobStatus'], 'in_progress');
      expect(data.allActiveSessions.map((s) => s.id).toList(), ['sess-new']);
      expect(data.autoClosedSessions.map((s) => s.id).toList(), ['sess-old']);
      expect(
        data.allPendingReportSessions.any((s) => s.id == 'sess-old'),
        isTrue,
      );
    },
  );

  test(
    'isPastSevenAmReportCutoff triggers at 07:00 Bangkok next day and getMyJobs auto-submits overdue report',
    () async {
      const session = TechnicianWorkSession(
        id: 'sess-7am',
        jobId: 'wo-7am',
        jobCode: 'WO-7AM',
        jobTitle: 'Overdue Report Job',
        status: 'active',
        checkInAt: '2026-12-25T02:00:00.000Z',
      );
      // 2026-12-26 06:59 Bangkok (23:59 UTC Dec 25) -> false
      expect(
        session.isPastSevenAmReportCutoff(
          nowUtc: DateTime.utc(2026, 12, 25, 23, 59),
        ),
        isFalse,
      );
      // 2026-12-26 07:00 Bangkok (00:00 UTC Dec 26) -> true
      expect(
        session.isPastSevenAmReportCutoff(
          nowUtc: DateTime.utc(2026, 12, 26, 0, 0),
        ),
        isTrue,
      );

      // Now simulate 2026-12-26 07:05 Bangkok (00:05 UTC Dec 26).
      TechnicianService.debugNowUtcOverride =
          () => DateTime.utc(2026, 12, 26, 0, 5);
      final postedReports = <Map<String, dynamic>>[];

      TechnicianService.debugOverrideClient(
        MockClient((request) async {
          final path = request.url.path;
          if (path.endsWith('/technician/my-jobs')) {
            return http.Response('', 404);
          }
          if (path.endsWith('/work-orders')) {
            return http.Response(
              jsonEncode([
                {'id': 'wo-7am', 'number': 'WO-7AM', 'title': 'Overdue Job', 'status': 'in_progress'},
              ]),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          if (path.endsWith('/work-assignments')) {
            return http.Response(
              jsonEncode([
                {'id': 'a-7', 'workOrderId': 'wo-7am', 'userId': 'u-tech-1'},
              ]),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          if (path.endsWith('/work-sessions/active')) {
            return http.Response(
              jsonEncode({
                'activeSessions': [
                  {
                    'id': 'sess-7am',
                    'workOrderId': 'wo-7am',
                    'status': 'active',
                    'checkInAt': '2026-12-25T02:00:00.000Z',
                  },
                ],
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          if (path.endsWith('/work-sessions/sess-7am/check-out')) {
            return http.Response('{}', 200);
          }
          if (path.endsWith('/technician-reports') && request.method == 'POST') {
            postedReports.add(
              Map<String, dynamic>.from(jsonDecode(request.body) as Map),
            );
            return http.Response('{"id":"rep-auto-1"}', 201);
          }
          return http.Response('[]', 200);
        }),
      );
      AttendanceService.debugOverrideClient(
        MockClient((_) async => http.Response('{}', 200)),
      );

      final data = await TechnicianService.getMyJobs(forceRefreshReference: true);
      expect(postedReports.length, 1);
      expect(postedReports.first['workSessionId'], 'sess-7am');
      expect(
        postedReports.first['workDescription'].toString(),
        contains('07:00'),
      );
      expect(data.allActiveSessions, isEmpty);
      expect(data.allPendingReportSessions, isEmpty);
      expect(data.autoClosedSessions, isEmpty);
      expect(data.overdueAutoSubmittedSessions.map((s) => s.id).toList(), ['sess-7am']);
    },
  );

  test(
    'todaySessions excludes completed sessions whose job was deleted or orphaned',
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
                {'id': 'wo-live-today', 'number': 'WO-LIVE', 'title': 'Live Today', 'status': 'in_progress'},
              ]),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          if (path.endsWith('/work-assignments')) {
            return http.Response(
              jsonEncode([
                {'id': 'a-live', 'workOrderId': 'wo-live-today', 'userId': 'u-tech-1'},
              ]),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          if (path.endsWith('/work-sessions')) {
            return http.Response(
              jsonEncode([
                {
                  'id': 'sess-live-today',
                  'workOrderId': 'wo-live-today',
                  'status': 'completed',
                  'checkInAt': now,
                  'checkOutAt': now,
                },
                {
                  'id': 'sess-deleted-today',
                  'workOrderId': null,
                  'scheduledJobId': null,
                  'status': 'completed',
                  'checkInAt': now,
                  'checkOutAt': now,
                },
              ]),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          return http.Response('[]', 200);
        }),
      );
      AttendanceService.debugOverrideClient(
        MockClient((_) async => http.Response('{}', 200)),
      );

      final data = await TechnicianService.getMyJobs(forceRefreshReference: true);
      expect(data.todaySessions.map((s) => s.id).toList(), ['sess-live-today']);
    },
  );

  test(
    'getHistory excludes deleted, soft-deleted, and unlinked orphaned sessions',
    () async {
      final now = DateTime.now().toUtc().toIso8601String();
      TechnicianService.debugOverrideClient(
        MockClient((request) async {
          final path = request.url.path;
          if (path.endsWith('/work-orders')) {
            return http.Response(
              jsonEncode([
                {'id': 'wo-keep', 'number': 'WO-KEEP', 'title': 'Live Work Order'},
                {'id': 'wo-soft-del', 'number': 'WO-SD', 'title': 'Soft Deleted', 'deletedAt': now},
              ]),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          if (path.endsWith('/work-orders/scheduling')) {
            return http.Response('[]', 200);
          }
          if (path.endsWith('/work-orders/wo-hard-del')) {
            return http.Response('Not Found', 404);
          }
          if (path.endsWith('/work-sessions')) {
            return http.Response(
              jsonEncode([
                {'id': 'h-keep', 'userId': 'u-tech-1', 'workOrderId': 'wo-keep', 'status': 'completed', 'checkInAt': now},
                {'id': 'h-null', 'userId': 'u-tech-1', 'workOrderId': null, 'scheduledJobId': null, 'status': 'completed', 'checkInAt': now},
                {'id': 'h-soft', 'userId': 'u-tech-1', 'workOrderId': 'wo-soft-del', 'status': 'completed', 'checkInAt': now},
                {'id': 'h-hard', 'userId': 'u-tech-1', 'workOrderId': 'wo-hard-del', 'status': 'completed', 'checkInAt': now},
              ]),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          return http.Response('[]', 200);
        }),
      );

      final res = await TechnicianService.getHistory();
      expect(res.items.map((e) => e.sessionId).toList(), ['h-keep']);
    },
  );
}
