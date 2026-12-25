import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/app_strings.dart';
import '../services/app_preferences_service.dart';
import '../services/technician_service.dart';
import '../theme/app_theme.dart';

/// User choice from the new/existing job pop-up dialog.
enum NewJobPopupAction { viewJob, acknowledge, later }

/// Result returned from [showNewJobPopupDialogWithAction].
class NewJobPopupResult {
  const NewJobPopupResult({required this.action, this.job});

  final NewJobPopupAction action;
  final TechnicianJob? job;
}

/// Displays an in-app pop-up dialog when one or more new jobs are assigned
/// to the technician. Returns the selected [TechnicianJob] if the user taps
/// `View Job`, or `null` if dismissed/acknowledged.
Future<TechnicianJob?> showNewJobPopupDialog(
  BuildContext context, {
  required List<TechnicianJob> jobs,
  required bool hasScannedAttendanceToday,
  bool existingJobs = false,
}) async {
  final result = await showNewJobPopupDialogWithAction(
    context,
    jobs: jobs,
    hasScannedAttendanceToday: hasScannedAttendanceToday,
    existingJobs: existingJobs,
  );
  return result.action == NewJobPopupAction.viewJob ? result.job : null;
}

/// Displays the 3-button job pop-up (`View Job`, `Acknowledge`, `Later`).
Future<NewJobPopupResult> showNewJobPopupDialogWithAction(
  BuildContext context, {
  required List<TechnicianJob> jobs,
  required bool hasScannedAttendanceToday,
  bool existingJobs = false,
}) async {
  if (jobs.isEmpty) {
    return const NewJobPopupResult(action: NewJobPopupAction.later);
  }

  if (AppPreferencesService.hapticsEnabled) {
    unawaited(HapticFeedback.heavyImpact());
  }
  if (AppPreferencesService.soundEffectsEnabled) {
    unawaited(SystemSound.play(SystemSoundType.alert));
  }

  final primary = jobs.firstWhere((j) => j.isMine, orElse: () => jobs.first);
  final extraJobs = jobs.where((j) => j.id != primary.id).toList();
  final visibleExtras = extraJobs.take(2).toList();
  final overflowCount = extraJobs.length - visibleExtras.length;

  final badgeText = existingJobs
      ? AppStrings.t('YOUR JOBS', 'งานของคุณ', 'KERJA ANDA')
      : jobs.length == 1
      ? AppStrings.t('NEW JOB', 'งานใหม่เข้า', 'KERJA BAHARU')
      : AppStrings.t(
          '${jobs.length} NEW JOBS',
          'งานใหม่เข้า ${jobs.length} งาน',
          '${jobs.length} KERJA BAHARU',
        );

  final res = await showDialog<NewJobPopupResult?>(
    context: context,
    barrierDismissible: true,
    builder: (ctx) => AlertDialog(
      key: const Key('new-job-popup-dialog'),
      backgroundColor: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.hero),
        side: BorderSide(
          color: AppColors.secondary.withValues(alpha: 0.45),
          width: 1.2,
        ),
      ),
      titlePadding: const EdgeInsets.fromLTRB(22, 22, 22, 8),
      contentPadding: const EdgeInsets.fromLTRB(22, 4, 22, 16),
      actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      title: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.secondary.withValues(alpha: 0.16),
            ),
            child: Icon(
              Icons.notifications_active_rounded,
              color: AppColors.secondary,
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.secondary.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                  ),
                  child: Text(
                    badgeText,
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.5,
                      color: AppColors.neutral,
                    ),
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  existingJobs
                      ? AppStrings.t(
                          jobs.length == 1 ? 'You have 1 job to review' : 'You have ${jobs.length} jobs to review',
                          'คุณมีงานรออยู่ ${jobs.length} งาน',
                          'Anda mempunyai ${jobs.length} kerja',
                        )
                      : AppStrings.t(
                    'New job assigned to you',
                    'มีงานใหม่มอบหมายให้คุณ',
                    'Kerja baharu ditugaskan kepada anda',
                  ),
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: AppColors.neutral,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.primary,
                borderRadius: BorderRadius.circular(AppRadius.input),
                border: Border.all(color: AppColors.cardBorder),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    primary.jobCode,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                      color: AppColors.neutral,
                    ),
                  ),
                  if (primary.title.trim().isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      primary.title.trim(),
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.neutral.withValues(alpha: 0.85),
                      ),
                    ),
                  ],
                  if (primary.vesselName != null &&
                      primary.vesselName!.trim().isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Icon(
                          Icons.directions_boat_outlined,
                          size: 15,
                          color: AppColors.textSecondary,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            primary.vesselName!.trim(),
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            if (visibleExtras.isNotEmpty) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final extra in visibleExtras)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.primary,
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                        border: Border.all(color: AppColors.cardBorder),
                      ),
                      child: Text(
                        extra.jobCode,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppColors.neutral,
                        ),
                      ),
                    ),
                  if (overflowCount > 0)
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
                        '+$overflowCount',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: AppColors.neutral,
                        ),
                      ),
                    ),
                ],
              ),
            ],
            if (!hasScannedAttendanceToday) ...[
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: AppColors.warningContainer,
                  borderRadius: BorderRadius.circular(AppRadius.input),
                  border: Border.all(
                    color: AppColors.warning.withValues(alpha: 0.35),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.info_outline_rounded,
                      size: 16,
                      color: AppColors.onWarningContainer,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        AppStrings.t(
                          'Please scan attendance first',
                          'อย่าลืมไปสแกนเข้างานด้วย',
                          'Sila imbas kehadiran dahulu',
                        ),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppColors.onWarningContainer,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 46,
              child: FilledButton(
                key: const Key('new-job-popup-view'),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.neutral,
                  foregroundColor: AppColors.onNeutral,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                  ),
                ),
                onPressed: () => Navigator.of(ctx).pop(
                  NewJobPopupResult(
                    action: NewJobPopupAction.viewJob,
                    job: primary,
                  ),
                ),
                child: Text(
                  AppStrings.t('View Job', 'ดูงานนี้', 'Lihat Kerja'),
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 42,
                    child: OutlinedButton(
                      key: const Key('new-job-popup-acknowledge'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.neutral,
                        side: BorderSide(color: AppColors.cardBorder, width: 1.2),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(AppRadius.pill),
                        ),
                      ),
                      onPressed: () => Navigator.of(ctx).pop(
                        const NewJobPopupResult(
                          action: NewJobPopupAction.acknowledge,
                        ),
                      ),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          AppStrings.t('Acknowledge', 'รับทราบ', 'Faham'),
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: SizedBox(
                    height: 42,
                    child: TextButton(
                      key: const Key('new-job-popup-dismiss'),
                      onPressed: () => Navigator.of(ctx).pop(
                        const NewJobPopupResult(
                          action: NewJobPopupAction.later,
                        ),
                      ),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          AppStrings.t('Later', 'ภายหลัง', 'Kemudian'),
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ],
    ),
  );
  return res ?? const NewJobPopupResult(action: NewJobPopupAction.later);
}
