import 'dart:convert';
import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:cirrus_app/l10n/app_strings.dart';
import 'package:cirrus_app/models/captured_photo.dart';
import 'package:cirrus_app/screens/attendance_screen.dart';
import 'package:cirrus_app/screens/attendance_camera_screen.dart';
import 'package:cirrus_app/screens/profile_screen.dart';
import 'package:cirrus_app/screens/settings_screen.dart';
import 'package:cirrus_app/screens/technician_jobs_screen.dart';
import 'package:cirrus_app/screens/technician_report_screen.dart';
import 'package:cirrus_app/screens/technician_returned_reports_screen.dart';
import 'package:cirrus_app/services/attendance_service.dart';
import 'package:cirrus_app/services/auth_service.dart';
import 'package:cirrus_app/services/daily_break_quota_store.dart';
import 'package:cirrus_app/services/language_service.dart';
import 'package:cirrus_app/services/local_photo_store.dart';
import 'package:cirrus_app/services/technician_service.dart';
import 'package:cirrus_app/theme/app_theme.dart';
import 'package:cirrus_app/widgets/job_completed_dialog.dart';
import 'package:cirrus_app/widgets/technician_attendance_section.dart';
import 'package:cirrus_app/widgets/time_action_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show MethodChannel;
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    dotenv.loadFromString(envString: '', isOptional: true);
  });

  tearDown(() {
    AuthService.debugResetClient();
    AttendanceService.debugResetClient();
    TechnicianService.debugResetClient();
    TechnicianService.getMyJobsOverride = null;
    TechnicianService.checkInOverride = null;
    TechnicianService.checkOutOverride = null;
    TechnicianService.submitReportOverride = null;
    TechnicianReportScreen.debugPickGalleryPhotosOverride = null;
    LocalPhotoStore.debugSaveOverride = null;
    LocalPhotoStore.debugDeleteOverride = null;
    TechnicianService.getHistoryOverride = null;
    TechnicianService.startBreakOverride = null;
    TechnicianService.endFromBreakOverride = null;
    TechnicianService.clearCachedDashboard();
  });

  Widget wrapScreen(Widget child) =>
      MaterialApp(theme: AppTheme.light(), home: child);

  test('session parses attendance photo keys and rejects unsafe paths', () {
    final session = TechnicianWorkSession.fromJson({
      'id': 'session', 'jobId': 'job', 'checkInAt': '2026-12-05',
      'check_in_selfie_storage_key': 'attendance/t1/in.jpg',
      'checkOutSelfieStorageKey': 'attendance/t1/out.jpg',
    });
    expect(session.checkInSelfieStorageKey, 'attendance/t1/in.jpg');
    expect(session.checkOutSelfieStorageKey, 'attendance/t1/out.jpg');
    expect(TechnicianService.attendancePhotoStorageKey('https://old.example/api/v1/ems/storage/files/attendance/t1/in.jpg'), 'attendance/t1/in.jpg');
    expect(TechnicianService.attendancePhotoStorageKey('attendance/t1/%2Fescape'), isNull);
    expect(TechnicianService.attendancePhotoStorageKey('https://evil.example/other/secret'), isNull);
  });

  test('session detail retrieves photo keys for the requested session only', () async {
    SharedPreferences.setMockInitialValues({'ems.authToken': 'test-token'});
    TechnicianService.debugOverrideClient(MockClient((request) async {
      expect(request.url.path, endsWith('/work-sessions/session-1'));
      expect(request.headers['Authorization'], 'Bearer test-token');
      return http.Response(jsonEncode({'data': {
        'id': 'session-1', 'checkInSelfieStorageKey': 'attendance/t1/in.jpg',
        'checkOutSelfieStorageKey': 'attendance/t1/out.jpg',
      }}), 200);
    }));
    final session = await TechnicianService.getSessionForReport('session-1');
    expect(session?.checkInSelfieStorageKey, 'attendance/t1/in.jpg');
    expect(session?.checkOutSelfieStorageKey, 'attendance/t1/out.jpg');
  });

  test('session detail rejects a different session ID', () async {
    SharedPreferences.setMockInitialValues({'ems.authToken': 'test-token'});
    TechnicianService.debugOverrideClient(MockClient((_) async => http.Response(jsonEncode({
      'id': 'other-session', 'checkInSelfieStorageKey': 'attendance/other/in.jpg',
    }), 200)));
    await expectLater(TechnicianService.getSessionForReport('session-1'), throwsFormatException);
  });

  testWidgets('session refresh failure keeps known photo and shows missing photo error', (tester) async {
    SharedPreferences.setMockInitialValues({'ems.authToken': 'test-token', 'ems.user': jsonEncode({'id': 't1'})});
    await LanguageService.setLanguage(AppLanguage.en);
    TechnicianService.debugOverrideClient(MockClient((_) async => http.Response('', 503)));
    await tester.pumpWidget(wrapScreen(const TechnicianReportScreen(
      session: TechnicianWorkSession(
        id: 'session', jobId: 'job', jobCode: 'WO-1', jobTitle: 'Pump',
        status: 'completed', checkInAt: '2026-12-05T01:00:00Z',
        checkInSelfieStorageKey: 'attendance/t1/in.jpg',
      ),
    )));
    await tester.pumpAndSettle();
    final imageFinder = find.descendant(of: find.byKey(const Key('report-check-in-photo')), matching: find.byType(Image));
    expect((tester.widget<Image>(imageFinder).image as NetworkImage).headers?['Authorization'], 'Bearer test-token');
    expect(find.descendant(of: find.byKey(const Key('report-check-out-photo')), matching: find.text('Unable to load photo')), findsOneWidget);
    expect(find.text('Check photos again'), findsOneWidget);
  });

  testWidgets('report labels attendance photos and attaches their existing keys', (tester) async {
    SharedPreferences.setMockInitialValues({
      'ems.authToken': 'test-token',
      'ems.user': jsonEncode({'id': 't1'}),
    });
    await LanguageService.setLanguage(AppLanguage.en);
    LocalPhotoStore.debugSaveOverride = (_, _) async => '/tmp/work.jpg';
    LocalPhotoStore.debugDeleteOverride = (_) async {};
    TechnicianReportScreen.debugPickGalleryPhotosOverride = (_) async =>
        List.generate(
          4,
          (i) => CapturedPhoto(
            bytes: Uint8List.fromList([1, 2, 3, i]),
            fileName: 'work_$i.jpg',
            mimeType: 'image/jpeg',
          ),
        );
    AttendanceService.debugOverrideClient(MockClient((_) async => http.Response(jsonEncode({'storageKey': 'technician-report/t1/work.jpg'}), 200)));
    List<String>? sentPhotos;
    TechnicianService.submitReportOverride = ({required sessionId, required workDescription, workType = 'service', findings, recommendations, photos = const []}) async {
      sentPhotos = List<String>.from(photos);
      return {'ok': true};
    };
    await tester.pumpWidget(wrapScreen(const TechnicianReportScreen(
      session: TechnicianWorkSession(
        id: 's1', jobId: 'job', jobCode: 'WO-1', jobTitle: 'Pump',
        status: 'completed', checkInAt: '2026-12-05T01:00:00Z',
        checkInSelfieStorageKey: 'attendance/t1/in.jpg',
        checkOutSelfieStorageKey: 'attendance/t1/out.jpg',
      ),
    )));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('report-check-in-photo')), findsOneWidget);
    expect(find.byKey(const Key('report-check-out-photo')), findsOneWidget);
    final inImage = tester.widget<Image>(find.descendant(of: find.byKey(const Key('report-check-in-photo')), matching: find.byType(Image)));
    expect((inImage.image as NetworkImage).headers?['Authorization'], 'Bearer test-token');
    await tester.enterText(find.byKey(const Key('report-description-field')), 'Repaired pump');
    await tester.ensureVisible(find.byKey(const Key('pick-report-gallery-button')));
    await tester.tap(find.byKey(const Key('pick-report-gallery-button')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('submit-technician-report-button')));
    await tester.tap(find.byKey(const Key('submit-technician-report-button')));
    await tester.pumpAndSettle();
    expect(find.text('Attendance photos: 2/2'), findsOneWidget);
    await tester.tap(find.byKey(const Key('confirm-submit-report-button')));
    await tester.pumpAndSettle();
    expect(sentPhotos, [
      'attendance/t1/in.jpg',
      'attendance/t1/out.jpg',
      'technician-report/t1/work.jpg',
      'technician-report/t1/work.jpg',
      'technician-report/t1/work.jpg',
      'technician-report/t1/work.jpg',
    ]);
  });

  testWidgets('job list groups progress before scheduled without changing job selection', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await LanguageService.setLanguage(AppLanguage.en);
    await tester.pumpWidget(wrapScreen(const TechnicianJobsScreen(jobs: [
      TechnicianJob(id: 's', jobCode: 'SHIFT-S', title: 'Scheduled', status: 'scheduled', jobSource: 'scheduled_job'),
      TechnicianJob(id: 'p', jobCode: 'SHIFT-P', title: 'Ongoing', status: 'in_progress', jobSource: 'scheduled_job'),
    ])));
    await tester.pumpAndSettle();
    expect(find.text('IN PROGRESS (1)'), findsOneWidget);
    expect(find.text('SCHEDULED (1)'), findsOneWidget);
    expect(tester.getTopLeft(find.text('IN PROGRESS (1)')).dy,
        lessThan(tester.getTopLeft(find.text('SCHEDULED (1)')).dy));
    await tester.ensureVisible(find.byKey(const Key('job-item-SHIFT-P')));
    await tester.tap(find.byKey(const Key('job-item-SHIFT-P')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('select-job-for-checkin-button')), findsOneWidget);
  });

  testWidgets('Thai job status chips fit a narrow phone', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await LanguageService.setLanguage(AppLanguage.th);
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(wrapScreen(const TechnicianJobsScreen(jobs: [
      TechnicianJob(id: 's', jobCode: 'SHIFT-S', title: 'งาน', status: 'scheduled', jobSource: 'scheduled_job'),
      TechnicianJob(id: 'p', jobCode: 'SHIFT-P', title: 'งาน', status: 'in_progress', jobSource: 'scheduled_job'),
    ])));
    await tester.pumpAndSettle();
    expect(find.text('งานที่กำลังทำ (1)'), findsOneWidget);
    expect(find.text('งานตามกำหนดการ (1)'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('job list status filter switches between all, in progress, and scheduled', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await LanguageService.setLanguage(AppLanguage.en);
    await tester.pumpWidget(wrapScreen(const TechnicianJobsScreen(jobs: [
      TechnicianJob(id: 's', jobCode: 'SHIFT-S', title: 'Scheduled Job', status: 'scheduled', jobSource: 'scheduled_job'),
      TechnicianJob(id: 'p', jobCode: 'SHIFT-P', title: 'Ongoing Job', status: 'in_progress', jobSource: 'scheduled_job'),
    ])));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('job-item-SHIFT-P')), findsOneWidget);
    expect(find.byKey(const Key('job-item-SHIFT-S')), findsOneWidget);

    await tester.tap(find.byKey(const Key('job-filter-in-progress')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('job-item-SHIFT-P')), findsOneWidget);
    expect(find.byKey(const Key('job-item-SHIFT-S')), findsNothing);

    await tester.tap(find.byKey(const Key('job-filter-in-progress')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('job-item-SHIFT-S')), findsOneWidget);

    await tester.tap(find.byKey(const Key('job-filter-scheduled')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('job-item-SHIFT-P')), findsNothing);
    expect(find.byKey(const Key('job-item-SHIFT-S')), findsOneWidget);

    await tester.tap(find.byKey(const Key('job-filter-all')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('job-item-SHIFT-P')), findsOneWidget);
    expect(find.byKey(const Key('job-item-SHIFT-S')), findsOneWidget);
  });

  testWidgets('empty job filter explains the result and restores all jobs', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await LanguageService.setLanguage(AppLanguage.en);
    await tester.pumpWidget(wrapScreen(const TechnicianJobsScreen(jobs: [
      TechnicianJob(id: 's', jobCode: 'SHIFT-S', title: 'Scheduled Job', status: 'scheduled', jobSource: 'scheduled_job'),
    ])));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('job-filter-in-progress')));
    await tester.pumpAndSettle();
    expect(find.text('No jobs with this status.'), findsOneWidget);
    expect(tester.getSize(find.byKey(const Key('job-filter-in-progress'))).height, greaterThanOrEqualTo(48));
    await tester.tap(find.text('Show all jobs'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('job-item-SHIFT-S')), findsOneWidget);
  });

  testWidgets('in-progress job requires after 08:00, prior check-in, and shows OT Bonus after 17:00', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await LanguageService.setLanguage(AppLanguage.en);
    const job = TechnicianJob(
      id: 'p',
      jobCode: 'WO-PROG-1',
      title: 'Ongoing Engine Repair',
      status: 'in_progress',
      isMine: true,
    );

    // 1) Before 08:00 -> disabled
    await tester.pumpWidget(wrapScreen(TechnicianJobDetailScreen(
      job: job,
      alreadyClockedIn: true,
      nowProvider: () => DateTime(2026, 12, 1, 7, 30),
    )));
    await tester.pumpAndSettle();
    expect(find.text('Available after 08:00 (Bangkok time).'), findsOneWidget);
    final btnBefore8 = tester.widget<FilledButton>(
      find.byKey(const Key('select-job-for-checkin-button')),
    );
    expect(btnBefore8.onPressed, isNull);

    // 2) After 08:00 but not clocked in -> disabled
    await tester.pumpWidget(wrapScreen(TechnicianJobDetailScreen(
      job: job,
      alreadyClockedIn: false,
      nowProvider: () => DateTime(2026, 12, 1, 9, 0),
    )));
    await tester.pumpAndSettle();
    expect(
      find.text('Please check in attendance first before continuing this job.'),
      findsOneWidget,
    );
    final btnNoScan = tester.widget<FilledButton>(
      find.byKey(const Key('select-job-for-checkin-button')),
    );
    expect(btnNoScan.onPressed, isNull);

    // 3) After 08:00 and clocked in -> enabled Continue This Job
    await tester.pumpWidget(wrapScreen(TechnicianJobDetailScreen(
      job: job,
      alreadyClockedIn: true,
      nowProvider: () => DateTime(2026, 12, 1, 9, 0),
    )));
    await tester.pumpAndSettle();
    expect(find.text('Continue This Job'), findsOneWidget);
    final btnNormal = tester.widget<FilledButton>(
      find.byKey(const Key('select-job-for-checkin-button')),
    );
    expect(btnNormal.onPressed, isNotNull);

    // 4) At/after 17:00 and clocked in -> enabled OT Bonus
    await tester.pumpWidget(wrapScreen(TechnicianJobDetailScreen(
      job: job,
      alreadyClockedIn: true,
      nowProvider: () => DateTime(2026, 12, 1, 17, 30),
    )));
    await tester.pumpAndSettle();
    expect(find.text('Continue This Job (OT Bonus)'), findsOneWidget);
    expect(
      find.text('After 17:00 — hours will be counted as OT Bonus.'),
      findsOneWidget,
    );
    final btnOt = tester.widget<FilledButton>(
      find.byKey(const Key('select-job-for-checkin-button')),
    );
    expect(btnOt.onPressed, isNotNull);
  });

  testWidgets('report draft restores its saved photo', (tester) async {
    final dir = await tester.runAsync(() => Directory.systemTemp.createTemp('ems_report_test_'));
    addTearDown(() => dir!.delete(recursive: true));
    final file = File('${dir!.path}${Platform.pathSeparator}photo.png');
    await tester.runAsync(() => file.writeAsBytes(base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jRZkAAAAASUVORK5CYII=',
    )));
    SharedPreferences.setMockInitialValues({
      'ems.reportDraft.session-photos': jsonEncode({
        'desc': 'Saved report', 'photoPaths': [file.path],
      }),
    });
    await tester.runAsync(() async {
      await tester.pumpWidget(wrapScreen(const TechnicianReportScreen(
        session: TechnicianWorkSession(
          id: 'session-photos', jobId: 'job', jobCode: 'WO-1', jobTitle: '',
          status: 'completed', checkInAt: '2026-12-01T05:00:00Z',
        ),
      )));
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('report-photo-thumb-0')), findsOneWidget);
    expect(find.text('Saved report'), findsOneWidget);
    final thumb = find.byKey(const Key('report-photo-thumb-0'));
    await tester.ensureVisible(thumb);
    await tester.tap(thumb);
    await tester.pumpAndSettle();
    expect(find.text('1 / 1'), findsOneWidget);
    expect(find.byType(InteractiveViewer), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(thumb, findsOneWidget);
    expect(find.text('Saved report'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('history filters toggle off and keep technician filters together', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await LanguageService.setLanguage(AppLanguage.en);
    TechnicianService.getHistoryOverride = () async =>
        const TechnicianHistoryResponse(isAdmin: true, items: []);
    await tester.pumpWidget(wrapScreen(const TechnicianHistoryScreen()));
    await tester.pumpAndSettle();
    ChoiceChip chip(String label) => tester.widget<ChoiceChip>(
      find.ancestor(of: find.text(label), matching: find.byType(ChoiceChip)),
    );
    await tester.tap(find.text('Completed'));
    await tester.pumpAndSettle();
    expect(chip('Completed').selected, isTrue);
    await tester.tap(find.text('Completed'));
    await tester.pumpAndSettle();
    expect(chip('All').selected, isTrue);
    await tester.tap(find.text('My Jobs Only'));
    await tester.pumpAndSettle();
    expect(chip('My Jobs Only').selected, isTrue);
    expect(tester.getTopLeft(find.text('All Technicians')).dy,
        tester.getTopLeft(find.text('My Jobs Only')).dy);
    await tester.tap(find.text('My Jobs Only'));
    await tester.pumpAndSettle();
    expect(chip('All Technicians').selected, isTrue);
  });

  void stubBaseAttendance() {
    AttendanceService.debugOverrideClient(
      MockClient((request) async {
        if (request.url.path.endsWith('/my-scans')) {
          return http.Response('[]', 200);
        }
        if (request.url.path.endsWith('/storage/uploads')) {
          return http.Response(
            jsonEncode({'storageKey': 'uploads/mock.jpg'}),
            200,
          );
        }
        return http.Response(
          jsonEncode({
            'currentWorkDate': '2026-11-25',
            'currentWindowCode': null,
            'latestEvent': null,
            'latestCountedEvent': null,
          }),
          200,
        );
      }),
    );
  }

  test('unlinked completed session does not force a pending report', () async {
    SharedPreferences.setMockInitialValues({
      'ems.user': jsonEncode({'id': 't1', 'name': 'Bom'}),
    });
    final now = DateTime.now().toIso8601String();
    TechnicianService.debugOverrideClient(MockClient((request) async {
      final path = request.url.path;
      if (path.endsWith('/technician/my-jobs')) {
        return http.Response('', 404);
      }
      if (path.endsWith('/work-sessions')) {
        return http.Response(jsonEncode([{
          'id': 'orphan', 'userId': 't1', 'workOrderId': null,
          'scheduledJobId': null, 'checkInAt': now, 'checkOutAt': now,
          'status': 'completed',
        }]), 200);
      }
      return http.Response('[]', 200);
    }));
    final dashboard = await TechnicianService.getMyJobs(
      prefetchedAttendanceStatus: const {}, forceRefreshReference: true,
    );
    expect(dashboard.pendingReportSession, isNull);
    expect(dashboard.todaySessions, isEmpty);
  });

  test('unassigned scheduled session unlocks only after assignments load', () async {
    SharedPreferences.setMockInitialValues({
      'ems.user': jsonEncode({'id': 't1', 'name': 'Bom'}),
    });
    final now = DateTime.now().toIso8601String();
    var assignmentsAvailable = true;
    TechnicianService.debugOverrideClient(MockClient((request) async {
      final path = request.url.path;
      if (path.endsWith('/technician/my-jobs')) {
        return http.Response('', 404);
      }
      if (path.endsWith('/work-assignments')) {
        return assignmentsAvailable ? http.Response('[]', 200) : http.Response('', 503);
      }
      if (path.endsWith('/work-sessions')) {
        return http.Response(jsonEncode([{
          'id': 'session', 'userId': 't1', 'scheduledJobId': 'shift',
          'checkInAt': now, 'checkOutAt': now, 'status': 'completed',
        }]), 200);
      }
      return http.Response('[]', 200);
    }));
    var dashboard = await TechnicianService.getMyJobs(
      prefetchedAttendanceStatus: const {}, forceRefreshReference: true,
    );
    expect(dashboard.pendingReportSession, isNull);
    expect(dashboard.unassignedSession?.id, 'session');
    assignmentsAvailable = false;
    dashboard = await TechnicianService.getMyJobs(
      prefetchedAttendanceStatus: const {}, forceRefreshReference: true,
    );
    expect(dashboard.pendingReportSession?.id, 'session');
    expect(dashboard.unassignedSession, isNull);
  });

  test('open break segment is shown as break and resumes the same session', () async {
    SharedPreferences.setMockInitialValues({
      'ems.user': jsonEncode({'id': 't1', 'name': 'Bom'}),
    });
    final calls = <String>[];
    var segment = 'break';
    TechnicianService.debugOverrideClient(MockClient((request) async {
      final path = request.url.path;
      calls.add('${request.method} $path');
      if (path.endsWith('/technician/my-jobs')) {
        return http.Response('', 404);
      }
      if (path.endsWith('/work-sessions/session-1/resume')) {
        expect(request.method, 'POST');
        expect(request.body, isEmpty);
        segment = 'work';
        return http.Response('{}', 200);
      }
      if (path.endsWith('/work-sessions/session-1/break')) {
        expect(request.method, 'POST');
        expect(request.body, isEmpty);
        segment = 'break';
        return http.Response('{}', 200);
      }
      if (path.endsWith('/work-sessions')) {
        return http.Response(jsonEncode([{
          'id': 'session-1', 'userId': 't1', 'workOrderId': 'wo-1',
          'status': 'active', 'checkInAt': DateTime.now().toIso8601String(),
          'checkOutAt': null, 'currentSegmentType': segment,
          'checkInSelfieStorageKey': 'attendance/t1/in.jpg',
        }]), 200);
      }
      return http.Response('[]', 200);
    }));
    var data = await TechnicianService.getMyJobs(prefetchedAttendanceStatus: const {});
    expect(data.activeSession, isNull);
    expect(data.breakSession?.id, 'session-1');
    expect(data.breakSession?.checkInSelfieStorageKey, 'attendance/t1/in.jpg');
    expect(data.pendingReportSession, isNull);
    await TechnicianService.resumeBreak('session-1');
    data = await TechnicianService.getMyJobs(prefetchedAttendanceStatus: const {});
    expect(data.activeSession?.id, 'session-1');
    expect(data.activeSession?.checkInSelfieStorageKey, 'attendance/t1/in.jpg');
    expect(data.breakSession, isNull);
    await TechnicianService.startBreak(sessionId: 'session-1');
    expect(calls, contains(endsWith('/work-sessions/session-1/break')));
  });

  testWidgets('active shift hides Take a Break while legacy break session still shows resume state', (tester) async {
    SharedPreferences.setMockInitialValues({
      'ems.user': jsonEncode({'id': 't1', 'name': 'Bom'}),
      'ems.roles': jsonEncode(['Technician']),
    });
    await LanguageService.setLanguage(AppLanguage.en);
    stubBaseAttendance();
    var paused = false;
    final checkInAt = DateTime.now().toIso8601String();
    TechnicianService.getMyJobsOverride = () async {
      final session = TechnicianWorkSession(
        id: 'session-1', jobId: 'job', jobCode: 'WO-1', jobTitle: 'Job',
        status: 'active', checkInAt: checkInAt,
        currentSegmentType: paused ? 'break' : 'work',
      );
      return TechnicianDashboardData(
        workDate: '2026-12-01', jobs: const [], todaySessions: [session],
        completedWindows: const {}, activeSession: paused ? null : session,
        breakSession: paused ? session : null,
      );
    };
    await tester.pumpWidget(wrapScreen(const AttendanceScreen()));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('technician-break-button')), findsNothing);
    expect(find.text('END JOB'), findsOneWidget);

    // Pre-existing paused session from server still renders Resume Work fallback.
    paused = true;
    await tester.pumpWidget(wrapScreen(const AttendanceScreen(key: ValueKey('legacy-break'))));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('technician-on-break-card')), findsOneWidget);
    expect(find.text('RESUME WORK'), findsOneWidget);
  });

  testWidgets('removed assignment shows a notice on attendance', (tester) async {
    SharedPreferences.setMockInitialValues({
      'ems.user': jsonEncode({'id': 't1', 'name': 'Bom'}),
      'ems.roles': jsonEncode(['Technician']),
    });
    await LanguageService.setLanguage(AppLanguage.en);
    stubBaseAttendance();
    TechnicianService.getMyJobsOverride = () async => TechnicianDashboardData(
      workDate: '2026-12-01', jobs: const [], todaySessions: const [],
      completedWindows: const {},
      unassignedSession: const TechnicianWorkSession(
        id: 'session', jobId: 'shift', jobCode: 'JOB', jobTitle: '',
        status: 'completed', checkInAt: '2026-12-01T05:00:00Z',
      ),
    );
    await tester.pumpWidget(wrapScreen(const AttendanceScreen()));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('This job is no longer assigned to you.'), findsOneWidget);
  });

  test(
    'history uses supported reports route and excludes unknown owners',
    () async {
      SharedPreferences.setMockInitialValues({
        'ems.user': jsonEncode({'id': 't1', 'name': 'Bom'}),
      });
      final paths = <String>[];
      TechnicianService.debugOverrideClient(
        MockClient((request) async {
          final path = request.url.path;
          paths.add(path);
          if (path.endsWith('/technician/history')) {
            return http.Response('', 404);
          }
          if (path.endsWith('/work-sessions')) {
            return http.Response(
              jsonEncode([
                {'id': 'own', 'userId': 't1', 'scheduledJobId': 'shift-1'},
                {'id': 'other', 'userId': 't2'},
                {'id': 'unknown'},
              ]),
              200,
            );
          }
          if (path.endsWith('/technician-reports')) {
            expect(request.url.queryParameters, isEmpty);
            return http.Response(
              jsonEncode([
                {'id': 'report-1', 'workSessionId': 'own'},
              ]),
              200,
            );
          }
          if (path.endsWith('/work-orders/scheduling')) {
            return http.Response(jsonEncode([
              {'id': 'shift-1', 'jobNumber': 'WO-000018-BV-2T9H', 'title': 'Shift work'},
            ]), 200);
          }
          return http.Response('[]', 200);
        }),
      );
      final history = await TechnicianService.getHistory();
      expect(history.items.map((item) => item.sessionId), ['own']);
      expect(history.items.single.reportId, 'report-1');
      expect(history.items.single.jobCode, 'WO-000018-BV-2T9H');
      expect(history.items.single.jobTitle, 'Shift work');
      expect(
        paths.any((path) => path.endsWith('/technician-reports/my-reports')),
        isFalse,
      );
      expect(paths.any((path) => path.endsWith('/technician-reports')), isTrue);
      expect(paths.any((path) => path.endsWith('/work-sessions/my-sessions')), isFalse);
      expect(paths.any((path) => path.endsWith('/work-sessions')), isTrue);
    },
  );

  test('history hides deleted jobs but keeps jobs when lookup fails', () async {
    SharedPreferences.setMockInitialValues({
      'ems.user': jsonEncode({'id': 't1', 'name': 'Bom'}),
    });
    TechnicianService.debugOverrideClient(MockClient((request) async {
      final path = request.url.path;
      if (path.endsWith('/technician/history')) {
        return http.Response('', 404);
      }
      if (path.endsWith('/work-sessions')) {
        return http.Response(jsonEncode([
          {'id': 'deleted-session', 'userId': 't1', 'scheduledJobId': 'deleted'},
          {'id': 'unknown-session', 'userId': 't1', 'scheduledJobId': 'unknown'},
        ]), 200);
      }
      if (path.endsWith('/work-orders/scheduling/deleted')) {
        return http.Response('', 404);
      }
      if (path.endsWith('/work-orders/scheduling/unknown')) {
        return http.Response('', 503);
      }
      return http.Response('[]', 200);
    }));
    final result = await TechnicianService.getHistory();
    expect(result.items.map((item) => item.sessionId), ['unknown-session']);
  });

  test(
    'AuthService.hasTechnicianRole allows Technician only; history allows Technician and Admin',
    () {
      expect(AuthService.hasTechnicianRole(['Technician']), isTrue);
      expect(AuthService.hasTechnicianRole(['Staff', 'technician']), isTrue);
      expect(AuthService.hasTechnicianRole(['Admin']), isFalse);
      expect(AuthService.hasTechnicianRole(['Staff', 'HR Officer']), isFalse);
      expect(AuthService.hasTechnicianRole(const []), isFalse);
      expect(AuthService.hasTechnicianHistoryAccess(['Technician']), isTrue);
      expect(AuthService.hasTechnicianHistoryAccess(['Admin']), isTrue);
      expect(AuthService.hasTechnicianHistoryAccess(['Staff']), isFalse);
    },
  );

  test(
    'scheduled jobs are separated by ID and shown only to assigned user',
    () async {
      SharedPreferences.setMockInitialValues({
        'ems.user': jsonEncode({'id': 't1', 'name': 'Bom'}),
      });
      TechnicianService.debugOverrideClient(
        MockClient((request) async {
          final path = request.url.path;
          if (path.endsWith('/technician/my-jobs')) {
            return http.Response('', 404);
          }
          if (path.endsWith('/work-orders/scheduling')) {
            return http.Response(
              jsonEncode([
                {
                  'id': 's1',
                  'jobNumber': 'WO-000018-BV-2T9H',
                  'status': 'scheduled',
                },
                {
                  'id': 's2',
                  'jobNumber': 'WO-000018-BV-2FOT',
                  'status': 'scheduled',
                },
                {
                  'id': 's3',
                  'jobNumber': 'WO-000018-BV-1VB9',
                  'status': 'scheduled',
                },
                {
                  'id': 's4',
                  'jobNumber': 'WO-000018-BV-1HF9',
                  'status': 'scheduled',
                },
              ]),
              200,
            );
          }
          if (path.endsWith('/work-assignments')) {
            return http.Response(
              jsonEncode([
                {'scheduledJobId': 's1', 'teamMemberId': 't1'},
                {'scheduledJobId': 's2', 'teamMemberId': 't1'},
                {'scheduledJobId': 's3', 'teamMemberId': 'another-user'},
              ]),
              200,
            );
          }
          return http.Response('[]', 200);
        }),
      );
      final dashboard = await TechnicianService.getMyJobs(
        prefetchedAttendanceStatus: const {},
        forceRefreshReference: true,
      );
      expect(
        dashboard.jobs.map((job) => job.id),
        unorderedEquals(['s1', 's2']),
      );
      expect(
        dashboard.jobs.every((job) => job.isSelectableForCheckIn),
        isTrue,
      );
    },
  );

  testWidgets('scheduled job details allow selecting an assigned shift', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await LanguageService.setLanguage(AppLanguage.en);
    await tester.pumpWidget(
      wrapScreen(
        const TechnicianJobDetailScreen(
          job: TechnicianJob(
            id: 's1',
            jobCode: 'WO-000018-BV-2T9H',
            title: 'Shift',
            jobSource: 'scheduled_job',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('scheduled-job-view-only-banner')),
      findsNothing,
    );
    expect(
      find.byKey(const Key('select-job-for-checkin-button')),
      findsOneWidget,
    );
  });

  testWidgets('assigned scheduled jobs count in badge', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'ems.user': jsonEncode({'id': 't1', 'name': 'Bom'}),
      'ems.roles': jsonEncode(['Technician']),
    });
    await LanguageService.setLanguage(AppLanguage.en);
    stubBaseAttendance();
    TechnicianService.getMyJobsOverride = () async =>
        const TechnicianDashboardData(
          workDate: '2026-11-30',
          jobs: [
            TechnicianJob(
              id: 's1',
              jobCode: 'WO-1-A',
              title: 'Shift 1',
              jobSource: 'scheduled_job',
            ),
            TechnicianJob(
              id: 's2',
              jobCode: 'WO-1-B',
              title: 'Shift 2',
              jobSource: 'scheduled_job',
            ),
            TechnicianJob(
              id: 's3',
              jobCode: 'WO-1-C',
              title: 'Other user',
              jobSource: 'scheduled_job',
              isMine: false,
            ),
            TechnicianJob(
              id: 's4',
              jobCode: 'WO-1-D',
              title: 'Closed',
              jobSource: 'scheduled_job',
              status: 'completed',
            ),
          ],
          todaySessions: [],
          completedWindows: {},
        );
    await tester.pumpWidget(wrapScreen(const AttendanceScreen()));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('technician-my-jobs-badge')), findsOneWidget);
    expect(find.text('2 YOURS'), findsOneWidget);
    expect(
      tester.widget<TimeActionButton>(find.byType(TimeActionButton)).enabled,
      isFalse,
    );
  });

  testWidgets('tapping a scheduled job opens selectable details', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await LanguageService.setLanguage(AppLanguage.en);
    await tester.pumpWidget(
      wrapScreen(
        const TechnicianJobsScreen(
          jobs: [
            TechnicianJob(
              id: 's1',
              jobCode: 'WO-000018-BV-2T9H',
              title: 'Shift',
              jobSource: 'scheduled_job',
            ),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Tap for shift details'), findsOneWidget);
    await tester.tap(find.byKey(const Key('job-item-WO-000018-BV-2T9H')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('scheduled-job-view-only-banner')),
      findsNothing,
    );
    expect(
      find.byKey(const Key('select-job-for-checkin-button')),
      findsOneWidget,
    );
  });

  testWidgets(
    'scheduled shift displays Bangkok time and allows selection',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      await LanguageService.setLanguage(AppLanguage.th);
      const job = TechnicianJob(
        id: 's-time',
        jobCode: 'WO-SHIFT',
        title: 'Shift',
        jobSource: 'scheduled_job',
        scheduleStart: '2026-12-01T23:00:00.000Z',
        scheduleEnd: '2026-12-02T05:00:00.000Z',
      );
      await tester.pumpWidget(
        wrapScreen(const TechnicianJobsScreen(jobs: [job])),
      );
      await tester.pumpAndSettle();
      expect(
        find.textContaining('2 ธ.ค. 2026 · 06:00–12:00 (UTC+7)'),
        findsOneWidget,
      );
      expect(find.text('แตะดูรายละเอียดกะงาน'), findsOneWidget);
      await tester.tap(find.byKey(const Key('job-item-WO-SHIFT')));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('2 ธ.ค. 2026 · 06:00–12:00 (UTC+7)'),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('select-job-for-checkin-button')),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'date-only and unparseable schedules are not converted to invented times',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      await LanguageService.setLanguage(AppLanguage.en);
      await tester.pumpWidget(
        wrapScreen(
          const TechnicianJobDetailScreen(
            job: TechnicianJob(
              id: 's-date',
              jobCode: 'DATE',
              title: 'Shift',
              jobSource: 'scheduled_job',
              scheduleStart: '2026-12-02',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Dec 2, 2026'), findsOneWidget);
      await tester.pumpWidget(
        wrapScreen(
          const TechnicianJobDetailScreen(
            job: TechnicianJob(
              id: 's-invalid',
              jobCode: 'INVALID',
              title: 'Shift',
              jobSource: 'scheduled_job',
              scheduleStart: 'unparseable',
            ),
            key: ValueKey('invalid-job'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('unparseable'), findsOneWidget);
      await tester.pumpWidget(
        wrapScreen(
          const TechnicianJobDetailScreen(
            job: TechnicianJob(
              id: 's-offset',
              jobCode: 'OFFSET',
              title: 'Shift',
              jobSource: 'scheduled_job',
              scheduleStart: '2026-12-01T18:00:00-05:00',
              scheduleEnd: '2026-12-02T18:00:00-05:00',
            ),
            key: ValueKey('offset-job'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.text('Dec 2, 2026 · 06:00 (UTC+7) → Dec 3, 2026 · 06:00 (UTC+7)'),
        findsOneWidget,
      );
      await tester.pumpWidget(
        wrapScreen(
          const TechnicianJobDetailScreen(
            job: TechnicianJob(
              id: 's-bad-time',
              jobCode: 'BAD',
              title: 'Shift',
              jobSource: 'scheduled_job',
              scheduleStart: '2026-12-02T25:00:00Z',
            ),
            key: ValueKey('bad-time-job'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('2026-12-02T25:00:00Z'), findsOneWidget);
    },
  );

  test(
    'scheduled check-in and report include scheduledJobId',
    () async {
      SharedPreferences.setMockInitialValues({
        'ems.user': jsonEncode({'id': 't1', 'name': 'Bom'}),
      });
      Map<String, dynamic>? sessionBody;
      Map<String, dynamic>? reportBody;
      final requestPaths = <String>[];
      TechnicianService.debugOverrideClient(
        MockClient((request) async {
          final path = request.url.path;
          requestPaths.add(path);
          if (path.endsWith('/technician/check-in') ||
              path.endsWith('/technician/reports')) {
            return http.Response('', 404);
          }
          if (path.endsWith('/work-sessions/check-in')) {
            sessionBody = jsonDecode(request.body) as Map<String, dynamic>;
            return http.Response('{}', 201);
          }
          if (path.endsWith('/technician-reports')) {
            if (request.method == 'GET') {
              return http.Response(jsonEncode([{
                'workSessionId': 'session-1', 'scheduledJobId': 'shift-1', 'status': 'submitted',
              }]), 200);
            }
            reportBody = jsonDecode(request.body) as Map<String, dynamic>;
            return http.Response('{}', 201);
          }
          return http.Response('{}', 200);
        }),
      );
      await TechnicianService.checkIn(
        jobId: 'shift-1',
        jobSource: 'scheduled_job',
        windowCode: 'morning_in',
        latitude: 13.0,
        longitude: 100.0,
        accuracy: 5,
        photoStorageKey: 'attendance/t1/photo.jpg',
      );
      await TechnicianService.submitReport(
        sessionId: 'session-1',
        scheduledJobId: 'shift-1',
        workDescription: 'Done',
        photos: ['attendance/t1/check-in.jpg', 'attendance/t1/check-out.jpg', 'technician-report/t1/image.jpg'],
      );
      expect(sessionBody?['scheduledJobId'], 'shift-1');
      expect(sessionBody?.containsKey('workOrderId'), isFalse);
      expect(sessionBody?.containsKey('teamMemberId'), isFalse);
      expect(sessionBody?.containsKey('createdBy'), isFalse);
      expect(
        requestPaths.any((path) => path.endsWith('/technician/check-in')),
        isFalse,
      );
      expect(sessionBody?['latitude'], 13.0);
      expect(sessionBody?['longitude'], 100.0);
      expect(sessionBody?['accuracy'], 5);
      expect(sessionBody?['selfieStorageKey'], 'attendance/t1/photo.jpg');
      expect(sessionBody?['startNow'], isTrue);
      expect(reportBody?['scheduledJobId'], 'shift-1');
      expect(reportBody?['workSessionId'], 'session-1');
      expect(reportBody?.containsKey('workOrderId'), isFalse);
      expect(
        ((reportBody?['photos'] as List)[2] as Map)['url'],
        endsWith('/storage/files/technician-report/t1/image.jpg'),
      );
      expect(((reportBody?['photos'] as List)[0] as Map)['url'], endsWith('/storage/files/attendance/t1/check-in.jpg'));
      expect(((reportBody?['photos'] as List)[1] as Map)['url'], endsWith('/storage/files/attendance/t1/check-out.jpg'));
    },
  );

  test('unconfirmed report is checked again without posting twice', () async {
    SharedPreferences.setMockInitialValues({
      'ems.user': jsonEncode({'id': 't1', 'name': 'Bom'}),
    });
    var posts = 0;
    var visible = false;
    TechnicianService.debugOverrideClient(MockClient((request) async {
      if (request.url.path.endsWith('/technician-reports')) {
        if (request.method == 'POST') {
          posts++;
          return http.Response('{}', 201);
        }
        return http.Response(jsonEncode(visible ? [
          {'workSessionId': 'session-1', 'scheduledJobId': 'shift-1', 'status': 'submitted'}
        ] : []), 200);
      }
      return http.Response('', 404);
    }));
    Future<void> submit() async => TechnicianService.submitReport(
      sessionId: 'session-1', scheduledJobId: 'shift-1', workDescription: 'Done',
    );
    await expectLater(submit(), throwsA(isA<ReportVerificationPendingException>()));
    await expectLater(submit(), throwsA(isA<ReportVerificationPendingException>()));
    expect(posts, 1);
    visible = true;
    await submit();
    await submit();
    expect(posts, 1);
  });

  test('pending report cannot be cleared when another report exists or API fails', () async {
    SharedPreferences.setMockInitialValues({
      'ems.user': jsonEncode({'id': 't1'}),
      'ems.reportVerification.t1.session-1': true,
    });
    var state = 'draft';
    TechnicianService.debugOverrideClient(MockClient((request) async {
      if (state == 'offline') return http.Response('', 503);
      return http.Response(jsonEncode(state == 'none' ? [] : [{
        'workSessionId': 'session-1', 'scheduledJobId': 'shift-1', 'status': state,
      }]), 200);
    }));
    Future<bool> clear() => TechnicianService.clearPendingReportAfterConfirmation(
      sessionId: 'session-1', scheduledJobId: 'shift-1',
    );
    expect(await clear(), isFalse);
    state = 'offline';
    expect(await clear(), isFalse);
    expect((await SharedPreferences.getInstance()).getBool('ems.reportVerification.t1.session-1'), isTrue);
    state = 'none';
    expect(await clear(), isTrue);
    expect((await SharedPreferences.getInstance()).getBool('ems.reportVerification.t1.session-1'), isNull);
  });

  testWidgets('pending report offers a status check after reopening', (tester) async {
    SharedPreferences.setMockInitialValues({
      'ems.user': jsonEncode({'id': 't1'}),
      'ems.reportVerification.t1.session-1': true,
    });
    await LanguageService.setLanguage(AppLanguage.en);
    await tester.pumpWidget(wrapScreen(const TechnicianReportScreen(
      session: TechnicianWorkSession(
        id: 'session-1', jobId: 'shift-1', jobSource: 'scheduled_job',
        jobCode: 'WO-1', jobTitle: 'Job', status: 'completed', checkInAt: '2026-12-01T05:00:00Z',
      ),
    )));
    await tester.pumpAndSettle();
    expect(find.text('Check report status'), findsOneWidget);
  });

  testWidgets('found pending report finishes without posting or requiring photos', (tester) async {
    SharedPreferences.setMockInitialValues({
      'ems.user': jsonEncode({'id': 't1'}),
      'ems.reportVerification.t1.session-1': true,
    });
    await LanguageService.setLanguage(AppLanguage.en);
    var posts = 0;
    TechnicianService.debugOverrideClient(MockClient((request) async {
      if (request.method == 'POST') posts++;
      return http.Response(jsonEncode([{
        'workSessionId': 'session-1', 'scheduledJobId': 'shift-1', 'status': 'submitted',
      }]), 200);
    }));
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: Builder(builder: (context) => TextButton(
      onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const TechnicianReportScreen(
        session: TechnicianWorkSession(
          id: 'session-1', jobId: 'shift-1', jobSource: 'scheduled_job',
          jobCode: 'WO-1', jobTitle: 'Job', status: 'completed', checkInAt: '2026-12-01T05:00:00Z',
        ),
      ))),
      child: const Text('Open report'),
    )))));
    await tester.tap(find.text('Open report'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Check report status'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Finish'));
    await tester.pumpAndSettle();
    expect(find.text('Open report'), findsOneWidget);
    expect(posts, 0);
  });

  test('a rejected report can be tried again if job status is unavailable', () async {
    SharedPreferences.setMockInitialValues({
      'ems.user': jsonEncode({'id': 't1', 'name': 'Bom'}),
    });
    var posts = 0;
    TechnicianService.debugOverrideClient(MockClient((request) async {
      if (request.url.path.endsWith('/technician-reports') && request.method == 'POST') {
        posts++;
        return http.Response(jsonEncode({'message': 'confirm the job status'}), 400);
      }
      return http.Response('[]', 200);
    }));
    Future<void> submit() async => TechnicianService.submitReport(
      sessionId: 'session-1', scheduledJobId: 'shift-1', workDescription: 'Done',
    );
    await expectLater(submit(), throwsA(isA<TechnicianApiException>()));
    await expectLater(submit(), throwsA(isA<TechnicianApiException>()));
    expect(posts, 2);
  });

  test('a retry after status confirmation stays protected when its outcome is unknown', () async {
    SharedPreferences.setMockInitialValues({
      'ems.user': jsonEncode({'id': 't1', 'name': 'Bom'}),
    });
    var posts = 0;
    TechnicianService.debugOverrideClient(MockClient((request) async {
      if (request.url.path.endsWith('/confirm-job-status')) return http.Response('{}', 200);
      if (request.url.path.endsWith('/technician-reports')) {
        if (request.method == 'GET') return http.Response('[]', 200);
        posts++;
        if (posts == 1) return http.Response(jsonEncode({'message': 'confirm the job status'}), 400);
        throw http.ClientException('connection lost');
      }
      return http.Response('', 404);
    }));
    Future<void> submit() async => TechnicianService.submitReport(
      sessionId: 'session-1', scheduledJobId: 'shift-1',
      jobStatusAtCheckout: 'completed', workDescription: 'Done',
    );
    await expectLater(submit(), throwsA(isA<ReportVerificationPendingException>()));
    await expectLater(submit(), throwsA(isA<ReportVerificationPendingException>()));
    expect(posts, 2);
  });

  test(
    'work order check-in uses workOrderId and rejects unknown job type',
    () async {
      SharedPreferences.setMockInitialValues({
        'ems.user': jsonEncode({'id': 't1', 'name': 'Bom'}),
      });
      Map<String, dynamic>? body;
      var requests = 0;
      TechnicianService.debugOverrideClient(
        MockClient((request) async {
          requests++;
          if (request.url.path.endsWith('/technician/check-in')) {
            return http.Response('', 404);
          }
          if (request.url.path.endsWith('/work-sessions/check-in')) {
            body = jsonDecode(request.body) as Map<String, dynamic>;
            return http.Response('{}', 201);
          }
          return http.Response('{}', 200);
        }),
      );
      await TechnicianService.checkIn(
        jobId: 'order-1',
        jobSource: 'work_order',
        windowCode: 'morning_in',
      );
      expect(body?['workOrderId'], 'order-1');
      expect(body?.containsKey('scheduledJobId'), isFalse);
      expect(body?.containsKey('teamMemberId'), isFalse);
      expect(body?.containsKey('createdBy'), isFalse);
      final before = requests;
      await expectLater(
        TechnicianService.checkIn(
          jobId: 'shift-1',
          jobSource: 'unknown',
          windowCode: 'morning_in',
        ),
        throwsA(isA<TechnicianApiException>()),
      );
      expect(requests, before);
    },
  );

  test('check-in preserves backend morning-scan conflict', () async {
    TechnicianService.debugOverrideClient(
      MockClient((request) async {
        if (request.url.path.endsWith('/work-sessions/check-in')) {
          return http.Response(
            jsonEncode({'message': 'A counted morning scan is required'}),
            409,
          );
        }
        return http.Response('{}', 200);
      }),
    );
    await expectLater(
      TechnicianService.checkIn(
        jobId: 'shift-1',
        jobSource: 'scheduled_job',
        windowCode: 'morning_in',
      ),
      throwsA(
        isA<TechnicianApiException>()
            .having((e) => e.statusCode, 'status', 409)
            .having((e) => e.message, 'message', contains('morning scan')),
      ),
    );
  });

  test(
    'scheduled workflow reports backend rejection instead of false success',
    () async {
      SharedPreferences.setMockInitialValues({
        'ems.user': jsonEncode({'id': 't1', 'name': 'Bom'}),
      });
      final requests = <String>[];
      TechnicianService.debugOverrideClient(
        MockClient((request) async {
          final path = request.url.path;
          requests.add(path);
          if (path.endsWith('/technician/check-in') ||
              path.endsWith('/technician/check-out') ||
              path.endsWith('/technician/reports')) {
            return http.Response('', 404);
          }
          if (path.endsWith('/work-sessions/check-in')) {
            final body = jsonDecode(request.body) as Map<String, dynamic>;
            expect(body['scheduledJobId'], 'shift-1');
            expect(body.containsKey('workOrderId'), isFalse);
            return http.Response(jsonEncode({'id': 'session-1'}), 201);
          }
          if (path.endsWith('/technician-reports')) {
            final body = jsonDecode(request.body) as Map<String, dynamic>;
            expect(body['workSessionId'], 'session-1');
            expect(body['scheduledJobId'], 'shift-1');
            return http.Response(
              jsonEncode({
                'message': 'Report rejected',
              }),
              400,
            );
          }
          return http.Response('{}', 200);
        }),
      );
      await TechnicianService.checkIn(
        jobId: 'shift-1',
        jobSource: 'scheduled_job',
        windowCode: 'morning_in',
      );
      await TechnicianService.checkOut(
        sessionId: 'session-1',
        windowCode: 'leave',
        jobStatus: 'completed',
      );
      await expectLater(
        TechnicianService.submitReport(
          sessionId: 'session-1',
          scheduledJobId: 'shift-1',
          workDescription: 'Done',
        ),
        throwsA(
          isA<TechnicianApiException>().having(
            (e) => e.statusCode,
            'status',
            400,
          ),
        ),
      );
      expect(
        requests.any((p) => p.endsWith('/work-sessions/session-1/check-out')),
        isTrue,
      );
      expect(
        requests.any(
          (p) => p.endsWith('/work-sessions/session-1/confirm-job-status'),
        ),
        isTrue,
      );
    },
  );

  testWidgets('Non-technician account does NOT see Technician mode UI', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'ems.user': jsonEncode({'id': 'u1', 'name': 'Staff User'}),
      'ems.roles': jsonEncode(['Staff', 'HR Officer']),
    });
    await LanguageService.setLanguage(AppLanguage.en);
    stubBaseAttendance();

    await tester.pumpWidget(wrapScreen(const AttendanceScreen()));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('technician-role-badge')), findsNothing);
    expect(find.byKey(const Key('technician-job-picker')), findsNothing);
  });

  testWidgets('check-in conflict refreshes the job state and explains it', (tester) async {
    const locationChannel = MethodChannel('flutter.baseflow.com/geolocator');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      locationChannel,
      (call) async => call.method == 'isLocationServiceEnabled' ? false : null,
    );
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(locationChannel, null));
    SharedPreferences.setMockInitialValues({
      'ems.authToken': 'test-token',
      'ems.user': jsonEncode({'id': 't1', 'name': 'Touch'}),
      'ems.roles': jsonEncode(['Technician']),
    });
    await LanguageService.setLanguage(AppLanguage.en);
    stubBaseAttendance();
    var refreshes = 0;
    const job = TechnicianJob(id: 'wo-1', jobCode: 'WO-1', title: 'Pump', isMine: true);
    TechnicianService.getMyJobsOverride = () async {
      refreshes++;
      return const TechnicianDashboardData(
        workDate: '2026-11-25', jobs: [job], todaySessions: [],
        completedWindows: {'morning_in'}, nextWindowCode: 'morning_in',
      );
    };
    TechnicianService.checkInOverride = ({
      required jobId, required jobSource, required windowCode,
      latitude, longitude, accuracy, photoStorageKey, notes,
    }) async => throw const TechnicianApiException(statusCode: 409, message: 'Conflict');

    await tester.pumpWidget(wrapScreen(const AttendanceScreen()));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('technician-job-picker')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('job-item-WO-1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('confirm-select-job-button')));
    await tester.pumpAndSettle();
    final before = refreshes;
    await tester.ensureVisible(find.byType(TimeActionButton));
    await tester.tap(find.byType(TimeActionButton));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    Navigator.of(tester.element(find.byType(AttendanceCameraScreen))).pop(CapturedPhoto(
      bytes: Uint8List.fromList([1, 2, 3]), fileName: 'photo.jpg', mimeType: 'image/jpeg',
    ));
    await tester.pumpAndSettle();
    expect(refreshes, greaterThan(before));
    expect(
      find.textContaining(
        'The server reported a conflict. Refresh and check the job status before trying again.',
      ),
      findsOneWidget,
    );
  });

  testWidgets(
    'Technician sees role badge, selects own Job Code, and unlocks Check In',
    (tester) async {
      SharedPreferences.setMockInitialValues({
        'ems.user': jsonEncode({'id': 't1', 'name': 'Touch'}),
        'ems.roles': jsonEncode(['Staff', 'Technician']),
      });
      await LanguageService.setLanguage(AppLanguage.en);
      stubBaseAttendance();

      TechnicianService.getMyJobsOverride = () async =>
          const TechnicianDashboardData(
            workDate: '2026-11-25',
            jobs: [
              TechnicianJob(
                id: 'wo-1',
                jobCode: 'JOB-2611-101',
                title: 'Marine Generator Maintenance',
                description: '500-hour generator inspection at Pier A',
                vesselName: 'M/Y Andaman Star',
                projectName: 'Annual Refit 2026',
                isMine: true,
                assignedToName: 'Touch',
              ),
              TechnicianJob(
                id: 'wo-2',
                jobCode: 'JOB-2611-202',
                title: 'Electrical Panel Diagnostics',
                description: 'Breaker inspection at Dock B',
                isMine: false,
                assignedToName: 'Owen',
              ),
            ],
            todaySessions: [],
            completedWindows: {'morning_in'},
            nextWindowCode: 'morning_in',
          );

      await tester.pumpWidget(wrapScreen(const AttendanceScreen()));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('technician-role-badge')), findsOneWidget);
      expect(find.byKey(const Key('technician-job-picker')), findsOneWidget);
      expect(find.byKey(const Key('technician-my-jobs-badge')), findsOneWidget);
      expect(find.textContaining('Select your Job Code above'), findsOneWidget);

      // Open All Job Codes page -> own job highlighted at top, other jobs below
      await tester.tap(find.byKey(const Key('technician-job-picker')));
      await tester.pumpAndSettle();

      expect(find.text('YOUR JOB'), findsOneWidget);
      expect(find.text('JOB-2611-101'), findsOneWidget);
      expect(find.text('M/Y Andaman Star'), findsOneWidget);
      expect(find.text('JOB-2611-202'), findsOneWidget);

      // Tap own job -> shows confirmation dialog to prevent human error -> confirm -> pops back to AttendanceScreen
      await tester.tap(find.byKey(const Key('job-item-JOB-2611-101')));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('confirm-job-selection-dialog')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const Key('confirm-select-job-button')));
      await tester.pumpAndSettle();

      expect(
        find.text('500-hour generator inspection at Pier A'),
        findsOneWidget,
      );
      expect(find.descendant(
        of: find.byKey(const Key('shift-job-heading')),
        matching: find.text('M/Y Andaman Star'),
      ), findsOneWidget);
      expect(find.textContaining('Start Job · JOB-2611-101'), findsOneWidget);

      // Unselect via quick clear button -> Check In disables again
      await tester.tap(find.byKey(const Key('technician-clear-job-button')));
      await tester.pumpAndSettle();

      expect(find.textContaining('Select your Job Code above'), findsOneWidget);
    },
  );

  testWidgets(
    'Technician with active session sees GPS badge and Lunch/Leave Check Out options',
    (tester) async {
      SharedPreferences.setMockInitialValues({
        'ems.authToken': 'test-token',
        'ems.user': jsonEncode({'id': 't1', 'name': 'Touch'}),
        'ems.roles': jsonEncode(['Technician']),
      });
      await LanguageService.setLanguage(AppLanguage.en);
      stubBaseAttendance();

      TechnicianService.getMyJobsOverride = () async =>
          const TechnicianDashboardData(
            workDate: '2026-11-25',
            jobs: [
              TechnicianJob(
                id: 'wo-1',
                jobCode: 'JOB-2611-101',
                title: 'Marine Generator Maintenance',
              ),
            ],
            activeSession: TechnicianWorkSession(
              id: 'sess-1',
              jobId: 'wo-1',
              jobCode: 'JOB-2611-101',
              jobTitle: 'Marine Generator Maintenance',
              vesselName: 'M/Y Andaman Star',
              status: 'active',
              checkInAt: '2026-11-25T01:30:00.000Z',
              checkInLatitude: 7.8804,
              checkInLongitude: 98.3923,
            ),
            todaySessions: [
              TechnicianWorkSession(
                id: 'sess-1',
                jobId: 'wo-1',
                jobCode: 'JOB-2611-101',
                jobTitle: 'Marine Generator Maintenance',
                status: 'active',
                checkInAt: '2026-11-25T01:30:00.000Z',
                checkInLatitude: 7.8804,
                checkInLongitude: 98.3923,
              ),
            ],
            completedWindows: {'morning_in'},
            nextWindowCode: 'lunch_out',
          );

      await tester.pumpWidget(wrapScreen(const AttendanceScreen()));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('technician-active-job-card')),
        findsOneWidget,
      );
      expect(find.text('M/Y Andaman Star'), findsWidgets);
      expect(find.byKey(const Key('technician-work-timer')), findsOneWidget);
      expect(find.textContaining('GPS 7.8804, 98.3923'), findsOneWidget);
      expect(find.byKey(const Key('technician-break-button')), findsNothing);
      expect(find.text('END JOB'), findsOneWidget);

      // Tap Check Out -> opens auto-locked checkout sheet (no manual period toggle)
      await tester.tap(find.text('END JOB'));
      await tester.pumpAndSettle();

      expect(find.text('Lunch Break Out'), findsOneWidget);
      expect(find.text('End of Day (Leave)'), findsNothing);
      expect(find.text('In Progress'), findsOneWidget);
      expect(find.text('Completed'), findsOneWidget);
      expect(find.text('Take Photo & Check Out'), findsOneWidget);
    },
  );

  testWidgets(
    'Technician on break sees Resume Work button and End Shift Now prompt',
    (tester) async {
      SharedPreferences.setMockInitialValues({
        'ems.authToken': 'test-token',
        'ems.user': jsonEncode({'id': 't1', 'name': 'Touch'}),
        'ems.roles': jsonEncode(['Technician']),
      });
      await LanguageService.setLanguage(AppLanguage.en);
      stubBaseAttendance();

      TechnicianService.getMyJobsOverride = () async =>
          const TechnicianDashboardData(
            workDate: '2026-11-26',
            jobs: [
              TechnicianJob(
                id: 'wo-1',
                jobCode: 'JOB-2611-101',
                title: 'Marine Generator Maintenance',
              ),
            ],
            breakSession: TechnicianWorkSession(
              id: 'sess-brk',
              jobId: 'wo-1',
              jobCode: 'JOB-2611-101',
              jobTitle: 'Marine Generator Maintenance',
              status: 'completed',
              checkInAt: '2026-11-26T01:30:00.000Z',
              checkOutAt: '2026-11-26T05:00:00.000Z',
              jobStatusAtCheckout: 'on_break',
            ),
            todaySessions: [],
            completedWindows: {'morning_in', 'lunch_out'},
            nextWindowCode: 'afternoon_in',
          );

      await tester.pumpWidget(wrapScreen(const AttendanceScreen()));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('technician-on-break-card')), findsOneWidget);
      expect(find.text('RESUME WORK'), findsOneWidget);
      expect(
        find.byKey(const Key('technician-end-from-break-card')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('technician-end-from-break-button')),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'Pending work report locks next job until technician submits the report',
    (tester) async {
      SharedPreferences.setMockInitialValues({
        'ems.authToken': 'test-token',
        'ems.user': jsonEncode({'id': 't1', 'name': 'Touch'}),
        'ems.roles': jsonEncode(['Technician']),
      });
      await LanguageService.setLanguage(AppLanguage.en);
      stubBaseAttendance();

      var reportSubmitted = false;
      TechnicianService.getMyJobsOverride = () async => TechnicianDashboardData(
        workDate: '2026-11-25',
        jobs: const [
          TechnicianJob(
            id: 'wo-1',
            jobCode: 'JOB-2611-101',
            title: 'Marine Generator Maintenance',
          ),
        ],
        pendingReportSession: reportSubmitted
            ? null
            : const TechnicianWorkSession(
                id: 'sess-1',
                jobId: 'wo-1',
                jobCode: 'JOB-2611-101',
                jobTitle: 'Marine Generator Maintenance',
                status: 'completed',
                checkInAt: '2026-11-25T01:30:00.000Z',
                checkOutAt: '2026-11-25T05:00:00.000Z',
                durationMinutes: 210,
              ),
        todaySessions: const [],
        completedWindows: const {'morning_in', 'lunch_out'},
        nextWindowCode: 'afternoon_in',
      );

      String? submittedFindings;
      TechnicianService.submitReportOverride =
          ({
            required sessionId,
            required workDescription,
            required workType,
            findings,
            recommendations,
            photos = const [],
          }) async {
            reportSubmitted = true;
            submittedFindings = findings;
            return {
              'report': {'id': 'rep-1', 'status': 'submitted'},
            };
          };

      LocalPhotoStore.debugSaveOverride = (_, _) async => '/tmp/mock.jpg';
      LocalPhotoStore.debugDeleteOverride = (_) async {};
      TechnicianReportScreen.debugPickGalleryPhotosOverride = (_) async =>
          List.generate(
            4,
            (i) => CapturedPhoto(
              bytes: Uint8List.fromList([1, 2, 3, i]),
              fileName: 'work_$i.jpg',
              mimeType: 'image/jpeg',
            ),
          );

      await tester.pumpWidget(wrapScreen(const AttendanceScreen()));
      await tester.pumpAndSettle();

      // Startup center alert appears automatically for the pending report
      expect(
        find.byKey(const Key('pending-report-startup-dialog')),
        findsOneWidget,
      );
      await tester.tap(
        find.byKey(const Key('pending-report-startup-ok-button')),
      );
      await tester.pumpAndSettle();

      // Navigates straight to the pending report screen
      expect(find.byKey(const Key('add-report-photo-button')), findsOneWidget);
      expect(find.byKey(const Key('report-findings-field')), findsOneWidget);

      final galleryBtn = find.byKey(const Key('pick-report-gallery-button'));
      await tester.ensureVisible(galleryBtn);
      await tester.pumpAndSettle();
      await tester.tap(galleryBtn);
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('report-description-field')),
        'Replaced oil filter and verified voltage output.',
      );
      await tester.enterText(
        find.byKey(const Key('report-findings-field')),
        'Minor oil seepage around gasket.',
      );
      final submitBtn = find.byKey(
        const Key('submit-technician-report-button'),
      );
      await tester.ensureVisible(submitBtn);
      await tester.pumpAndSettle();
      await tester.tap(submitBtn);
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('confirm-submit-report-dialog')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const Key('confirm-submit-report-button')));
      await tester.pumpAndSettle();

      expect(submittedFindings, 'Minor oil seepage around gasket.');
      // Report lock disappears and Job Picker unlocks for the next job
      expect(
        find.byKey(const Key('technician-pending-report-card')),
        findsNothing,
      );
      expect(find.byKey(const Key('technician-job-picker')), findsOneWidget);
    },
  );

  testWidgets(
    'Settings shows Job & Report History for Technician/Admin and displays reports',
    (tester) async {
      SharedPreferences.setMockInitialValues({
        'ems.authToken': 'test-token',
        'ems.user': jsonEncode({'id': 't1', 'name': 'Touch'}),
        'ems.roles': jsonEncode(['Technician']),
      });
      await LanguageService.setLanguage(AppLanguage.en);

      TechnicianService.getHistoryOverride = () async =>
          const TechnicianHistoryResponse(
            isAdmin: false,
            items: [
              TechnicianHistoryItem(
                sessionId: 'sess-1',
                technicianName: 'Touch',
                isMine: true,
                jobCode: 'JOB-2611-101',
                jobTitle: 'Marine Generator Maintenance',
                sessionStatus: 'completed',
                checkInAt: '2026-11-25T01:30:00.000Z',
                checkOutAt: '2026-11-25T05:00:00.000Z',
                durationMinutes: 210,
                jobStatusAtCheckout: 'completed',
                hasGps: true,
                reportId: 'rep-1',
                reportNumber: 'TR-20261125-ABCD',
                workType: 'maintenance',
                workDescription: 'Changed oil filter and checked voltage.',
                findings: 'Minor oil leak on gasket',
                photoCount: 2,
                reportStatus: 'submitted',
              ),
            ],
          );

      await tester.pumpWidget(wrapScreen(const SettingsScreen()));
      await tester.pumpAndSettle();

      expect(find.text('Job & Report History'), findsOneWidget);
      await tester.ensureVisible(find.text('Job & Report History'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Job & Report History'));
      await tester.pumpAndSettle();

      expect(find.text('JOB-2611-101'), findsOneWidget);
      expect(find.textContaining('TR-20261125-ABCD'), findsOneWidget);
      expect(find.text('2 photos'), findsOneWidget);
      expect(
        find.text('Changed oil filter and checked voltage.'),
        findsNothing,
      );
      expect(find.textContaining('Minor oil leak on gasket'), findsNothing);

      await tester.tap(find.byKey(const Key('history-card-sess-1')));
      await tester.pumpAndSettle();

      expect(
        find.text('Changed oil filter and checked voltage.'),
        findsOneWidget,
      );
      expect(find.textContaining('Minor oil leak on gasket'), findsOneWidget);
    },
  );

  testWidgets(
    'TechnicianReportScreen restores saved draft and deletes it on submit',
    (tester) async {
      final uploadResponse = Completer<http.Response>();
      SharedPreferences.setMockInitialValues({
        'ems.authToken': 'test-token',
        'ems.user': jsonEncode({'id': 't1', 'name': 'Touch'}),
        'ems.reportDraft.job-draft-1': jsonEncode({
          'workType': 'repair',
          'desc': 'Replaced coolant pump seal',
          'findings': 'Minor wear on impeller',
          'recommend': 'Recheck after sea trial',
        }),
      });
      TechnicianService.submitReportOverride = ({
        required String sessionId,
        required String workDescription,
        String workType = 'service',
        String? findings,
        String? recommendations,
        List<String> photos = const [],
      }) async => {'ok': true};

      AttendanceService.debugOverrideClient(
        MockClient((_) => uploadResponse.future),
      );
      LocalPhotoStore.debugSaveOverride = (_, _) async => '/tmp/draft.jpg';
      LocalPhotoStore.debugDeleteOverride = (_) async {};
      TechnicianReportScreen.debugPickGalleryPhotosOverride = (_) async =>
          List.generate(
            4,
            (i) => CapturedPhoto(
              bytes: Uint8List.fromList([5, 6, 7, i]),
              fileName: 'draft_$i.jpg',
              mimeType: 'image/jpeg',
            ),
          );

      await tester.pumpWidget(
        wrapScreen(
          const TechnicianReportScreen(
            job: TechnicianJob(
              id: 'job-draft-1',
              jobCode: 'WO-000099',
              title: 'Coolant Pump Repair',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('report-draft-restored-banner')),
        findsOneWidget,
      );
      expect(find.text('Replaced coolant pump seal'), findsOneWidget);

      final galleryBtn = find.byKey(const Key('pick-report-gallery-button'));
      await tester.ensureVisible(galleryBtn);
      await tester.pumpAndSettle();
      await tester.tap(galleryBtn);
      await tester.pumpAndSettle();

      final submitBtn = find.byKey(
        const Key('submit-technician-report-button'),
      );
      await tester.ensureVisible(submitBtn);
      await tester.pumpAndSettle();
      await tester.tap(submitBtn);
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('confirm-submit-report-dialog')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const Key('confirm-submit-report-button')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.byKey(const Key('report-submitting-overlay')), findsOneWidget);
      expect(
        tester.widget<FilledButton>(find.byKey(const Key('submit-technician-report-button'))).onPressed,
        isNull,
      );
      uploadResponse.complete(http.Response(jsonEncode({'storageKey': 'uploads/draft.jpg'}), 200));
      await tester.pumpAndSettle();

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('ems.reportDraft.job-draft-1'), isNull);
    },
  );

  testWidgets(
    'TechnicianReportScreen requires at least 4 photos before submitting',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      await LanguageService.setLanguage(AppLanguage.en);

      var calledSubmit = false;
      TechnicianService.submitReportOverride = ({
        required String sessionId,
        required String workDescription,
        String workType = 'service',
        String? findings,
        String? recommendations,
        List<String> photos = const [],
      }) async {
        calledSubmit = true;
        return {'ok': true};
      };

      await tester.pumpWidget(
        wrapScreen(
          const TechnicianReportScreen(
            job: TechnicianJob(
              id: 'job-photo-req',
              jobCode: 'WO-REQ-1',
              title: 'Photo Required Job',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('report-photo-required-hint')),
        findsOneWidget,
      );

      await tester.enterText(
        find.byKey(const Key('report-description-field')),
        'Replaced bilge pump and tested flow.',
      );
      final submitBtn = find.byKey(
        const Key('submit-technician-report-button'),
      );
      await tester.ensureVisible(submitBtn);
      await tester.pumpAndSettle();
      await tester.tap(submitBtn);
      await tester.pumpAndSettle();

      expect(
        find.text('Please attach at least 4 work photos before submitting.'),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('confirm-submit-report-dialog')),
        findsNothing,
      );
      expect(calledSubmit, isFalse);
    },
  );

  testWidgets(
    'TechnicianReportScreen asks confirmation before clearing saved draft',
    (tester) async {
      SharedPreferences.setMockInitialValues({
        'ems.reportDraft.job-draft-2': jsonEncode({
          'workType': 'service',
          'desc': 'Checked generator belts',
          'findings': '',
          'recommend': '',
        }),
      });
      await LanguageService.setLanguage(AppLanguage.en);

      await tester.pumpWidget(
        wrapScreen(
          const TechnicianReportScreen(
            job: TechnicianJob(
              id: 'job-draft-2',
              jobCode: 'WO-000100',
              title: 'Belt Check',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Checked generator belts'), findsOneWidget);

      await tester.tap(find.text('Clear'));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('confirm-clear-draft-dialog')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const Key('confirm-clear-draft-button')));
      await tester.pumpAndSettle();

      expect(find.text('Checked generator belts'), findsNothing);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('ems.reportDraft.job-draft-2'), isNull);
    },
  );

  test(
    'AppStrings.friendlyError translates network and server errors cleanly',
    () async {
      await LanguageService.setLanguage(AppLanguage.en);
      expect(
        AppStrings.friendlyError(Exception('TimeoutException after 0:00:15')),
        contains('Connection timed out'),
      );
      expect(
        AppStrings.friendlyError(
          Exception('SocketException: Failed host lookup'),
        ),
        contains('Unable to connect to the server'),
      );
      expect(
        AppStrings.friendlyError(Exception('502 Bad Gateway')),
        contains('temporarily unavailable'),
      );
      expect(
        AppStrings.friendlyError(Exception('Work order already closed')),
        'Work order already closed',
      );
    },
  );

  testWidgets(
    'ProfileScreen blocks Log Out and Switch Account when ON SITE session is active',
    (tester) async {
      SharedPreferences.setMockInitialValues({
        'ems.token': 'tok-1',
        'ems.user': jsonEncode({'id': 't1', 'name': 'Touch'}),
        'ems.roles': jsonEncode(['Technician']),
      });
      await LanguageService.setLanguage(AppLanguage.en);

      AuthService.debugOverrideClient(
        MockClient((request) async {
          return http.Response(
            jsonEncode({
              'user': {'id': 't1', 'name': 'Touch'},
              'roles': ['Technician'],
            }),
            200,
          );
        }),
      );
      TechnicianService.lastDashboardData = const TechnicianDashboardData(
        workDate: '2026-11-27',
        jobs: [],
        activeSession: TechnicianWorkSession(
          id: 'sess-active-1',
          jobId: 'wo-17',
          jobCode: 'WO-000017',
          jobTitle: 'Engine Overhaul',
          status: 'active',
          checkInAt: '2026-11-27T01:30:00.000Z',
        ),
        todaySessions: [],
        completedWindows: {},
      );

      await tester.pumpWidget(wrapScreen(const ProfileScreen()));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('profile-active-job-lock-banner')),
        findsOneWidget,
      );

      final logoutBtn = find.text('Log Out');
      await tester.ensureVisible(logoutBtn);
      await tester.pumpAndSettle();
      await tester.tap(logoutBtn);
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('logout-warning-dialog')), findsOneWidget);
      expect(find.textContaining('WO-000017'), findsWidgets);
      expect(find.byKey(const Key('confirm-logout-button')), findsNothing);

      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();

      final switchBtn = find.byKey(const Key('switch-account-button'));
      await tester.ensureVisible(switchBtn);
      await tester.pumpAndSettle();
      await tester.tap(switchBtn);
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('switch-account-blocked-dialog')),
        findsOneWidget,
      );
      expect(find.textContaining('WO-000017'), findsWidgets);
    },
  );

  testWidgets(
    'ProfileScreen blocks Log Out and Switch Account while on break',
    (tester) async {
      SharedPreferences.setMockInitialValues({
        'ems.token': 'tok-1',
        'ems.user': jsonEncode({'id': 't1', 'name': 'Touch'}),
        'ems.roles': jsonEncode(['Technician']),
      });
      await LanguageService.setLanguage(AppLanguage.en);

      AuthService.debugOverrideClient(
        MockClient((request) async {
          return http.Response(
            jsonEncode({
              'user': {'id': 't1', 'name': 'Touch'},
              'roles': ['Technician'],
            }),
            200,
          );
        }),
      );
      TechnicianService.lastDashboardData = const TechnicianDashboardData(
        workDate: '2026-11-27',
        jobs: [],
        breakSession: TechnicianWorkSession(
          id: 'sess-brk-9',
          jobId: 'wo-19',
          jobCode: 'WO-000019',
          jobTitle: 'Generator Check',
          status: 'active',
          checkInAt: '2026-11-27T01:30:00.000Z',
          currentSegmentType: 'break',
        ),
        todaySessions: [],
        completedWindows: {},
      );

      await tester.pumpWidget(wrapScreen(const ProfileScreen()));
      await tester.pumpAndSettle();

      final switchBtn = find.byKey(const Key('switch-account-button'));
      await tester.ensureVisible(switchBtn);
      await tester.pumpAndSettle();
      await tester.tap(switchBtn);
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('switch-account-blocked-dialog')),
        findsOneWidget,
      );
      expect(find.textContaining('WO-000019'), findsWidgets);

      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();

      final logoutBtn = find.text('Log Out');
      await tester.ensureVisible(logoutBtn);
      await tester.pumpAndSettle();
      await tester.tap(logoutBtn);
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('logout-warning-dialog')), findsOneWidget);
      expect(find.byKey(const Key('confirm-logout-button')), findsNothing);
    },
  );

  testWidgets(
    'TechnicianJobsScreen hides completed submitted jobs and closed jobs',
    (tester) async {
      await LanguageService.setLanguage(AppLanguage.en);

      await tester.pumpWidget(
        wrapScreen(
          const TechnicianJobsScreen(
            jobs: [
              TechnicianJob(
                id: 'wo-open',
                jobCode: 'WO-OPEN-1',
                title: 'Active Generator Job',
                isMine: true,
                status: 'open',
              ),
              TechnicianJob(
                id: 'wo-done',
                jobCode: 'WO-DONE-1',
                title: 'Submitted Engine Job',
                isMine: true,
                status: 'open',
                reportSubmitted: true,
                lastCheckoutStatus: 'completed',
              ),
              TechnicianJob(
                id: 'wo-closed',
                jobCode: 'WO-CLOSED-1',
                title: 'Closed Archive Job',
                isMine: true,
                status: 'closed',
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('ASSIGNED TO YOU (1)'), findsOneWidget);
      expect(find.text('WO-OPEN-1'), findsOneWidget);
      expect(find.text('WO-DONE-1'), findsNothing);
      expect(find.text('WO-CLOSED-1'), findsNothing);
      expect(find.textContaining('SUBMITTED'), findsNothing);
    },
  );

  testWidgets(
    'Technician who already scanned attendance sees Start Job instead of Check In',
    (tester) async {
      SharedPreferences.setMockInitialValues({
        'ems.authToken': 'test-token',
        'ems.user': jsonEncode({'id': 't1', 'name': 'Touch'}),
        'ems.roles': jsonEncode(['Technician']),
      });
      await LanguageService.setLanguage(AppLanguage.en);

      AttendanceService.debugOverrideClient(
        MockClient((request) async {
          if (request.url.path.endsWith('/my-scans')) {
            return http.Response('[]', 200);
          }
          return http.Response(
            jsonEncode({
              'currentWorkDate': '2026-11-27',
              'currentWindowCode': 'morning_in',
              'latestEvent': {
                'windowCode': 'morning_in',
                'scannedAt': '2026-11-27T01:00:00.000Z',
              },
              'latestCountedEvent': {
                'windowCode': 'morning_in',
                'scannedAt': '2026-11-27T01:00:00.000Z',
              },
            }),
            200,
          );
        }),
      );

      TechnicianService.getMyJobsOverride = () async =>
          const TechnicianDashboardData(
            workDate: '2026-11-27',
            jobs: [
              TechnicianJob(
                id: 'wo-200',
                jobCode: 'WO-200',
                title: 'Hull Inspection',
                isMine: true,
              ),
            ],
            todaySessions: [],
            completedWindows: {'morning_in'},
            nextWindowCode: 'afternoon_in',
          );

      await tester.pumpWidget(wrapScreen(const AttendanceScreen()));
      await tester.pumpAndSettle();

      expect(find.text('START JOB'), findsOneWidget);
      expect(find.text('CHECK IN'), findsNothing);
      expect(
        find.byKey(const Key('technician-scan-reminder-banner')),
        findsNothing,
      );
    },
  );

  testWidgets(
    'Technician with job today and stale yesterday scan sees scan reminder and Check In',
    (tester) async {
      SharedPreferences.setMockInitialValues({
        'ems.authToken': 'test-token',
        'ems.user': jsonEncode({'id': 't1', 'name': 'Touch'}),
        'ems.roles': jsonEncode(['Technician']),
      });
      await LanguageService.setLanguage(AppLanguage.en);

      AttendanceService.debugOverrideClient(
        MockClient((request) async {
          if (request.url.path.endsWith('/my-scans')) {
            return http.Response('[]', 200);
          }
          return http.Response(
            jsonEncode({
              'currentWorkDate': '2026-11-27',
              'currentWindowCode': 'morning_in',
              'latestEvent': {
                'workDate': '2026-11-26',
                'windowCode': 'leave',
                'scannedAt': '2026-11-26T10:00:00.000Z',
              },
              'latestCountedEvent': {
                'workDate': '2026-11-26',
                'windowCode': 'leave',
                'scannedAt': '2026-11-26T10:00:00.000Z',
              },
            }),
            200,
          );
        }),
      );

      TechnicianService.getMyJobsOverride = () async =>
          const TechnicianDashboardData(
            workDate: '2026-11-27',
            jobs: [
              TechnicianJob(
                id: 'wo-201',
                jobCode: 'WO-201',
                title: 'Engine Check',
                isMine: true,
              ),
            ],
            todaySessions: [],
            completedWindows: {},
            nextWindowCode: 'morning_in',
          );

      await tester.pumpWidget(wrapScreen(const AttendanceScreen()));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('technician-scan-reminder-banner')),
        findsOneWidget,
      );
      expect(find.text('CHECK IN'), findsOneWidget);
      expect(find.text('START JOB'), findsNothing);
    },
  );

  testWidgets(
    'Pending TechnicianReportScreen shows back button and saves draft on maybePop',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      await LanguageService.setLanguage(AppLanguage.en);
      await tester.pumpWidget(
        wrapScreen(
          Builder(
            builder: (btnCtx) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  key: const Key('open-locked-report-btn'),
                  onPressed: () {
                    Navigator.of(btnCtx).push(
                      MaterialPageRoute(
                        builder: (_) => const TechnicianReportScreen(
                          session: TechnicianWorkSession(
                            id: 'sess-lock-1',
                            jobId: 'wo-lock-1',
                            jobCode: 'WO-900',
                            jobTitle: 'Locked Report Job',
                            status: 'completed',
                            checkInAt: '2026-11-27T08:00:00Z',
                            reportSubmitted: false,
                          ),
                        ),
                      ),
                    );
                  },
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('open-locked-report-btn')));
      await tester.pumpAndSettle();

      expect(find.byType(TechnicianReportScreen), findsOneWidget);
      expect(find.byType(BackButton), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key('report-description-field')),
        'Checked wiring before leaving for check-out',
      );
      await tester.pump();

      final ctx = tester.element(find.byType(TechnicianReportScreen));
      await Navigator.of(ctx).maybePop();
      await tester.pumpAndSettle();

      expect(find.byType(TechnicianReportScreen), findsNothing);
      expect(find.byKey(const Key('open-locked-report-btn')), findsOneWidget);

      final prefs = await SharedPreferences.getInstance();
      final savedDraft = prefs.getString('ems.reportDraft.sess-lock-1');
      expect(savedDraft, isNotNull);
      expect(savedDraft, contains('Checked wiring before leaving for check-out'));
    },
  );

  testWidgets(
    'Technician with no jobs and no scan today still sees scan reminder banner',
    (tester) async {
      SharedPreferences.setMockInitialValues({
        'ems.authToken': 'test-token',
        'ems.user': jsonEncode({'id': 't1', 'name': 'Touch'}),
        'ems.roles': jsonEncode(['Technician']),
      });
      await LanguageService.setLanguage(AppLanguage.en);
      stubBaseAttendance();

      TechnicianService.getMyJobsOverride = () async =>
          const TechnicianDashboardData(
            workDate: '2026-11-27',
            jobs: [],
            todaySessions: [],
            completedWindows: {},
            nextWindowCode: 'morning_in',
          );

      await tester.pumpWidget(wrapScreen(const AttendanceScreen()));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('technician-scan-reminder-banner')),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'TechnicianJobDetailScreen shows VESSEL & EQUIPMENT card when specs exist and hides when empty',
    (tester) async {
      await LanguageService.setLanguage(AppLanguage.en);

      await tester.pumpWidget(
        wrapScreen(
          const TechnicianJobDetailScreen(
            job: TechnicianJob(
              id: 'wo-spec-1',
              jobCode: 'WO-301',
              title: 'Main Engine Overhaul',
              vesselName: 'PUNN',
              vesselType: 'Tugboat',
              vesselRegistration: 'TH-9981',
              assetName: 'Caterpillar C32',
              assetModel: 'C32 ACERT',
              assetSerial: 'SN-44102',
            ),
            isSelected: false,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('job-vessel-equipment-card')),
        findsOneWidget,
      );
      expect(find.text('Tugboat'), findsOneWidget);
      expect(find.text('TH-9981'), findsOneWidget);
      expect(find.text('Caterpillar C32'), findsOneWidget);
      expect(find.text('C32 ACERT'), findsOneWidget);
      expect(find.text('SN-44102'), findsOneWidget);

      await tester.pumpWidget(
        wrapScreen(
          const TechnicianJobDetailScreen(
            key: ValueKey('detail-spec-2'),
            job: TechnicianJob(
              id: 'wo-spec-2',
              jobCode: 'WO-302',
              title: 'Deck Paint',
              vesselName: 'PUNN',
            ),
            isSelected: false,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('job-vessel-equipment-card')), findsNothing);
    },
  );

  test('TechnicianWorkSession.reportLateMinutes counts minutes past 07:00 next day', () {
    final session = TechnicianWorkSession(
      id: 'sess-dl-1',
      jobId: 'wo-dl-1',
      jobCode: 'WO-401',
      jobTitle: 'Deadline Check',
      status: 'completed',
      checkInAt: DateTime(2026, 11, 26, 8, 0).toIso8601String(),
      checkOutAt: DateTime(2026, 11, 26, 17, 0).toIso8601String(),
      reportSubmitted: false,
    );

    final beforeDeadline = DateTime(2026, 11, 27, 6, 30);
    expect(session.reportLateMinutes(beforeDeadline), 0);
    expect(
      session.reportRemainingTime(beforeDeadline),
      const Duration(minutes: 30),
    );

    final afterDeadline = DateTime(2026, 11, 27, 7, 45);
    expect(session.reportLateMinutes(afterDeadline), 45);
    expect(session.reportRemainingTime(afterDeadline), isNull);
  });

  testWidgets(
    'TechnicianReportScreen shows overdue late-minutes banner when past 07:00 next day',
    (tester) async {
      await LanguageService.setLanguage(AppLanguage.en);

      await tester.pumpWidget(
        wrapScreen(
          TechnicianReportScreen(
            session: TechnicianWorkSession(
              id: 'sess-overdue-1',
              jobId: 'wo-overdue-1',
              jobCode: 'WO-402',
              jobTitle: 'Overdue Report Test',
              status: 'completed',
              checkInAt: DateTime(2026, 11, 20, 8, 0).toIso8601String(),
              checkOutAt: DateTime(2026, 11, 20, 17, 0).toIso8601String(),
              reportSubmitted: false,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('report-late-banner')), findsOneWidget);
      expect(find.textContaining('Overdue by'), findsOneWidget);
    },
  );

  testWidgets(
    'Completed submitted job is cleared from AttendanceScreen selection on refresh',
    (tester) async {
      SharedPreferences.setMockInitialValues({
        'ems.authToken': 'test-token',
        'ems.user': jsonEncode({'id': 't1', 'name': 'Touch'}),
        'ems.roles': jsonEncode(['Technician']),
      });
      await LanguageService.setLanguage(AppLanguage.en);
      stubBaseAttendance();

      var completed = false;
      TechnicianService.getMyJobsOverride = () async => TechnicianDashboardData(
        workDate: '2026-11-27',
        jobs: [
          TechnicianJob(
            id: 'wo-18',
            jobCode: 'WO-000018',
            title: 'Test Job',
            isMine: true,
            reportSubmitted: completed,
            lastCheckoutStatus: completed ? 'completed' : null,
          ),
        ],
        todaySessions: const [],
        completedWindows: const {'morning_in'},
        nextWindowCode: 'afternoon_in',
      );

      await tester.pumpWidget(wrapScreen(const AttendanceScreen()));
      await tester.pumpAndSettle();

      // Open job picker and select WO-000018
      await tester.tap(find.byKey(const Key('technician-job-picker')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('job-item-WO-000018')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('confirm-select-job-button')));
      await tester.pumpAndSettle();

      expect(find.textContaining('WO-000018'), findsWidgets);

      // Now backend reflects reportSubmitted + completed -> refresh clears selection
      completed = true;
      await tester.tap(find.byTooltip('Refresh'));
      await tester.pumpAndSettle();

      expect(find.text('START JOB · WO-000018'), findsNothing);
      expect(find.text('No jobs available today'), findsOneWidget);
      expect(find.textContaining('Tap to view all Job Codes'), findsNothing);
    },
  );

  testWidgets(
    'Submitting report for completed job shows Job Completed celebratory dialog',
    (tester) async {
      SharedPreferences.setMockInitialValues({
        'ems.authToken': 'test-token',
        'ems.user': jsonEncode({'id': 't1', 'name': 'Touch'}),
        'ems.roles': jsonEncode(['Technician']),
      });
      await LanguageService.setLanguage(AppLanguage.en);
      stubBaseAttendance();

      var reportSubmitted = false;
      TechnicianService.getMyJobsOverride = () async => TechnicianDashboardData(
        workDate: '2026-11-27',
        jobs: [
          TechnicianJob(
            id: 'wo-18',
            jobCode: 'WO-000018',
            title: 'Test Job',
            isMine: true,
            reportSubmitted: reportSubmitted,
            lastCheckoutStatus: reportSubmitted ? 'completed' : null,
          ),
        ],
        pendingReportSession: reportSubmitted
            ? null
            : const TechnicianWorkSession(
                id: 'sess-18',
                jobId: 'wo-18',
                jobCode: 'WO-000018',
                jobTitle: 'Test Job',
                status: 'completed',
                jobStatusAtCheckout: 'completed',
                checkInAt: '2026-11-27T01:30:00.000Z',
                checkOutAt: '2026-11-27T09:00:00.000Z',
                durationMinutes: 450,
              ),
        todaySessions: const [],
        completedWindows: const {'morning_in', 'leave_out'},
        nextWindowCode: null,
      );

      TechnicianService.submitReportOverride =
          ({
            required sessionId,
            required workDescription,
            required workType,
            findings,
            recommendations,
            photos = const [],
          }) async {
            reportSubmitted = true;
            return {
              'report': {'id': 'rep-18', 'status': 'submitted'},
            };
          };

      LocalPhotoStore.debugSaveOverride = (_, _) async => '/tmp/final.jpg';
      LocalPhotoStore.debugDeleteOverride = (_) async {};
      TechnicianReportScreen.debugPickGalleryPhotosOverride = (_) async =>
          List.generate(
            4,
            (i) => CapturedPhoto(
              bytes: Uint8List.fromList([9, 10, 11, i]),
              fileName: 'final_$i.jpg',
              mimeType: 'image/jpeg',
            ),
          );

      await tester.pumpWidget(wrapScreen(const AttendanceScreen()));
      await tester.pumpAndSettle();

      await tester.tap(
        find.byKey(const Key('pending-report-startup-ok-button')),
      );
      await tester.pumpAndSettle();

      final galleryBtn = find.byKey(const Key('pick-report-gallery-button'));
      await tester.ensureVisible(galleryBtn);
      await tester.pumpAndSettle();
      await tester.tap(galleryBtn);
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('report-description-field')),
        'Completed final testing and cleanup.',
      );
      final submitBtn = find.byKey(
        const Key('submit-technician-report-button'),
      );
      await tester.ensureVisible(submitBtn);
      await tester.pumpAndSettle();
      await tester.tap(submitBtn);
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('confirm-submit-report-button')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('job-completed-dialog')), findsOneWidget);
      expect(find.text('Job Completed!'), findsOneWidget);
      expect(
        find.textContaining('WO-000018 is completed and your work report'),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const Key('job-completed-ok-button')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('job-completed-dialog')), findsNothing);
    },
  );

  testWidgets(
    'Technician with no jobs and open attendance window can scan attendance directly',
    (tester) async {
      SharedPreferences.setMockInitialValues({
        'ems.authToken': 'test-token',
        'ems.user': jsonEncode({'id': 't1', 'name': 'Touch'}),
        'ems.roles': jsonEncode(['Technician']),
      });
      await LanguageService.setLanguage(AppLanguage.en);

      AttendanceService.debugOverrideClient(
        MockClient((request) async {
          if (request.url.path.endsWith('/my-scans')) {
            return http.Response('[]', 200);
          }
          return http.Response(
            jsonEncode({
              'currentWorkDate': '2026-11-28',
              'currentWindowCode': 'morning_in',
              'latestEvent': null,
              'latestCountedEvent': null,
            }),
            200,
          );
        }),
      );

      TechnicianService.getMyJobsOverride = () async =>
          const TechnicianDashboardData(
            workDate: '2026-11-28',
            jobs: [],
            todaySessions: [],
            completedWindows: {},
            nextWindowCode: 'morning_in',
          );

      await tester.pumpWidget(wrapScreen(const AttendanceScreen()));
      await tester.pumpAndSettle();

      expect(find.text('CHECK IN'), findsOneWidget);
      expect(find.textContaining('Scan · Morning In'), findsOneWidget);
      final button = tester.widget<TimeActionButton>(
        find.byType(TimeActionButton),
      );
      expect(button.enabled, isTrue);
      TechnicianService.debugOverrideClient(MockClient((_) async => http.Response('[]', 200)));
      await tester.tap(find.byKey(const Key('technician-job-picker')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('job-filter-returned')), findsOneWidget);
    },
  );

  testWidgets(
    'TechnicianJobDetailScreen shows ASSIGNED CREW card with crew chips and highlights current user',
    (tester) async {
      SharedPreferences.setMockInitialValues({
        'ems.user': jsonEncode({'id': 't1', 'name': 'Touch'}),
      });
      await LanguageService.setLanguage(AppLanguage.en);

      await tester.pumpWidget(
        wrapScreen(
          const TechnicianJobDetailScreen(
            job: TechnicianJob(
              id: 'wo-crew',
              jobCode: 'WO-CREW-1',
              title: 'Engine Overhaul',
              isMine: true,
              assignedToName: 'M, Bom V.2, Touch',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('job-assigned-crew-card')), findsOneWidget);
      expect(find.text('ASSIGNED CREW (3)'), findsOneWidget);
      expect(find.text('Bom V.2'), findsOneWidget);
      expect(find.text('Touch'), findsOneWidget);
      expect(find.text('YOU'), findsOneWidget);
    },
  );

  testWidgets(
    'JobCompletedDialog shows Shift Report Saved copy for in-progress jobs',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      await LanguageService.setLanguage(AppLanguage.en);

      await tester.pumpWidget(
        wrapScreen(const JobCompletedDialog(jobCode: 'WO-99', isCompleted: false)),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('job-completed-dialog')), findsOneWidget);
      expect(find.text('Shift Report Saved!'), findsOneWidget);
      expect(find.textContaining('WO-99'), findsOneWidget);
      expect(find.text('Got It'), findsOneWidget);
    },
  );

  testWidgets(
    'TechnicianReportScreen attaches photos from gallery and caps at 50',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      await LanguageService.setLanguage(AppLanguage.en);
      LocalPhotoStore.debugSaveOverride = (id, _) async => '/mock/$id.png';

      final pngBytes = base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jRZkAAAAASUVORK5CYII=',
      );
      TechnicianReportScreen.debugPickGalleryPhotosOverride = (remaining) async {
        return List.generate(
          52,
          (i) => CapturedPhoto(
            bytes: pngBytes,
            fileName: 'gal_$i.png',
            mimeType: 'image/png',
          ),
        );
      };

      await tester.pumpWidget(
        wrapScreen(
          const TechnicianReportScreen(
            job: TechnicianJob(
              id: 'j-gal',
              jobCode: 'WO-GAL-1',
              title: 'Gallery Upload Test',
              isMine: true,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.ensureVisible(
        find.byKey(const Key('pick-report-gallery-button')),
      );
      await tester.pumpAndSettle();
      final galleryBtn = find.byKey(const Key('pick-report-gallery-button'));
      await tester.ensureVisible(galleryBtn);
      await tester.pumpAndSettle();
      await tester.tap(galleryBtn);
      await tester.pumpAndSettle();

      expect(
        find.text('WORK PHOTOS * (50/50 · MIN 4)', skipOffstage: false),
        findsOneWidget,
      );
      expect(find.text('Max 50'), findsOneWidget);
    },
  );

  testWidgets(
    'TechnicianReportScreen shows loading dialog immediately while picking photos and closes when done',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      await LanguageService.setLanguage(AppLanguage.en);
      LocalPhotoStore.debugSaveOverride = (id, _) async => '/mock/$id.png';

      final pngBytes = base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jRZkAAAAASUVORK5CYII=',
      );
      final completer = Completer<List<CapturedPhoto>>();
      TechnicianReportScreen.debugPickGalleryPhotosOverride = (_) {
        return completer.future;
      };

      await tester.pumpWidget(
        wrapScreen(
          const TechnicianReportScreen(
            job: TechnicianJob(
              id: 'j-load',
              jobCode: 'WO-LOAD-1',
              title: 'Loading Dialog Test',
              isMine: true,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final galleryBtn = find.byKey(const Key('pick-report-gallery-button'));
      await tester.ensureVisible(galleryBtn);
      await tester.pumpAndSettle();
      await tester.tap(galleryBtn);
      await tester.pump();

      expect(
        find.byKey(const Key('report-photo-loading-dialog')),
        findsOneWidget,
      );
      expect(find.text('Opening photo library...'), findsOneWidget);

      completer.complete([
        CapturedPhoto(
          bytes: pngBytes,
          fileName: 'gal_0.png',
          mimeType: 'image/png',
        ),
      ]);
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('report-photo-loading-dialog')),
        findsNothing,
      );
      expect(
        find.text('WORK PHOTOS * (1/50 · MIN 4)', skipOffstage: false),
        findsOneWidget,
      );
    },
  );

  test(
    'DailyBreakQuotaStore accumulates breaks per day, caps at 1h, and resets next Bangkok day',
    () async {
      SharedPreferences.setMockInitialValues({});
      addTearDown(() => DailyBreakQuotaStore.nowProvider = DateTime.now);

      final day1Start = DateTime.utc(2026, 12, 2, 3, 0); // 10:00 BKK
      DailyBreakQuotaStore.nowProvider = () => day1Start;
      await DailyBreakQuotaStore.markBreakStarted(
        userId: 't1',
        sessionId: 's1',
      );
      final after20m = await DailyBreakQuotaStore.markBreakEnded(
        userId: 't1',
        now: day1Start.add(const Duration(minutes: 20)),
      );
      expect(after20m.usedSeconds, 1200);
      expect(after20m.remainingSeconds(day1Start.add(const Duration(minutes: 20))), 2400);
      expect(after20m.isExhausted(day1Start.add(const Duration(minutes: 20))), isFalse);

      // Second break on same day for 45 mins -> capped at 3600s
      final break2Start = day1Start.add(const Duration(hours: 2));
      await DailyBreakQuotaStore.markBreakStarted(
        userId: 't1',
        sessionId: 's1',
        now: break2Start,
      );
      final after65m = await DailyBreakQuotaStore.markBreakEnded(
        userId: 't1',
        now: break2Start.add(const Duration(minutes: 45)),
      );
      expect(after65m.usedSeconds, 3600);
      expect(after65m.isExhausted(break2Start.add(const Duration(minutes: 45))), isTrue);

      // Other user still has full 1h
      final otherUser = await DailyBreakQuotaStore.load(
        userId: 't2',
        now: break2Start,
      );
      expect(otherUser.usedSeconds, 0);

      // Next Bangkok day resets to 0 used
      final nextBkkDay = DateTime.utc(2026, 12, 2, 17, 5); // 00:05 BKK Dec 3
      final resetQuota = await DailyBreakQuotaStore.load(
        userId: 't1',
        now: nextBkkDay,
      );
      expect(resetQuota.usedSeconds, 0);
      expect(resetQuota.isExhausted(nextBkkDay), isFalse);
    },
  );

  testWidgets(
    'TechnicianJobActionZone shows Check Out without Take a Break when active',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      await LanguageService.setLanguage(AppLanguage.en);
      addTearDown(() => DailyBreakQuotaStore.nowProvider = DateTime.now);

      final activeSession = TechnicianWorkSession(
        id: 'sess-1',
        jobId: 'wo-1',
        jobCode: 'WO-000018',
        jobTitle: 'Engine Service',
        status: 'active',
        checkInAt: DateTime.now().toIso8601String(),
      );

      await tester.pumpWidget(
        wrapScreen(
          SingleChildScrollView(
            child: TechnicianJobActionZone(
              data: TechnicianDashboardData(
                workDate: '2026-12-02',
                jobs: const [],
                activeSession: activeSession,
                todaySessions: const [],
                completedWindows: const {},
              ),
              selectedJob: null,
              actionInProgress: false,
              stageLabel: null,
              errorMessage: null,
              dailyBreakQuota: const DailyBreakQuotaState(usedSeconds: 3600),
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
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('technician-break-button')), findsNothing);
      expect(find.text('END JOB'), findsOneWidget);
    },
  );

  testWidgets(
    'AttendanceScreen auto-resumes break when 1-hour daily break quota expires',
    (tester) async {
      final now = DateTime.utc(2026, 12, 2, 5, 0);
      DailyBreakQuotaStore.nowProvider = () => now;
      addTearDown(() => DailyBreakQuotaStore.nowProvider = DateTime.now);

      SharedPreferences.setMockInitialValues({
        'ems.authToken': 'test-token',
        'ems.user': jsonEncode({'id': 't1', 'name': 'Touch'}),
        'ems.roles': jsonEncode(['Technician']),
      });
      await LanguageService.setLanguage(AppLanguage.en);

      // Seed active break that started 61 minutes ago
      await DailyBreakQuotaStore.save(
        userId: 't1',
        now: now,
        state: DailyBreakQuotaState(
          usedSeconds: 0,
          activeBreakSessionId: 'sess-brk-1',
          activeBreakStartedAt: now.subtract(const Duration(minutes: 61)),
        ),
      );

      var resumed = false;
      TechnicianService.getMyJobsOverride = () async => TechnicianDashboardData(
        workDate: '2026-12-02',
        jobs: const [],
        activeSession: resumed
            ? TechnicianWorkSession(
                id: 'sess-brk-1',
                jobId: 'wo-1',
                jobCode: 'WO-000018',
                jobTitle: 'Engine Service',
                status: 'active',
                checkInAt: now.subtract(const Duration(hours: 2)).toIso8601String(),
                currentSegmentType: 'work',
              )
            : null,
        breakSession: resumed
            ? null
            : TechnicianWorkSession(
                id: 'sess-brk-1',
                jobId: 'wo-1',
                jobCode: 'WO-000018',
                jobTitle: 'Engine Service',
                status: 'active',
                checkInAt: now.subtract(const Duration(hours: 2)).toIso8601String(),
                currentSegmentType: 'break',
              ),
        todaySessions: const [],
        completedWindows: const {},
      );
      TechnicianService.debugOverrideClient(
        MockClient((request) async {
          if (request.url.path.endsWith('/work-sessions/sess-brk-1/resume')) {
            resumed = true;
            return http.Response('{"ok":true}', 200);
          }
          return http.Response('{}', 200);
        }),
      );
      AttendanceService.debugOverrideClient(
        MockClient((_) async => http.Response('{}', 200)),
      );

      await tester.pumpWidget(wrapScreen(const AttendanceScreen()));
      await tester.pumpAndSettle();

      expect(resumed, isTrue);
      expect(
        find.text('1-hour daily break limit reached — resumed work automatically'),
        findsOneWidget,
      );
      expect(find.byKey(const Key('technician-break-button')), findsNothing);
      expect(find.text('END JOB'), findsOneWidget);
    },
  );

  test(
    'DailyBreakQuotaStore preserves active break across Bangkok midnight and clears on end',
    () async {
      SharedPreferences.setMockInitialValues({});
      // 2026-12-02 23:40 BKK = 16:40 UTC
      final startUtc = DateTime.utc(2026, 12, 2, 16, 40);
      await DailyBreakQuotaStore.markBreakStarted(
        userId: 'u-midnight',
        sessionId: 'sess-mid',
        now: startUtc,
      );

      // 2026-12-03 00:15 BKK = 2026-12-02 17:15 UTC (35 mins elapsed across midnight)
      final afterMidnightUtc = DateTime.utc(2026, 12, 2, 17, 15);
      final loaded = await DailyBreakQuotaStore.load(
        userId: 'u-midnight',
        now: afterMidnightUtc,
      );
      expect(loaded.activeBreakSessionId, 'sess-mid');
      expect(loaded.remainingSeconds(afterMidnightUtc), 3600 - (35 * 60));

      final ended = await DailyBreakQuotaStore.markBreakEnded(
        userId: 'u-midnight',
        now: afterMidnightUtc,
      );
      expect(ended.activeBreakStartedAt, isNull);
      expect(ended.usedSeconds, 35 * 60);

      // Subsequent load must NOT re-inherit yesterday's closed break
      final reloaded = await DailyBreakQuotaStore.load(
        userId: 'u-midnight',
        now: afterMidnightUtc.add(const Duration(minutes: 5)),
      );
      expect(reloaded.activeBreakStartedAt, isNull);
      expect(reloaded.usedSeconds, 35 * 60);
    },
  );

  testWidgets(
    'TechnicianJobActionZone shows office-style Lunch Out scan button during active job and can skip back to job controls',
    (tester) async {
      await LanguageService.setLanguage(AppLanguage.en);
      var scanned = false;
      var dismissed = false;
      var restored = false;

      Widget buildZone({required bool isDismissed}) => wrapScreen(
        Scaffold(
          body: SingleChildScrollView(
            child: TechnicianJobActionZone(
              data: const TechnicianDashboardData(
                workDate: '2026-12-23',
                jobs: [],
                todaySessions: [],
                completedWindows: {'morning_in'},
                nextWindowCode: 'lunch_out',
                activeSession: TechnicianWorkSession(
                  id: 'sess-lunch-1',
                  jobId: 'wo-1',
                  jobCode: 'OHN3122',
                  jobTitle: 'Engine Overhaul',
                  status: 'active',
                  checkInAt: '2026-12-23T01:00:00Z',
                ),
              ),
              selectedJob: null,
              actionInProgress: false,
              stageLabel: null,
              errorMessage: null,
              openAttendanceWindowCode: 'lunch_out',
              openAttendanceWindowKind: 'lunch',
              openAttendanceWindowLabel: 'Lunch Out',
              openAttendanceWindowIcon: Icons.restaurant,
              midDayAttendanceDismissed: isDismissed,
              onDismissMidDayAttendance: () => dismissed = true,
              onRestoreMidDayAttendance: () => restored = true,
              onScanAttendance: () => scanned = true,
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
      );

      await tester.pumpWidget(buildZone(isDismissed: false));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('technician-midday-attendance-button')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('technician-break-button')), findsNothing);

      await tester.tap(
        find.byKey(const Key('technician-midday-attendance-button')),
      );
      expect(scanned, isTrue);

      await tester.tap(find.byKey(const Key('technician-midday-skip-button')));
      expect(dismissed, isTrue);

      await tester.pumpWidget(buildZone(isDismissed: true));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('technician-break-button')), findsNothing);
      expect(find.text('END JOB'), findsOneWidget);
      expect(
        find.byKey(const Key('technician-midday-restore-button')),
        findsOneWidget,
      );

      await tester.tap(
        find.byKey(const Key('technician-midday-restore-button')),
      );
      expect(restored, isTrue);
    },
  );

  testWidgets(
    'TechnicianJobActionZone shows office-style Afternoon In scan button while on break',
    (tester) async {
      await LanguageService.setLanguage(AppLanguage.en);
      await tester.pumpWidget(
        wrapScreen(
          Scaffold(
            body: SingleChildScrollView(
              child: TechnicianJobActionZone(
                data: const TechnicianDashboardData(
                  workDate: '2026-12-23',
                  jobs: [],
                  todaySessions: [],
                  completedWindows: {'morning_in', 'lunch_out'},
                  nextWindowCode: 'afternoon_in',
                  breakSession: TechnicianWorkSession(
                    id: 'sess-break-1',
                    jobId: 'wo-2',
                    jobCode: 'WKS0001',
                    jobTitle: 'Workshop Welding',
                    status: 'paused',
                    checkInAt: '2026-12-23T01:00:00Z',
                  ),
                ),
                selectedJob: null,
                actionInProgress: false,
                stageLabel: null,
                errorMessage: null,
                openAttendanceWindowCode: 'afternoon_in',
                openAttendanceWindowKind: 'in',
                openAttendanceWindowLabel: 'Afternoon In',
                openAttendanceWindowIcon: Icons.wb_twilight,
                onScanAttendance: () {},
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
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('technician-midday-attendance-button')),
        findsOneWidget,
      );
      expect(find.text('AFTERNOON IN'), findsOneWidget);
      expect(
        find.byKey(const Key('technician-end-from-break-card')),
        findsNothing,
      );
    },
  );

  testWidgets(
    'Technician attendanceOnly mode hides job picker while technicianWorkbench shows it with Scan Attendance link',
    (tester) async {
      SharedPreferences.setMockInitialValues({
        'ems.authToken': 'test-token',
        'ems.user': jsonEncode({'id': 't1', 'name': 'Art'}),
        'ems.roles': jsonEncode(['Technician']),
      });
      await LanguageService.setLanguage(AppLanguage.en);
      stubBaseAttendance();
      TechnicianService.getMyJobsOverride = () async =>
          const TechnicianDashboardData(
            workDate: '2026-12-24',
            jobs: [
              TechnicianJob(
                id: 'wo-sep-1',
                jobCode: 'OHN3122',
                title: 'Hull Inspection',
                status: 'open',
                isMine: true,
              ),
            ],
            todaySessions: [],
            completedWindows: {},
            nextWindowCode: 'morning_in',
          );

      // Pure 4-window Attendance tab for Technician
      await tester.pumpWidget(
        wrapScreen(
          const AttendanceScreen(mode: AttendanceScreenMode.attendanceOnly),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(TechnicianJobActionZone), findsNothing);
      expect(find.text('OHN3122'), findsNothing);
      expect(find.byKey(const Key('technician-scan-reminder-banner')), findsNothing);

      // Dedicated Technician workbench tab
      var jumpedToAttendance = false;
      await tester.pumpWidget(
        wrapScreen(
          AttendanceScreen(
            mode: AttendanceScreenMode.technicianWorkbench,
            onOpenAttendanceTab: () => jumpedToAttendance = true,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(TechnicianJobActionZone), findsOneWidget);
      expect(
        find.byKey(const Key('technician-scan-reminder-banner')),
        findsOneWidget,
      );
      await tester.tap(
        find.byKey(const Key('technician-go-to-attendance-button')),
      );
      expect(jumpedToAttendance, isTrue);
    },
  );

  test(
    'returned revision and submitted scheduled job reports prevent duplicate check-in',
    () async {
      SharedPreferences.setMockInitialValues({
        'ems.user': jsonEncode({'id': 't1', 'name': 'Art'}),
      });
      TechnicianService.debugOverrideClient(
        MockClient((request) async {
          final path = request.url.path;
          if (path.endsWith('/technician/my-jobs')) {
            return http.Response('', 404);
          }
          if (path.endsWith('/work-orders/scheduling')) {
            return http.Response(
              jsonEncode([
                {
                  'id': 'sched-returned',
                  'jobNumber': 'OHN3122',
                  'title': 'Returned Shift',
                  'status': 'in_progress',
                },
                {
                  'id': 'sched-submitted',
                  'jobNumber': 'WKS0001',
                  'title': 'Submitted Shift',
                  'status': 'open',
                },
              ]),
              200,
            );
          }
          if (path.endsWith('/work-assignments')) {
            return http.Response(
              jsonEncode([
                {'scheduledJobId': 'sched-returned', 'teamMemberId': 't1'},
                {'scheduledJobId': 'sched-submitted', 'teamMemberId': 't1'},
              ]),
              200,
            );
          }
          if (path.endsWith('/work-sessions')) {
            return http.Response(
              jsonEncode([
                {
                  'id': 'sess-ret',
                  'userId': 't1',
                  'scheduledJobId': 'sched-returned',
                  'status': 'completed',
                  'jobStatusAtCheckout': 'in_progress',
                  'checkInAt': '2026-12-23T01:00:00Z',
                  'checkOutAt': '2026-12-23T09:00:00Z',
                },
              ]),
              200,
            );
          }
          if (path.endsWith('/technician-reports')) {
            return http.Response.bytes(
              utf8.encode(
                jsonEncode([
                  {
                    'id': 'rep-ret',
                    'workSessionId': 'sess-ret',
                    'scheduledJobId': 'sched-returned',
                    'technicianId': 't1',
                    'status': 'draft',
                    'updatedAt': '2026-12-24T01:00:00Z',
                    'workDescription':
                        'Old work\n[ขอแก้ไข / Revision Required] Please add clear photo',
                  },
                  {
                    'id': 'rep-sub',
                    'workSessionId': 'sess-sub',
                    'scheduledJobId': 'sched-submitted',
                    'technicianId': 't1',
                    'status': 'submitted',
                    'updatedAt': '2026-12-24T01:00:00Z',
                    'workDescription': 'Completed shift',
                  },
                ]),
              ),
              200,
              headers: const {
                'content-type': 'application/json; charset=utf-8',
              },
            );
          }
          return http.Response('[]', 200);
        }),
      );

      final dashboard = await TechnicianService.getMyJobs(
        prefetchedAttendanceStatus: const {},
        forceRefreshReference: true,
      );
      final byId = {for (final j in dashboard.jobs) j.id: j};
      expect(byId['sched-returned']?.hasReturnedRevision, isTrue);
      expect(byId['sched-returned']?.isSelectableForCheckIn, isFalse);
      expect(byId['sched-submitted']?.reportSubmitted, isTrue);
      expect(byId['sched-submitted']?.isSubmittedAwaitingClose, isTrue);
      expect(byId['sched-submitted']?.isSelectableForCheckIn, isFalse);
    },
  );

  test('under_qc blocks check-in and isScheduledToday uses Bangkok date', () {
    const qcJob = TechnicianJob(
      id: 'qc-1',
      jobCode: 'WO-QC',
      title: 'QC Review',
      status: 'under_qc',
      isMine: true,
    );
    expect(qcJob.isClosedOnBackend, isTrue);
    expect(qcJob.isSelectableForCheckIn, isFalse);

    final bkkMorning = DateTime.utc(2026, 12, 24, 2, 0); // 2026-12-24 09:00 BKK
    const todayJob = TechnicianJob(
      id: 'today-1',
      jobCode: 'WO-TODAY',
      title: 'Today Shift',
      status: 'scheduled',
      scheduleStart: '2026-12-23T18:00:00Z', // 2026-12-24 01:00 BKK
      scheduleEnd: '2026-12-24T10:00:00Z',
    );
    const yesterdayJob = TechnicianJob(
      id: 'yest-1',
      jobCode: 'WO-YEST',
      title: 'Yesterday Shift',
      status: 'scheduled',
      scheduleStart: '2026-12-23T01:00:00Z',
      scheduleEnd: '2026-12-23T09:00:00Z',
    );
    expect(todayJob.isScheduledToday(now: bkkMorning), isTrue);
    expect(yesterdayJob.isScheduledToday(now: bkkMorning), isFalse);
  });

  testWidgets(
    'TechnicianJobsScreen groups Scheduled Today first and labels returned reports clearly',
    (tester) async {
      tester.view.physicalSize = const Size(430, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      SharedPreferences.setMockInitialValues({
        'ems.authToken': 'token',
        'ems.user': jsonEncode({'id': 't1', 'name': 'Art'}),
      });
      await LanguageService.setLanguage(AppLanguage.en);
      TechnicianService.debugOverrideClient(
        MockClient((request) async {
          if (request.url.path.endsWith('/technician-reports')) {
            return http.Response.bytes(
              utf8.encode(
                jsonEncode([
                  {
                    'id': 'rep-1',
                    'workOrderId': 'wo-ret',
                    'displayJobCode': 'OHN3122',
                    'technicianId': 't1',
                    'status': 'draft',
                    'updatedAt': '2026-12-24T01:00:00Z',
                    'workDescription':
                        '[ขอแก้ไข / Revision Required] Fix photo',
                  },
                ]),
              ),
              200,
              headers: const {
                'content-type': 'application/json; charset=utf-8',
              },
            );
          }
          return http.Response('[]', 200);
        }),
      );

      final now = DateTime.utc(2026, 12, 24, 3, 0);
      await tester.pumpWidget(
        wrapScreen(
          TechnicianJobsScreen(
            nowProvider: () => now,
            jobs: const [
              TechnicianJob(
                id: 'wo-prog',
                jobCode: 'WO-OLD',
                title: 'Old In Progress',
                status: 'in_progress',
              ),
              TechnicianJob(
                id: 'wo-today',
                jobCode: 'WO-TODAY',
                title: 'Scheduled Shift Today',
                status: 'scheduled',
                scheduleStart: '2026-12-24T01:00:00Z',
                scheduleEnd: '2026-12-24T09:00:00Z',
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Do not check in again'), findsOneWidget);
      expect(
        find.byKey(const Key('returned-report-edit-btn-rep-1')),
        findsOneWidget,
      );
      expect(find.text("TODAY'S JOBS (1)"), findsOneWidget);
      expect(find.text('IN PROGRESS (1)'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text("TODAY'S JOBS (1)")).dy,
        lessThan(tester.getTopLeft(find.text('IN PROGRESS (1)')).dy),
      );
    },
  );

  testWidgets(
    'TechnicianJobDetailScreen blocks check-in and shows edit button for returned revision',
    (tester) async {
      await LanguageService.setLanguage(AppLanguage.en);
      await tester.pumpWidget(
        wrapScreen(
          const TechnicianJobDetailScreen(
            returnedReportId: 'rep-1',
            job: TechnicianJob(
              id: 'wo-ret',
              jobCode: 'OHN3122',
              title: 'Returned Engine Job',
              status: 'in_progress',
              isMine: true,
              hasReturnedRevision: true,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('job-returned-revision-banner')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('job-detail-edit-returned-report-button')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('select-job-for-checkin-button')),
        findsNothing,
      );
    },
  );

  testWidgets(
    'TechnicianJobActionZone shows prominent returned report card and opens editor',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      await LanguageService.setLanguage(AppLanguage.en);
      Map<String, dynamic>? opened;
      final report = <String, dynamic>{
        'id': 'rep-99',
        'displayJobCode': 'OHN3122',
        'displayJobTitle': 'Main Engine Check',
        'workDescription':
            'Old summary\n[ขอแก้ไข / Revision Required] Please add clearer photo',
      };

      await tester.pumpWidget(
        wrapScreen(
          Scaffold(
            body: SingleChildScrollView(
              child: TechnicianJobActionZone(
                data: const TechnicianDashboardData(
                  workDate: '2026-12-24',
                  jobs: [],
                  todaySessions: [],
                  completedWindows: {},
                  nextWindowCode: 'morning_in',
                ),
                selectedJob: null,
                actionInProgress: false,
                stageLabel: null,
                errorMessage: null,
                alreadyClockedIn: true,
                returnedReports: [report],
                onOpenReturnedReport: (r) => opened = r,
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
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('technician-returned-reports-card')),
        findsOneWidget,
      );
      expect(find.text('OHN3122'), findsOneWidget);
      expect(find.text('Please add clearer photo'), findsOneWidget);
      expect(
        find.text(
          'No need to check in again — edit and resubmit your existing report.',
        ),
        findsOneWidget,
      );

      await tester.tap(
        find.byKey(const Key('technician-open-returned-report-button')),
      );
      await tester.pump();
      expect(opened?['id'], 'rep-99');

      // Hidden when empty
      await tester.pumpWidget(
        wrapScreen(
          Scaffold(
            body: SingleChildScrollView(
              child: TechnicianJobActionZone(
                data: const TechnicianDashboardData(
                  workDate: '2026-12-24',
                  jobs: [],
                  todaySessions: [],
                  completedWindows: {},
                  nextWindowCode: 'morning_in',
                ),
                selectedJob: null,
                actionInProgress: false,
                stageLabel: null,
                errorMessage: null,
                alreadyClockedIn: true,
                returnedReports: const [],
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
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('technician-returned-reports-card')),
        findsNothing,
      );
    },
  );

  test(
    'TechnicianService checkIn and checkOut do not post to /app-attendance/events',
    () async {
      SharedPreferences.setMockInitialValues({
        'ems.authToken': 'test-token',
        'ems.user': jsonEncode({'id': 't1', 'name': 'Art'}),
      });
      final hitPaths = <String>[];
      TechnicianService.debugOverrideClient(
        MockClient((request) async {
          hitPaths.add(request.url.path);
          if (request.url.path.endsWith('/technician/check-in') ||
              request.url.path.endsWith('/technician/check-out')) {
            return http.Response('', 404);
          }
          if (request.url.path.endsWith('/work-sessions/check-in')) {
            return http.Response(jsonEncode({'id': 'sess-1'}), 201);
          }
          if (request.url.path.endsWith('/work-sessions/sess-1/check-out')) {
            return http.Response(jsonEncode({'id': 'sess-1'}), 200);
          }
          return http.Response('{}', 200);
        }),
      );

      await TechnicianService.checkIn(
        jobId: 'wo-1',
        jobSource: 'work_order',
        windowCode: 'morning_in',
      );
      await TechnicianService.checkOut(
        sessionId: 'sess-1',
        windowCode: 'leave',
        jobStatus: 'in_progress',
      );

      expect(
        hitPaths.any((p) => p.contains('/app-attendance/events')),
        isFalse,
      );
      expect(
        hitPaths.any((p) => p.endsWith('/work-sessions/check-in')),
        isTrue,
      );
      expect(
        hitPaths.any((p) => p.endsWith('/work-sessions/sess-1/check-out')),
        isTrue,
      );

      // When recordAttendance: true (not clocked in today), /app-attendance/events IS called.
      hitPaths.clear();
      await TechnicianService.checkIn(
        jobId: 'wo-1',
        jobSource: 'work_order',
        windowCode: 'morning_in',
        recordAttendance: true,
      );
      expect(
        hitPaths.any((p) => p.contains('/app-attendance/events')),
        isTrue,
      );
      expect(
        hitPaths.any((p) => p.endsWith('/work-sessions/check-in')),
        isTrue,
      );
    },
  );

  testWidgets(
    'technicianWorkbench does not show Scan Leave Check Out button when no jobs are assigned',
    (tester) async {
      SharedPreferences.setMockInitialValues({
        'ems.authToken': 'test-token',
        'ems.user': jsonEncode({'id': 't1', 'name': 'Art'}),
        'ems.roles': jsonEncode(['Technician']),
      });
      await LanguageService.setLanguage(AppLanguage.en);
      AttendanceService.debugOverrideClient(
        MockClient((request) async {
          if (request.url.path.contains('status')) {
            return http.Response(
              jsonEncode({
                'currentWorkDate': '2026-12-24',
                'currentWindowCode': 'leave',
                'latestCountedEvent': {
                  'workDate': '2026-12-24',
                  'windowCode': 'morning_in',
                  'counted': true,
                },
              }),
              200,
            );
          }
          return http.Response('[]', 200);
        }),
      );
      TechnicianService.getMyJobsOverride = () async =>
          const TechnicianDashboardData(
            workDate: '2026-12-24',
            jobs: [],
            todaySessions: [],
            completedWindows: {'morning_in'},
            nextWindowCode: 'leave',
          );

      await tester.pumpWidget(
        wrapScreen(
          const AttendanceScreen(
            mode: AttendanceScreenMode.technicianWorkbench,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('Scan · Leave'), findsNothing);
      expect(find.text('CHECK OUT'), findsNothing);
      expect(find.text('START JOB'), findsOneWidget);
    },
  );

  testWidgets(
    'TechnicianJobActionZone shows Check In when not clocked in today and Start Job once clocked in',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      await LanguageService.setLanguage(AppLanguage.en);
      const job = TechnicianJob(
        id: 'wo-open-1',
        jobCode: 'OHN3122',
        title: 'Engine Check',
        status: 'open',
        isMine: true,
      );

      Widget buildZone({required bool clockedIn}) => wrapScreen(
        Scaffold(
          body: SingleChildScrollView(
            child: TechnicianJobActionZone(
              data: const TechnicianDashboardData(
                workDate: '2026-12-25',
                jobs: [job],
                todaySessions: [],
                completedWindows: {},
                nextWindowCode: 'morning_in',
              ),
              selectedJob: job,
              actionInProgress: false,
              stageLabel: null,
              errorMessage: null,
              alreadyClockedIn: clockedIn,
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
      );

      await tester.pumpWidget(buildZone(clockedIn: false));
      await tester.pumpAndSettle();

      final checkInBtn = tester.widget<TimeActionButton>(
        find.byType(TimeActionButton),
      );
      expect(checkInBtn.onPressed, isNotNull);
      expect(find.textContaining('Check In & Start'), findsOneWidget);

      await tester.pumpWidget(buildZone(clockedIn: true));
      await tester.pumpAndSettle();

      final startBtn = tester.widget<TimeActionButton>(
        find.byType(TimeActionButton),
      );
      expect(startBtn.onPressed, isNotNull);
      expect(find.textContaining('Start Job · OHN3122'), findsOneWidget);
    },
  );

  testWidgets(
    'TechnicianReportScreen displays and attaches 4 daily attendance scan photos',
    (tester) async {
      SharedPreferences.setMockInitialValues({
        'ems.authToken': 'test-token',
        'ems.user': jsonEncode({'id': 't1', 'name': 'Art'}),
      });
      await LanguageService.setLanguage(AppLanguage.en);
      LocalPhotoStore.debugSaveOverride = (id, _) async => '/tmp/$id.jpg';
      LocalPhotoStore.debugDeleteOverride = (_) async {};
      TechnicianReportScreen.debugPickGalleryPhotosOverride = (_) async =>
          List.generate(
            4,
            (i) => CapturedPhoto(
              bytes: Uint8List.fromList([1, 2, 3, i]),
              fileName: 'work_$i.jpg',
              mimeType: 'image/jpeg',
            ),
          );
      AttendanceService.debugOverrideClient(
        MockClient((request) async {
          if (request.url.path.endsWith('/my-scans')) {
            return http.Response(
              jsonEncode([
                {
                  'windowCode': 'morning_in',
                  'photoStorageKey': 'attendance/t1/morning.jpg',
                },
                {
                  'windowCode': 'lunch_out',
                  'photoStorageKey': 'attendance/t1/lunch.jpg',
                },
                {
                  'windowCode': 'afternoon_in',
                  'photoStorageKey': 'attendance/t1/afternoon.jpg',
                },
                {
                  'windowCode': 'leave',
                  'photoStorageKey': 'attendance/t1/leave.jpg',
                },
              ]),
              200,
            );
          }
          return http.Response(
            jsonEncode({'storageKey': 'technician-report/t1/work.jpg'}),
            200,
          );
        }),
      );
      List<String>? sentPhotos;
      TechnicianService.submitReportOverride =
          ({
            required sessionId,
            required workDescription,
            workType = 'service',
            findings,
            recommendations,
            photos = const [],
          }) async {
            sentPhotos = List<String>.from(photos);
            return {'ok': true};
          };

      await tester.pumpWidget(
        wrapScreen(
          const TechnicianReportScreen(
            session: TechnicianWorkSession(
              id: 's-4scan',
              jobId: 'job',
              jobCode: 'WO-4SCAN',
              jobTitle: 'Daily Photos Job',
              status: 'completed',
              checkInAt: '2026-12-25T01:00:00Z',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('report-daily-attendance-photos-section')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('report-check-in-photo')), findsOneWidget);
      expect(find.byKey(const Key('report-scan-lunch_out')), findsOneWidget);
      expect(find.byKey(const Key('report-scan-afternoon_in')), findsOneWidget);
      expect(find.byKey(const Key('report-check-out-photo')), findsOneWidget);
      expect(find.text('CHECK-IN & ATTENDANCE PHOTOS (4/4)'), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key('report-description-field')),
        'Completed engine service',
      );
      await tester.ensureVisible(
        find.byKey(const Key('pick-report-gallery-button')),
      );
      await tester.tap(find.byKey(const Key('pick-report-gallery-button')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.byKey(const Key('submit-technician-report-button')),
      );
      await tester.tap(find.byKey(const Key('submit-technician-report-button')));
      await tester.pumpAndSettle();
      expect(find.text('Daily scan photos: 4/4'), findsOneWidget);
      await tester.tap(find.byKey(const Key('confirm-submit-report-button')));
      await tester.pumpAndSettle();

      expect(
        sentPhotos,
        containsAll([
          'attendance/t1/morning.jpg',
          'attendance/t1/lunch.jpg',
          'attendance/t1/afternoon.jpg',
          'attendance/t1/leave.jpg',
        ]),
      );
    },
  );

  testWidgets(
    'TechnicianJobActionZone does not render mid-day attendance jump banner and keeps END JOB visible',
    (tester) async {
      await LanguageService.setLanguage(AppLanguage.en);

      await tester.pumpWidget(
        wrapScreen(
          Scaffold(
            body: SingleChildScrollView(
              child: TechnicianJobActionZone(
                data: const TechnicianDashboardData(
                  workDate: '2026-12-25',
                  jobs: [],
                  todaySessions: [],
                  completedWindows: {'morning_in'},
                  activeSession: TechnicianWorkSession(
                    id: 'sess-jump-1',
                    jobId: 'wo-1',
                    jobCode: 'OHN3122',
                    jobTitle: 'Engine Overhaul',
                    status: 'active',
                    checkInAt: '2026-12-25T01:00:00Z',
                  ),
                ),
                selectedJob: null,
                actionInProgress: false,
                stageLabel: null,
                errorMessage: null,
                alreadyClockedIn: true,
                onOpenAttendanceTab: () {},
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
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('technician-attendance-window-banner')),
        findsNothing,
      );
      expect(
        find.byKey(const Key('technician-attendance-window-jump-button')),
        findsNothing,
      );
      expect(find.text('END JOB'), findsOneWidget);
    },
  );

  testWidgets(
    'TechnicianJobActionZone shows View All Returned Reports when multiple returned reports exist',
    (tester) async {
      await LanguageService.setLanguage(AppLanguage.en);
      Map<String, dynamic>? openedReport;
      var viewedAll = false;

      final reports = [
        {
          'id': 'rep-1',
          'displayJobCode': 'OHN3122',
          'displayJobTitle': 'Main Engine',
          'workDescription': 'Check\n[ขอแก้ไข / Revision Required]\nAdd oil photo',
        },
        {
          'id': 'rep-2',
          'displayJobCode': 'WKS0001',
          'displayJobTitle': 'Workshop Pump',
          'workDescription': 'Pump\n[ขอแก้ไข / Revision Required]\nFix serial',
        },
        {
          'id': 'rep-3',
          'displayJobCode': 'OHN3199',
          'displayJobTitle': 'Hull Valve',
          'workDescription': 'Valve\n[ขอแก้ไข / Revision Required]\nClarify parts',
        },
      ];

      await tester.pumpWidget(
        wrapScreen(
          Scaffold(
            body: SingleChildScrollView(
              child: TechnicianJobActionZone(
                data: const TechnicianDashboardData(
                  workDate: '2026-12-25',
                  jobs: [],
                  todaySessions: [],
                  completedWindows: {'morning_in'},
                ),
                selectedJob: null,
                actionInProgress: false,
                stageLabel: null,
                errorMessage: null,
                returnedReports: reports,
                onOpenReturnedReport: (r) => openedReport = r,
                onViewAllReturnedReports: () => viewedAll = true,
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
      await tester.pumpAndSettle();

      expect(find.text('View All Returned Reports (3)'), findsOneWidget);
      await tester.tap(find.text('OHN3122'));
      expect(openedReport?['id'], 'rep-1');

      await tester.tap(
        find.byKey(const Key('technician-open-returned-report-button')),
      );
      expect(viewedAll, isTrue);
    },
  );

  testWidgets(
    'TechnicianReturnedReportsScreen lists all returned reports and shows empty state after resubmitting all',
    (tester) async {
      await LanguageService.setLanguage(AppLanguage.en);
      SharedPreferences.setMockInitialValues({
        'ems.authToken': 'test-token',
        'ems.user': jsonEncode({'id': 't1'}),
      });
      TechnicianService.debugOverrideClient(
        MockClient((_) async => http.Response('[]', 200)),
      );

      final initial = [
        {
          'id': 'ret-1',
          'displayJobCode': 'OHN3122',
          'displayJobTitle': 'Main Engine',
          'reviewNote': 'Please attach engine gauge photo',
        },
        {
          'id': 'ret-2',
          'displayJobCode': 'WKS0001',
          'displayJobTitle': 'Workshop Pump',
          'workDescription': 'Work\n[ขอแก้ไข / Revision Required]\nAdd torque spec',
        },
      ];

      await tester.pumpWidget(
        wrapScreen(
          TechnicianReturnedReportsScreen(
            initialReports: initial,
            onOpenReport: (_) async => true,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('returned-report-item-ret-1')), findsOneWidget);
      expect(find.byKey(const Key('returned-report-item-ret-2')), findsOneWidget);
      expect(find.text('Please attach engine gauge photo'), findsOneWidget);
      expect(find.text('Add torque spec'), findsOneWidget);

      await tester.tap(find.byKey(const Key('returned-report-item-ret-1')));
      await tester.pumpAndSettle();

      // MockClient returns empty list on background refresh, so empty state appears
      expect(
        find.byKey(const Key('returned-reports-empty-state')),
        findsOneWidget,
      );
    },
  );
}
