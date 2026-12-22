import 'dart:convert';

import 'package:cirrus_app/services/technician_service.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  dotenv.loadFromString(envString: '', isOptional: true);

  setUp(() {
    SharedPreferences.setMockInitialValues({
      'ems.authToken': 'tok-tech',
      'ems.user': jsonEncode({'id': 'u-tech-1', 'name': 'Tech One'}),
      'ems.roles': jsonEncode(['Technician']),
    });
  });

  tearDown(() {
    TechnicianService.debugResetClient();
  });

  test('auto-closes active session when work order returns 404 (deleted)', () async {
    var autoClosed = false;
    final nowIso = DateTime.now().toUtc().toIso8601String();

    TechnicianService.debugOverrideClient(
      MockClient((req) async {
        final path = req.url.path;
        if (path.endsWith('/technician/my-jobs')) {
          return http.Response('Not found', 404);
        }
        if (path.endsWith('/work-orders')) {
          return http.Response(jsonEncode({'data': []}), 200);
        }
        if (path.endsWith('/work-orders/wo-deleted')) {
          return http.Response(jsonEncode({'message': 'Not found'}), 404);
        }
        if (path.endsWith('/work-sessions/sess-del/check-out') &&
            req.method == 'POST') {
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          expect(body.containsKey('jobStatus'), isFalse);
          expect(body['notes'], isNotEmpty);
          autoClosed = true;
          return http.Response(jsonEncode({'status': 'completed'}), 200);
        }
        if (path.endsWith('/work-sessions/active')) {
          return http.Response(
            jsonEncode({
              'activeSession': {
                'id': 'sess-del',
                'workOrderId': 'wo-deleted',
                'userId': 'u-tech-1',
                'status': 'active',
                'checkInAt': nowIso,
              },
            }),
            200,
          );
        }
        if (path.endsWith('/work-sessions')) {
          return http.Response(jsonEncode({'data': []}), 200);
        }
        return http.Response(jsonEncode({'data': []}), 200);
      }),
    );

    final dash = await TechnicianService.getMyJobs(forceRefreshReference: true);
    expect(dash.activeSession, isNull);
    expect(dash.breakSession, isNull);
    expect(dash.cancelledSession?.jobId, 'wo-deleted');
    expect(autoClosed, isTrue);
  });

  test('auto-closes active session when work order status is cancelled', () async {
    var autoClosed = false;
    final nowIso = DateTime.now().toUtc().toIso8601String();

    TechnicianService.debugOverrideClient(
      MockClient((req) async {
        final path = req.url.path;
        if (path.endsWith('/technician/my-jobs')) {
          return http.Response('Not found', 404);
        }
        if (path.endsWith('/work-orders')) {
          return http.Response(
            jsonEncode({
              'data': [
                {
                  'id': 'wo-cancelled',
                  'orderNumber': 'WO-999',
                  'title': 'Cancelled Job',
                  'status': 'cancelled',
                },
              ],
            }),
            200,
          );
        }
        if (path.endsWith('/work-sessions/sess-can/check-out') &&
            req.method == 'POST') {
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          expect(body.containsKey('jobStatus'), isFalse);
          expect(body['notes'], isNotEmpty);
          autoClosed = true;
          return http.Response(jsonEncode({'status': 'completed'}), 200);
        }
        if (path.endsWith('/work-sessions/active')) {
          return http.Response(
            jsonEncode({
              'activeSession': {
                'id': 'sess-can',
                'workOrderId': 'wo-cancelled',
                'userId': 'u-tech-1',
                'status': 'active',
                'checkInAt': nowIso,
              },
            }),
            200,
          );
        }
        return http.Response(jsonEncode({'data': []}), 200);
      }),
    );

    final dash = await TechnicianService.getMyJobs(forceRefreshReference: true);
    expect(dash.activeSession, isNull);
    expect(dash.breakSession, isNull);
    expect(dash.cancelledSession?.jobId, 'wo-cancelled');
    expect(autoClosed, isTrue);
  });

  test('getReportForRevision clears returnedReportCount and throws 404 when report deleted', () async {
    TechnicianService.debugOverrideClient(
      MockClient((req) async {
        final path = req.url.path;
        if (req.method == 'GET' && path.endsWith('/technician-reports')) {
          return http.Response.bytes(
            utf8.encode(
              jsonEncode({
                'data': [
                  {
                    'id': 'rep-del',
                    'technicianId': 'u-tech-1',
                    'status': 'draft',
                    'workDescription':
                        '[ขอแก้ไข / Revision Required] Fix details',
                    'updatedAt': '2026-12-22T01:00:00.000Z',
                  },
                ],
              }),
            ),
            200,
            headers: const {'content-type': 'application/json; charset=utf-8'},
          );
        }
        if (req.method == 'GET' && path.endsWith('/technician-reports/rep-del')) {
          return http.Response(jsonEncode({'message': 'Not found'}), 404);
        }
        return http.Response(jsonEncode({'data': []}), 200);
      }),
    );

    final returned = await TechnicianService.getReturnedReports();
    expect(returned, hasLength(1));
    expect(TechnicianService.returnedReportCount.value, 1);

    await expectLater(
      () => TechnicianService.getReportForRevision('rep-del'),
      throwsA(
        isA<TechnicianApiException>().having(
          (e) => e.statusCode,
          'statusCode',
          404,
        ),
      ),
    );
    expect(TechnicianService.returnedReportCount.value, 0);
  });

  test('checks /work-orders/scheduling/:id for deleted scheduled_job session', () async {
    var checkedCorrectRoute = false;
    var checkedWrongRoute = false;
    var autoClosed = false;
    final nowIso = DateTime.now().toUtc().toIso8601String();

    TechnicianService.debugOverrideClient(
      MockClient((req) async {
        final path = req.url.path;
        if (path.endsWith('/technician/my-jobs')) {
          return http.Response('Not found', 404);
        }
        if (path.contains('/scheduled-jobs/')) {
          checkedWrongRoute = true;
          return http.Response('Wrong route', 404);
        }
        if (path.endsWith('/work-orders/scheduling/sj-deleted')) {
          checkedCorrectRoute = true;
          return http.Response(jsonEncode({'message': 'Not found'}), 404);
        }
        if (path.endsWith('/work-sessions/sess-sj/check-out') &&
            req.method == 'POST') {
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          expect(body.containsKey('jobStatus'), isFalse);
          autoClosed = true;
          return http.Response(jsonEncode({'status': 'completed'}), 200);
        }
        if (path.endsWith('/work-sessions/active')) {
          return http.Response(
            jsonEncode({
              'activeSession': {
                'id': 'sess-sj',
                'scheduledJobId': 'sj-deleted',
                'jobSource': 'scheduled_job',
                'userId': 'u-tech-1',
                'status': 'active',
                'checkInAt': nowIso,
              },
            }),
            200,
          );
        }
        return http.Response(jsonEncode({'data': []}), 200);
      }),
    );

    final dash = await TechnicianService.getMyJobs(forceRefreshReference: true);
    expect(checkedCorrectRoute, isTrue);
    expect(checkedWrongRoute, isFalse);
    expect(autoClosed, isTrue);
    expect(dash.cancelledSession?.jobId, 'sj-deleted');
  });
}
