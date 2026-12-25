import 'dart:convert';

import 'package:cirrus_app/models/payroll_calculator.dart';
import 'package:cirrus_app/screens/pay_calculator_screen.dart';
import 'package:cirrus_app/screens/work_trial_screen.dart';
import 'package:cirrus_app/services/attendance_service.dart';
import 'package:cirrus_app/services/auth_service.dart';
import 'package:cirrus_app/services/language_service.dart';
import 'package:cirrus_app/services/payroll_service.dart';
import 'package:cirrus_app/services/theme_service.dart';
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
    ThemeService.debugReset();
    LanguageService.debugReset();
  });

  tearDown(() {
    AuthService.debugResetClient();
    AttendanceService.debugResetClient();
    ThemeService.debugReset();
    LanguageService.debugReset();
  });

  test(
    'PaySettings.fromMonthlySalary computes salary ÷ baseDays ÷ dailyHours',
    () {
      final s30 = PaySettings.fromMonthlySalary(16000);
      expect(s30.isSalaryBased, isTrue);
      expect(s30.baseDays, 30);
      expect(s30.dailyHours, 8);
      expect(s30.hourlySatang, 6667); // THB 66.67/hr

      final s22 = PaySettings.fromMonthlySalary(16000, baseDays: 22);
      expect(s22.hourlySatang, 9091); // THB 90.91/hr

      final fallback = PaySettings.forEmployeeSalary(null);
      expect(fallback.isSalaryBased, isFalse);
      expect(fallback.hourlySatang, 3750); // THB 37.50/hr
    },
  );

  testWidgets(
    'EarningsTrialTab uses employee base salary formula and opens PayCalculatorScreen',
    (tester) async {
      final now = bangkokNow();
      final date = calendarDate(PayrollCycle.forDate(now).start);
      SharedPreferences.setMockInitialValues({
        'ems.user': jsonEncode({
          'id': 'salary-user',
          'name': 'Jirawat',
          'salary': 99000,
        }),
        'ems.authToken': 'test-token',
      });
      AuthService.debugOverrideClient(
        MockClient((request) async {
          if (request.url.path.endsWith('/auth/me')) {
            return http.Response(
              jsonEncode({
                'user': {'id': 'salary-user', 'name': 'Jirawat'},
              }),
              200,
            );
          }
          return http.Response('{}', 200);
        }),
      );
      PayrollService.debugOverrideClient(
        MockClient((request) async {
          if (request.url.path.endsWith('/compensation/current')) {
            return http.Response(
              jsonEncode({
                'current': {
                  'id': 'salary-compensation',
                  'employeeId': 'salary-user',
                  'compensationType': 'salary',
                  'baseSalary': '16000.00',
                  'paymentFrequency': 'monthly',
                  'effectiveDate': '2026-11-01',
                },
              }),
              200,
            );
          }
          if (request.url.path.endsWith('/team-members/salary-user')) {
            return http.Response('{"id":"salary-user"}', 200);
          }
          return http.Response('[]', 404);
        }),
      );
      addTearDown(PayrollService.debugReset);
      AttendanceService.debugOverrideClient(
        MockClient((_) async {
          return http.Response(
            jsonEncode([
              {
                'windowCode': 'morning_in',
                'workDate': date,
                'scannedAt': '${date}T08:00:00+07:00',
              },
              {
                'windowCode': 'lunch_out',
                'workDate': date,
                'scannedAt': '${date}T12:00:00+07:00',
              },
              {
                'windowCode': 'afternoon_in',
                'workDate': date,
                'scannedAt': '${date}T13:00:00+07:00',
              },
              {
                'windowCode': 'leave',
                'workDate': date,
                'scannedAt': '${date}T17:00:00+07:00',
              },
            ]),
            200,
          );
        }),
      );

      await tester.pumpWidget(
        MaterialApp(theme: AppTheme.light(), home: const WorkTrialScreen()),
      );
      await tester.pumpAndSettle();

      // 8h × THB 66.67/hr = THB 533.36
      expect(find.text('THB 533.36'), findsOneWidget);
      expect(find.text('THB 66.67 / hr'), findsOneWidget);

      // Open custom Pay Simulator
      final simBtn = find.byKey(const Key('open-pay-calculator'));
      await tester.ensureVisible(simBtn);
      await tester.pumpAndSettle();
      await tester.tap(simBtn);
      await tester.pumpAndSettle();

      expect(find.byType(PayCalculatorScreen), findsOneWidget);
      expect(find.text('Pay Simulator'), findsOneWidget);
      expect(
        tester.widget<Text>(find.byKey(const Key('sim-result-amount'))).data,
        'THB 533.33',
      );

      // Change hours to 10h and base days to 22 -> 16000 / 22 / 8 * 10 = 909.09
      await tester.tap(find.text('22 days'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('sim-hours-input')), '10');
      await tester.pumpAndSettle();
      expect(find.text('THB 909.09'), findsOneWidget);

      // Tapping Full month (176h for 22 days) equals exact monthly salary
      final fullMonthChip = find.text('Full month (176h)');
      await tester.ensureVisible(fullMonthChip);
      await tester.pumpAndSettle();
      await tester.tap(fullMonthChip);
      await tester.pumpAndSettle();
      expect(find.text('THB 16,000.00'), findsOneWidget);

      // Change salary to 24000 with 30 days and 10h -> 24000 / 30 / 8 * 10 = 1,000.00
      final days30 = find.text('30 days');
      await tester.ensureVisible(days30);
      await tester.pumpAndSettle();
      await tester.tap(days30);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('sim-salary-input')),
        '24000',
      );
      await tester.enterText(find.byKey(const Key('sim-hours-input')), '10');
      await tester.pumpAndSettle();
      expect(find.text('THB 1,000.00'), findsOneWidget);
    },
  );

  test(
    'PaySettings.isInternProfile detects intern across employment type, status, and roles',
    () {
      expect(PaySettings.isInternProfile(employmentType: 'intern'), isTrue);
      expect(PaySettings.isInternProfile(employmentStatus: 'Internship'), isTrue);
      expect(PaySettings.isInternProfile(roles: ['ฝึกงาน']), isTrue);
      expect(PaySettings.isInternProfile(roles: ['นักศึกษาฝึกงาน']), isTrue);
      expect(
        PaySettings.isInternProfile(
          employmentType: 'full_time',
          employmentStatus: 'active',
          roles: ['Technician'],
        ),
        isFalse,
      );
    },
  );

  test(
    'calculateScanPay with PaySettings.internDaily pays flat THB 300 per worked day with no OT',
    () {
      final scans = <Map<String, dynamic>>[
        // Day 1: 4h
        {'windowCode': 'morning_in', 'workDate': '2026-12-01', 'scannedAt': '2026-12-01T08:00:00+07:00'},
        {'windowCode': 'lunch_out', 'workDate': '2026-12-01', 'scannedAt': '2026-12-01T12:00:00+07:00'},
        // Day 2: 8h
        {'windowCode': 'morning_in', 'workDate': '2026-12-02', 'scannedAt': '2026-12-02T08:00:00+07:00'},
        {'windowCode': 'lunch_out', 'workDate': '2026-12-02', 'scannedAt': '2026-12-02T12:00:00+07:00'},
        {'windowCode': 'afternoon_in', 'workDate': '2026-12-02', 'scannedAt': '2026-12-02T13:00:00+07:00'},
        {'windowCode': 'leave', 'workDate': '2026-12-02', 'scannedAt': '2026-12-02T17:00:00+07:00'},
        // Day 3: 10h (incl. 2h after 17:00)
        {'windowCode': 'morning_in', 'workDate': '2026-12-03', 'scannedAt': '2026-12-03T08:00:00+07:00'},
        {'windowCode': 'lunch_out', 'workDate': '2026-12-03', 'scannedAt': '2026-12-03T12:00:00+07:00'},
        {'windowCode': 'afternoon_in', 'workDate': '2026-12-03', 'scannedAt': '2026-12-03T13:00:00+07:00'},
        {'windowCode': 'leave', 'workDate': '2026-12-03', 'scannedAt': '2026-12-03T19:00:00+07:00'},
      ];

      final estimate = calculateScanPay(
        scans,
        DateTime(2026, 12),
        PaySettings.internDaily,
      );

      expect(estimate.workDays, 3);
      expect(estimate.regularSatang, 90000);
      expect(estimate.otSatang, 0);
      expect(estimate.totalSatang, 90000);
    },
  );

  testWidgets(
    'EarningsTrialTab shows flat THB 300/day for Intern even if monthly salary exists',
    (tester) async {
      final now = bangkokNow();
      final cycle = PayrollCycle.forDate(now);
      final day1 = calendarDate(cycle.start);
      final day2 = calendarDate(cycle.start.add(const Duration(days: 1)));
      SharedPreferences.setMockInitialValues({
        'ems.user': jsonEncode({
          'id': 'intern-user',
          'name': 'Nong Intern',
          'employmentType': 'intern',
        }),
        'ems.roles': jsonEncode(['Intern']),
        'ems.authToken': 'test-token',
      });
      AuthService.debugOverrideClient(
        MockClient((request) async {
          if (request.url.path.endsWith('/auth/me')) {
            return http.Response(
              jsonEncode({
                'user': {
                  'id': 'intern-user',
                  'name': 'Nong Intern',
                  'employmentType': 'intern',
                },
              }),
              200,
            );
          }
          return http.Response('{}', 200);
        }),
      );
      PayrollService.debugOverrideClient(
        MockClient((request) async {
          if (request.url.path.endsWith('/compensation/current')) {
            return http.Response(
              jsonEncode({
                'current': {
                  'id': 'intern-comp',
                  'employeeId': 'intern-user',
                  'compensationType': 'salary',
                  'baseSalary': '18000.00',
                  'paymentFrequency': 'monthly',
                  'effectiveDate': '2026-11-01',
                },
              }),
              200,
            );
          }
          if (request.url.path.endsWith('/team-members/intern-user')) {
            return http.Response(
              jsonEncode({
                'id': 'intern-user',
                'employmentType': 'intern',
              }),
              200,
            );
          }
          return http.Response('[]', 404);
        }),
      );
      addTearDown(PayrollService.debugReset);
      AttendanceService.debugOverrideClient(
        MockClient((_) async {
          return http.Response(
            jsonEncode([
              {'windowCode': 'morning_in', 'workDate': day1, 'scannedAt': '${day1}T08:00:00+07:00'},
              {'windowCode': 'lunch_out', 'workDate': day1, 'scannedAt': '${day1}T12:00:00+07:00'},
              {'windowCode': 'morning_in', 'workDate': day2, 'scannedAt': '${day2}T08:00:00+07:00'},
              {'windowCode': 'lunch_out', 'workDate': day2, 'scannedAt': '${day2}T12:00:00+07:00'},
            ]),
            200,
          );
        }),
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: const WorkTrialScreen(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Base salary'), findsOneWidget);
      expect(find.text('THB 7,800.00'), findsOneWidget);
      expect(
        find.text('Estimate · 26 days × THB 300/day (deductions may apply)'),
        findsOneWidget,
      );
      expect(
        find.text('Estimate only — deductions may apply'),
        findsOneWidget,
      );
      expect(find.text('THB 600.00'), findsOneWidget);

      // Flip PayWalletCard to back and confirm it shows ESTIMATED PAY
      await tester.tap(find.byKey(const Key('pay-wallet-card')));
      await tester.pumpAndSettle();
      expect(find.text('ESTIMATED PAY'), findsNWidgets(2));
      expect(find.text('THB 600.00'), findsNWidgets(2));

      await tester.ensureVisible(find.text('How this is calculated'));
      await tester.tap(find.text('How this is calculated'));
      await tester.pumpAndSettle();
      expect(find.text('Intern flat daily rate'), findsWidgets);
      expect(find.text('THB 300.00/day × 2 days'), findsOneWidget);
      expect(find.text('= THB 600.00'), findsOneWidget);
    },
  );

  testWidgets(
    'EarningsTrialTab shows No salary data yet when employee has no base salary in DB',
    (tester) async {
      SharedPreferences.setMockInitialValues({
        'ems.user': jsonEncode({
          'id': 'no-sal-user',
          'name': 'No Salary User',
          'employmentType': 'full_time',
        }),
        'ems.authToken': 'test-token',
      });
      AuthService.debugOverrideClient(
        MockClient((request) async {
          if (request.url.path.endsWith('/auth/me')) {
            return http.Response(
              jsonEncode({
                'user': {
                  'id': 'no-sal-user',
                  'name': 'No Salary User',
                  'employmentType': 'full_time',
                },
              }),
              200,
            );
          }
          return http.Response('{}', 200);
        }),
      );
      PayrollService.debugOverrideClient(
        MockClient((_) async => http.Response('{"current":null}', 200)),
      );
      addTearDown(PayrollService.debugReset);
      AttendanceService.debugOverrideClient(
        MockClient((_) async => http.Response('[]', 200)),
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: const WorkTrialScreen(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Base salary'), findsOneWidget);
      expect(find.text('Not in database'), findsOneWidget);
      expect(find.text('Tap card to view estimated pay'), findsOneWidget);
    },
  );
}
