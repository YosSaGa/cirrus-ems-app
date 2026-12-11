import 'dart:convert';

import 'package:cirrus_app/screens/profile_screen.dart';
import 'package:cirrus_app/services/auth_service.dart';
import 'package:cirrus_app/services/language_service.dart';
import 'package:cirrus_app/services/leave_service.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  dotenv.loadFromString(envString: '', isOptional: true);

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await LanguageService.setLanguage(AppLanguage.en);
  });

  tearDown(() {
    AuthService.debugResetClient();
  });

  group('AuthService nickname helpers', () {
    test('extractNickname reads top-level and nested userProfile/employee', () {
      expect(
        AuthService.extractNickname({'nickname': '  Chai  '}),
        'Chai',
      );
      expect(
        AuthService.extractNickname({
          'userProfile': {'nickname': 'Golf'},
        }),
        'Golf',
      );
      expect(
        AuthService.extractNickname({
          'employee': {'nick_name': 'Ton'},
        }),
        'Ton',
      );
      expect(
        AuthService.extractNickname({'nickName': '  '}),
        isNull,
      );
    });

    test('preferredDisplayName prefers nickname and falls back cleanly', () {
      final withNick = {
        'username': 'somchai.j',
        'name': 'Somchai Jaidee',
        'userProfile': {'nickname': 'Chai'},
      };
      expect(AuthService.preferredDisplayName(withNick), 'Chai');
      expect(AuthService.fullName(withNick), 'Somchai Jaidee');

      final withFirstLast = {
        'username': 'anuchit',
        'name': 'anuchit',
        'userProfile': {'firstName': 'Anuchit', 'lastName': 'Srisai'},
      };
      expect(AuthService.preferredDisplayName(withFirstLast), 'Anuchit Srisai');

      final usernameOnly = {'username': 'tech01'};
      expect(AuthService.preferredDisplayName(usernameOnly), 'tech01');
    });
  });

  test('LeaveRequestRecord.fromJson prefers nested nickname when present', () {
    final withNick = LeaveRequestRecord.fromJson({
      'id': 'lv-1',
      'employeeId': 'emp-1',
      'employeeName': 'Somchai Jaidee',
      'userProfile': {'nickname': 'Chai'},
      'leaveType': 'sick',
      'startDate': '2026-12-11',
      'endDate': '2026-12-11',
      'reason': 'Fever',
      'status': 'pending',
    });
    expect(withNick.employeeName, 'Chai');

    final withoutNick = LeaveRequestRecord.fromJson({
      'id': 'lv-2',
      'employeeId': 'emp-2',
      'employeeName': 'Suda Dee',
      'leaveType': 'annual',
      'startDate': '2026-12-12',
      'endDate': '2026-12-12',
      'reason': 'Rest',
      'status': 'approved',
    });
    expect(withoutNick.employeeName, 'Suda Dee');
  });

  testWidgets('ProfileScreen shows Full Name (Nickname) and Nickname row', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'ems.authToken': 'tok-1'});
    AuthService.debugOverrideClient(
      MockClient((req) async {
        return http.Response(
          jsonEncode({
            'user': {
              'id': 'u-1',
              'username': 'somchai',
              'name': 'Somchai Jaidee',
              'email': 'somchai@cirrus.local',
              'employeeCode': 'EMP-001',
              'userProfile': {'nickname': 'Chai'},
            },
            'roles': ['Technician'],
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
    );

    await tester.pumpWidget(const MaterialApp(home: ProfileScreen()));
    await tester.pumpAndSettle();

    expect(find.text('Somchai Jaidee (Chai)'), findsOneWidget);
    expect(find.text('NICKNAME'), findsOneWidget);
    expect(find.text('Chai'), findsOneWidget);
  });

  testWidgets('ProfileScreen omits Nickname row when nickname is absent', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'ems.authToken': 'tok-2'});
    AuthService.debugOverrideClient(
      MockClient((req) async {
        return http.Response(
          jsonEncode({
            'user': {
              'id': 'u-2',
              'username': 'suda',
              'name': 'Suda Dee',
              'email': 'suda@cirrus.local',
              'employeeCode': 'EMP-002',
            },
            'roles': ['Employee'],
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
    );

    await tester.pumpWidget(const MaterialApp(home: ProfileScreen()));
    await tester.pumpAndSettle();

    expect(find.text('Suda Dee'), findsOneWidget);
    expect(find.text('NICKNAME'), findsNothing);
  });
}
