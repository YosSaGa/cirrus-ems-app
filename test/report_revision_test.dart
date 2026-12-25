import 'dart:convert';
import 'dart:io';

import 'package:cirrus_app/services/technician_service.dart';
import 'package:cirrus_app/screens/main_shell.dart';
import 'package:cirrus_app/screens/technician_jobs_screen.dart';
import 'package:cirrus_app/screens/settings_screen.dart';
import 'package:cirrus_app/services/attendance_service.dart';
import 'package:cirrus_app/services/auth_service.dart';
import 'package:cirrus_app/widgets/job_completed_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    dotenv.loadFromString(envString: '', isOptional: true);
    SharedPreferences.setMockInitialValues({'ems.authToken': 'token'});
  });
  tearDown(() {
    TechnicianService.debugResetClient();
    AttendanceService.debugResetClient();
    TechnicianService.clearCachedDashboard();
  });

  test('resolves legacy storage URLs without trusting their host', () {
    final base = AuthService.baseUrl;
    expect(TechnicianService.reportPhotoUrl('http://192.168.1.13:3000/api/v1/ems/storage/files/technician-report/a%20b.jpg'), '$base/storage/files/technician-report/a%20b.jpg');
    expect(TechnicianService.reportPhotoUrl('/api/v1/ems/storage/download/technician-report/file.jpg'), '$base/storage/files/technician-report/file.jpg');
    expect(TechnicianService.reportPhotoUrl('technician-report/file.jpg'), '$base/storage/files/technician-report/file.jpg');
    expect(TechnicianService.reportPhotoUrl('https://other.example/photo.jpg'), 'https://other.example/photo.jpg');
  });

  test('retries report GET once for server and network failures, not 401', () async {
    var calls = 0;
    TechnicianService.debugOverrideClient(MockClient((request) async {
      calls++;
      if (calls == 1) return http.Response('{}', 503);
      return http.Response('{"id":"id"}', 200);
    }));
    expect((await TechnicianService.getReportForRevision('id'))['id'], 'id');
    expect(calls, 2);
    calls = 0;
    TechnicianService.debugOverrideClient(MockClient((request) async {
      calls++;
      if (calls == 1) throw http.ClientException('network');
      return http.Response('{"id":"id"}', 200);
    }));
    await TechnicianService.getReportForRevision('id');
    expect(calls, 2);
    calls = 0;
    TechnicianService.debugOverrideClient(MockClient((request) async {
      calls++;
      return http.Response('{}', 401);
    }));
    await expectLater(TechnicianService.getReportForRevision('id'), throwsA(isA<TechnicianApiException>()));
    expect(calls, 1);
  });

  test('submits the existing report without overwriting photos', () async {
    final requests = <http.Request>[];
    TechnicianService.debugOverrideClient(
      MockClient((request) async {
        requests.add(request);
        if (request.method == 'GET') {
          return http.Response(
            jsonEncode({'status': 'draft', 'updatedAt': 'v1'}),
            200,
          );
        }
        return http.Response('{}', 200);
      }),
    );
    await TechnicianService.submitReportRevision(
      reportId: 'report-id',
      originalUpdatedAt: 'v1',
      description: 'fixed',
    );
    expect(requests.map((r) => r.method), ['GET', 'PATCH']);
    expect(requests.last.url.path, endsWith('/technician-reports/report-id'));
    expect(jsonDecode(requests.last.body), {
      'workDescription': 'fixed',
      'status': 'submitted',
    });
  });

  test('revision submission removes feedback lines but keeps later work text', () async {
    final requests = <http.Request>[];
    TechnicianService.debugOverrideClient(MockClient((request) async {
      requests.add(request);
      return request.method == 'GET'
          ? http.Response(jsonEncode({'status': 'draft', 'updatedAt': 'v1'}), 200)
          : http.Response('{}', 200);
    }));
    await TechnicianService.submitReportRevision(
      reportId: 'report-id', originalUpdatedAt: 'v1',
      description: 'งานใหม่\n[ขอแก้ไข / Revision Required] รอบแรก\nรายละเอียดเพิ่มเติม\n[ขอแก้ไข / Revision Required] รอบสอง',
    );
    expect(jsonDecode(requests.last.body)['workDescription'], 'งานใหม่\nรายละเอียดเพิ่มเติม');
  });

  test('does not submit when the report has changed', () async {
    var patches = 0;
    TechnicianService.debugOverrideClient(
      MockClient((request) async {
        if (request.method == 'PATCH') patches++;
        return http.Response(
          jsonEncode({'status': 'draft', 'updatedAt': 'v2'}),
          200,
        );
      }),
    );
    await expectLater(
      TechnicianService.submitReportRevision(
        reportId: 'id',
        originalUpdatedAt: 'v1',
        description: 'fixed',
      ),
      throwsA(isA<TechnicianApiException>()),
    );
    expect(patches, 0);
  });

  test('submits edited photos without sending protected fields', () async {
    late Map<String, dynamic> payload;
    TechnicianService.debugOverrideClient(MockClient((request) async {
      if (request.method == 'GET') return http.Response(jsonEncode({'status': 'draft', 'updatedAt': 'v1'}), 200);
      payload = jsonDecode(request.body) as Map<String, dynamic>;
      return http.Response('{}', 200);
    }));
    await TechnicianService.submitReportRevision(reportId: 'id', originalUpdatedAt: 'v1', description: 'fixed', photos: [{'url': 'https://example.test/photo', 'caption': 'kept'}]);
    expect(payload, {'status': 'submitted', 'workDescription': 'fixed', 'photos': [{'url': 'https://example.test/photo', 'caption': 'kept'}]});
  });

  test('finds only returned drafts owned by the current account', () async {
    SharedPreferences.setMockInitialValues({
      'ems.authToken': 'token',
      'ems.user': jsonEncode({'id': 'user-one'}),
    });
    TechnicianService.debugOverrideClient(
      MockClient((request) async {
        expect(request.url.path, endsWith('/technician-reports'));
        return http.Response(
          jsonEncode([
            {
              'id': 'mine',
              'technicianId': 'user-one',
              'status': 'draft',
              'updatedAt': 'v1',
              'workDescription': '[ขอแก้ไข / Revision Required] test',
            },
            {
              'id': 'other',
              'technicianId': 'user-two',
              'status': 'draft',
              'updatedAt': 'v1',
              'workDescription': '[ขอแก้ไข / Revision Required] test',
            },
            {
              'id': 'ordinary',
              'technicianId': 'user-one',
              'status': 'draft',
              'updatedAt': 'v1',
              'workDescription': 'draft',
            },
            {
              'id': 'submitted',
              'technicianId': 'user-one',
              'status': 'submitted',
              'updatedAt': 'v1',
              'workDescription': '[ขอแก้ไข / Revision Required] test',
            },
          ]),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }),
    );
    final reports = await TechnicianService.getReturnedReports();
    expect(reports.map((r) => r['id']), ['mine']);
    expect(TechnicianService.returnedReportCount.value, 1);
  });

  test('confirmed submission clears badge and ignores stale draft version', () async {
    SharedPreferences.setMockInitialValues({'ems.authToken': 'token', 'ems.user': jsonEncode({'id': 'user-one'})});
    var version = 'v1';
    TechnicianService.debugOverrideClient(MockClient((request) async {
      if (request.method == 'PATCH') return http.Response('{}', 200);
      final data = {'id': 'report-one', 'technicianId': 'user-one', 'status': 'draft', 'updatedAt': version, 'workDescription': '[ขอแก้ไข / Revision Required] fix'};
      return http.Response(jsonEncode(request.url.path.endsWith('/technician-reports') ? [data] : data), 200, headers: {'content-type': 'application/json; charset=utf-8'});
    }));
    await TechnicianService.getReturnedReports();
    expect(TechnicianService.returnedReportCount.value, 1);
    await TechnicianService.submitReportRevision(reportId: 'report-one', originalUpdatedAt: 'v1', description: 'fixed');
    expect(TechnicianService.returnedReportCount.value, 0);
    expect(await TechnicianService.getReturnedReports(), isEmpty);
    version = 'v2';
    expect((await TechnicianService.getReturnedReports()).length, 1);
    expect(TechnicianService.returnedReportCount.value, 1);
  });

  testWidgets('returned report shows once and opens the revision editor', (tester) async {
    SharedPreferences.setMockInitialValues({
      'ems.authToken': 'token',
      'ems.user': jsonEncode({'id': 'user-one', 'username': 'tech'}),
      'ems.roles': jsonEncode(['Technician']),
    });
    TechnicianService.debugOverrideClient(MockClient((request) async {
      if (request.url.path.endsWith('/technician-reports')) {
        return http.Response(jsonEncode([{
          'id': 'report-one', 'technicianId': 'user-one', 'status': 'draft',
          'updatedAt': 'v1', 'workDescription': '[ขอแก้ไข / Revision Required] test',
        }]), 200, headers: {'content-type': 'application/json; charset=utf-8'});
      }
      if (request.url.path.endsWith('/technician-reports/report-one')) {
        return http.Response(jsonEncode({
          'id': 'report-one', 'status': 'draft', 'updatedAt': 'v1',
          'workDescription': '[ขอแก้ไข / Revision Required] test',
        }), 200, headers: {'content-type': 'application/json; charset=utf-8'});
      }
      return http.Response('[]', 200, headers: {'content-type': 'application/json'});
    }));
    AttendanceService.debugOverrideClient(MockClient((_) async => http.Response('{}', 200)));
    await tester.pumpWidget(const MaterialApp(home: MainShell()));
    for (var i = 0; i < 12; i++) { await tester.pump(const Duration(milliseconds: 100)); }
    expect(find.text('Report returned'), findsOneWidget);
    expect(find.descendant(of: find.byType(AlertDialog), matching: find.text('test')), findsOneWidget);
    await tester.tap(find.text('View report'));
    for (var i = 0; i < 12; i++) { await tester.pump(const Duration(milliseconds: 100)); }
    expect(find.text('Edit returned report'), findsOneWidget);
    expect(find.textContaining('Revision Required'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('returned report appears in the job list and opens its editor', (tester) async {
    SharedPreferences.setMockInitialValues({
      'ems.authToken': 'token', 'ems.user': jsonEncode({'id': 'user-one'}),
    });
    TechnicianService.debugOverrideClient(MockClient((request) async {
      Object result = [];
      if (request.url.path.endsWith('/technician-reports')) {
        result = [{'id': 'report-one', 'technicianId': 'user-one', 'status': 'draft', 'updatedAt': 'v1', 'scheduledJobId': 'job-one', 'workDescription': '[ขอแก้ไข / Revision Required] test'}];
      } else if (request.url.path.endsWith('/work-orders/scheduling')) {
        result = [{'id': 'job-one', 'jobNumber': 'WO-000018-BV-TZPF', 'title': 'Repair'}];
      } else if (request.url.path.endsWith('/technician-reports/report-one')) {
        result = {'id': 'report-one', 'status': 'draft', 'updatedAt': 'v1', 'workDescription': 'original\n\n[ขอแก้ไข / Revision Required] test'};
      }
      return http.Response(jsonEncode(result), 200, headers: {'content-type': 'application/json; charset=utf-8'});
    }));
    await tester.pumpWidget(const MaterialApp(home: TechnicianJobsScreen(jobs: [])));
    for (var i = 0; i < 10; i++) { await tester.pump(const Duration(milliseconds: 100)); }
    expect(find.text('WO-000018-BV-TZPF'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('returned-report-report-one')),
        matching: find.text('test'),
      ),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('returned-report-report-one')));
    for (var i = 0; i < 10; i++) { await tester.pump(const Duration(milliseconds: 100)); }
    expect(find.text('Edit returned report'), findsOneWidget);
    await tester.enterText(find.byType(TextField).last, 'updated work');
    await tester.tap(find.text('Send again'));
    for (var i = 0; i < 20; i++) { await tester.pump(const Duration(milliseconds: 100)); }
    expect(find.byKey(const Key('revision-submitted-dialog')), findsOneWidget);
    await tester.tap(find.text('Done'));
    for (var i = 0; i < 20; i++) { await tester.pump(const Duration(milliseconds: 100)); }
    expect(find.byKey(const Key('returned-report-report-one')), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('removing a report photo sends the remaining photos', (tester) async {
    SharedPreferences.setMockInitialValues({'ems.authToken': 'token', 'ems.user': jsonEncode({'id': 'user-one'})});
    Map<String, dynamic>? payload;
    TechnicianService.debugOverrideClient(MockClient((request) async {
      if (request.method == 'PATCH') {
        payload = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response('{}', 200);
      }
      if (request.url.path.endsWith('/technician-reports/report-one')) {
        return http.Response(jsonEncode({'status': 'draft', 'updatedAt': 'v1', 'workDescription': 'work\n\n[ขอแก้ไข / Revision Required] first\n\n[ขอแก้ไข / Revision Required] second', 'photos': [{'url': 'https://example.test/one'}, {'url': 'https://example.test/two', 'caption': 'keep'}]}), 200, headers: {'content-type': 'application/json; charset=utf-8'});
      }
      return http.Response('[]', 200, headers: {'content-type': 'application/json'});
    }));
    await tester.pumpWidget(const MaterialApp(home: TechnicianHistoryScreen(revisionReportId: 'report-one')));
    for (var i = 0; i < 12; i++) { await tester.pump(const Duration(milliseconds: 100)); }
    expect(tester.widget<TextField>(find.byType(TextField).last).controller!.text, 'work');
    expect(find.byKey(const Key('revision-feedback')), findsOneWidget);
    await tester.tap(find.text('Send again'));
    await tester.pump();
    expect(find.byKey(const Key('revision-validation-error')), findsOneWidget);
    expect(payload, isNull);
    await tester.ensureVisible(find.byTooltip('Remove photo').first);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Remove photo').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Keep photo'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Remove photo'), findsNWidgets(2));
    await tester.tap(find.byTooltip('Remove photo').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remove'));
    await tester.pump();
    await tester.tap(find.text('Send again'));
    for (var i = 0; i < 12; i++) { await tester.pump(const Duration(milliseconds: 100)); }
    expect(payload?['photos'], [{'url': 'https://example.test/two', 'caption': 'keep'}]);
    expect(payload?['status'], 'submitted');
    expect(payload?['workDescription'], 'work');
    expect(find.byKey(const Key('revision-submitted-dialog')), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('unloadable existing previews are not removed when editing text', (tester) async {
    SharedPreferences.setMockInitialValues({'ems.authToken': 'token', 'ems.user': jsonEncode({'id': 'user-one'})});
    Map<String, dynamic>? payload;
    TechnicianService.debugOverrideClient(MockClient((request) async {
      if (request.method == 'PATCH') {
        payload = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response('{}', 200);
      }
      if (request.url.path.endsWith('/technician-reports/report-one')) {
        return http.Response(jsonEncode({
          'status': 'draft', 'updatedAt': 'v1',
          'workDescription': 'original\n[ขอแก้ไข / Revision Required] first\nwork after feedback\n[ขอแก้ไข / Revision Required] second',
          'photos': [{'url': 'https://example.test/one'}, {'url': 'https://example.test/broken'}],
        }), 200, headers: {'content-type': 'application/json; charset=utf-8'});
      }
      return http.Response('[]', 200, headers: {'content-type': 'application/json'});
    }));
    await tester.pumpWidget(const MaterialApp(home: TechnicianHistoryScreen(revisionReportId: 'report-one')));
    for (var i = 0; i < 12; i++) { await tester.pump(const Duration(milliseconds: 100)); }
    final field = tester.widget<TextField>(find.byType(TextField).last);
    expect(field.controller!.text, 'original\nwork after feedback');
    expect(find.byTooltip('Remove photo'), findsNWidgets(2));
    await tester.enterText(find.byType(TextField).last, 'updated work');
    await tester.tap(find.text('Send again'));
    for (var i = 0; i < 12; i++) { await tester.pump(const Duration(milliseconds: 100)); }
    expect(payload?['workDescription'], 'updated work');
    expect(payload?.containsKey('photos'), isFalse);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('adding a photo preserves both existing photos even when previews fail', (tester) async {
    SharedPreferences.setMockInitialValues({'ems.authToken': 'token', 'ems.user': jsonEncode({'id': 'user-one'})});
    final directory = Directory.systemTemp.createTempSync('revision_photo_test_');
    final file = File('${directory.path}/new.png');
    file.writeAsBytesSync(base64Decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jRZkAAAAASUVORK5CYII='));
    const pickerChannel = MethodChannel('plugins.flutter.io/image_picker');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(pickerChannel, (call) async => call.method == 'pickImage' ? file.path : null);
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(pickerChannel, null);
      file.deleteSync();
      directory.deleteSync();
    });
    Map<String, dynamic>? payload;
    TechnicianService.debugOverrideClient(MockClient((request) async {
      if (request.method == 'PATCH') {
        payload = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response('{}', 200);
      }
      if (request.url.path.endsWith('/work-sessions/session-one')) {
        return http.Response(jsonEncode({
          'id': 'session-one',
          'checkInSelfieStorageKey': 'attendance/user-one/in.jpg',
          'checkOutSelfieStorageKey': 'attendance/user-one/out.jpg',
        }), 200);
      }
      if (request.url.path.endsWith('/technician-reports/report-one')) {
        return http.Response(jsonEncode({
          'status': 'draft', 'updatedAt': 'v1', 'workDescription': 'original\n[ขอแก้ไข / Revision Required] fix',
          'workSessionId': 'session-one',
          'photos': [
            {'url': 'https://api.cirrusmarine.site/api/v1/ems/storage/files/attendance/user-one/in.jpg'},
            {'url': 'https://api.cirrusmarine.site/api/v1/ems/storage/files/attendance/user-one/out.jpg'},
            {'url': 'https://example.test/one', 'caption': 'first'},
            {'url': 'http://192.168.1.13:3000/api/v1/ems/storage/files/technician-report/broken.jpg', 'caption': 'second'},
          ],
        }), 200, headers: {'content-type': 'application/json; charset=utf-8'});
      }
      return http.Response('[]', 200, headers: {'content-type': 'application/json'});
    }));
    AttendanceService.debugOverrideClient(MockClient((_) async => http.Response(jsonEncode({'storageKey': 'technician-report/new.png'}), 200, headers: {'content-type': 'application/json'})));
    await tester.pumpWidget(const MaterialApp(home: TechnicianHistoryScreen(revisionReportId: 'report-one')));
    for (var i = 0; i < 12; i++) { await tester.pump(const Duration(milliseconds: 100)); }
    expect(find.text('Check-in'), findsOneWidget);
    expect(find.text('Check-out'), findsOneWidget);
    await tester.ensureVisible(find.text('Choose photo'));
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await tester.tap(find.text('Choose photo'));
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('revision-photo-loading-dialog')), findsNothing);
    expect(find.text('Photos (3/50)'), findsOneWidget);
    await tester.tap(find.text('Send again'));
    for (var i = 0; i < 15; i++) { await tester.pump(const Duration(milliseconds: 100)); }
    final photos = payload?['photos'] as List<dynamic>?;
    expect(photos, hasLength(5));
    expect(photos![0]['url'], endsWith('/attendance/user-one/in.jpg'));
    expect(photos[1]['url'], endsWith('/attendance/user-one/out.jpg'));
    expect(photos[2], {'url': 'https://example.test/one', 'caption': 'first'});
    expect(photos[3], {'url': 'http://192.168.1.13:3000/api/v1/ems/storage/files/technician-report/broken.jpg', 'caption': 'second'});
    expect(photos[4]['url'], endsWith('/storage/files/technician-report/new.png'));
    expect(payload?['workDescription'], 'original');
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('revision confirmation respects reduced motion', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: MediaQuery(data: MediaQueryData(disableAnimations: true), child: Scaffold(body: JobCompletedDialog(jobCode: '', isRevision: true))),
    ));
    await tester.pump();
    expect(find.byKey(const Key('revision-submitted-dialog')), findsOneWidget);
    expect(find.text('Report sent!'), findsOneWidget);
    expect(tester.binding.transientCallbackCount, 0);
  });

  testWidgets('settings report badge follows returned report count', (tester) async {
    SharedPreferences.setMockInitialValues({'ems.roles': jsonEncode(['Technician'])});
    TechnicianService.returnedReportCount.value = 1;
    await tester.pumpWidget(const MaterialApp(home: SettingsScreen()));
    await tester.pumpAndSettle();
    final badge = find.byKey(const Key('settings-revision-badge'));
    await tester.ensureVisible(badge);
    expect(tester.widget<Badge>(badge).isLabelVisible, isTrue);
    TechnicianService.returnedReportCount.value = 0;
    await tester.pump();
    expect(tester.widget<Badge>(badge).isLabelVisible, isFalse);
  });

  testWidgets('cancelling returned report edit asks confirmation when text was edited', (tester) async {
    SharedPreferences.setMockInitialValues({'ems.authToken': 'token', 'ems.user': jsonEncode({'id': 'user-one'})});
    TechnicianService.debugOverrideClient(MockClient((request) async {
      if (request.url.path.endsWith('/technician-reports/report-one')) {
        return http.Response(
          jsonEncode({
            'status': 'draft',
            'updatedAt': 'v1',
            'workDescription': 'original\n[ขอแก้ไข / Revision Required] fix',
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      return http.Response(
        '[]',
        200,
        headers: {'content-type': 'application/json'},
      );
    }));
    await tester.pumpWidget(const MaterialApp(home: TechnicianHistoryScreen(revisionReportId: 'report-one')));
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    expect(find.text('Edit returned report'), findsOneWidget);
    await tester.enterText(find.byType(TextField).last, 'edited long text');
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('revision-discard-dialog')), findsOneWidget);
    await tester.tap(find.byKey(const Key('revision-discard-keep-button')));
    await tester.pumpAndSettle();
    expect(find.text('Edit returned report'), findsOneWidget);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('revision-discard-confirm-button')));
    await tester.pumpAndSettle();
    expect(find.text('Edit returned report'), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('attendance photos (check-in, check-out, daily scans) cannot be removed in edit returned report', (tester) async {
    SharedPreferences.setMockInitialValues({'ems.authToken': 'token', 'ems.user': jsonEncode({'id': 'user-one'})});
    TechnicianService.debugOverrideClient(MockClient((request) async {
      if (request.url.path.endsWith('/technician-reports/report-lock')) {
        return http.Response(
          jsonEncode({
            'id': 'report-lock',
            'status': 'draft',
            'updatedAt': 'v1',
            'workSessionId': 'sess-lock',
            'workDescription': 'work\n\n[ขอแก้ไข / Revision Required] fix text',
            'photos': [
              {'url': '${AuthService.baseUrl}/storage/files/attendance/t1/morning.jpg'},
              {'url': '${AuthService.baseUrl}/storage/files/attendance/t1/checkout.jpg'},
              {'url': '${AuthService.baseUrl}/storage/files/technician-report/work1.jpg'},
            ],
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      if (request.url.path.endsWith('/work-sessions/sess-lock')) {
        return http.Response(
          jsonEncode({
            'id': 'sess-lock',
            'checkInSelfieStorageKey': 'attendance/t1/morning.jpg',
            'checkOutSelfieStorageKey': 'attendance/t1/checkout.jpg',
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      return http.Response('[]', 200, headers: {'content-type': 'application/json'});
    }));

    await tester.pumpWidget(const MaterialApp(home: TechnicianHistoryScreen(revisionReportId: 'report-lock')));
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    expect(find.byTooltip('Remove photo'), findsOneWidget);
    expect(find.byKey(const Key('locked-attendance-photo-badge')), findsNWidgets(2));

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}
