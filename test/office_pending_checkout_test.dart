import 'dart:convert';

import 'package:cirrus_app/screens/attendance_screen.dart';
import 'package:cirrus_app/screens/history_screen.dart';
import 'package:cirrus_app/services/attendance_service.dart';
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
  setUp(() {
    dotenv.loadFromString(envString: '', isOptional: true);
  });

  tearDown(() {
    AttendanceScreen.debugNowProvider = DateTime.now;
    AttendanceService.debugResetClient();
    AuthService.debugResetClient();
    TechnicianService.debugResetClient();
    TechnicianService.getMyJobsOverride = null;
    TechnicianService.clearCachedDashboard();
  });

  test('isPastOfficeCutoff enforces 23:00 BKK and earlier hr.attendance_windows leave endTime', () {
    // 22:59 BKK = 15:59 UTC -> allowed
    expect(
      AttendanceService.isPastOfficeCutoff(
        nowUtc: DateTime.utc(2026, 12, 3, 15, 59),
      ),
      isFalse,
    );
    // 23:00 BKK = 16:00 UTC -> closed
    expect(
      AttendanceService.isPastOfficeCutoff(
        nowUtc: DateTime.utc(2026, 12, 3, 16, 0),
      ),
      isTrue,
    );
    // Custom leave window ending at 22:00 BKK -> closed at 22:00 BKK (15:00 UTC)
    final windows = [
      const AttendanceWindowConfig(
        code: 'leave',
        label: 'Leave',
        startTime: '17:00',
        endTime: '22:00',
      ),
    ];
    expect(
      AttendanceService.isPastOfficeCutoff(
        nowUtc: DateTime.utc(2026, 12, 3, 14, 59),
        windows: windows,
      ),
      isFalse,
    );
    expect(
      AttendanceService.isPastOfficeCutoff(
        nowUtc: DateTime.utc(2026, 12, 3, 15, 0),
        windows: windows,
      ),
      isTrue,
    );
  });

  testWidgets(
    'Office user sees mandatory next-day Leave Check-Out popup, confirms it, and records forgot date',
    (tester) async {
      AttendanceScreen.debugNowProvider =
          () => DateTime.utc(2026, 12, 3, 1, 30); // 08:30 BKK
      SharedPreferences.setMockInitialValues({
        'ems.authToken': 'office-token',
        'ems.user': jsonEncode({'id': 'office-1', 'name': 'Somchai'}),
        'ems.roles': jsonEncode(['Employee']),
      });
      await LanguageService.setLanguage(AppLanguage.en);

      var resolvedWorkDate = '';
      var pendingStillExists = true;
      var attempts = 0;

      AttendanceService.debugOverrideClient(
        MockClient((request) async {
          final path = request.url.path;
          if (path.endsWith('/status')) {
            return http.Response(
              jsonEncode({
                'currentWorkDate': '2026-12-03',
                'currentWindowCode': 'morning_in',
                'pendingCheckoutCheckStatus': 'ok',
                'pendingCheckout': pendingStillExists
                    ? {
                        'workDate': '2026-12-02',
                        'originalInEvent': {
                          'scannedAt': '2026-12-02T05:49:18.000Z',
                        },
                      }
                    : null,
              }),
              200,
            );
          }
          if (path.endsWith('/pending-checkout/resolve')) {
            attempts++;
            if (attempts == 1) {
              return http.Response(jsonEncode({'message': 'Temporary failure'}), 503);
            }
            final body = jsonDecode(request.body) as Map<String, dynamic>;
            resolvedWorkDate = body['workDate']?.toString() ?? '';
            pendingStillExists = false;
            return http.Response(jsonEncode({'ok': true}), 200);
          }
          if (path.endsWith('/my-scans')) {
            return http.Response('[]', 200);
          }
          if (path.endsWith('/windows')) {
            return http.Response(
              jsonEncode([
                {'code': 'leave', 'label': 'Leave', 'startTime': '17:00', 'endTime': '23:00'},
              ]),
              200,
            );
          }
          return http.Response('{}', 200);
        }),
      );

      await tester.pumpWidget(
        MaterialApp(theme: AppTheme.light(), home: const AttendanceScreen()),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('office-pending-checkout-dialog')),
        findsOneWidget,
      );
      expect(find.text('Forgot to Check Out Yesterday'), findsOneWidget);

      await tester.tap(
        find.byKey(const Key('office-pending-checkout-ok-button')),
      );
      await tester.pumpAndSettle();

      expect(find.text('Retry'), findsOneWidget);
      expect(find.text('Close'), findsOneWidget);
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();

      expect(resolvedWorkDate, '2026-12-02');
      expect(
        find.byKey(const Key('office-pending-checkout-dialog')),
        findsNothing,
      );
      final recorded = await AttendanceService.getConfirmedForgotCheckouts();
      expect(recorded, contains('2026-12-02'));
    },
  );

  testWidgets(
    'Technician with assigned jobs does NOT see Office pending-checkout popup',
    (tester) async {
      AttendanceScreen.debugNowProvider =
          () => DateTime.utc(2026, 12, 3, 1, 30);
      SharedPreferences.setMockInitialValues({
        'ems.authToken': 'tech-token',
        'ems.user': jsonEncode({'id': 'tech-1', 'name': 'Touch'}),
        'ems.roles': jsonEncode(['Technician']),
      });
      await LanguageService.setLanguage(AppLanguage.en);

      TechnicianService.getMyJobsOverride = () async => const TechnicianDashboardData(
        workDate: '2026-12-03',
        jobs: [
          TechnicianJob(
            id: 'wo-1',
            jobCode: 'WO-0001',
            title: 'Engine Service',
            isMine: true,
          ),
        ],
        todaySessions: [],
        completedWindows: {},
      );
      AttendanceService.debugOverrideClient(
        MockClient((request) async {
          if (request.url.path.endsWith('/status')) {
            return http.Response(
              jsonEncode({
                'currentWorkDate': '2026-12-03',
                'currentWindowCode': 'morning_in',
                'pendingCheckoutCheckStatus': 'ok',
                'pendingCheckout': {
                  'workDate': '2026-12-02',
                },
              }),
              200,
            );
          }
          return http.Response('[]', 200);
        }),
      );

      await tester.pumpWidget(
        MaterialApp(theme: AppTheme.light(), home: const AttendanceScreen()),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('office-pending-checkout-dialog')),
        findsNothing,
      );
    },
  );

  testWidgets(
    'Technician with NO jobs sees Office pending-checkout popup and confirms it',
    (tester) async {
      AttendanceScreen.debugNowProvider =
          () => DateTime.utc(2026, 12, 3, 1, 30); // 08:30 BKK
      SharedPreferences.setMockInitialValues({
        'ems.authToken': 'tech-token',
        'ems.user': jsonEncode({'id': 'tech-nojob', 'name': 'Touch'}),
        'ems.roles': jsonEncode(['Technician']),
      });
      await LanguageService.setLanguage(AppLanguage.en);

      var pendingStillExists = true;
      var resolvedWorkDate = '';
      TechnicianService.getMyJobsOverride = () async => const TechnicianDashboardData(
        workDate: '2026-12-03',
        jobs: [],
        todaySessions: [],
        completedWindows: {},
      );
      AttendanceService.debugOverrideClient(
        MockClient((request) async {
          final path = request.url.path;
          if (path.endsWith('/status')) {
            return http.Response(
              jsonEncode({
                'currentWorkDate': '2026-12-03',
                'currentWindowCode': 'morning_in',
                'pendingCheckoutCheckStatus': 'ok',
                'pendingCheckout': pendingStillExists
                    ? {'workDate': '2026-12-02'}
                    : null,
              }),
              200,
            );
          }
          if (path.endsWith('/pending-checkout/resolve')) {
            final body = jsonDecode(request.body) as Map<String, dynamic>;
            resolvedWorkDate = body['workDate']?.toString() ?? '';
            pendingStillExists = false;
            return http.Response(jsonEncode({'ok': true}), 200);
          }
          if (path.endsWith('/windows')) {
            return http.Response(
              jsonEncode([
                {'code': 'leave', 'label': 'Leave', 'startTime': '17:00', 'endTime': '23:00'},
              ]),
              200,
            );
          }
          return http.Response('[]', 200);
        }),
      );

      await tester.pumpWidget(
        MaterialApp(theme: AppTheme.light(), home: const AttendanceScreen()),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('office-pending-checkout-dialog')),
        findsOneWidget,
      );
      await tester.tap(
        find.byKey(const Key('office-pending-checkout-ok-button')),
      );
      await tester.pumpAndSettle();

      expect(resolvedWorkDate, '2026-12-02');
      expect(
        find.byKey(const Key('office-pending-checkout-dialog')),
        findsNothing,
      );
      final recorded = await AttendanceService.getConfirmedForgotCheckouts();
      expect(recorded, contains('2026-12-02'));
    },
  );

  testWidgets(
    'Technician with NO jobs cannot scan directly after 23:00 Office cutoff',
    (tester) async {
      AttendanceScreen.debugNowProvider =
          () => DateTime.utc(2026, 12, 3, 16, 0); // 23:00 BKK
      SharedPreferences.setMockInitialValues({
        'ems.authToken': 'tech-token',
        'ems.user': jsonEncode({'id': 'tech-nojob-late', 'name': 'Touch'}),
        'ems.roles': jsonEncode(['Technician']),
      });
      await LanguageService.setLanguage(AppLanguage.en);

      TechnicianService.getMyJobsOverride = () async => const TechnicianDashboardData(
        workDate: '2026-12-03',
        jobs: [],
        todaySessions: [],
        completedWindows: {},
      );
      AttendanceService.debugOverrideClient(
        MockClient((request) async {
          final path = request.url.path;
          if (path.endsWith('/status')) {
            return http.Response(
              jsonEncode({
                'currentWorkDate': '2026-12-03',
                'currentWindowCode': 'leave',
              }),
              200,
            );
          }
          if (path.endsWith('/windows')) {
            return http.Response(
              jsonEncode([
                {'code': 'leave', 'label': 'Leave', 'startTime': '17:00', 'endTime': '23:00'},
              ]),
              200,
            );
          }
          return http.Response('[]', 200);
        }),
      );

      await tester.pumpWidget(
        MaterialApp(theme: AppTheme.light(), home: const AttendanceScreen()),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('technician-direct-scan-button')),
        findsNothing,
      );
    },
  );

  testWidgets(
    'HistoryScreen shows Forgot Check-Out badge on confirmed forgot-checkout date',
    (tester) async {
      final now = DateTime.now();
      final month =
          '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}';
      final dayStr = '$month-02';
      SharedPreferences.setMockInitialValues({
        'ems.authToken': 'office-token',
        'ems.user': jsonEncode({'id': 'office-1', 'name': 'Somchai'}),
        'ems.confirmedForgotCheckouts.office-1': jsonEncode([dayStr]),
      });
      await LanguageService.setLanguage(AppLanguage.en);

      AttendanceService.debugOverrideClient(
        MockClient((request) async {
          if (request.url.path.endsWith('/my-scans')) {
            return http.Response(
              jsonEncode([
                {
                  'workDate': dayStr,
                  'windowCode': 'morning_in',
                  'scannedAt': '${dayStr}T01:30:00.000Z',
                  'counted': true,
                },
              ]),
              200,
            );
          }
          return http.Response('[]', 200);
        }),
      );

      await tester.pumpWidget(
        MaterialApp(theme: AppTheme.light(), home: const HistoryScreen()),
      );
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.byKey(Key('history-forgot-checkout-badge-$dayStr')),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(Key('history-forgot-checkout-badge-$dayStr')),
        findsOneWidget,
      );
      expect(find.text('Forgot Check-Out · Confirmed'), findsOneWidget);
    },
  );
}
