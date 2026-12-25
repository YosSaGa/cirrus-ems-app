import 'dart:io';
import 'dart:typed_data';

import 'package:cirrus_app/data/technician_manual_data.dart';
import 'package:cirrus_app/screens/technician_manual_screen.dart';
import 'package:cirrus_app/services/file_download_service.dart';
import 'package:cirrus_app/services/language_service.dart';
import 'package:cirrus_app/services/technician_manual_pdf_builder.dart';
import 'package:cirrus_app/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await LanguageService.setLanguage(AppLanguage.th);
  });

  tearDown(() {
    FileDownloadService.debugDownloadOverride = null;
  });

  Widget wrap(Widget child) =>
      MaterialApp(theme: AppTheme.light(), home: child);

  test('buildTechnicianManualPdf generates valid PDF with all 26 screenshots', () async {
    final allAssets = technicianManualSteps
        .expand((s) => s.screenshots.map((sh) => sh.assetPath))
        .toSet();
    expect(allAssets.length, 26);

    final bytes = await buildTechnicianManualPdf();
    expect(bytes.length, greaterThan(100000));
    expect(String.fromCharCodes(bytes.take(5)), '%PDF-');

    // Optional export hook when GENERATE_MANUAL_PDF=1 is set.
    if (Platform.environment['GENERATE_MANUAL_PDF'] == '1') {
      const outPath =
          r'C:\Users\yossa\OneDrive\รูปภาพ\doc\Cirrus_EMS_Technician_Manual.pdf';
      final file = File(outPath);
      await file.parent.create(recursive: true);
      await file.writeAsBytes(bytes, flush: true);
    }
  });

  testWidgets(
    'TechnicianManualScreen filters chapters, opens zoom viewer, and exports PDF',
    (tester) async {
      tester.view.physicalSize = const Size(430, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      Uint8List? exportedBytes;
      String? exportedName;
      FileDownloadService.debugDownloadOverride = (bytes, filename) async {
        exportedBytes = bytes;
        exportedName = filename;
        return '/Downloads/$filename';
      };

      await tester.pumpWidget(wrap(const TechnicianManualScreen()));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('technician-manual-screen')), findsOneWidget);
      expect(find.text('คู่มือการใช้งานระบบช่าง'), findsOneWidget);
      expect(find.text('บทที่ 1: ภาพรวมและการรับงานใหม่'), findsOneWidget);

      // Tap first screenshot to open fullscreen pinch-to-zoom viewer.
      final firstShot = find.byKey(const Key('manual-shot-1.1-0'));
      await tester.ensureVisible(firstShot);
      await tester.pumpAndSettle();
      await tester.tap(firstShot);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('manual-photo-viewer')), findsOneWidget);
      expect(find.text('1 / 2'), findsOneWidget);
      await tester.tap(find.byType(CloseButton));
      await tester.pumpAndSettle();

      // Filter to Chapter 6 (Special Cases).
      await tester.dragUntilVisible(
        find.byKey(const Key('manual-chapter-chip-all')),
        find.byType(ListView).first,
        const Offset(0, 400),
      );
      await tester.ensureVisible(find.byKey(const Key('manual-chapter-chip-ch6')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('manual-chapter-chip-ch6')));
      await tester.pumpAndSettle();
      expect(find.text('บทที่ 1: ภาพรวมและการรับงานใหม่'), findsNothing);
      expect(find.text('บทที่ 6: เคสพิเศษและข้อควรรู้หน้างาน'), findsOneWidget);

      // Trigger PDF export.
      await tester.tap(find.byKey(const Key('manual-download-pdf-button')));
      await tester.pump();
      await tester.pump(const Duration(seconds: 2));
      expect(exportedName, 'Cirrus_EMS_Technician_Manual.pdf');
      expect(exportedBytes, isNotNull);
      expect(exportedBytes!.length, greaterThan(100000));
    },
  );
}
