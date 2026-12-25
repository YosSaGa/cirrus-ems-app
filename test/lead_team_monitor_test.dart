import 'dart:convert';

import 'package:cirrus_app/screens/lead_team_monitor_screen.dart';
import 'package:cirrus_app/services/auth_service.dart';
import 'package:cirrus_app/services/language_service.dart';
import 'package:cirrus_app/services/technician_service.dart';
import 'package:cirrus_app/theme/app_theme.dart';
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
      'ems.authToken': 'lead-token',
      'ems.user': jsonEncode({'id': 'u-lead', 'name': 'Lead Arthur'}),
      'ems.roles': jsonEncode(['Lead Technician']),
    });
    await LanguageService.setLanguage(AppLanguage.en);
  });

  tearDown(() {
    TechnicianService.debugResetClient();
    TechnicianService.getLeadTeamOverviewOverride = null;
  });

  Widget wrap(Widget child) =>
      MaterialApp(theme: AppTheme.light(), home: child);

  test('hasLeadTechnicianRole grants access only to Lead Technician and Admin', () {
    expect(AuthService.hasLeadTechnicianRole(['Lead Technician']), isTrue);
    expect(AuthService.hasLeadTechnicianRole(['lead_technician']), isTrue);
    expect(AuthService.hasLeadTechnicianRole(['lead-technician']), isTrue);
    expect(AuthService.hasLeadTechnicianRole(['Admin']), isTrue);
    expect(AuthService.hasLeadTechnicianRole(['Technician']), isFalse);
    expect(AuthService.hasLeadTechnicianRole(['Employee']), isFalse);
  });

  test('getLeadTeamOverview computes progress %, counts, and crew statuses', () async {
    final now = DateTime.now().toUtc().toIso8601String();
    TechnicianService.debugOverrideClient(
      MockClient((request) async {
        final path = request.url.path;
        if (path.endsWith('/projects')) {
          return http.Response(
            jsonEncode([
              {'id': 'p1', 'name': 'M/Y Solaris', 'status': 'active'},
              {'id': 'p-cancel', 'name': 'Cancelled Boat', 'status': 'cancelled'},
            ]),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        if (path.endsWith('/work-orders')) {
          return http.Response(
            jsonEncode([
              {
                'id': 'wo-1',
                'number': 'WO-1001',
                'title': 'Engine Service',
                'projectId': 'p1',
                'status': 'in_progress',
                'progressPercent': 65,
              },
              {
                'id': 'wo-2',
                'number': 'WO-1002',
                'title': 'Hull Check',
                'projectId': 'p1',
                'status': 'completed',
              },
              {
                'id': 'wo-3',
                'number': 'WO-1003',
                'title': 'Bilge Pump',
                'projectId': 'p1',
                'status': 'in_progress',
              },
              {
                'id': 'wo-cancel',
                'number': 'WO-9999',
                'title': 'Hidden Cancelled',
                'projectId': 'p-cancel',
                'status': 'open',
              },
            ]),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        if (path.endsWith('/work-orders/scheduling')) {
          return http.Response('[]', 200);
        }
        if (path.endsWith('/work-assignments')) {
          return http.Response(
            jsonEncode([
              {'id': 'a1', 'workOrderId': 'wo-1', 'employeeName': 'Arthur'},
              {'id': 'a2', 'workOrderId': 'wo-2', 'employeeName': 'John'},
              {'id': 'a3', 'workOrderId': 'wo-3', 'employeeName': 'Dutch'},
            ]),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        if (path.endsWith('/work-sessions')) {
          return http.Response(
            jsonEncode([
              {
                'id': 's1',
                'workOrderId': 'wo-1',
                'employeeName': 'Arthur',
                'status': 'active',
                'checkInAt': now,
              },
              {
                'id': 's2',
                'workOrderId': 'wo-2',
                'employeeName': 'John',
                'status': 'completed',
                'checkInAt': now,
                'checkOutAt': now,
              },
              {
                'id': 's3',
                'workOrderId': 'wo-3',
                'employeeName': 'Dutch',
                'status': 'completed',
                'checkInAt': now,
                'checkOutAt': now,
              },
            ]),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        if (path.endsWith('/technician-reports')) {
          return http.Response(
            jsonEncode([
              {
                'id': 'r2',
                'workSessionId': 's2',
                'workOrderId': 'wo-2',
                'status': 'submitted',
                'workDescription': 'Completed hull inspection.',
                'createdAt': now,
                'photos': [],
              },
            ]),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response('[]', 200);
      }),
    );

    final overview = await TechnicianService.getLeadTeamOverview();
    expect(overview.jobs.length, 3);
    expect(overview.onSiteCount, 1);
    expect(overview.submittedCount, 1);
    expect(overview.pendingReportCount, 1);
    expect(overview.returnedCount, 0);
    // (65 + 100 + 45) / 3 = 70
    expect(overview.overallProgressPercent, 70);
    expect(overview.members.first.name, 'Arthur');
    expect(overview.members.first.isOnSite, isTrue);
  });

  test('getLeadTeamOverview resolves real technician names via /team-members and title fallback', () async {
    final now = DateTime.now().toUtc().toIso8601String();
    TechnicianService.debugOverrideClient(
      MockClient((request) async {
        final path = request.url.path;
        if (path.endsWith('/team-members')) {
          return http.Response(
            jsonEncode([
              {'id': 'u-arthur', 'nickname': 'Arthur', 'name': 'Arthur Morgan'},
            ]),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        if (path.endsWith('/work-orders/scheduling')) {
          return http.Response(
            jsonEncode([
              {
                'id': 'sj-1',
                'jobNumber': 'ST1202-A-7B01',
                'title': '[ST1202] Engine Check — Arthur',
                'status': 'completed',
              },
              {
                'id': 'sj-2',
                'jobNumber': 'WO-000030-A-1E5D',
                'title': '[WO-000030] Steering Gear — Arthur',
                'status': 'scheduled',
              },
            ]),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        if (path.endsWith('/work-sessions')) {
          return http.Response(
            jsonEncode([
              {
                'id': 's-1',
                'scheduledJobId': 'sj-1',
                'userId': 'u-arthur',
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

    final overview = await TechnicianService.getLeadTeamOverview();
    final j1 = overview.jobs.firstWhere((j) => j.jobId == 'sj-1');
    final j2 = overview.jobs.firstWhere((j) => j.jobId == 'sj-2');
    expect(j1.assignedTechnicians, ['Arthur']);
    expect(j2.assignedTechnicians, ['Arthur']);
    expect(overview.members.map((m) => m.name).toList(), ['Arthur']);
  });

  testWidgets(
    'LeadTeamMonitorScreen renders hero KPIs, filters jobs, switches to Crew tab, and opens Report Details',
    (tester) async {
      tester.view.physicalSize = const Size(430, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      TechnicianService.getLeadTeamOverviewOverride = () async =>
          LeadTeamOverviewData(
            jobs: [
              const LeadTeamJobProgress(
                jobId: 'j1',
                jobCode: 'WO-101',
                title: 'Main Engine Overhaul',
                vesselOrProject: 'M/Y Horizon',
                status: 'in_progress',
                progressPercent: 60,
                assignedTechnicians: ['Arthur'],
                activeTechnicians: ['Arthur'],
                activeCheckInAt: '2026-12-25T05:00:00Z',
                reportState: LeadReportState.notStarted,
              ),
              const LeadTeamJobProgress(
                jobId: 'j2',
                jobCode: 'WO-102',
                title: 'Generator Check',
                vesselOrProject: 'S/Y Ohana',
                status: 'completed',
                progressPercent: 100,
                assignedTechnicians: ['John'],
                reportState: LeadReportState.submitted,
                latestReport: TechnicianHistoryItem(
                  sessionId: 'sess-r2',
                  technicianName: 'John',
                  isMine: false,
                  jobCode: 'WO-102',
                  jobTitle: 'Generator Check',
                  sessionStatus: 'completed',
                  checkInAt: '2026-12-25T02:00:00Z',
                  checkOutAt: '2026-12-25T04:00:00Z',
                  jobStatusAtCheckout: 'completed',
                  reportId: 'rep-102',
                  reportNumber: 'TR-102',
                  workDescription: 'Tested generator load at 80%.',
                  reportStatus: 'submitted',
                ),
              ),
            ],
            members: const [
              LeadTeamMemberStatus(
                name: 'Arthur',
                isOnSite: true,
                activeJobCode: 'WO-101',
                activeJobTitle: 'Main Engine Overhaul',
                activeCheckInAt: '2026-12-25T05:00:00Z',
              ),
              LeadTeamMemberStatus(
                name: 'John',
                isOnSite: false,
                completedToday: 1,
                submittedReportCount: 1,
              ),
            ],
            onSiteCount: 1,
            pendingReportCount: 0,
            submittedCount: 1,
            returnedCount: 0,
            overallProgressPercent: 80,
            fetchedAt: DateTime.utc(2026, 12, 25, 8, 10),
          );

      await tester.pumpWidget(wrap(const LeadTeamMonitorScreen()));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('lead-team-monitor-screen')), findsOneWidget);
      expect(find.text('80%'), findsOneWidget);
      expect(find.text('WO-101'), findsOneWidget);
      expect(find.text('WO-102'), findsOneWidget);

      // Filter to ON SITE only.
      await tester.tap(find.byKey(const Key('lead-kpi-on_site')));
      await tester.pumpAndSettle();
      expect(find.text('WO-101'), findsOneWidget);
      expect(find.text('WO-102'), findsNothing);

      // Toggle filter off.
      await tester.tap(find.byKey(const Key('lead-kpi-on_site')));
      await tester.pumpAndSettle();
      expect(find.text('WO-102'), findsOneWidget);

      // Open Crew tab.
      await tester.tap(find.byKey(const Key('lead-tab-crew')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('lead-member-card-Arthur')), findsOneWidget);
      expect(find.byKey(const Key('lead-member-card-John')), findsOneWidget);
      expect(find.text('Idle / Not on site'), findsOneWidget);

      // Switch back to Jobs tab and open submitted report detail.
      await tester.tap(find.byKey(const Key('lead-tab-jobs')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('lead-view-report-j2')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('report-detail-screen')), findsOneWidget);
      expect(find.text('Tested generator load at 80%.'), findsOneWidget);
    },
  );

  testWidgets(
    'LeadTeamMonitorScreen paginates jobs at 5 per page with Prev/Next controls',
    (tester) async {
      tester.view.physicalSize = const Size(430, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final sevenJobs = List.generate(
        7,
        (i) => LeadTeamJobProgress(
          jobId: 'job-${i + 1}',
          jobCode: 'WO-PAG-${i + 1}',
          title: 'Task ${i + 1}',
          status: 'in_progress',
          progressPercent: (i + 1) * 10,
          assignedTechnicians: const ['Arthur'],
          reportState: LeadReportState.submitted,
        ),
      );

      TechnicianService.getLeadTeamOverviewOverride = () async =>
          LeadTeamOverviewData(
            jobs: sevenJobs,
            members: const [LeadTeamMemberStatus(name: 'Arthur')],
            onSiteCount: 0,
            pendingReportCount: 0,
            submittedCount: 7,
            returnedCount: 0,
            overallProgressPercent: 40,
            fetchedAt: DateTime.utc(2026, 12, 25, 8, 25),
          );

      await tester.pumpWidget(wrap(const LeadTeamMonitorScreen()));
      await tester.pumpAndSettle();

      // Page 1 shows jobs 1..5, hides 6..7.
      expect(find.text('WO-PAG-1'), findsOneWidget);
      expect(find.text('WO-PAG-5'), findsOneWidget);
      expect(find.text('WO-PAG-6'), findsNothing);
      expect(find.byKey(const Key('lead-pagination-bar')), findsOneWidget);
      expect(find.text('1 / 2'), findsOneWidget);

      // Go to Page 2.
      await tester.ensureVisible(find.byKey(const Key('lead-page-next')));
      await tester.tap(find.byKey(const Key('lead-page-next')));
      await tester.pumpAndSettle();
      expect(find.text('2 / 2'), findsOneWidget);
      expect(find.text('WO-PAG-6'), findsOneWidget);
      expect(find.text('WO-PAG-7'), findsOneWidget);
      expect(find.text('WO-PAG-1'), findsNothing);

      // Back to Page 1.
      await tester.ensureVisible(find.byKey(const Key('lead-page-prev')));
      await tester.tap(find.byKey(const Key('lead-page-prev')));
      await tester.pumpAndSettle();
      expect(find.text('1 / 2'), findsOneWidget);
      expect(find.text('WO-PAG-1'), findsOneWidget);
    },
  );
}
