import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/app_strings.dart';
import '../services/technician_service.dart';
import '../theme/app_theme.dart';
import 'technician_history_screen.dart';

/// Dedicated list screen for all technician work reports currently returned
/// for revision (`needs_revision`), so technicians with multiple returned
/// reports can review feedback and edit/resubmit each one without checking in
/// again.
class TechnicianReturnedReportsScreen extends StatefulWidget {
  const TechnicianReturnedReportsScreen({
    super.key,
    required this.initialReports,
    this.onOpenReport,
  });

  final List<Map<String, dynamic>> initialReports;

  /// Optional override used by tests; defaults to opening
  /// [TechnicianHistoryScreen] directly in revision mode.
  final Future<bool?> Function(Map<String, dynamic> report)? onOpenReport;

  @override
  State<TechnicianReturnedReportsScreen> createState() =>
      _TechnicianReturnedReportsScreenState();
}

class _TechnicianReturnedReportsScreenState
    extends State<TechnicianReturnedReportsScreen> {
  late List<Map<String, dynamic>> _reports;
  bool _refreshing = false;
  bool _anySubmitted = false;

  @override
  void initState() {
    super.initState();
    _reports = List<Map<String, dynamic>>.from(widget.initialReports);
  }

  Future<void> _refresh({bool silent = false}) async {
    if (_refreshing) return;
    if (!silent) setState(() => _refreshing = true);
    try {
      final fresh = await TechnicianService.getReturnedReports();
      if (!mounted) return;
      setState(() => _reports = fresh);
    } catch (_) {
      // Keep current list on transient network error.
    } finally {
      if (mounted && !silent) setState(() => _refreshing = false);
    }
  }

  Future<void> _openReport(Map<String, dynamic> report) async {
    HapticFeedback.selectionClick();
    final id = report['id']?.toString();
    if (id == null || id.isEmpty) return;

    final bool? submitted;
    if (widget.onOpenReport != null) {
      submitted = await widget.onOpenReport!(report);
    } else {
      submitted = await Navigator.of(context).push<bool>(
        MaterialPageRoute<bool>(
          builder: (_) => TechnicianHistoryScreen(revisionReportId: id),
        ),
      );
    }
    if (!mounted) return;
    if (submitted == true) {
      setState(() {
        _anySubmitted = true;
        _reports = _reports
            .where((entry) => entry['id']?.toString() != id)
            .toList(growable: false);
      });
      unawaited(_refresh(silent: true));
    } else {
      unawaited(_refresh(silent: true));
    }
  }

  static String _feedbackText(Map<String, dynamic> report) {
    for (final key in const [
      'reviewNote',
      'reviewNotes',
      'revisionNote',
      'rejectionReason',
      'rejectionNote',
      'feedback',
      'reviewComment',
      'comment',
      'reviewerComment',
    ]) {
      final value = report[key]?.toString().trim();
      if (value != null && value.isNotEmpty) return value;
    }
    final description =
        (report['workDescription'] ?? report['description'])?.toString() ?? '';
    final marker = TechnicianService.revisionFeedbackMarker;
    final idx = description.lastIndexOf(marker);
    if (idx >= 0) {
      final feedback = description.substring(idx + marker.length).trim();
      if (feedback.isNotEmpty) return feedback;
    }
    return AppStrings.t(
      'Please review the report details and resubmit.',
      'กรุณาตรวจสอบรายละเอียดรายงานและส่งแก้ไขใหม่',
      'Sila semak butiran laporan dan hantar semula.',
    );
  }

  static String _subtitleText(Map<String, dynamic> report) {
    final title =
        (report['displayJobTitle'] ?? report['jobTitle'])?.toString().trim() ??
        '';
    final vessel =
        (report['vesselName'] ?? report['vessel_name'])?.toString().trim() ??
        '';
    if (vessel.isNotEmpty && title.isNotEmpty) return '$vessel · $title';
    if (vessel.isNotEmpty) return vessel;
    return title;
  }

  void _popWithResult() {
    Navigator.of(context).pop(_anySubmitted);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        _popWithResult();
      },
      child: Scaffold(
        backgroundColor: AppColors.primary,
        appBar: AppBar(
          backgroundColor: AppColors.primary,
          surfaceTintColor: Colors.transparent,
          foregroundColor: AppColors.neutral,
          leading: IconButton(
            tooltip: AppStrings.t('Back', 'ย้อนกลับ', 'Kembali'),
            onPressed: _popWithResult,
            icon: const Icon(Icons.arrow_back_rounded),
          ),
          title: Row(
            children: [
              Flexible(
                child: Text(
                  AppStrings.t(
                    'Returned Reports',
                    'รายงานที่ถูกตีกลับ',
                    'Laporan Dipulangkan',
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (_reports.isNotEmpty) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.warning,
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                  ),
                  child: Text(
                    '${_reports.length}',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ],
          ),
          actions: [
            IconButton(
              tooltip: AppStrings.t('Refresh', 'รีเฟรช', 'Muat Semula'),
              onPressed: _refreshing ? null : () => _refresh(),
              icon: _refreshing
                  ? SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppColors.neutral,
                      ),
                    )
                  : const Icon(Icons.refresh_rounded),
            ),
          ],
        ),
        body: RefreshIndicator(
          color: AppColors.secondary,
          onRefresh: () => _refresh(),
          child: _reports.isEmpty
              ? ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(24),
                  children: [
                    const SizedBox(height: 48),
                    Container(
                      key: const Key('returned-reports-empty-state'),
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(AppRadius.surface),
                        border: Border.all(color: AppColors.cardBorder),
                      ),
                      child: Column(
                        children: [
                          Container(
                            width: 56,
                            height: 56,
                            decoration: BoxDecoration(
                              color: AppColors.success.withValues(alpha: 0.14),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              Icons.task_alt_rounded,
                              size: 30,
                              color: AppColors.success,
                            ),
                          ),
                          const SizedBox(height: 14),
                          Text(
                            AppStrings.t(
                              'All returned reports resubmitted',
                              'ส่งรายงานที่ถูกตีกลับครบแล้ว',
                              'Semua laporan dipulangkan telah dihantar semula',
                            ),
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: AppColors.neutral,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            AppStrings.t(
                              'You have no more reports waiting for revision.',
                              'ไม่มีรายงานที่รอแก้ไขค้างอยู่แล้ว',
                              'Tiada lagi laporan menunggu pembetulan.',
                            ),
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 13,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 18),
                          FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.neutral,
                              foregroundColor: AppColors.onNeutral,
                              minimumSize: const Size(160, 44),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(
                                  AppRadius.pill,
                                ),
                              ),
                            ),
                            onPressed: _popWithResult,
                            child: Text(
                              AppStrings.t('Back', 'ย้อนกลับ', 'Kembali'),
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                )
              : ListView.separated(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
                  itemCount: _reports.length + 1,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    if (index == 0) {
                      return Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 11,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.warningContainer,
                          borderRadius: BorderRadius.circular(AppRadius.input),
                          border: Border.all(
                            color: AppColors.warning.withValues(alpha: 0.55),
                          ),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              Icons.info_outline_rounded,
                              size: 18,
                              color: AppColors.onWarningContainer,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                AppStrings.t(
                                  'No need to check in again — tap any returned report below to edit and resubmit.',
                                  'ไม่ต้องกด Check-in ใหม่ — แตะรายงานที่ต้องการด้านล่างเพื่อแก้ไขและส่งใหม่ได้เลย',
                                  'Tidak perlu daftar masuk semula — ketik mana-mana laporan di bawah untuk edit dan hantar semula.',
                                ),
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.onWarningContainer,
                                  height: 1.35,
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    }
                    final report = _reports[index - 1];
                    final id = report['id']?.toString() ?? '$index';
                    final jobCode = (report['displayJobCode'] ??
                            report['jobCode'] ??
                            AppStrings.t(
                              'Work report',
                              'รายงานการทำงาน',
                              'Laporan kerja',
                            ))
                        .toString();
                    final subtitle = _subtitleText(report);
                    final feedback = _feedbackText(report);

                    return Material(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(AppRadius.surface),
                      child: InkWell(
                        key: Key('returned-report-item-$id'),
                        borderRadius: BorderRadius.circular(AppRadius.surface),
                        onTap: () => _openReport(report),
                        child: Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(
                              AppRadius.surface,
                            ),
                            border: Border.all(
                              color: AppColors.warning.withValues(alpha: 0.5),
                              width: 1.2,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      jobCode,
                                      style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w800,
                                        color: AppColors.neutral,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.warning,
                                      borderRadius: BorderRadius.circular(
                                        AppRadius.pill,
                                      ),
                                    ),
                                    child: Text(
                                      AppStrings.t(
                                        'NEEDS REVISION',
                                        'รอแก้ไข',
                                        'PERLU PEMBETULAN',
                                      ),
                                      style: const TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w800,
                                        color: Colors.white,
                                        letterSpacing: 0.3,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              if (subtitle.isNotEmpty) ...[
                                const SizedBox(height: 4),
                                Text(
                                  subtitle,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                              const SizedBox(height: 10),
                              Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: AppColors.warningContainer.withValues(
                                    alpha: 0.55,
                                  ),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: AppColors.warning.withValues(
                                      alpha: 0.3,
                                    ),
                                  ),
                                ),
                                child: Text(
                                  feedback,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: AppColors.onWarningContainer,
                                    height: 1.35,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 12),
                              FilledButton.icon(
                                style: FilledButton.styleFrom(
                                  backgroundColor: AppColors.neutral,
                                  foregroundColor: AppColors.onNeutral,
                                  minimumSize: const Size(double.infinity, 44),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(
                                      AppRadius.pill,
                                    ),
                                  ),
                                ),
                                onPressed: () => _openReport(report),
                                icon: const Icon(
                                  Icons.edit_note_rounded,
                                  size: 20,
                                ),
                                label: Text(
                                  AppStrings.t(
                                    'Edit & Resubmit',
                                    'แก้ไขและส่งใหม่',
                                    'Edit & Hantar Semula',
                                  ),
                                  style: const TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
        ),
      ),
    );
  }
}
