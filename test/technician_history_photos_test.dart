import 'package:cirrus_app/screens/technician_history_screen.dart';
import 'package:cirrus_app/services/language_service.dart';
import 'package:cirrus_app/services/technician_service.dart';
import 'package:cirrus_app/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    dotenv.loadFromString(envString: '', isOptional: true);
    SharedPreferences.setMockInitialValues({});
  });

  tearDown(() {
    TechnicianService.getHistoryOverride = null;
    TechnicianService.clearCachedDashboard();
  });

  group('TechnicianHistoryItem photoUrls parsing', () {
    test('extracts photoUrls from both string lists and object maps', () {
      final fromStrings = TechnicianHistoryItem.fromJson({
        'sessionId': 's-1',
        'technicianName': 'Tech A',
        'isMine': true,
        'jobCode': 'WO-101',
        'jobTitle': 'Pump Check',
        'sessionStatus': 'completed',
        'checkInAt': '2026-12-07T01:00:00Z',
        'photos': [
          'attendance/checkin-1.jpg',
          'technician-report/work-1.jpg',
        ],
      });
      expect(fromStrings.photoUrls, [
        'attendance/checkin-1.jpg',
        'technician-report/work-1.jpg',
      ]);
      expect(fromStrings.photoCount, 2);

      final fromMaps = TechnicianHistoryItem.fromJson({
        'sessionId': 's-2',
        'technicianName': 'Tech B',
        'isMine': true,
        'jobCode': 'WO-102',
        'jobTitle': 'Chiller Repair',
        'sessionStatus': 'completed',
        'checkInAt': '2026-12-07T02:00:00Z',
        'photos': [
          {'url': 'https://example.com/a.jpg', 'caption': 'Before'},
          {'storageKey': 'technician-report/b.jpg'},
        ],
      });
      expect(fromMaps.photoUrls, [
        'https://example.com/a.jpg',
        'technician-report/b.jpg',
      ]);
      expect(fromMaps.photoCount, 2);
    });
  });

  group('TechnicianHistoryScreen report text and photos viewer', () {
    testWidgets(
      'expands card to show report text & photo thumbnails, and opens fullscreen viewer',
      (tester) async {
        await LanguageService.setLanguage(AppLanguage.en);

        TechnicianService.getHistoryOverride = () async =>
            const TechnicianHistoryResponse(
              isAdmin: false,
              items: [
                TechnicianHistoryItem(
                  sessionId: 'sess-99',
                  technicianName: 'Tech One',
                  isMine: true,
                  jobCode: 'WO-0099',
                  jobTitle: 'Freezer Compressor Overhaul',
                  sessionStatus: 'completed',
                  checkInAt: '2026-12-07T01:30:00Z',
                  checkOutAt: '2026-12-07T04:30:00Z',
                  durationMinutes: 180,
                  jobStatusAtCheckout: 'completed',
                  hasGps: true,
                  reportId: 'rep-99',
                  reportNumber: 'RPT-0099',
                  workType: 'repair',
                  workDescription: 'Replaced condenser valve and tested pressure.',
                  findings: 'Minor refrigerant leak at joint.',
                  recommendations: 'Recheck gauge after 24 hours.',
                  photoCount: 2,
                  photoUrls: [
                    'attendance/u1/checkin-99.jpg',
                    'technician-report/work-99.jpg',
                  ],
                  checkInSelfieStorageKey: 'attendance/u1/checkin-99.jpg',
                  reportStatus: 'submitted',
                ),
              ],
            );

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light(),
            home: const TechnicianHistoryScreen(),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('2 photos'), findsOneWidget);
        expect(
          find.byKey(const Key('history-report-photos-sess-99')),
          findsNothing,
        );

        await tester.tap(find.byKey(const Key('history-card-sess-99')));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('history-detail-screen')),
          findsOneWidget,
        );
        expect(
          find.text('Replaced condenser valve and tested pressure.'),
          findsOneWidget,
        );
        expect(find.text('Minor refrigerant leak at joint.'), findsOneWidget);
        expect(find.text('Recheck gauge after 24 hours.'), findsOneWidget);
        expect(
          find.byKey(const Key('history-report-photos-sess-99')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('history-photo-thumb-sess-99-0')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('history-photo-thumb-sess-99-1')),
          findsOneWidget,
        );
        expect(find.text('Check-in'), findsOneWidget);

        await tester.ensureVisible(
          find.byKey(const Key('history-photo-thumb-sess-99-0')),
        );
        await tester.tap(
          find.byKey(const Key('history-photo-thumb-sess-99-0')),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('history-photo-viewer')),
          findsOneWidget,
        );
        expect(find.text('1 / 2'), findsOneWidget);

        await tester.tap(
          find.byKey(const Key('history-photo-viewer-close')),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('history-photo-viewer')),
          findsNothing,
        );
      },
    );
  });
}
