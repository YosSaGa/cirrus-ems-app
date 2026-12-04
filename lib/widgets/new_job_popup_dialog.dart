import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/app_strings.dart';
import '../services/app_preferences_service.dart';
import '../services/technician_service.dart';
import '../theme/app_theme.dart';

/// Displays an in-app pop-up dialog when one or more new jobs are assigned
/// to the technician. Returns the selected [TechnicianJob] if the user taps
/// `View Job`, or `null` if dismissed.
Future<TechnicianJob?> showNewJobPopupDialog(
  BuildContext context, {
  required List<TechnicianJob> jobs,
  required bool hasScannedAttendanceToday,
  bool existingJobs = false,
}) {
  if (jobs.isEmpty) return Future<TechnicianJob?>.value(null);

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

  return showDialog<TechnicianJob?>(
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
        TextButton(
          key: const Key('new-job-popup-dismiss'),
          onPressed: () => Navigator.of(ctx).pop(null),
          child: Text(
            AppStrings.t('Later', 'ไว้ทีหลัง', 'Kemudian'),
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: AppColors.textSecondary,
            ),
          ),
        ),
        FilledButton(
          key: const Key('new-job-popup-view'),
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.neutral,
            foregroundColor: AppColors.onNeutral,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.pill),
            ),
          ),
          onPressed: () => Navigator.of(ctx).pop(primary),
          child: Text(
            AppStrings.t('View Job', 'ดูงานนี้', 'Lihat Kerja'),
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
        ),
      ],
    ),
  );
}
