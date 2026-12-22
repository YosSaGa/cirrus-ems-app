import 'dart:convert';

import 'package:cirrus_app/screens/leave_trial_tab.dart';
import 'package:cirrus_app/services/language_service.dart';
import 'package:cirrus_app/services/leave_service.dart';
import 'package:cirrus_app/services/work_trial_store.dart';
import 'package:cirrus_app/widgets/dynamic_island_toast.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  dotenv.loadFromString(envString: '', isOptional: true);

  setUp(() async {
    SharedPreferences.setMockInitialValues({
      'ems.authToken': 'tok-emp',
      'ems.user': jsonEncode({'id': 'emp-1', 'name': 'Staff'}),
    });
    await LanguageService.setLanguage(AppLanguage.en);
    LeaveService.getLeavesOverride = null;
    DynamicIslandToast.dismiss();
  });

  tearDown(() {
    LeaveService.getLeavesOverride = null;
    DynamicIslandToast.dismiss();
  });

  testWidgets('shows LEAVE APPROVED toast once for newly approved leave', (
    tester,
  ) async {
    LeaveService.getLeavesOverride = ({bool onlyMine = false}) async => [
      LeaveRequestRecord(
        id: 'leave-1',
        employeeId: 'emp-1',
        employeeName: 'Staff',
        leaveType: LeaveType.sick,
        startDate: DateTime(2026, 12, 18),
        endDate: DateTime(2026, 12, 18),
        reason: 'Flu',
        status: 'approved',
        createdAt: DateTime(2026, 12, 16),
      ),
    ];

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: LeaveTrialTab(store: WorkTrialStore('emp-1'))),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('LEAVE APPROVED'), findsOneWidget);
    expect(find.text('Your leave request has been approved.'), findsOneWidget);

    DynamicIslandToast.dismiss();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: LeaveTrialTab(
            key: const ValueKey('reopen'),
            store: WorkTrialStore('emp-1'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('LEAVE APPROVED'), findsNothing);
  });

  testWidgets('shows LEAVE REJECTED toast with reviewer note', (tester) async {
    LeaveService.getLeavesOverride = ({bool onlyMine = false}) async => [
      LeaveRequestRecord(
        id: 'leave-2',
        employeeId: 'emp-1',
        employeeName: 'Staff',
        leaveType: LeaveType.annual,
        startDate: DateTime(2026, 12, 20),
        endDate: DateTime(2026, 12, 21),
        reason: 'Trip',
        status: 'rejected',
        createdAt: DateTime(2026, 12, 16),
        reviewNote: 'Team busy on this date',
      ),
    ];

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: LeaveTrialTab(store: WorkTrialStore('emp-1'))),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('LEAVE REJECTED'), findsOneWidget);
    expect(find.text('Team busy on this date'), findsOneWidget);
  });
}
