import 'dart:convert';

import 'package:cirrus_app/screens/office_report_screen.dart';
import 'package:cirrus_app/services/attendance_service.dart';
import 'package:cirrus_app/services/language_service.dart';
import 'package:cirrus_app/services/office_report_service.dart';
import 'package:cirrus_app/widgets/primary_action_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  dotenv.loadFromString(envString: '', isOptional: true);

  setUp(() async {
    OfficeReportScreen.debugEnabledOverride = true;
    SharedPreferences.setMockInitialValues({
      'ems.authToken': 'tok-office',
      'ems.user': jsonEncode({'id': 'u-office-1', 'name': 'Office Staff'}),
    });
    await LanguageService.setLanguage(AppLanguage.en);
    OfficeReportService.debugNowProvider = DateTime.now;
    OfficeReportService.debugOverrideClient = null;
  });

  tearDown(() {
    OfficeReportScreen.debugEnabledOverride = null;
    OfficeReportService.debugOverrideClient = null;
    OfficeReportService.debugNowProvider = DateTime.now;
    OfficeReportScreen.debugNowProvider = DateTime.now;
  });

  test('isReportWindowOpen unlocks only after Leave Check-Out', () {
    final at16 = DateTime.utc(2026, 12, 16, 9, 0);
    final morning = DateTime.utc(2026, 12, 16, 3, 0);

    expect(
      OfficeReportService.isReportWindowOpen(nowUtc: at16),
      isFalse,
    );
    expect(
      OfficeReportService.isReportWindowOpen(
        nowUtc: morning,
        hasLeaveCheckout: true,
      ),
      isTrue,
    );
  });

  test('submitOfficeReport posts clean payload and clears draft', () async {
    final nowUtc = DateTime.utc(2026, 12, 16, 9, 30);
    await OfficeReportService.saveDraft('Summary draft', nowUtc: nowUtc);

    Map<String, dynamic>? sentBody;
    OfficeReportService.debugOverrideClient = MockClient((req) async {
      if (req.method == 'POST' && req.url.path.endsWith('/technician-reports')) {
        sentBody = jsonDecode(req.body) as Map<String, dynamic>;
        return http.Response(
          jsonEncode({
            'id': 'rep-1',
            'userId': 'u-office-1',
            'workDate': '2026-12-16',
            'workDescription': sentBody!['workDescription'],
            'status': 'submitted',
            'reportKind': 'office',
          }),
          201,
          headers: {'content-type': 'application/json'},
        );
      }
      return http.Response('[]', 200);
    });

    final record = await OfficeReportService.submitOfficeReport(
      workDescription: 'Processed payroll & leave requests',
      nowUtc: nowUtc,
    );

    expect(sentBody, {
      'workDescription': 'Processed payroll & leave requests',
      'status': 'submitted',
    });
    expect(sentBody!.containsKey('workOrderId'), isFalse);
    expect(sentBody!.containsKey('scheduledJobId'), isFalse);
    expect(sentBody!.containsKey('photos'), isFalse);
    expect(record.reportKind, 'office');
    expect(await OfficeReportService.loadDraft(nowUtc: nowUtc), isEmpty);
  });

  test('submitOfficeReport includes photos when photoKeys are provided', () async {
    final nowUtc = DateTime.utc(2026, 12, 16, 11, 0);
    late Map<String, dynamic> capturedBody;

    OfficeReportService.debugOverrideClient = MockClient((req) async {
      capturedBody = jsonDecode(req.body) as Map<String, dynamic>;
      return http.Response(
        jsonEncode({
          'id': 'rep-photo-1',
          'userId': 'u-office-1',
          'workDate': '2026-12-16',
          'workDescription': 'Checked documents with photo',
          'status': 'submitted',
          'reportKind': 'office',
        }),
        201,
      );
    });

    await OfficeReportService.submitOfficeReport(
      workDescription: 'Checked documents with photo',
      photoKeys: const ['uploads/p1.jpg'],
      nowUtc: nowUtc,
    );

    final photos = capturedBody['photos'] as List<dynamic>;
    expect(photos, hasLength(1));
    expect(
      (photos.first as Map<String, dynamic>)['url'].toString(),
      endsWith('/storage/files/uploads/p1.jpg'),
    );
  });

  test('409 preserves draft and uncertain submission checks GET before re-POST', () async {
    final nowUtc = DateTime.utc(2026, 12, 16, 10, 0);
    await OfficeReportService.saveDraft('My daily work', nowUtc: nowUtc);

    OfficeReportService.debugOverrideClient = MockClient((req) async {
      return http.Response(
        jsonEncode({'message': 'Attendance check-in/out required'}),
        409,
      );
    });

    await expectLater(
      () => OfficeReportService.submitOfficeReport(
        workDescription: 'My daily work',
        nowUtc: nowUtc,
      ),
      throwsA(
        isA<OfficeReportException>().having(
          (e) => e.isMissingAttendance,
          'isMissingAttendance',
          isTrue,
        ),
      ),
    );
    expect(await OfficeReportService.loadDraft(nowUtc: nowUtc), 'My daily work');

    // Simulate network failure -> sets uncertain flag, then next submit checks GET
    var postCount = 0;
    OfficeReportService.debugOverrideClient = MockClient((req) async {
      if (req.method == 'POST') {
        postCount++;
        return http.Response('Server error', 503);
      }
      return http.Response('[]', 200);
    });

    await expectLater(
      () => OfficeReportService.submitOfficeReport(
        workDescription: 'My daily work',
        nowUtc: nowUtc,
      ),
      throwsA(isA<OfficeReportSubmissionPendingException>()),
    );
    expect(await OfficeReportService.hasUncertainSubmission(nowUtc: nowUtc), isTrue);

    postCount = 0;
    OfficeReportService.debugOverrideClient = MockClient((req) async {
      if (req.method == 'GET') {
        return http.Response(
          jsonEncode([
            {
              'id': 'rep-existing',
              'userId': 'u-office-1',
              'workDate': '2026-12-16',
              'workDescription': 'My daily work',
              'status': 'submitted',
              'reportKind': 'office',
            },
          ]),
          200,
        );
      }
      postCount++;
      return http.Response('{}', 201);
    });

    final recovered = await OfficeReportService.submitOfficeReport(
      workDescription: 'My daily work',
      nowUtc: nowUtc,
    );
    expect(recovered.id, 'rep-existing');
    expect(postCount, 0);
    expect(await OfficeReportService.hasUncertainSubmission(nowUtc: nowUtc), isFalse);
  });

  testWidgets('OfficeReportScreen supports quick tag and submits report', (
    tester,
  ) async {
    OfficeReportService.debugOverrideClient = MockClient((req) async {
      if (req.method == 'GET') {
        return http.Response('[]', 200);
      }
      final body = jsonDecode(req.body) as Map<String, dynamic>;
      return http.Response(
        jsonEncode({
          'id': 'rep-widget',
          'userId': 'u-office-1',
          'workDate': '2026-12-16',
          'workDescription': body['workDescription'],
          'status': 'submitted',
          'reportKind': 'office',
        }),
        201,
      );
    });

    OfficeReportScreen.debugNowProvider = () => DateTime.utc(2026, 12, 16, 4, 30);

    await tester.pumpWidget(
      const MaterialApp(home: OfficeReportScreen(hasLeaveCheckout: false)),
    );
    await tester.pumpAndSettle();

    expect(
      find.byKey(const Key('office-report-countdown-banner')),
      findsOneWidget,
    );
    expect(find.byKey(const Key('office-report-add-photo')), findsOneWidget);
    expect(find.textContaining('5h 30m until 17:00'), findsOneWidget);

    // Before Leave Check-Out -> button remains disabled even with text
    await tester.enterText(
      find.byKey(const Key('office-report-input')),
      'Draft before checkout',
    );
    await tester.pump();
    final lockedBtn = tester.widget<PrimaryActionButton>(
      find.byKey(const Key('office-report-submit')),
    );
    expect(lockedBtn.onPressed, isNull);

    // After Leave Check-Out -> empty input disabled, quick tag + text submits cleanly
    await tester.pumpWidget(
      const MaterialApp(
        home: OfficeReportScreen(
          key: ValueKey('unlocked'),
          hasLeaveCheckout: true,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('office-report-countdown-banner')),
      findsNothing,
    );
    await tester.enterText(
      find.byKey(const Key('office-report-input')),
      '',
    );
    await tester.pump();

    final emptyBtn = tester.widget<PrimaryActionButton>(
      find.byKey(const Key('office-report-submit')),
    );
    expect(emptyBtn.onPressed, isNull);

    await tester.tap(find.text('+ Daily Tasks'));
    await tester.pump();
    await tester.enterText(
      find.byKey(const Key('office-report-input')),
      'Completed HR filing',
    );
    await tester.pump();

    final submitFinder = find.byKey(const Key('office-report-submit'));
    await tester.ensureVisible(submitFinder);
    await tester.tap(submitFinder);
    await tester.pumpAndSettle();

    expect(find.text("Today's report submitted"), findsOneWidget);
    expect(find.text('Completed HR filing'), findsWidgets);
  });

  testWidgets(
      'OfficeReportScreen auto-detects Leave check-out from server when opened with default flag',
      (tester) async {
    final nowUtc = DateTime.utc(2026, 12, 25, 10, 23); // 17:23 BKK
    OfficeReportScreen.debugNowProvider = () => nowUtc;
    OfficeReportService.debugNowProvider = () => nowUtc;

    OfficeReportService.debugOverrideClient = MockClient((req) async {
      return http.Response('[]', 200,
          headers: {'content-type': 'application/json'});
    });
    AttendanceService.debugOverrideClient(MockClient((req) async {
      if (req.url.path.endsWith('/app-attendance/my-scans')) {
        return http.Response(
          jsonEncode([
            {'windowCode': 'morning_in', 'workDate': '2026-12-25'},
            {'windowCode': 'leave', 'workDate': '2026-12-25'},
          ]),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      return http.Response('{}', 200,
          headers: {'content-type': 'application/json'});
    }));
    addTearDown(AttendanceService.debugResetClient);

    await tester.pumpWidget(
      const MaterialApp(
        home: OfficeReportScreen(),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.byKey(const Key('office-report-countdown-banner')),
      findsNothing,
    );
    expect(find.text('UNLOCKS AFTER CHECK-OUT'), findsNothing);

    await tester.enterText(
      find.byKey(const Key('office-report-input')),
      'Daily summary after check-out',
    );
    await tester.pump();

    final submitBtn = tester.widget<PrimaryActionButton>(
      find.byKey(const Key('office-report-submit')),
    );
    expect(submitBtn.onPressed, isNotNull);
  });
}
