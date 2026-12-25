import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/technician_manual_data.dart';
import '../l10n/app_strings.dart';
import '../services/file_download_service.dart';
import '../services/technician_manual_pdf_builder.dart';
import '../theme/app_theme.dart';
import '../widgets/ambient_panel.dart';

/// Illustrated in-app Technician User Manual with chapter filtering,
/// pinch-to-zoom screenshot viewer, and one-tap PDF manual export.
class TechnicianManualScreen extends StatefulWidget {
  const TechnicianManualScreen({super.key});

  @override
  State<TechnicianManualScreen> createState() => _TechnicianManualScreenState();
}

class _TechnicianManualScreenState extends State<TechnicianManualScreen> {
  String _selectedChapterId = 'all';
  bool _exportingPdf = false;

  bool get _isThai => AppStrings.isThai;

  String _pick(String th, String en) => _isThai ? th : en;

  TextStyle get _bodyStyle => TextStyle(
    fontFamily: 'IBMPlexSansThai',
    color: AppColors.neutral,
    letterSpacing: 0.0,
  );

  Future<void> _downloadPdf() async {
    if (_exportingPdf) return;
    HapticFeedback.selectionClick();
    setState(() => _exportingPdf = true);
    try {
      final bytes = await buildTechnicianManualPdf();
      final savedPath = await FileDownloadService.downloadFile(
        bytes: bytes,
        filename: 'Cirrus_EMS_Technician_Manual.pdf',
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            content: Text(
              AppStrings.t(
                'Saved PDF: $savedPath',
                'บันทึก PDF เรียบร้อยแล้ว: $savedPath',
                'PDF disimpan: $savedPath',
              ),
            ),
          ),
        );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            content: Text(
              AppStrings.t(
                'Could not export PDF: $e',
                'ไม่สามารถสร้างไฟล์ PDF ได้: $e',
                'Gagal eksport PDF: $e',
              ),
            ),
          ),
        );
    } finally {
      if (mounted) setState(() => _exportingPdf = false);
    }
  }

  void _openPhotoViewer(
    List<TechnicianManualScreenshot> shots,
    int initialIndex,
  ) {
    HapticFeedback.selectionClick();
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => _ManualPhotoViewer(
          screenshots: shots,
          initialIndex: initialIndex,
          isThai: _isThai,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final visibleChapters = _selectedChapterId == 'all'
        ? technicianManualChapters
        : technicianManualChapters
              .where((c) => c.id == _selectedChapterId)
              .toList(growable: false);

    return Scaffold(
      key: const Key('technician-manual-screen'),
      backgroundColor: AppColors.primary,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.neutral,
        elevation: 0,
        title: Text(
          AppStrings.t(
            'Technician Manual',
            'คู่มือการใช้งานช่าง',
            'Manual Juruteknik',
          ),
          style: TextStyle(
            color: AppColors.neutral,
            fontWeight: FontWeight.w800,
          ),
        ),
        actions: [
          IconButton(
            key: const Key('manual-download-pdf-button'),
            tooltip: AppStrings.t(
              'Download PDF',
              'ดาวน์โหลด PDF',
              'Muat turun PDF',
            ),
            onPressed: _exportingPdf ? null : _downloadPdf,
            icon: _exportingPdf
                ? SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.2,
                      color: AppColors.secondary,
                    ),
                  )
                : const Icon(Icons.picture_as_pdf_rounded),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
          children: [
            AmbientPanel(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: AppColors.secondary.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(
                          Icons.menu_book_rounded,
                          color: AppColors.secondary,
                          size: 24,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _pick(
                                'คู่มือการใช้งานระบบช่าง',
                                'Technician User Manual',
                              ),
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              _pick(
                                'ครบทุกขั้นตอน พร้อมภาพจริง 26 ภาพ · $technicianManualUpdatedDateTh',
                                'Step-by-step with 26 real screenshots · $technicianManualUpdatedDateEn',
                              ),
                              style: _bodyStyle.copyWith(
                                fontSize: 12,
                                color: AppColors.onNeutralMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    height: 44,
                    child: FilledButton.icon(
                      key: const Key('manual-hero-download-pdf-button'),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.secondary,
                        foregroundColor: AppColors.neutral,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(AppRadius.pill),
                        ),
                      ),
                      onPressed: _exportingPdf ? null : _downloadPdf,
                      icon: _exportingPdf
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.download_rounded, size: 19),
                      label: Text(
                        _exportingPdf
                            ? _pick('กำลังสร้างไฟล์ PDF...', 'Generating PDF...')
                            : _pick(
                                'ดาวน์โหลดคู่มือฉบับ PDF',
                                'Download Full PDF Manual',
                              ),
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 13.5,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            SizedBox(
              height: 40,
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _chapterChip(
                      id: 'all',
                      label: AppStrings.t('All', 'ทั้งหมด', 'Semua'),
                    ),
                    for (final ch in technicianManualChapters)
                      _chapterChip(
                        id: ch.id,
                        label: _pick(ch.shortLabelTh, ch.shortLabelEn),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            for (final chapter in visibleChapters) ...[
              _chapterHeader(chapter),
              const SizedBox(height: 10),
              if (chapter.id == 'ch6')
                for (final sc in technicianManualSpecialCases)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _specialCaseCard(sc),
                  )
              else
                for (final step in technicianManualSteps.where(
                  (s) => s.chapterId == chapter.id,
                ))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: _VisualManualStepCard(
                      step: step,
                      isThai: _isThai,
                      onOpenPhoto: _openPhotoViewer,
                    ),
                  ),
              const SizedBox(height: 6),
            ],
          ],
        ),
      ),
    );
  }

  Widget _chapterChip({required String id, required String label}) {
    final selected = _selectedChapterId == id;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        key: Key('manual-chapter-chip-$id'),
        selected: selected,
        showCheckmark: false,
        backgroundColor: AppColors.surface,
        selectedColor: AppColors.neutral,
        side: BorderSide(
          color: selected ? AppColors.neutral : AppColors.cardBorder,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.pill),
        ),
        label: Text(
          label,
          style: _bodyStyle.copyWith(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: selected ? AppColors.onNeutral : AppColors.neutral,
          ),
        ),
        onSelected: (_) {
          HapticFeedback.selectionClick();
          setState(() => _selectedChapterId = id);
        },
      ),
    );
  }

  Widget _chapterHeader(TechnicianManualChapter chapter) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.neutral,
        borderRadius: BorderRadius.circular(AppRadius.input),
      ),
      child: Row(
        children: [
          Container(
            width: 4,
            height: 36,
            decoration: BoxDecoration(
              color: AppColors.secondary,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _pick(chapter.titleTh, chapter.titleEn),
                  style: _bodyStyle.copyWith(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: AppColors.onNeutral,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  _pick(chapter.descriptionTh, chapter.descriptionEn),
                  style: _bodyStyle.copyWith(
                    fontSize: 12,
                    color: AppColors.onNeutralMuted,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _specialCaseCard(TechnicianManualSpecialCase sc) {
    final bullets = _isThai ? sc.bulletsTh : sc.bulletsEn;
    final badge = _isThai ? sc.badgeTh : sc.badgeEn;

    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: sc.isWarning ? AppColors.warningContainer : AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.surface),
        border: Border.all(
          color: sc.isWarning
              ? AppColors.warning.withValues(alpha: 0.55)
              : AppColors.cardBorder,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (badge != null) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
              decoration: BoxDecoration(
                color: sc.isWarning
                    ? AppColors.warning
                    : AppColors.secondary.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(AppRadius.pill),
              ),
              child: Text(
                badge,
                style: _bodyStyle.copyWith(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: sc.isWarning ? Colors.white : AppColors.neutral,
                ),
              ),
            ),
            const SizedBox(height: 8),
          ],
          Text(
            _pick(sc.titleTh, sc.titleEn),
            style: _bodyStyle.copyWith(
              fontSize: 14.5,
              fontWeight: FontWeight.w800,
              color: sc.isWarning
                  ? AppColors.onWarningContainer
                  : AppColors.neutral,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            _pick(sc.summaryTh, sc.summaryEn),
            style: _bodyStyle.copyWith(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: sc.isWarning
                  ? AppColors.onWarningContainer.withValues(alpha: 0.85)
                  : AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 8),
          for (final b in bullets)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '• ',
                    style: TextStyle(
                      color: sc.isWarning
                          ? AppColors.onWarningContainer
                          : AppColors.secondary,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  Expanded(
                    child: Text(
                      b,
                      style: _bodyStyle.copyWith(
                        fontSize: 12.8,
                        height: 1.45,
                        color: sc.isWarning
                            ? AppColors.onWarningContainer
                            : AppColors.neutral,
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
}

class _VisualManualStepCard extends StatefulWidget {
  const _VisualManualStepCard({
    required this.step,
    required this.isThai,
    required this.onOpenPhoto,
  });

  final TechnicianManualStep step;
  final bool isThai;
  final void Function(List<TechnicianManualScreenshot> shots, int index)
  onOpenPhoto;

  @override
  State<_VisualManualStepCard> createState() => _VisualManualStepCardState();
}

class _VisualManualStepCardState extends State<_VisualManualStepCard> {
  final PageController _pageController = PageController();
  int _activePage = 0;
  bool _showDetails = false;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  String _pick(String th, String en) => widget.isThai ? th : en;

  TextStyle get _bodyStyle => TextStyle(
    fontFamily: 'IBMPlexSansThai',
    color: AppColors.neutral,
    letterSpacing: 0.0,
  );

  @override
  Widget build(BuildContext context) {
    final step = widget.step;
    final shots = step.screenshots;
    final bullets = widget.isThai ? step.bulletsTh : step.bulletsEn;
    final tip = widget.isThai ? step.tipTh : step.tipEn;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.surface),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: AppColors.secondary.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
                child: Text(
                  _pick('ขั้นตอน ${step.stepNumber}', 'STEP ${step.stepNumber}'),
                  style: _bodyStyle.copyWith(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _pick(step.titleTh, step.titleEn),
                  style: _bodyStyle.copyWith(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          if (shots.isNotEmpty) ...[
            const SizedBox(height: 12),
            SizedBox(
              height: 400,
              child: PageView.builder(
                controller: _pageController,
                itemCount: shots.length,
                onPageChanged: (i) => setState(() => _activePage = i),
                itemBuilder: (_, index) {
                  final shot = shots[index];
                  return GestureDetector(
                    key: Key('manual-shot-${step.stepNumber}-$index'),
                    onTap: () => widget.onOpenPhoto(shots, index),
                    child: Container(
                      margin: const EdgeInsets.symmetric(horizontal: 2),
                      decoration: BoxDecoration(
                        color: AppColors.primary,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: AppColors.cardBorder),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          Image.asset(
                            shot.assetPath,
                            fit: BoxFit.contain,
                          ),
                          if (shots.length > 1)
                            Positioned(
                              top: 10,
                              right: 10,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 9,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.65),
                                  borderRadius: BorderRadius.circular(
                                    AppRadius.pill,
                                  ),
                                ),
                                child: Text(
                                  '${index + 1} / ${shots.length}',
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w800,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ),
                          Positioned(
                            right: 10,
                            bottom: 10,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.65),
                                borderRadius: BorderRadius.circular(
                                  AppRadius.pill,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.zoom_in_rounded,
                                    size: 15,
                                    color: Colors.white,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    _pick('แตะซูม', 'Zoom'),
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: Colors.white,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 8),
            if (shots.length > 1) ...[
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < shots.length; i++)
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      width: i == _activePage ? 18 : 7,
                      height: 7,
                      decoration: BoxDecoration(
                        color: i == _activePage
                            ? AppColors.secondary
                            : AppColors.cardBorder,
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 6),
            ],
            Center(
              child: Text(
                _pick(
                  shots[_activePage].captionTh,
                  shots[_activePage].captionEn,
                ),
                textAlign: TextAlign.center,
                style: _bodyStyle.copyWith(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.neutral,
                ),
              ),
            ),
          ],
          const SizedBox(height: 8),
          Text(
            _pick(step.subtitleTh, step.subtitleEn),
            style: _bodyStyle.copyWith(
              fontSize: 13.5,
              height: 1.4,
              color: AppColors.textSecondary,
            ),
          ),
          if (tip != null && tip.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
              decoration: BoxDecoration(
                color: step.isWarning
                    ? AppColors.warningContainer
                    : AppColors.secondary.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: step.isWarning
                      ? AppColors.warning.withValues(alpha: 0.5)
                      : AppColors.secondary.withValues(alpha: 0.4),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    step.isWarning
                        ? Icons.warning_amber_rounded
                        : Icons.lightbulb_outline_rounded,
                    size: 16,
                    color: step.isWarning
                        ? AppColors.onWarningContainer
                        : AppColors.neutral,
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      tip,
                      style: _bodyStyle.copyWith(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        height: 1.35,
                        color: step.isWarning
                            ? AppColors.onWarningContainer
                            : AppColors.neutral,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 6),
          InkWell(
            key: Key('manual-details-toggle-${step.stepNumber}'),
            borderRadius: BorderRadius.circular(10),
            onTap: () {
              HapticFeedback.selectionClick();
              setState(() => _showDetails = !_showDetails);
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    _showDetails
                        ? _pick('ซ่อนรายละเอียด', 'Hide details')
                        : _pick('ดูรายละเอียดเพิ่มเติม', 'More details'),
                    style: _bodyStyle.copyWith(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: AppColors.secondary,
                    ),
                  ),
                  const SizedBox(width: 2),
                  AnimatedRotation(
                    turns: _showDetails ? 0.5 : 0.0,
                    duration: const Duration(milliseconds: 200),
                    child: Icon(
                      Icons.keyboard_arrow_down_rounded,
                      size: 18,
                      color: AppColors.secondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: _showDetails
                ? Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (final bullet in bullets)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (!bullet.startsWith('  •'))
                                  Text(
                                    '• ',
                                    style: TextStyle(
                                      color: AppColors.secondary,
                                      fontWeight: FontWeight.w900,
                                      fontSize: 13.5,
                                    ),
                                  ),
                                Expanded(
                                  child: Text(
                                    bullet,
                                    style: _bodyStyle.copyWith(
                                      fontSize: 12.5,
                                      height: 1.45,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }
}

class _ManualPhotoViewer extends StatefulWidget {
  const _ManualPhotoViewer({
    required this.screenshots,
    required this.initialIndex,
    required this.isThai,
  });

  final List<TechnicianManualScreenshot> screenshots;
  final int initialIndex;
  final bool isThai;

  @override
  State<_ManualPhotoViewer> createState() => _ManualPhotoViewerState();
}

class _ManualPhotoViewerState extends State<_ManualPhotoViewer> {
  late final PageController _controller = PageController(
    initialPage: widget.initialIndex,
  );
  late int _currentIndex = widget.initialIndex;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final shot = widget.screenshots[_currentIndex];
    return Scaffold(
      key: const Key('manual-photo-viewer'),
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        elevation: 0,
        title: Text(
          '${_currentIndex + 1} / ${widget.screenshots.length}',
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: PageView.builder(
              controller: _controller,
              itemCount: widget.screenshots.length,
              onPageChanged: (i) => setState(() => _currentIndex = i),
              itemBuilder: (_, index) => InteractiveViewer(
                minScale: 1.0,
                maxScale: 4.0,
                child: Center(
                  child: Image.asset(
                    widget.screenshots[index].assetPath,
                    fit: BoxFit.contain,
                  ),
                ),
              ),
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 18),
              child: Text(
                widget.isThai ? shot.captionTh : shot.captionEn,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontFamily: 'IBMPlexSansThai',
                  color: Colors.white,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
