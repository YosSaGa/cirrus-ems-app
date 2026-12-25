import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../data/technician_manual_data.dart';

const _navy = PdfColor.fromInt(0xFF102D40);
const _navyLight = PdfColor.fromInt(0xFF174558);
const _teal = PdfColor.fromInt(0xFF32D5C0);
const _tealSoft = PdfColor.fromInt(0xFFE6FAF7);
const _canvas = PdfColor.fromInt(0xFFF3F6F7);
const _border = PdfColor.fromInt(0xFFDFE8EC);
const _textMuted = PdfColor.fromInt(0xFF536575);
const _warnBg = PdfColor.fromInt(0xFFFFF4E0);
const _warnBorder = PdfColor.fromInt(0xFFE09F3E);
const _warnText = PdfColor.fromInt(0xFF7A4B00);

/// Builds the complete illustrated Cirrus EMS Technician User Manual PDF
/// using the bundled Sarabun Thai fonts and all 26 real app screenshots.
Future<Uint8List> buildTechnicianManualPdf() async {
  final regular = pw.Font.ttf(
    await rootBundle.load('assets/fonts/Sarabun-Regular.ttf'),
  );
  final bold = pw.Font.ttf(
    await rootBundle.load('assets/fonts/Sarabun-Bold.ttf'),
  );
  final logoData = await rootBundle.load('lib/assets/cirrus_group_logo.png');
  final logoImage = pw.MemoryImage(logoData.buffer.asUint8List());

  // Preload all unique screenshot assets into memory once.
  final imageCache = <String, pw.MemoryImage>{};
  for (final step in technicianManualSteps) {
    for (final shot in step.screenshots) {
      if (!imageCache.containsKey(shot.assetPath)) {
        final data = await rootBundle.load(shot.assetPath);
        imageCache[shot.assetPath] = pw.MemoryImage(data.buffer.asUint8List());
      }
    }
  }

  final doc = pw.Document(
    title: 'Cirrus EMS — คู่มือการใช้งานระบบช่าง',
    author: 'Cirrus Marine Group',
    subject: 'Technician User Manual',
  );

  final baseTheme = pw.ThemeData.withFont(base: regular, bold: bold);

  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.fromLTRB(28, 28, 28, 34),
      maxPages: 40,
      theme: baseTheme,
      footer: (context) => _buildFooter(context, regular, bold),
      build: (context) {
        final widgets = <pw.Widget>[
          _buildCoverHeader(logoImage, regular, bold),
          pw.SizedBox(height: 16),
          _buildTableOfContents(regular, bold),
          pw.SizedBox(height: 18),
          _buildQuickSummaryStrip(regular, bold),
        ];

        for (final chapter in technicianManualChapters) {
          widgets.add(pw.NewPage());
          widgets.add(_buildChapterHeader(chapter, regular, bold));
          widgets.add(pw.SizedBox(height: 12));

          if (chapter.id == 'ch6') {
            for (final sc in technicianManualSpecialCases) {
              widgets.add(_buildSpecialCaseCard(sc, regular, bold));
              widgets.add(pw.SizedBox(height: 10));
            }
          } else {
            final steps = technicianManualSteps
                .where((s) => s.chapterId == chapter.id)
                .toList(growable: false);
            for (var i = 0; i < steps.length; i++) {
              if (i > 0) {
                widgets.add(pw.NewPage());
              }
              widgets.add(_buildStepCard(steps[i], imageCache, regular, bold));
            }
          }
        }

        return widgets;
      },
    ),
  );

  return doc.save();
}

pw.Widget _buildCoverHeader(
  pw.MemoryImage logo,
  pw.Font regular,
  pw.Font bold,
) {
  return pw.Container(
    padding: const pw.EdgeInsets.all(24),
    decoration: pw.BoxDecoration(
      color: _navy,
      borderRadius: pw.BorderRadius.circular(14),
    ),
    child: pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          crossAxisAlignment: pw.CrossAxisAlignment.center,
          children: [
            pw.Container(
              padding: const pw.EdgeInsets.symmetric(
                horizontal: 10,
                vertical: 6,
              ),
              decoration: pw.BoxDecoration(
                color: PdfColors.white,
                borderRadius: pw.BorderRadius.circular(8),
              ),
              child: pw.Image(logo, height: 28),
            ),
            pw.Container(
              padding: const pw.EdgeInsets.symmetric(
                horizontal: 10,
                vertical: 4,
              ),
              decoration: pw.BoxDecoration(
                color: _teal,
                borderRadius: pw.BorderRadius.circular(6),
              ),
              child: pw.Text(
                'TECHNICIAN GUIDE · $technicianManualVersion',
                style: pw.TextStyle(
                  font: bold,
                  fontSize: 9,
                  color: _navy,
                ),
              ),
            ),
          ],
        ),
        pw.SizedBox(height: 20),
        pw.Text(
          'คู่มือการใช้งานระบบช่าง',
          style: pw.TextStyle(
            font: bold,
            fontSize: 26,
            color: PdfColors.white,
          ),
        ),
        pw.SizedBox(height: 4),
        pw.Text(
          'Cirrus EMS Mobile Application — Field Technician User Manual',
          style: pw.TextStyle(
            font: bold,
            fontSize: 12,
            color: _teal,
          ),
        ),
        pw.SizedBox(height: 10),
        pw.Text(
          'เอกสารแนะนำการใช้งานแอปพลิเคชัน Cirrus EMS สำหรับทีมช่างแบบละเอียดทุกขั้นตอน '
          'ตั้งแต่การรับแจ้งเตือนงานใหม่ การเริ่มงานและถ่ายรูปยืนยันตัวตน การจบงาน (End Job) '
          'การเขียนและส่งรายงาน (Work Report) ตลอดจนการดูประวัติงานและจัดการเคสพิเศษหน้างาน',
          style: pw.TextStyle(
            font: regular,
            fontSize: 10.5,
            color: PdfColors.grey200,
            lineSpacing: 3,
          ),
        ),
        pw.SizedBox(height: 14),
        pw.Container(height: 2, width: 64, color: _teal),
        pw.SizedBox(height: 10),
        pw.Text(
          'อัปเดตล่าสุด: $technicianManualUpdatedDateTh  ·  ภาพประกอบจริงจากแอป 26 ภาพ',
          style: pw.TextStyle(
            font: regular,
            fontSize: 9.5,
            color: PdfColors.grey300,
          ),
        ),
      ],
    ),
  );
}

pw.Widget _buildTableOfContents(pw.Font regular, pw.Font bold) {
  return pw.Container(
    padding: const pw.EdgeInsets.all(16),
    decoration: pw.BoxDecoration(
      color: _canvas,
      borderRadius: pw.BorderRadius.circular(10),
      border: pw.Border.all(color: _border),
    ),
    child: pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(
          'สารบัญ (Table of Contents)',
          style: pw.TextStyle(font: bold, fontSize: 13, color: _navy),
        ),
        pw.SizedBox(height: 8),
        for (final ch in technicianManualChapters)
          pw.Padding(
            padding: const pw.EdgeInsets.symmetric(vertical: 4),
            child: pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Container(
                  width: 22,
                  height: 22,
                  alignment: pw.Alignment.center,
                  decoration: pw.BoxDecoration(
                    color: _navy,
                    borderRadius: pw.BorderRadius.circular(6),
                  ),
                  child: pw.Text(
                    ch.number,
                    style: pw.TextStyle(
                      font: bold,
                      fontSize: 10,
                      color: PdfColors.white,
                    ),
                  ),
                ),
                pw.SizedBox(width: 10),
                pw.Expanded(
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        ch.titleTh,
                        style: pw.TextStyle(
                          font: bold,
                          fontSize: 10.5,
                          color: _navy,
                        ),
                      ),
                      pw.Text(
                        ch.descriptionTh,
                        style: pw.TextStyle(
                          font: regular,
                          fontSize: 8.8,
                          color: _textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    ),
  );
}

pw.Widget _buildQuickSummaryStrip(pw.Font regular, pw.Font bold) {
  final steps = const [
    ('1', 'รับงาน', 'ดูใน JOB CODE'),
    ('2', 'เริ่มงาน', 'ถ่ายเซลฟี่ + GPS'),
    ('3', 'จบงาน', 'เลือกสถานะ + รูป'),
    ('4', 'ส่งรายงาน', 'ก่อน 07:00 น.'),
    ('5', 'ประวัติ', 'ดู/ซูมรูปย้อนหลัง'),
  ];
  return pw.Container(
    padding: const pw.EdgeInsets.all(14),
    decoration: pw.BoxDecoration(
      color: _tealSoft,
      borderRadius: pw.BorderRadius.circular(10),
      border: pw.Border.all(color: _teal),
    ),
    child: pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(
          'สรุปขั้นตอนหลักใน 1 นาที (Quick Workflow)',
          style: pw.TextStyle(font: bold, fontSize: 11, color: _navy),
        ),
        pw.SizedBox(height: 8),
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            for (final s in steps)
              pw.Expanded(
                child: pw.Container(
                  margin: const pw.EdgeInsets.symmetric(horizontal: 3),
                  padding: const pw.EdgeInsets.symmetric(
                    vertical: 8,
                    horizontal: 4,
                  ),
                  decoration: pw.BoxDecoration(
                    color: PdfColors.white,
                    borderRadius: pw.BorderRadius.circular(8),
                    border: pw.Border.all(color: _border),
                  ),
                  child: pw.Column(
                    children: [
                      pw.Container(
                        width: 18,
                        height: 18,
                        alignment: pw.Alignment.center,
                        decoration: pw.BoxDecoration(
                          color: _teal,
                          borderRadius: pw.BorderRadius.circular(6),
                        ),
                        child: pw.Text(
                          s.$1,
                          style: pw.TextStyle(
                            font: bold,
                            fontSize: 9,
                            color: _navy,
                          ),
                        ),
                      ),
                      pw.SizedBox(height: 4),
                      pw.Text(
                        s.$2,
                        style: pw.TextStyle(
                          font: bold,
                          fontSize: 9,
                          color: _navy,
                        ),
                      ),
                      pw.Text(
                        s.$3,
                        textAlign: pw.TextAlign.center,
                        style: pw.TextStyle(
                          font: regular,
                          fontSize: 7.5,
                          color: _textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ],
    ),
  );
}

pw.Widget _buildChapterHeader(
  TechnicianManualChapter chapter,
  pw.Font regular,
  pw.Font bold,
) {
  return pw.Container(
    padding: const pw.EdgeInsets.symmetric(horizontal: 14, vertical: 10),
    decoration: pw.BoxDecoration(
      color: _navy,
      borderRadius: pw.BorderRadius.circular(8),
    ),
    child: pw.Row(
      children: [
        pw.Container(
          width: 4,
          height: 30,
          decoration: pw.BoxDecoration(
            color: _teal,
            borderRadius: pw.BorderRadius.circular(2),
          ),
        ),
        pw.SizedBox(width: 10),
        pw.Expanded(
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                chapter.titleTh,
                style: pw.TextStyle(
                  font: bold,
                  fontSize: 13.5,
                  color: PdfColors.white,
                ),
              ),
              pw.Text(
                chapter.descriptionTh,
                style: pw.TextStyle(
                  font: regular,
                  fontSize: 8.8,
                  color: PdfColors.grey200,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

pw.Widget _buildStepCard(
  TechnicianManualStep step,
  Map<String, pw.MemoryImage> imageCache,
  pw.Font regular,
  pw.Font bold,
) {
  return pw.Container(
    padding: const pw.EdgeInsets.all(12),
    decoration: pw.BoxDecoration(
      color: PdfColors.white,
      borderRadius: pw.BorderRadius.circular(10),
      border: pw.Border.all(color: _border, width: 0.9),
    ),
    child: pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.center,
          children: [
            pw.Container(
              padding: const pw.EdgeInsets.symmetric(
                horizontal: 8,
                vertical: 3,
              ),
              decoration: pw.BoxDecoration(
                color: _navyLight,
                borderRadius: pw.BorderRadius.circular(5),
              ),
              child: pw.Text(
                'ขั้นตอน ${step.stepNumber}',
                style: pw.TextStyle(
                  font: bold,
                  fontSize: 8.5,
                  color: PdfColors.white,
                ),
              ),
            ),
            pw.SizedBox(width: 8),
            pw.Expanded(
              child: pw.Text(
                step.titleTh,
                style: pw.TextStyle(font: bold, fontSize: 11.5, color: _navy),
              ),
            ),
          ],
        ),
        pw.SizedBox(height: 6),
        for (final bullet in step.bulletsTh)
          pw.Padding(
            padding: const pw.EdgeInsets.only(bottom: 2.5, left: 4),
            child: pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  bullet.startsWith('  •') ? '' : '• ',
                  style: pw.TextStyle(
                    font: bold,
                    fontSize: 9,
                    color: _teal,
                  ),
                ),
                pw.Expanded(
                  child: pw.Text(
                    bullet,
                    style: pw.TextStyle(
                      font: regular,
                      fontSize: 9.2,
                      color: PdfColors.grey900,
                      lineSpacing: 1.8,
                    ),
                  ),
                ),
              ],
            ),
          ),
        if (step.tipTh != null) ...[
          pw.SizedBox(height: 5),
          pw.Container(
            width: double.infinity,
            padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: pw.BoxDecoration(
              color: step.isWarning ? _warnBg : _tealSoft,
              borderRadius: pw.BorderRadius.circular(6),
              border: pw.Border.all(
                color: step.isWarning ? _warnBorder : _teal,
                width: 0.7,
              ),
            ),
            child: pw.Text(
              '${step.isWarning ? 'ข้อควรระวัง: ' : 'หมายเหตุ: '}${step.tipTh!}',
              style: pw.TextStyle(
                font: bold,
                fontSize: 8.6,
                color: step.isWarning ? _warnText : _navy,
              ),
            ),
          ),
        ],
        if (step.screenshots.isNotEmpty) ...[
          pw.SizedBox(height: 8),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.center,
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              for (final shot in step.screenshots)
                pw.Expanded(
                  child: pw.Padding(
                    padding: const pw.EdgeInsets.symmetric(horizontal: 4),
                    child: pw.Column(
                      children: [
                        pw.Container(
                          padding: const pw.EdgeInsets.all(2),
                          decoration: pw.BoxDecoration(
                            color: _canvas,
                            borderRadius: pw.BorderRadius.circular(6),
                            border: pw.Border.all(color: _border, width: 0.7),
                          ),
                          child: pw.Image(
                            imageCache[shot.assetPath]!,
                            height: step.screenshots.length >= 3 ? 280 : 340,
                            fit: pw.BoxFit.contain,
                          ),
                        ),
                        pw.SizedBox(height: 3),
                        pw.Text(
                          shot.captionTh,
                          textAlign: pw.TextAlign.center,
                          style: pw.TextStyle(
                            font: regular,
                            fontSize: 7.5,
                            color: _textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ],
      ],
    ),
  );
}

pw.Widget _buildSpecialCaseCard(
  TechnicianManualSpecialCase sc,
  pw.Font regular,
  pw.Font bold,
) {
  return pw.Container(
    padding: const pw.EdgeInsets.all(12),
    decoration: pw.BoxDecoration(
      color: sc.isWarning ? _warnBg : PdfColors.white,
      borderRadius: pw.BorderRadius.circular(8),
      border: pw.Border.all(
        color: sc.isWarning ? _warnBorder : _border,
        width: 0.9,
      ),
    ),
    child: pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Row(
          children: [
            if (sc.badgeTh != null) ...[
              pw.Container(
                padding: const pw.EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 2.5,
                ),
                decoration: pw.BoxDecoration(
                  color: sc.isWarning ? _warnBorder : _teal,
                  borderRadius: pw.BorderRadius.circular(5),
                ),
                child: pw.Text(
                  sc.badgeTh!,
                  style: pw.TextStyle(
                    font: bold,
                    fontSize: 7.8,
                    color: sc.isWarning ? PdfColors.white : _navy,
                  ),
                ),
              ),
              pw.SizedBox(width: 8),
            ],
            pw.Expanded(
              child: pw.Text(
                sc.titleTh,
                style: pw.TextStyle(
                  font: bold,
                  fontSize: 10.8,
                  color: sc.isWarning ? _warnText : _navy,
                ),
              ),
            ),
          ],
        ),
        pw.SizedBox(height: 3),
        pw.Text(
          sc.summaryTh,
          style: pw.TextStyle(
            font: bold,
            fontSize: 9.2,
            color: sc.isWarning ? _warnText : _navyLight,
          ),
        ),
        pw.SizedBox(height: 5),
        for (final bullet in sc.bulletsTh)
          pw.Padding(
            padding: const pw.EdgeInsets.only(bottom: 2, left: 4),
            child: pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  '• ',
                  style: pw.TextStyle(
                    font: bold,
                    fontSize: 9,
                    color: sc.isWarning ? _warnBorder : _teal,
                  ),
                ),
                pw.Expanded(
                  child: pw.Text(
                    bullet,
                    style: pw.TextStyle(
                      font: regular,
                      fontSize: 9,
                      color: PdfColors.grey900,
                      lineSpacing: 1.7,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    ),
  );
}

pw.Widget _buildFooter(pw.Context context, pw.Font regular, pw.Font bold) {
  return pw.Container(
    padding: const pw.EdgeInsets.only(top: 6),
    decoration: const pw.BoxDecoration(
      border: pw.Border(top: pw.BorderSide(color: _border, width: 0.6)),
    ),
    child: pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: [
        pw.Text(
          'Cirrus EMS · คู่มือการใช้งานระบบช่าง ($technicianManualVersion)',
          style: pw.TextStyle(font: regular, fontSize: 8, color: _textMuted),
        ),
        pw.Text(
          'หน้า ${context.pageNumber} / ${context.pagesCount}',
          style: pw.TextStyle(font: bold, fontSize: 8, color: _navy),
        ),
      ],
    ),
  );
}
