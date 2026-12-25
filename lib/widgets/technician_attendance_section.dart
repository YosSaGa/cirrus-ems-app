import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/app_strings.dart';
import '../screens/technician_jobs_screen.dart';
import '../services/daily_break_quota_store.dart';
import '../services/technician_service.dart';
import '../theme/app_theme.dart';
import 'status_banner.dart';
import 'status_chip.dart';
import 'time_action_button.dart';

/// Subtle Technician Role badge displayed inside the Attendance hero header
/// so technicians immediately know they are in Field Job Attendance mode.
class TechnicianRoleBadge extends StatelessWidget {
  const TechnicianRoleBadge({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('technician-role-badge'),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.secondary.withValues(alpha: 0.20),
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(
          color: AppColors.secondary.withValues(alpha: 0.55),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.build_rounded,
            size: 12,
            color: AppColors.secondary,
          ),
          const SizedBox(width: 5),
          Text(
            AppStrings.t('TECHNICIAN', 'โหมดช่าง', 'JURUTEKNIK'),
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: AppColors.secondary,
              letterSpacing: 0.4,
            ),
          ),
        ],
      ),
    );
  }
}

/// Job Code selector + Check-In / Check-Out action zone for accounts with the
/// `Technician` role. Strictly displays only jobs assigned to the current user.
class TechnicianJobActionZone extends StatelessWidget {
  const TechnicianJobActionZone({
    super.key,
    required this.data,
    required this.selectedJob,
    required this.actionInProgress,
    required this.stageLabel,
    required this.errorMessage,
    required this.onSelectJob,
    required this.onClearJob,
    required this.onCheckIn,
    required this.onCheckOut,
    this.onCheckOutSession,
    this.onCheckOutAllSessions,
    this.onStartAdditionalJob,
    required this.onBreak,
    required this.onResumeFromBreak,
    required this.onEndFromBreak,
    required this.onWriteReport,
    this.onRetry,
    this.alreadyClockedIn = false,
    this.openAttendanceWindowLabel,
    this.openAttendanceWindowKind,
    this.openAttendanceWindowIcon,
    this.openAttendanceWindowCode,
    this.dueAttendanceWindowCode,
    this.midDayAttendanceDismissed = false,
    this.onDismissMidDayAttendance,
    this.onRestoreMidDayAttendance,
    this.onScanAttendance,
    this.onOpenAttendanceTab,
    this.dailyBreakQuota,
    this.returnedReports = const [],
    this.onOpenReturnedReport,
    this.onViewAllReturnedReports,
  });

  final TechnicianDashboardData? data;
  final TechnicianJob? selectedJob;
  final bool actionInProgress;
  final String? stageLabel;
  final String? errorMessage;
  final ValueChanged<TechnicianJob> onSelectJob;
  final VoidCallback onClearJob;
  final VoidCallback onCheckIn;
  final VoidCallback onCheckOut;
  final ValueChanged<TechnicianWorkSession>? onCheckOutSession;
  final VoidCallback? onCheckOutAllSessions;
  final ValueChanged<TechnicianJob>? onStartAdditionalJob;
  final VoidCallback onBreak;
  final ValueChanged<TechnicianWorkSession> onResumeFromBreak;
  final ValueChanged<TechnicianWorkSession> onEndFromBreak;
  final ValueChanged<TechnicianWorkSession> onWriteReport;
  final VoidCallback? onRetry;
  final bool alreadyClockedIn;
  final String? openAttendanceWindowLabel;
  final String? openAttendanceWindowKind;
  final IconData? openAttendanceWindowIcon;
  final String? openAttendanceWindowCode;
  final String? dueAttendanceWindowCode;
  final bool midDayAttendanceDismissed;
  final VoidCallback? onDismissMidDayAttendance;
  final VoidCallback? onRestoreMidDayAttendance;
  final VoidCallback? onScanAttendance;
  final VoidCallback? onOpenAttendanceTab;
  final DailyBreakQuotaState? dailyBreakQuota;
  final List<Map<String, dynamic>> returnedReports;
  final ValueChanged<Map<String, dynamic>>? onOpenReturnedReport;
  final VoidCallback? onViewAllReturnedReports;

  @override
  Widget build(BuildContext context) {
    final activeSessions =
        data?.allActiveSessions ?? const <TechnicianWorkSession>[];
    final active = activeSessions.isNotEmpty ? activeSessions.first : null;
    final breakSession = data?.breakSession;
    final pendingReports =
        data?.allPendingReportSessions ?? const <TechnicianWorkSession>[];
    final pendingReport =
        pendingReports.isNotEmpty ? pendingReports.first : null;
    final activeJobIds = data?.activeJobIds ?? const <String>{};
    final jobs = data?.jobs ?? const <TechnicianJob>[];
    final otherSelectableJobs = jobs
        .where(
          (j) => j.isSelectableForCheckIn && !activeJobIds.contains(j.id),
        )
        .toList(growable: false);
    final isLoadError =
        data == null && errorMessage != null && errorMessage!.isNotEmpty;

    final String buttonLabel;
    final IconData buttonIcon;
    final String? windowLabel;
    final String? helperText;
    final bool canTap;
    final VoidCallback? onPressed;

    if (pendingReport != null && active == null) {
      buttonLabel = AppStrings.t('Check In', 'เช็คอิน', 'Daftar Masuk');
      buttonIcon = Icons.schedule_rounded;
      windowLabel = null;
      helperText = AppStrings.t(
        'Submit work report for ${pendingReport.jobCode} first',
        'กรุณาส่งรายงานงาน ${pendingReport.jobCode} ก่อนเริ่มงานอื่น',
        'Hantar laporan kerja ${pendingReport.jobCode} dahulu',
      );
      canTap = false;
      onPressed = null;
    } else if (breakSession != null && active == null) {
      buttonLabel = AppStrings.t('Resume Work', 'กลับเข้าทำงาน', 'Sambung Kerja');
      buttonIcon = Icons.play_arrow_rounded;
      windowLabel = AppStrings.t(
        'Resume · ${breakSession.jobCode}',
        'กลับเข้างาน · ${breakSession.jobCode}',
        'Sambung · ${breakSession.jobCode}',
      );
      helperText = AppStrings.t(
        'Tap to resume this work session',
        'แตะเพื่อกลับเข้าทำงานต่อ',
        'Ketik untuk sambung sesi kerja ini',
      );
      canTap = !actionInProgress;
      onPressed = canTap ? () => onResumeFromBreak(breakSession) : null;
    } else if (active != null) {
      buttonLabel = AppStrings.t('End Job', 'จบงาน', 'Tamat Kerja');
      buttonIcon = Icons.logout_rounded;
      windowLabel = AppStrings.t(
        'End Job · ${active.jobCode}',
        'จบงาน · ${active.jobCode}',
        'Tamat Kerja · ${active.jobCode}',
      );
      helperText = AppStrings.t(
        'Tap to end this job & write your work report',
        'แตะเพื่อจบงานนี้และเขียนรายงานการทำงาน',
        'Ketik untuk tamat kerja ini & tulis laporan',
      );
      canTap = !actionInProgress;
      onPressed = canTap ? onCheckOut : null;
    } else if (selectedJob == null &&
        onScanAttendance != null &&
        openAttendanceWindowLabel != null) {
      final isInWindow = openAttendanceWindowKind == 'in';
      buttonLabel = isInWindow
          ? AppStrings.t('Check In', 'ลงเวลาเข้า', 'Daftar Masuk')
          : AppStrings.t('Check Out', 'ลงเวลาออก', 'Daftar Keluar');
      buttonIcon = openAttendanceWindowIcon ?? Icons.fingerprint_rounded;
      windowLabel = AppStrings.t(
        'Scan · $openAttendanceWindowLabel',
        'สแกน · $openAttendanceWindowLabel',
        'Imbas · $openAttendanceWindowLabel',
      );
      helperText = AppStrings.t(
        'Tap to scan $openAttendanceWindowLabel attendance in app',
        'แตะเพื่อสแกนลงเวลาช่วง$openAttendanceWindowLabelผ่านแอป',
        'Ketik untuk imbas kehadiran $openAttendanceWindowLabel',
      );
      canTap = !actionInProgress;
      onPressed = canTap ? onScanAttendance : null;
    } else if (jobs.isEmpty) {
      buttonLabel = alreadyClockedIn
          ? AppStrings.t('Start Job', 'เริ่มงาน', 'Mula Kerja')
          : AppStrings.t('Check In', 'เช็คอิน', 'Daftar Masuk');
      buttonIcon = alreadyClockedIn
          ? Icons.play_arrow_rounded
          : Icons.schedule_rounded;
      windowLabel = null;
      helperText = isLoadError
          ? AppStrings.t(
              'Unable to reach server · tap retry above',
              'เชื่อมต่อเซิร์ฟเวอร์ไม่ได้ · แตะลองใหม่ด้านบน',
              'Gagal sambung ke pelayan · ketik cuba lagi di atas',
            )
          : AppStrings.t(
              'No jobs assigned to you today',
              'ยังไม่มี Job Code ที่มอบหมายให้คุณวันนี้',
              'Tiada kod kerja ditetapkan hari ini',
            );
      canTap = false;
      onPressed = null;
    } else if (selectedJob == null) {
      buttonLabel = alreadyClockedIn
          ? AppStrings.t('Start Job', 'เริ่มงาน', 'Mula Kerja')
          : AppStrings.t('Check In', 'เช็คอิน', 'Daftar Masuk');
      buttonIcon = alreadyClockedIn
          ? Icons.play_arrow_rounded
          : Icons.schedule_rounded;
      windowLabel = null;
      helperText = alreadyClockedIn
          ? AppStrings.t(
              'Select your Job Code above to start job',
              'เลือก Job Code ของคุณด้านบนก่อนเริ่มงาน',
              'Pilih Kod Kerja anda di atas untuk mula kerja',
            )
          : AppStrings.t(
              'Select your Job Code above to check in',
              'เลือก Job Code ของคุณด้านบนก่อนเช็คอิน',
              'Pilih Kod Kerja anda di atas untuk daftar masuk',
            );
      canTap = false;
      onPressed = null;
    } else {
      buttonLabel = alreadyClockedIn
          ? AppStrings.t('Start Job', 'เริ่มงาน', 'Mula Kerja')
          : AppStrings.t('Check In', 'เช็คอิน', 'Daftar Masuk');
      buttonIcon = alreadyClockedIn
          ? Icons.play_arrow_rounded
          : Icons.login_rounded;
      windowLabel = alreadyClockedIn
          ? AppStrings.t(
              'Start Job · ${selectedJob!.jobCode}',
              'เริ่มงาน · ${selectedJob!.jobCode}',
              'Mula Kerja · ${selectedJob!.jobCode}',
            )
          : AppStrings.t(
              'Check In & Start · ${selectedJob!.jobCode}',
              'เช็คอินและเริ่มงาน · ${selectedJob!.jobCode}',
              'Daftar Masuk & Mula · ${selectedJob!.jobCode}',
            );
      helperText = alreadyClockedIn
          ? AppStrings.t(
              'Attendance already recorded · tap to start ${selectedJob!.jobCode}',
              'ลงเวลาเข้างานแล้ว · แตะเพื่อเริ่มงาน ${selectedJob!.jobCode}',
              'Kehadiran direkod · ketik untuk mula ${selectedJob!.jobCode}',
            )
          : AppStrings.t(
              'Records attendance, photo & GPS for ${selectedJob!.jobCode}',
              'ลงเวลาเข้างาน ถ่ายรูป และเริ่มงาน ${selectedJob!.jobCode} พร้อมกัน',
              'Rekod kehadiran, foto & mula kerja ${selectedJob!.jobCode}',
            );
      canTap = !actionInProgress;
      onPressed = canTap ? onCheckIn : null;
    }

    final hasActionableJobs = jobs.any((j) => j.isSelectableForCheckIn);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final showScanReminder =
        active == null &&
        breakSession == null &&
        pendingReport == null &&
        !alreadyClockedIn;

    final session = active ?? pendingReport ?? breakSession;
    final job = session == null ? selectedJob : jobs.where((j) => j.id == session.jobId).firstOrNull;
    final code = session?.jobCode ?? job?.jobCode;
    final vessel = session?.vesselName ?? job?.vesselName;
    final title = session?.jobTitle ?? job?.title ?? '';
    final paused = active == null && pendingReport == null && breakSession != null;
    final needsReport = active == null && pendingReport != null;
    final isMidDayWindow =
        openAttendanceWindowCode == 'lunch_out' ||
        openAttendanceWindowCode == 'afternoon_in';
    final hasLiveJob = active != null || breakSession != null;
    final showMidDayAttendancePrompt =
        hasLiveJob &&
        !needsReport &&
        isMidDayWindow &&
        onScanAttendance != null &&
        !midDayAttendanceDismissed;
    final accent = paused || needsReport ? AppColors.warning : AppColors.secondary;
    final duration = reduceMotion ? Duration.zero : const Duration(milliseconds: 280);

    final controls = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AnimatedSize(
          duration: reduceMotion ? Duration.zero : const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: showScanReminder
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 10),
                    Container(
                      key: const Key('technician-scan-reminder-banner'),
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
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Icon(
                                Icons.fingerprint_rounded,
                                size: 20,
                                color: AppColors.warning,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  hasActionableJobs
                                      ? AppStrings.t(
                                          'You have an assigned job — please scan attendance first before starting work.',
                                          'มีงานเข้าแล้ว กรุณาไปสแกนเข้างานด้วยก่อนเริ่มงาน',
                                          'Anda ada kerja baharu — sila imbas kehadiran dahulu sebelum mula kerja.',
                                        )
                                      : AppStrings.t(
                                          'You have not scanned attendance today — please scan in at the fingerprint device or in the app.',
                                          'วันนี้คุณยังไม่ได้สแกนเข้างาน กรุณาไปสแกนนิ้วหรือลงเวลาเข้างานด้วย',
                                          'Anda belum mengimbas kehadiran hari ini — sila imbas di mesin cap jari atau aplikasi.',
                                        ),
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.onWarningContainer,
                                    height: 1.3,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (onOpenAttendanceTab != null) ...[
                            const SizedBox(height: 10),
                            Align(
                              alignment: Alignment.centerLeft,
                              child: FilledButton.icon(
                                key: const Key('technician-go-to-attendance-button'),
                                style: FilledButton.styleFrom(
                                  backgroundColor: AppColors.neutral,
                                  foregroundColor: AppColors.onNeutral,
                                  minimumSize: const Size(0, 38),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 8,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(
                                      AppRadius.pill,
                                    ),
                                  ),
                                ),
                                onPressed: onOpenAttendanceTab,
                                icon: const Icon(
                                  Icons.event_available_rounded,
                                  size: 16,
                                ),
                                label: Text(
                                  AppStrings.t(
                                    'Scan Attendance',
                                    'ไปหน้าลงเวลา',
                                    'Imbas Kehadiran',
                                  ),
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                )
              : const SizedBox.shrink(),
        ),
        const SizedBox(height: AppSpacing.lg),
        if (needsReport)
          _PendingReportAlertCard(
            session: pendingReport,
            actionInProgress: actionInProgress,
            openAttendanceWindowKind: openAttendanceWindowKind,
            openAttendanceWindowLabel: openAttendanceWindowLabel,
            openAttendanceWindowIcon: openAttendanceWindowIcon,
            onWriteReport: () => onWriteReport(pendingReport),
            onScanAttendance: onScanAttendance,
          )
        else if (showMidDayAttendancePrompt) ...[
          TimeActionButton(
            key: const Key('technician-midday-attendance-button'),
            label:
                openAttendanceWindowLabel ??
                (openAttendanceWindowCode == 'afternoon_in'
                    ? AppStrings.t('Afternoon In', 'เข้างานบ่าย', 'Masuk Petang')
                    : AppStrings.t('Lunch Out', 'พักเที่ยง', 'Rehat Tengah Hari')),
            icon:
                openAttendanceWindowIcon ??
                (openAttendanceWindowCode == 'afternoon_in'
                    ? Icons.wb_twilight_rounded
                    : Icons.restaurant_rounded),
            hint: actionInProgress
                ? stageLabel
                : AppStrings.t(
                    'Tap to scan attendance — your active job stays open',
                    'แตะเพื่อถ่ายรูปลงเวลา (ใบงานที่ทำอยู่จะยังไม่ถูกปิด)',
                    'Ketik untuk imbas kehadiran — kerja aktif kekal dibuka',
                  ),
            loading: actionInProgress,
            enabled: !actionInProgress,
            onPressed: onScanAttendance,
          ),
          const SizedBox(height: 10),
          TextButton(
            key: const Key('technician-midday-skip-button'),
            onPressed: actionInProgress ? null : onDismissMidDayAttendance,
            child: Text(
              AppStrings.t(
                'Back to job controls',
                'กลับไปหน้างานก่อน',
                'Kembali ke kawalan kerja',
              ),
              style: TextStyle(
                color: AppColors.textSecondary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ]
        else
          TimeActionButton(
            label: buttonLabel,
            icon: buttonIcon,
            hint: actionInProgress
                ? stageLabel
                : (windowLabel ?? helperText),
            loading: actionInProgress,
            enabled: canTap,
            onPressed: onPressed,
          ),
        if (hasLiveJob &&
            !needsReport &&
            isMidDayWindow &&
            onScanAttendance != null &&
            midDayAttendanceDismissed &&
            !actionInProgress) ...[
          const SizedBox(height: 10),
          OutlinedButton.icon(
            key: const Key('technician-midday-restore-button'),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.neutral,
              side: BorderSide(color: AppColors.cardBorder),
              backgroundColor: AppColors.surface,
              minimumSize: const Size(0, 44),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadius.pill),
              ),
            ),
            onPressed: onRestoreMidDayAttendance,
            icon: Icon(
              openAttendanceWindowIcon ?? Icons.schedule_rounded,
              size: 18,
            ),
            label: Text(
              AppStrings.t(
                'Scan ${openAttendanceWindowLabel ?? 'Attendance'} Now',
                'สแกน${openAttendanceWindowLabel ?? 'ลงเวลา'}ตอนนี้',
                'Imbas ${openAttendanceWindowLabel ?? 'Kehadiran'} Sekarang',
              ),
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
        if (breakSession != null && active == null && !showMidDayAttendancePrompt) ...[
          const SizedBox(height: 14),
          Container(
            key: const Key('technician-end-from-break-card'),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.warningContainer,
              borderRadius: BorderRadius.circular(AppRadius.surface),
              border: Border.all(
                color: AppColors.warning.withValues(alpha: 0.55),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (dailyBreakQuota != null) ...[
                  RepaintBoundary(
                    child: _BreakCountdownPill(quota: dailyBreakQuota!),
                  ),
                  const SizedBox(height: 8),
                ],
                Text(
                  AppStrings.t(
                    'On break — would you like to finish work for today?',
                    'กำลังพักอยู่ — วันนี้จะจบงานเลยไหม?',
                    'Sedang rehat — mahu tamat kerja hari ini?',
                  ),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.onWarningContainer,
                  ),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  key: const Key('technician-end-from-break-button'),
                  style: OutlinedButton.styleFrom(
                    backgroundColor: AppColors.surface,
                    foregroundColor: AppColors.error,
                    side: BorderSide(
                      color: AppColors.error.withValues(alpha: 0.45),
                    ),
                    minimumSize: const Size(0, 44),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                    ),
                  ),
                  onPressed: actionInProgress
                      ? null
                      : () {
                          HapticFeedback.selectionClick();
                          onEndFromBreak(breakSession);
                        },
                  icon: const Icon(Icons.stop_circle_outlined, size: 18),
                  label: Text(
                    AppStrings.t(
                      'End Shift Now & Write Report',
                      'จบงานเลยและเขียนรายงาน',
                      'Tamat Kerja & Tulis Laporan',
                    ),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ),
        ],
        if (errorMessage != null && errorMessage!.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.md),
          StatusBanner(
            variant: StatusVariant.error,
            message: errorMessage!,
          ),
        ],
      ],
    );
    final returnedCard = returnedReports.isEmpty
        ? null
        : Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _ReturnedReportsAlertCard(
              reports: returnedReports,
              onOpenReport: onOpenReturnedReport,
              onViewAll: onViewAllReturnedReports,
            ),
          );
    final pendingReportCards = pendingReports.isEmpty
        ? const <Widget>[]
        : <Widget>[
            for (final pr in pendingReports)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _PendingReportAlertCard(
                  session: pr,
                  actionInProgress: actionInProgress,
                  openAttendanceWindowKind: openAttendanceWindowKind,
                  openAttendanceWindowLabel: openAttendanceWindowLabel,
                  openAttendanceWindowIcon: openAttendanceWindowIcon,
                  onWriteReport: () => onWriteReport(pr),
                  onScanAttendance: onScanAttendance,
                ),
              ),
          ];
    final addAnotherJobButton =
        activeSessions.isNotEmpty &&
            pendingReports.isEmpty &&
            otherSelectableJobs.isNotEmpty &&
            onStartAdditionalJob != null
        ? Padding(
            padding: const EdgeInsets.only(top: 14),
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppRadius.pill),
                boxShadow: actionInProgress
                    ? const []
                    : [
                        BoxShadow(
                          color: AppColors.secondary.withValues(alpha: 0.35),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ],
              ),
              child: FilledButton(
                key: const Key('technician-add-another-job-button'),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.secondary,
                  foregroundColor: const Color(0xFF0A2433),
                  elevation: 0,
                  minimumSize: const Size(double.infinity, 52),
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                  ),
                ),
                onPressed: actionInProgress
                    ? null
                    : () => _pickAdditionalJob(
                          context,
                          jobs: jobs,
                          activeJobIds: activeJobIds,
                        ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.add_task_rounded, size: 21),
                    const SizedBox(width: 8),
                    Text(
                      AppStrings.t(
                        'Start Another Job',
                        'รับงานเพิ่มอีกใบ',
                        'Mula Kerja Lain',
                      ),
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.neutral,
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                      ),
                      child: Text(
                        '+${otherSelectableJobs.length}',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          )
        : null;
    final attendanceJumpBanner =
        onOpenAttendanceTab != null &&
            !showMidDayAttendancePrompt &&
            (dueAttendanceWindowCode == 'lunch_out' ||
                dueAttendanceWindowCode == 'afternoon_in' ||
                dueAttendanceWindowCode == 'leave')
        ? Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _AttendanceWindowJumpBanner(
              windowCode: dueAttendanceWindowCode!,
              onJump: onOpenAttendanceTab!,
            ),
          )
        : null;

    if (activeSessions.length >= 2) {
      final canAddMore =
          pendingReports.isEmpty &&
          otherSelectableJobs.isNotEmpty &&
          onStartAdditionalJob != null;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ?returnedCard,
          ?attendanceJumpBanner,
          ...pendingReportCards,
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              children: [
                const _LivePulseDot(),
                const SizedBox(width: 8),
                Text(
                  AppStrings.t(
                    'ACTIVE JOBS',
                    'กำลังปฏิบัติงาน',
                    'KERJA AKTIF',
                  ),
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.5,
                    color: AppColors.neutral,
                  ),
                ),
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.neutral,
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                  ),
                  child: Text(
                    '${activeSessions.length}',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: AppColors.onNeutral,
                    ),
                  ),
                ),
                const Spacer(),
                if (canAddMore)
                  FilledButton.icon(
                    key: const Key('technician-add-another-job-button'),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.secondary,
                      foregroundColor: const Color(0xFF0A2433),
                      elevation: 0,
                      minimumSize: const Size(0, 36),
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                      ),
                    ),
                    onPressed: actionInProgress
                        ? null
                        : () => _pickAdditionalJob(
                              context,
                              jobs: jobs,
                              activeJobIds: activeJobIds,
                            ),
                    icon: const Icon(Icons.add_rounded, size: 17),
                    label: Text(
                      AppStrings.t('Add Job', 'รับงานเพิ่ม', 'Tambah'),
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          for (var i = 0; i < activeSessions.length; i++)
            _buildMultiActiveSessionCard(
              context,
              index: i + 1,
              session: activeSessions[i],
              jobs: jobs,
            ),
          if (pendingReports.isEmpty && onCheckOutAllSessions != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: FilledButton.icon(
                key: const Key('technician-end-all-jobs-button'),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.neutral,
                  foregroundColor: AppColors.onNeutral,
                  minimumSize: const Size(double.infinity, 48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                  ),
                ),
                onPressed: actionInProgress ? null : onCheckOutAllSessions,
                icon: const Icon(Icons.done_all_rounded, size: 19),
                label: Text(
                  AppStrings.t(
                    'End All Jobs (${activeSessions.length})',
                    'จบงานทั้งหมด (${activeSessions.length} งาน)',
                    'Tamat Semua Kerja (${activeSessions.length})',
                  ),
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
          if (errorMessage != null && errorMessage!.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            StatusBanner(
              variant: StatusVariant.error,
              message: errorMessage!,
            ),
          ],
        ],
      );
    }

    if (code == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ?returnedCard,
          ?attendanceJumpBanner,
          _jobSelectorCard(context, jobs: jobs),
          controls,
        ],
      );
    }

    final detailJob = job ??
        (session != null
            ? TechnicianJob(
                id: session.jobId,
                jobCode: session.jobCode,
                title: session.jobTitle,
                jobSource: session.jobSource,
                vesselName: session.vesselName,
                isMine: true,
              )
            : null);

    final header = Material(
      key: const Key('shift-job-heading'),
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: detailJob == null
            ? null
            : () => _openJobDetail(
                  context,
                  detailJob: detailJob,
                  readOnly: session != null,
                ),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(code, style: Theme.of(context).textTheme.titleLarge),
              if (vessel != null && vessel.isNotEmpty)
                Text(vessel, style: Theme.of(context).textTheme.titleMedium),
              if (title.isNotEmpty)
                Text(title, maxLines: 2, overflow: TextOverflow.ellipsis),
              if (detailJob != null) ...[
                const SizedBox(height: 6),
                Row(
                  key: const Key('shift-job-view-details'),
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.info_outline_rounded,
                      size: 14,
                      color: AppColors.secondary,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      AppStrings.t(
                        'View job details',
                        'ดูรายละเอียดงาน',
                        'Lihat butiran kerja',
                      ),
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.secondary,
                      ),
                    ),
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 16,
                      color: AppColors.secondary,
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );

    final shiftCard = AnimatedContainer(
      duration: duration,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.surface),
        border: Border.all(color: accent, width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: session != null && !reduceMotion
                  ? Hero(tag: 'work-report-header-${session.id}', child: header)
                  : header),
              if (session == null) ...[
                IconButton(
                  key: const Key('technician-job-picker'),
                  tooltip: AppStrings.t('Choose job', 'เลือกงาน', 'Pilih kerja'),
                  onPressed: isLoadError ? onRetry : () => _pickJob(context, jobs),
                  icon: const Icon(Icons.swap_horiz_rounded),
                ),
                IconButton(
                  key: const Key('technician-clear-job-button'),
                  tooltip: AppStrings.t('Unselect job', 'ยกเลิกการเลือกงาน', 'Nyahpilih kerja'),
                  onPressed: onClearJob,
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ],
          ),
          const SizedBox(height: 8),
          AnimatedSize(
            duration: duration,
            alignment: Alignment.topCenter,
            child: TweenAnimationBuilder<double>(
              key: ValueKey((active?.id, paused, needsReport)),
              duration: duration,
              tween: Tween(begin: 0, end: 1),
              curve: Curves.easeOutCubic,
              builder: (_, value, child) => Transform.translate(
                offset: Offset(0, 8 * (1 - value)),
                child: Opacity(opacity: value, child: child),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (session != null)
                    Wrap(
                      key: Key(needsReport ? 'technician-pending-report-card' :
                          paused ? 'technician-on-break-card' : 'technician-active-job-card'),
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (active != null) const _LivePulseDot(),
                        StatusChip(
                          label: needsReport
                              ? AppStrings.t('WORK REPORT REQUIRED', 'รอเขียนรายงาน', 'LAPORAN KERJA DIPERLUKAN')
                              : paused
                                  ? AppStrings.t('ON BREAK', 'กำลังพัก', 'REHAT')
                                  : AppStrings.t('ON SITE', 'กำลังปฏิบัติงาน', 'BERTUGAS'),
                          variant: active == null ? ChipVariant.warning : ChipVariant.active,
                        ),
                        if (active != null && active.checkInAt.isNotEmpty)
                          _TechnicianWorkTimer(checkInAtIso: active.checkInAt),
                        if (active?.checkInLatitude != null && active?.checkInLongitude != null)
                          Text('GPS ${active!.checkInLatitude!.toStringAsFixed(4)}, ${active.checkInLongitude!.toStringAsFixed(4)}',
                              style: Theme.of(context).textTheme.bodySmall),
                      ],
                    ),
                  controls,
                ],
              ),
            ),
          ),
        ],
      ),
    );
    final showPendingAboveActive =
        activeSessions.isNotEmpty && pendingReports.isNotEmpty;
    if (returnedCard == null &&
        attendanceJumpBanner == null &&
        !showPendingAboveActive &&
        addAnotherJobButton == null) {
      return shiftCard;
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ?returnedCard,
        ?attendanceJumpBanner,
        if (showPendingAboveActive) ...pendingReportCards,
        shiftCard,
        ?addAnotherJobButton,
      ],
    );
  }

  Widget _buildMultiActiveSessionCard(
    BuildContext context, {
    required int index,
    required TechnicianWorkSession session,
    required List<TechnicianJob> jobs,
  }) {
    final matchingJob = jobs.where((j) => j.id == session.jobId).firstOrNull;
    final detailJob =
        matchingJob ??
        TechnicianJob(
          id: session.jobId,
          jobCode: session.jobCode,
          title: session.jobTitle,
          jobSource: session.jobSource,
          vesselName: session.vesselName,
          isMine: true,
        );
    final vessel = session.vesselName ?? matchingJob?.vesselName;
    final title = session.jobTitle.isNotEmpty
        ? session.jobTitle
        : (matchingJob?.title ?? '');

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
        key: Key('technician-active-session-card-${session.id}'),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.surface),
          border: Border.all(color: AppColors.cardBorder),
          boxShadow: [
            BoxShadow(
              color: AppColors.neutral.withValues(alpha: 0.04),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.surface - 1),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(width: 4, color: AppColors.secondary),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Material(
                                color: Colors.transparent,
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(8),
                                  onTap: () => _openJobDetail(
                                    context,
                                    detailJob: detailJob,
                                    readOnly: true,
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 7,
                                              vertical: 2,
                                            ),
                                            decoration: BoxDecoration(
                                              color: AppColors.secondary
                                                  .withValues(alpha: 0.18),
                                              borderRadius:
                                                  BorderRadius.circular(6),
                                            ),
                                            child: Text(
                                              '#$index',
                                              style: TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w900,
                                                color: AppColors.neutral,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 7),
                                          Expanded(
                                            child: Text(
                                              session.jobCode,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontSize: 17,
                                                fontWeight: FontWeight.w900,
                                                letterSpacing: 0.2,
                                                color: AppColors.neutral,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      if (vessel != null &&
                                          vessel.isNotEmpty) ...[
                                        const SizedBox(height: 1),
                                        Text(
                                          vessel,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w600,
                                            color: AppColors.textSecondary,
                                          ),
                                        ),
                                      ] else if (title.isNotEmpty) ...[
                                        const SizedBox(height: 1),
                                        Text(
                                          title,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 12.5,
                                            color: AppColors.textSecondary,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            if (session.checkInAt.isNotEmpty) ...[
                              const SizedBox(width: 8),
                              _TechnicianWorkTimer(
                                checkInAtIso: session.checkInAt,
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 10),
                        Divider(
                          height: 1,
                          thickness: 1,
                          color: AppColors.cardBorder.withValues(alpha: 0.65),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: Wrap(
                                spacing: 8,
                                runSpacing: 4,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  if (session.checkInLatitude != null &&
                                      session.checkInLongitude != null)
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppColors.secondary.withValues(
                                          alpha: 0.12,
                                        ),
                                        borderRadius: BorderRadius.circular(
                                          AppRadius.pill,
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            Icons.gps_fixed_rounded,
                                            size: 12,
                                            color: AppColors.neutral,
                                          ),
                                          const SizedBox(width: 4),
                                          Text(
                                            'GPS',
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w700,
                                              color: AppColors.neutral,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  InkWell(
                                    borderRadius: BorderRadius.circular(8),
                                    onTap: () => _openJobDetail(
                                      context,
                                      detailJob: detailJob,
                                      readOnly: true,
                                    ),
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 2,
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            AppStrings.t(
                                              'Details',
                                              'รายละเอียด',
                                              'Butiran',
                                            ),
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w700,
                                              color: AppColors.textSecondary,
                                            ),
                                          ),
                                          Icon(
                                            Icons.chevron_right_rounded,
                                            size: 16,
                                            color: AppColors.textSecondary,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            FilledButton.icon(
                              key: Key(
                                'technician-end-job-button-${session.id}',
                              ),
                              style: FilledButton.styleFrom(
                                backgroundColor: AppColors.neutral,
                                foregroundColor: AppColors.onNeutral,
                                minimumSize: const Size(0, 40),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(
                                    AppRadius.pill,
                                  ),
                                ),
                              ),
                              onPressed: actionInProgress
                                  ? null
                                  : () {
                                      HapticFeedback.selectionClick();
                                      if (onCheckOutSession != null) {
                                        onCheckOutSession!(session);
                                      } else {
                                        onCheckOut();
                                      }
                                    },
                              icon: const Icon(Icons.logout_rounded, size: 16),
                              label: Text(
                                AppStrings.t('End Job', 'จบงาน', 'Tamat Kerja'),
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _pickAdditionalJob(
    BuildContext context, {
    required List<TechnicianJob> jobs,
    required Set<String> activeJobIds,
  }) async {
    final onStart = onStartAdditionalJob;
    HapticFeedback.selectionClick();
    final result = await Navigator.of(context)
        .push<TechnicianJobSelectionResult>(
          MaterialPageRoute(
            builder: (_) => TechnicianJobsScreen(
              jobs: jobs,
              activeJobIds: activeJobIds,
              alreadyClockedIn: alreadyClockedIn,
            ),
          ),
        );
    if (result == null || result.job == null) return;
    final chosen = result.job!;
    if (!chosen.isSelectableForCheckIn || activeJobIds.contains(chosen.id)) {
      return;
    }
    onStart?.call(chosen);
  }

  Future<void> _openJobDetail(
    BuildContext context, {
    required TechnicianJob detailJob,
    required bool readOnly,
  }) async {
    HapticFeedback.selectionClick();
    final result = await Navigator.of(context)
        .push<TechnicianJobSelectionResult>(
          MaterialPageRoute(
            builder: (_) => TechnicianJobDetailScreen(
              job: detailJob,
              isSelected: !readOnly && selectedJob?.id == detailJob.id,
              alreadyClockedIn: alreadyClockedIn,
              readOnly: readOnly,
            ),
          ),
        );
    if (readOnly || !context.mounted || result == null) return;
    if (result.cleared) {
      onClearJob();
    } else if (result.job != null) {
      onSelectJob(result.job!);
    }
  }

  Future<void> _pickJob(BuildContext context, List<TechnicianJob> jobs) async {
    HapticFeedback.selectionClick();
    final result = await Navigator.of(context)
        .push<TechnicianJobSelectionResult>(
          MaterialPageRoute(
            builder: (_) => TechnicianJobsScreen(
              jobs: jobs,
              selectedJobId: selectedJob?.id,
              activeJobIds: data?.activeJobIds ?? const <String>{},
              alreadyClockedIn: alreadyClockedIn,
            ),
          ),
        );
    if (!context.mounted || result == null) return;
    if (result.cleared) {
      onClearJob();
    } else if (result.job != null) {
      onSelectJob(result.job!);
    }
  }

  Widget _jobSelectorCard(BuildContext context, {required List<TechnicianJob> jobs}) {
    final openJobs = jobs
        .where((j) => !j.isSubmittedAwaitingClose && !j.isClosedOnBackend)
        .toList(growable: false);
    final myJobsCount = jobs
        .where((j) => j.isMine && !j.isClosedOnBackend && !j.isSubmittedAwaitingClose)
        .length;
    final showMyJobsBadge = myJobsCount > 0;
    final isLoadError =
        data == null && errorMessage != null && errorMessage!.isNotEmpty;

    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(AppRadius.surface),
      child: InkWell(
        key: const Key('technician-job-picker'),
        borderRadius: BorderRadius.circular(AppRadius.surface),
        onTap: isLoadError
            ? () {
                HapticFeedback.selectionClick();
                onRetry?.call();
              }
            : () async {
                await _pickJob(context, jobs);
              },
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.surface),
            border: Border.all(
              color: AppColors.cardBorder,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: isLoadError
                              ? AppColors.error.withValues(alpha: 0.12)
                              : AppColors.secondary.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          isLoadError
                              ? Icons.cloud_off_rounded
                              : selectedJob != null
                              ? Icons.engineering_rounded
                              : Icons.assignment_outlined,
                          size: 20,
                          color: isLoadError
                              ? AppColors.error
                              : AppColors.neutral,
                        ),
                      ),
                      if (showMyJobsBadge)
                        Positioned(
                          right: -5,
                          top: -5,
                          child: Container(
                            key: const Key('technician-my-jobs-badge'),
                            constraints: const BoxConstraints(
                              minWidth: 20,
                              minHeight: 20,
                            ),
                            padding: const EdgeInsets.symmetric(horizontal: 5),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: AppColors.error,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: AppColors.surface,
                                width: 1.8,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: AppColors.error.withValues(
                                    alpha: 0.35,
                                  ),
                                  blurRadius: 6,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: Text(
                              '$myJobsCount',
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                                height: 1.0,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              AppStrings.t(
                                'JOB CODE',
                                'รหัสงาน (JOB CODE)',
                                'KOD KERJA',
                              ),
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.5,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            if (showMyJobsBadge) ...[
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.error.withValues(
                                    alpha: 0.12,
                                  ),
                                  borderRadius: BorderRadius.circular(
                                    AppRadius.pill,
                                  ),
                                ),
                                child: Text(
                                  AppStrings.t(
                                    '$myJobsCount YOURS',
                                    '$myJobsCount งานของคุณ',
                                    '$myJobsCount KERJA ANDA',
                                  ),
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.error,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          isLoadError
                              ? AppStrings.t(
                                  'Unable to load jobs — tap to retry',
                                  'โหลดรายการงานไม่สำเร็จ · แตะเพื่อลองใหม่',
                                  'Gagal memuatkan kerja — ketik untuk cuba lagi',
                                )
                              : openJobs.isEmpty
                              ? AppStrings.t(
                                  'No jobs available today',
                                  'ยังไม่มีรายการงานในระบบวันนี้',
                                  'Tiada kerja tersedia hari ini',
                                )
                              : AppStrings.t(
                                  'Tap to view all Job Codes (${openJobs.length})',
                                  'แตะเพื่อดูและเลือก Job Code (${openJobs.length} งาน)',
                                  'Ketik untuk lihat semua Kod Kerja (${openJobs.length})',
                                ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w500,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (isLoadError)
                    Icon(
                      Icons.refresh_rounded,
                      color: AppColors.error,
                    )
                  else if (openJobs.isNotEmpty)
                    Icon(
                      Icons.chevron_right_rounded,
                      color: AppColors.textSecondary,
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Full details of the currently selected or active technician job, rendered
/// inside the bottom activity card below the Check-In button so the primary
/// action stays centered and stable regardless of description length.
class TechnicianSelectedJobDetails extends StatelessWidget {
  const TechnicianSelectedJobDetails({
    super.key,
    required this.job,
    this.isActive = false,
  });

  final TechnicianJob job;
  final bool isActive;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      key: const Key('technician-selected-job-details'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.xs,
          children: [
            Text(
              isActive
                  ? AppStrings.t(
                      'ACTIVE JOB DETAILS',
                      'รายละเอียดงานที่กำลังทำ',
                      'BUTIRAN KERJA AKTIF',
                    )
                  : AppStrings.t(
                      'SELECTED JOB DETAILS',
                      'รายละเอียดงานที่เลือก',
                      'BUTIRAN KERJA DIPILIH',
                    ),
              style: textTheme.labelLarge,
            ),
            StatusChip(
              label: job.jobCode,
              variant: ChipVariant.active,
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (job.vesselName != null && job.vesselName!.isNotEmpty) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
            decoration: BoxDecoration(
              color: AppColors.neutral,
              borderRadius: BorderRadius.circular(AppRadius.pill),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.directions_boat_rounded,
                  size: 15,
                  color: AppColors.secondary,
                ),
                const SizedBox(width: 5),
                Flexible(
                  child: Text(
                    job.vesselName!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: AppColors.onNeutral,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
        ],
        if (job.title.isNotEmpty)
          Text(
            job.title,
            style: TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w700,
              color: AppColors.neutral,
            ),
          ),
        if (job.description.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            job.description,
            style: TextStyle(
              fontSize: 13,
              height: 1.4,
              color: AppColors.textSecondary,
            ),
          ),
        ],
        const SizedBox(height: 8),
        Wrap(
          spacing: 12,
          runSpacing: 6,
          children: [
            if (job.projectName != null && job.projectName!.isNotEmpty)
              _metaItem(Icons.folder_outlined, job.projectName!),
            if (job.scheduleStart != null || job.scheduleEnd != null)
              _metaItem(
                Icons.calendar_today_outlined,
                '${job.scheduleStart ?? '-'} → ${job.scheduleEnd ?? '-'}',
              ),
            if (job.location != null && job.location!.isNotEmpty)
              _metaItem(Icons.location_on_outlined, job.location!),
            _metaItem(Icons.flag_outlined, job.priority.toUpperCase()),
          ],
        ),
      ],
    );
  }

  Widget _metaItem(IconData icon, String text) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: 13, color: AppColors.textSecondary),
      const SizedBox(width: 4),
      Text(
        text,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
          color: AppColors.textSecondary,
        ),
      ),
    ],
  );
}

/// Today's Technician job session log displayed inside the bottom activity card.
class TechnicianTodaySessionsList extends StatefulWidget {
  const TechnicianTodaySessionsList({
    super.key,
    required this.sessions,
    this.hideActive = false,
    this.maxVisible = 4,
  });

  final List<TechnicianWorkSession> sessions;
  final bool hideActive;
  final int maxVisible;

  @override
  State<TechnicianTodaySessionsList> createState() =>
      _TechnicianTodaySessionsListState();
}

class _TechnicianTodaySessionsListState
    extends State<TechnicianTodaySessionsList> {
  bool _expanded = false;

  String _fmtTime(String? iso) {
    if (iso == null || iso.isEmpty) return '--:--';
    final dt = DateTime.tryParse(iso)?.toUtc().add(const Duration(hours: 7));
    if (dt == null) return '--:--';
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    return '$hh:$mm';
  }

  @override
  Widget build(BuildContext context) {
    final visible = widget.hideActive
        ? widget.sessions.where((s) => !s.isActive).toList(growable: false)
        : widget.sessions;
    if (visible.isEmpty) return const SizedBox.shrink();
    final hasOverflow = visible.length > widget.maxVisible;
    final displayed = (!_expanded && hasOverflow)
        ? visible.take(widget.maxVisible).toList(growable: false)
        : visible;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 10),
        for (final s in displayed)
          Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.primary,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: s.isActive ? AppColors.secondary : AppColors.cardBorder,
              ),
            ),
            child: Row(
              children: [
                Icon(
                  s.isActive
                      ? Icons.radio_button_checked
                      : Icons.check_circle_outline,
                  size: 16,
                  color: s.isActive ? AppColors.secondary : AppColors.success,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${s.jobCode}${s.jobTitle.isNotEmpty ? ' · ${s.jobTitle}' : ''}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppColors.neutral,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${_fmtTime(s.checkInAt)} → ${s.isActive ? AppStrings.t('Active', 'กำลังทำงาน', 'Aktif') : _fmtTime(s.checkOutAt)}'
                        '${s.checkInLatitude != null ? ' · GPS ✓' : ''}',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                if (s.durationMinutes != null)
                  Text(
                    '${s.durationMinutes!.round()}m',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.neutral,
                    ),
                  ),
              ],
            ),
          ),
        if (hasOverflow)
          Center(
            child: TextButton.icon(
              key: const Key('today-sessions-toggle-all-button'),
              onPressed: () => setState(() => _expanded = !_expanded),
              icon: Icon(
                _expanded
                    ? Icons.expand_less_rounded
                    : Icons.expand_more_rounded,
                size: 18,
              ),
              label: Text(
                _expanded
                    ? AppStrings.t('Show Less', 'ย่อรายการ', 'Tunjuk Sedikit')
                    : AppStrings.t(
                        'View All (${visible.length})',
                        'ดูทั้งหมด (${visible.length} รายการ)',
                        'Lihat Semua (${visible.length})',
                      ),
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
      ],
    );
  }
}

/// Self-contained 1-second live elapsed work timer for active Technician sessions.
/// Wrapped in [RepaintBoundary] so ticking never repaints the parent Attendance screen.
class _TechnicianWorkTimer extends StatefulWidget {
  const _TechnicianWorkTimer({required this.checkInAtIso});

  final String checkInAtIso;

  @override
  State<_TechnicianWorkTimer> createState() => _TechnicianWorkTimerState();
}

class _TechnicianWorkTimerState extends State<_TechnicianWorkTimer> {
  Timer? _timer;
  DateTime? _startTime;
  Duration _elapsed = Duration.zero;

  @override
  void initState() {
    super.initState();
    _initStart();
  }

  @override
  void didUpdateWidget(covariant _TechnicianWorkTimer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.checkInAtIso != widget.checkInAtIso) {
      _timer?.cancel();
      _initStart();
    }
  }

  void _initStart() {
    _startTime = DateTime.tryParse(widget.checkInAtIso)?.toLocal();
    _syncElapsed();
    if (_startTime != null) {
      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted) return;
        setState(_syncElapsed);
      });
    }
  }

  void _syncElapsed() {
    if (_startTime == null) {
      _elapsed = Duration.zero;
      return;
    }
    final diff = DateTime.now().difference(_startTime!);
    _elapsed = diff.isNegative ? Duration.zero : diff;
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  String _format(Duration d) {
    final h = d.inHours.toString().padLeft(2, '0');
    final m = (d.inMinutes % 60).toString().padLeft(2, '0');
    final s = (d.inSeconds % 60).toString().padLeft(2, '0');
    return '$h:$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: Container(
        key: const Key('technician-work-timer'),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: AppColors.secondary.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(AppRadius.pill),
          border: Border.all(
            color: AppColors.secondary.withValues(alpha: 0.45),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(
                color: AppColors.secondary,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 6),
            Text(
              AppStrings.t('SINCE CHECK-IN', 'เวลาตั้งแต่เช็กอิน', 'SEJAK DAFTAR MASUK'),
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.4,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(width: 6),
            Text(
              _format(_elapsed),
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                fontFeatures: const [FontFeature.tabularFigures()],
                color: AppColors.neutral,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LivePulseDot extends StatefulWidget {
  const _LivePulseDot();

  @override
  State<_LivePulseDot> createState() => _LivePulseDotState();
}

class _LivePulseDotState extends State<_LivePulseDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final inWidgetTest =
        WidgetsBinding.instance.runtimeType.toString().contains('Test');
    if (!reduceMotion && !inWidgetTest && !kIsWeb) {
      if (!_controller.isAnimating) {
        _controller.repeat();
      }
    } else {
      if (_controller.isAnimating) {
        _controller.stop();
      }
      _controller.value = 0.0;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: SizedBox(
        width: 14,
        height: 14,
        child: Stack(
          alignment: Alignment.center,
          children: [
            AnimatedBuilder(
              animation: _controller,
              builder: (context, _) {
                final scale = 0.8 + (_controller.value * 1.15);
                final opacity = (1.0 - _controller.value) * 0.45;
                return Transform.scale(
                  scale: scale,
                  child: Container(
                    width: 9,
                    height: 9,
                    decoration: BoxDecoration(
                      color: AppColors.success.withValues(alpha: opacity),
                      shape: BoxShape.circle,
                    ),
                  ),
                );
              },
            ),
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(
                color: AppColors.success,
                shape: BoxShape.circle,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Live 1-second countdown pill showing remaining daily 1-hour break quota
/// while the technician is on break.
class _BreakCountdownPill extends StatefulWidget {
  const _BreakCountdownPill({required this.quota});

  final DailyBreakQuotaState quota;

  @override
  State<_BreakCountdownPill> createState() => _BreakCountdownPillState();
}

class _BreakCountdownPillState extends State<_BreakCountdownPill> {
  Timer? _timer;
  int _remaining = 0;

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(covariant _BreakCountdownPill oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.quota.usedSeconds != widget.quota.usedSeconds ||
        oldWidget.quota.activeBreakStartedAt !=
            widget.quota.activeBreakStartedAt) {
      _timer?.cancel();
      _sync();
    }
  }

  void _sync() {
    _remaining = widget.quota.remainingSeconds();
    if (_remaining > 0) {
      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted) return;
        final next = widget.quota.remainingSeconds();
        setState(() => _remaining = next);
        if (next <= 0) {
          _timer?.cancel();
        }
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final m = (_remaining ~/ 60).toString().padLeft(2, '0');
    final s = (_remaining % 60).toString().padLeft(2, '0');
    return Container(
      key: const Key('technician-break-countdown'),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(
          color: AppColors.warning.withValues(alpha: 0.45),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.timer_outlined, size: 15, color: AppColors.warning),
          const SizedBox(width: 6),
          Text(
            AppStrings.t(
              'Break left · $m:$s · auto-resumes',
              'เหลือเวลาพัก · $m:$s · กลับทำงานอัตโนมัติ',
              'Baki rehat · $m:$s · sambung automatik',
            ),
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: AppColors.neutral,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class _PendingReportAlertCard extends StatelessWidget {
  const _PendingReportAlertCard({
    required this.session,
    required this.actionInProgress,
    required this.onWriteReport,
    this.openAttendanceWindowKind,
    this.openAttendanceWindowLabel,
    this.openAttendanceWindowIcon,
    this.onScanAttendance,
  });

  final TechnicianWorkSession session;
  final bool actionInProgress;
  final VoidCallback onWriteReport;
  final String? openAttendanceWindowKind;
  final String? openAttendanceWindowLabel;
  final IconData? openAttendanceWindowIcon;
  final VoidCallback? onScanAttendance;

  @override
  Widget build(BuildContext context) {
    final lateMin = session.reportLateMinutes();
    final canScanOut =
        onScanAttendance != null &&
        (openAttendanceWindowKind == 'out' ||
            openAttendanceWindowKind == 'lunch') &&
        !actionInProgress;

    return Container(
      key: const Key('pending-report-alert-card'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.warningContainer,
        borderRadius: BorderRadius.circular(AppRadius.surface),
        border: Border.all(
          color: AppColors.warning.withValues(alpha: 0.65),
          width: 1.4,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AppColors.warning.withValues(alpha: 0.18),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.assignment_late_rounded,
                  color: AppColors.warning,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppStrings.t(
                        'Pending Work Report',
                        'มีรายงานการทำงานค้างส่ง',
                        'Laporan Kerja Tertunda',
                      ),
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.onWarningContainer,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${session.jobCode}${session.jobTitle.isNotEmpty ? ' · ${session.jobTitle}' : ''}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.warning,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            AppStrings.t(
              'Submit this report before starting your next job. You can still scan Check Out or browse other tabs.',
              'กรุณาส่งรายงานนี้ให้เสร็จก่อนเริ่มงานถัดไป (สามารถสแกนออกงานหรือเปิดดูหน้าอื่นได้ ระบบบันทึกแบบร่างไว้แล้ว)',
              'Hantar laporan ini sebelum memulakan kerja seterusnya. Anda masih boleh imbas keluar atau buka tab lain.',
            ),
            style: TextStyle(
              fontSize: 13,
              height: 1.38,
              color: AppColors.onWarningContainer,
            ),
          ),
          if (lateMin > 0) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: AppColors.error.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(AppRadius.input),
                border: Border.all(
                  color: AppColors.error.withValues(alpha: 0.35),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.schedule_rounded,
                    size: 15,
                    color: AppColors.error,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      AppStrings.t(
                        'Overdue by $lateMin min (past 07:00 deadline)',
                        'เกินกำหนด 07:00 น. แล้ว $lateMin นาที',
                        'Lewat $lateMin minit (melepasi had 07:00)',
                      ),
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppColors.error,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 14),
          FilledButton.icon(
            key: const Key('open-pending-report-button'),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.neutral,
              foregroundColor: AppColors.onNeutral,
              minimumSize: const Size(0, 48),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadius.pill),
              ),
            ),
            onPressed: onWriteReport,
            icon: const Icon(Icons.edit_note_rounded, size: 20),
            label: Text(
              AppStrings.t(
                'Write & Submit Report',
                'เขียนและส่งรายงานตอนนี้',
                'Tulis & Hantar Laporan',
              ),
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
          if (canScanOut) ...[
            const SizedBox(height: 10),
            OutlinedButton.icon(
              key: const Key('pending-report-scan-checkout-button'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.neutral,
                side: BorderSide(color: AppColors.cardBorder),
                backgroundColor: AppColors.surface,
                minimumSize: const Size(0, 44),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
              ),
              onPressed: onScanAttendance,
              icon: Icon(
                openAttendanceWindowIcon ?? Icons.logout_rounded,
                size: 18,
              ),
              label: Text(
                openAttendanceWindowLabel != null &&
                        openAttendanceWindowLabel!.isNotEmpty
                    ? openAttendanceWindowLabel!
                    : AppStrings.t(
                        'Check Out',
                        'สแกนออกงาน',
                        'Daftar Keluar',
                      ),
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Prominent warning card displayed at the top of the Technician tab whenever
/// one or more submitted reports have been returned for revision.
class _ReturnedReportsAlertCard extends StatelessWidget {
  const _ReturnedReportsAlertCard({
    required this.reports,
    this.onOpenReport,
    this.onViewAll,
  });

  final List<Map<String, dynamic>> reports;
  final ValueChanged<Map<String, dynamic>>? onOpenReport;
  final VoidCallback? onViewAll;

  static String _feedbackPreview(Map<String, dynamic> report) {
    final description = report['workDescription']?.toString() ?? '';
    final marker = TechnicianService.revisionFeedbackMarker;
    final idx = description.lastIndexOf(marker);
    if (idx >= 0) {
      final feedback = description.substring(idx + marker.length).trim();
      if (feedback.isNotEmpty) return feedback;
    }
    return report['displayJobTitle']?.toString() ??
        AppStrings.t(
          'Tap to review and resubmit your report.',
          'แตะเพื่อตรวจสอบและส่งรายงานแก้ไข',
          'Ketik untuk menyemak dan menghantar semula laporan.',
        );
  }

  @override
  Widget build(BuildContext context) {
    final preview = reports.take(2).toList(growable: false);
    final extraCount = reports.length - preview.length;
    final first = reports.first;

    return Container(
      key: const Key('technician-returned-reports-card'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.warningContainer,
        borderRadius: BorderRadius.circular(AppRadius.surface),
        border: Border.all(
          color: AppColors.warning.withValues(alpha: 0.65),
          width: 1.6,
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.warning.withValues(alpha: 0.14),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: AppColors.warning.withValues(alpha: 0.22),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.assignment_late_rounded,
                  size: 19,
                  color: AppColors.onWarningContainer,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  AppStrings.t(
                    'Report Returned (${reports.length})',
                    'รายงานถูกตีกลับ (${reports.length})',
                    'Laporan Dipulangkan (${reports.length})',
                  ),
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: AppColors.onWarningContainer,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.warning,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
                child: Text(
                  AppStrings.t('NEEDS REVISION', 'รอแก้ไข', 'PERLU PEMBETULAN'),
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
          const SizedBox(height: 8),
          Text(
            AppStrings.t(
              'No need to check in again — edit and resubmit your existing report.',
              'ไม่ต้องกด Check-in ใหม่ — แตะแก้ไขและส่งรายงานเดิมได้เลย',
              'Tidak perlu daftar masuk semula — edit dan hantar semula laporan sedia ada.',
            ),
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: AppColors.onWarningContainer,
              height: 1.3,
            ),
          ),
          const SizedBox(height: 10),
          for (final report in preview)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: onOpenReport == null
                      ? null
                      : () => onOpenReport!(report),
                  child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.surface.withValues(alpha: 0.82),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: AppColors.warning.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              (report['displayJobCode'] ??
                                      report['jobCode'] ??
                                      AppStrings.t(
                                        'Work report',
                                        'รายงานการทำงาน',
                                        'Laporan kerja',
                                      ))
                                  .toString(),
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: AppColors.neutral,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              _feedbackPreview(report),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                color: AppColors.textSecondary,
                                height: 1.25,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 6),
                      Icon(
                        Icons.chevron_right_rounded,
                        size: 18,
                        color: AppColors.neutral,
                      ),
                    ],
                  ),
                ),
                ),
              ),
            ),
          if (extraCount > 0)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: onViewAll == null
                  ? Text(
                      AppStrings.t(
                        '+$extraCount more returned report(s)',
                        'และอีก $extraCount รายการที่รอแก้ไข',
                        '+$extraCount lagi laporan yang dipulangkan',
                      ),
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.onWarningContainer.withValues(
                          alpha: 0.85,
                        ),
                      ),
                    )
                  : InkWell(
                      borderRadius: BorderRadius.circular(8),
                      onTap: onViewAll,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        child: Text(
                          AppStrings.t(
                            '+$extraCount more returned report(s) — tap to view all',
                            'และอีก $extraCount รายการที่รอแก้ไข · แตะเพื่อดูทั้งหมด',
                            '+$extraCount lagi laporan yang dipulangkan — ketik untuk lihat semua',
                          ),
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: AppColors.onWarningContainer,
                            decoration: TextDecoration.underline,
                            decorationColor: AppColors.onWarningContainer
                                .withValues(alpha: 0.6),
                          ),
                        ),
                      ),
                    ),
            ),
          const SizedBox(height: 4),
          FilledButton.icon(
            key: const Key('technician-open-returned-report-button'),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.neutral,
              foregroundColor: AppColors.onNeutral,
              minimumSize: const Size(double.infinity, 46),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadius.pill),
              ),
            ),
            onPressed: reports.length > 1 && onViewAll != null
                ? onViewAll
                : (onOpenReport == null ? null : () => onOpenReport!(first)),
            icon: Icon(
              reports.length > 1 && onViewAll != null
                  ? Icons.list_alt_rounded
                  : Icons.edit_note_rounded,
              size: 20,
            ),
            label: Text(
              reports.length > 1 && onViewAll != null
                  ? AppStrings.t(
                      'View All Returned Reports (${reports.length})',
                      'ดูรายงานที่ถูกตีกลับทั้งหมด (${reports.length})',
                      'Lihat Semua Laporan Dipulangkan (${reports.length})',
                    )
                  : AppStrings.t(
                      'Edit Returned Report',
                      'แก้ไขรายงานที่ถูกตีกลับ',
                      'Edit Laporan Dipulangkan',
                    ),
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AttendanceWindowJumpBanner extends StatelessWidget {
  const _AttendanceWindowJumpBanner({
    required this.windowCode,
    required this.onJump,
  });

  final String windowCode;
  final VoidCallback onJump;

  @override
  Widget build(BuildContext context) {
    final IconData icon;
    final String title;
    final String subtitle;

    switch (windowCode) {
      case 'lunch_out':
        icon = Icons.restaurant_rounded;
        title = AppStrings.t(
          'Lunch Out scan is open',
          'ถึงเวลาสแกนพักเที่ยง (Lunch Out)',
          'Imbasan Rehat Tengah Hari dibuka',
        );
        subtitle = AppStrings.t(
          'No need to end your active job',
          'ไม่ต้องปิดใบงานที่ทำค้างอยู่',
          'Tidak perlu tamatkan kerja aktif',
        );
        break;
      case 'afternoon_in':
        icon = Icons.wb_sunny_rounded;
        title = AppStrings.t(
          'Afternoon In scan is open',
          'ถึงเวลาสแกนเข้าบ่าย (Afternoon In)',
          'Imbasan Masuk Petang dibuka',
        );
        subtitle = AppStrings.t(
          'No need to end your active job',
          'ไม่ต้องปิดใบงานที่ทำค้างอยู่',
          'Tidak perlu tamatkan kerja aktif',
        );
        break;
      default:
        icon = Icons.logout_rounded;
        title = AppStrings.t(
          'Leave scan is open',
          'ถึงเวลาสแกนเลิกงาน (Leave)',
          'Imbasan Pulang dibuka',
        );
        subtitle = AppStrings.t(
          'Scan your end-of-day attendance',
          'สแกนลงเวลาออกงานประจำวัน',
          'Imbas kehadiran tamat kerja harian',
        );
        break;
    }

    return Container(
      key: const Key('technician-attendance-window-banner'),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.warningContainer,
        borderRadius: BorderRadius.circular(AppRadius.surface),
        border: Border.all(
          color: AppColors.warning.withValues(alpha: 0.55),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: AppColors.warning.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              icon,
              size: 20,
              color: AppColors.onWarningContainer,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: AppColors.onWarningContainer,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.onWarningContainer.withValues(alpha: 0.85),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          FilledButton(
            key: const Key('technician-attendance-window-jump-button'),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.neutral,
              foregroundColor: AppColors.onNeutral,
              minimumSize: const Size(0, 38),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadius.pill),
              ),
            ),
            onPressed: () {
              HapticFeedback.selectionClick();
              onJump();
            },
            child: Text(
              AppStrings.t('Go to Scan', 'ไปสแกน', 'Pergi Imbas'),
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
