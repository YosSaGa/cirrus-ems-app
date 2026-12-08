import 'dart:convert';

import 'package:cirrus_app/services/auth_service.dart';
import 'package:cirrus_app/services/leave_service.dart';
import 'package:cirrus_app/services/work_trial_store.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    dotenv.loadFromString(
      envString:
          'API_BASE_URL_ANDROID=https://api.cirrusmarine.site/api/v1/ems',
      isOptional: true,
    );
    SharedPreferences.setMockInitialValues({'ems.authToken': 'test-token'});
    LeaveService.getLeavesOverride = null;
    LeaveService.createLeaveOverride = null;
    LeaveService.approveLeaveOverride = null;
    LeaveService.rejectLeaveOverride = null;
  });

  tearDown(() {
    LeaveService.debugResetClient();
    AuthService.debugResetClient();
  });

  void mockCurrentUser() {
    AuthService.debugOverrideClient(
      MockClient((request) async {
        expect(request.url.path, endsWith('/auth/me'));
        return http.Response(
          jsonEncode({
            'user': {'id': 'user-current'},
          }),
          200,
        );
      }),
    );
  }

  test('uncertain leave submission is retained and does not post twice', () async {
    mockCurrentUser();
    var posts = 0;
    LeaveService.debugOverrideClient(MockClient((request) async {
      posts++;
      throw http.ClientException('connection lost after request');
    }));
    Future<LeaveRequestRecord> submit() => LeaveService.submitLeaveRequest(
      type: LeaveType.sick, start: DateTime(2026, 12, 5), end: DateTime(2026, 12, 5), reason: 'Sick',
    );
    await expectLater(submit(), throwsA(isA<LeaveSubmissionPendingException>()));
    expect(await LeaveService.hasPendingSubmission(), isTrue);
    await expectLater(submit(), throwsA(isA<LeaveSubmissionPendingException>()));
    expect(posts, 1);
    await LeaveService.clearPendingSubmission();
    expect(await LeaveService.hasPendingSubmission(), isFalse);
  });

  test('invalid leave history is an error instead of an empty list', () async {
    mockCurrentUser();
    LeaveService.debugOverrideClient(MockClient((_) async => http.Response('{}', 200)));
    await expectLater(LeaveService.getLeaveRequests(onlyMine: true), throwsFormatException);
  });

  test('a rejected leave request can be corrected and submitted again', () async {
    mockCurrentUser();
    var posts = 0;
    LeaveService.debugOverrideClient(MockClient((_) async {
      posts++;
      return http.Response('{"message":"invalid date"}', 400);
    }));
    Future<LeaveRequestRecord> submit() => LeaveService.submitLeaveRequest(
      type: LeaveType.sick, start: DateTime(2026, 12, 5), end: DateTime(2026, 12, 5), reason: 'Sick',
    );
    await expectLater(submit(), throwsException);
    expect(await LeaveService.hasPendingSubmission(), isFalse);
    await expectLater(submit(), throwsException);
    expect(posts, 2);
  });

  test('leave response without a receipt remains pending', () async {
    mockCurrentUser();
    LeaveService.debugOverrideClient(MockClient((_) async => http.Response('{}', 201)));
    await expectLater(LeaveService.submitLeaveRequest(
      type: LeaveType.sick, start: DateTime(2026, 12, 5), end: DateTime(2026, 12, 5), reason: 'Sick',
    ), throwsA(isA<LeaveSubmissionPendingException>()));
    expect(await LeaveService.hasPendingSubmission(), isTrue);
  });

  test(
    'loads own requests from GET /leave with employeeId and filters results',
    () async {
      mockCurrentUser();
      LeaveService.debugOverrideClient(
        MockClient((request) async {
          expect(request.method, 'GET');
          expect(request.url.path, endsWith('/leave'));
          expect(request.url.queryParameters, {'employeeId': 'user-current'});
          return http.Response(
            jsonEncode([
              {
                'id': 'mine',
                'employeeId': 'user-current',
                'type': 'annual',
                'startDate': '2026-12-01',
                'endDate': '2026-12-01',
                'days': '1.00',
                'status': 'pending',
                'createdAt': '2026-11-30T05:00:00.000Z',
              },
              {
                'id': 'other',
                'employeeId': 'someone-else',
                'type': 'sick',
                'startDate': '2026-12-02',
                'endDate': '2026-12-02',
                'days': '1.00',
                'status': 'pending',
                'createdAt': '2026-11-30T04:00:00.000Z',
              },
            ]),
            200,
          );
        }),
      );

      final records = await LeaveService.getLeaveRequests(onlyMine: true);

      expect(records.map((record) => record.id), ['mine']);
    },
  );

  test(
    'submits backend leave DTO names and maps legacy personal to other',
    () async {
      mockCurrentUser();
      LeaveService.debugOverrideClient(
        MockClient((request) async {
          expect(request.method, 'POST');
          expect(request.url.path, endsWith('/leave'));
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          expect(body, {
            'employeeId': 'user-current',
            'createdBy': 'user-current',
            'type': 'other',
            'startDate': '2026-12-01',
            'endDate': '2026-12-02',
            'days': 2,
            'reason': 'Personal matter',
          });
          return http.Response(
            jsonEncode({
              'id': 'leave-created',
              'employeeId': 'user-current',
              'type': 'other',
              'startDate': '2026-12-01',
              'endDate': '2026-12-02',
              'days': '2.00',
              'reason': 'Personal matter',
              'status': 'pending',
              'createdAt': '2026-11-30T05:00:00.000Z',
              'createdBy': 'user-current',
            }),
            201,
          );
        }),
      );

      final record = await LeaveService.submitLeaveRequest(
        type: LeaveType.personal,
        start: DateTime(2026, 12, 1),
        end: DateTime(2026, 12, 2),
        reason: '  Personal matter  ',
      );

      expect(record.id, 'leave-created');
      expect(record.leaveType, LeaveType.other);
    },
  );

  test(
    'approval and rejection send required reviewedBy and reviewNote fields',
    () async {
      mockCurrentUser();
      final receivedBodies = <String, Map<String, dynamic>>{};
      LeaveService.debugOverrideClient(
        MockClient((request) async {
          final action = request.url.path.split('/').last;
          receivedBodies[action] =
              jsonDecode(request.body) as Map<String, dynamic>;
          return http.Response('', 204);
        }),
      );

      await LeaveService.approveLeave(
        'leave-123',
        payrollTreatment: 'unpaid',
        note: 'Approved after review',
      );
      await LeaveService.rejectLeave('leave-456', reason: 'Missing details');

      expect(receivedBodies['approve'], {
        'payrollTreatment': 'unpaid',
        'reviewedBy': 'user-current',
        'reviewNote': 'Approved after review',
      });
      expect(receivedBodies['reject'], {
        'reviewedBy': 'user-current',
        'reviewNote': 'Missing details',
      });
    },
  );

  test(
    'submits half-day morning and afternoon requests with days 0.5 and parses them back',
    () async {
      mockCurrentUser();
      final sentBodies = <Map<String, dynamic>>[];
      LeaveService.debugOverrideClient(
        MockClient((request) async {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          sentBodies.add(body);
          return http.Response(
            jsonEncode({
              'id': 'half-${sentBodies.length}',
              'employeeId': 'user-current',
              'type': body['type'],
              'startDate': body['startDate'],
              'endDate': body['endDate'],
              'days': '0.50',
              'reason': body['reason'],
              'status': 'pending',
              'createdAt': '2026-12-08T07:00:00.000Z',
            }),
            201,
          );
        }),
      );

      final am = await LeaveService.submitLeaveRequest(
        type: LeaveType.sick,
        start: DateTime(2026, 12, 9),
        end: DateTime(2026, 12, 11),
        reason: 'Doctor checkup',
        dayOption: LeaveDayOption.halfMorning,
      );
      final pm = await LeaveService.submitLeaveRequest(
        type: LeaveType.annual,
        start: DateTime(2026, 12, 10),
        end: DateTime(2026, 12, 10),
        reason: 'Family errand',
        dayOption: LeaveDayOption.halfAfternoon,
      );

      expect(sentBodies[0]['days'], 0.5);
      expect(sentBodies[0]['endDate'], '2026-12-09');
      expect(sentBodies[0]['reason'], '[Half-day Morning] Doctor checkup');
      expect(am.dayOption, LeaveDayOption.halfMorning);
      expect(am.effectiveDays, 0.5);

      expect(sentBodies[1]['days'], 0.5);
      expect(sentBodies[1]['endDate'], '2026-12-10');
      expect(sentBodies[1]['reason'], '[Half-day Afternoon] Family errand');
      expect(pm.dayOption, LeaveDayOption.halfAfternoon);
      expect(pm.effectiveDays, 0.5);
    },
  );
}
