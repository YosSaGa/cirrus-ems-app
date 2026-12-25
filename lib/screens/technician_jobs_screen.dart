import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/app_strings.dart';
import '../services/auth_service.dart';
import '../services/technician_service.dart';
import '../theme/app_theme.dart';
import '../widgets/ambient_panel.dart';
import '../widgets/shimmer_box.dart';
import 'technician_history_screen.dart';
import 'technician_schedule_screen.dart';

({String date, String? time, bool zoned})? _parseScheduleMoment(String raw) {
  final value = raw.trim();
  final dateMatch = RegExp(r'^(\d{4})-(\d{2})-(\d{2})').firstMatch(value);
  if (dateMatch == null) return null;
  final year = int.parse(dateMatch[1]!);
  final month = int.parse(dateMatch[2]!);
  final day = int.parse(dateMatch[3]!);
  final calendarDate = DateTime.utc(year, month, day);
  if (calendarDate.year != year || calendarDate.month != month || calendarDate.day != day) {
    return null;
  }
  final clockMatch = RegExp(r'[Tt ](\d{2}):(\d{2})(?::(\d{2}))?').firstMatch(value);
  if (clockMatch != null &&
      (int.parse(clockMatch[1]!) > 23 ||
          int.parse(clockMatch[2]!) > 59 ||
          (clockMatch[3] != null && int.parse(clockMatch[3]!) > 59))) {
    return null;
  }
  final parsed = DateTime.tryParse(value);
  if (parsed == null) return null;
  final hasTime = clockMatch != null;
  final zoned = hasTime && RegExp(r'(?:[zZ]|[+-]\d{2}:?\d{2})$').hasMatch(value);
  final shown = zoned ? parsed.toUtc().add(const Duration(hours: 7)) : parsed;
  final time = hasTime
      ? '${shown.hour.toString().padLeft(2, '0')}:${shown.minute.toString().padLeft(2, '0')}'
      : null;
  return (date: AppStrings.formatShortDate(shown), time: time, zoned: zoned);
}

String _formatJobSchedule(String? start, String? end) {
  final first = (start ?? '').trim();
  final last = (end ?? '').trim();
  if (first.isEmpty && last.isEmpty) {
    return AppStrings.t('Not specified', 'ไม่ระบุ', 'Tidak dinyatakan');
  }
  final a = first.isEmpty ? null : _parseScheduleMoment(first);
  final b = last.isEmpty ? null : _parseScheduleMoment(last);
  String zone(bool zoned) => zoned
      ? ' (UTC+7)'
      : AppStrings.t(' (time zone not specified)', ' (ไม่ระบุเขตเวลา)', ' (zon masa tidak dinyatakan)');
  String show(String raw, ({String date, String? time, bool zoned})? item) {
    if (item == null) return raw;
    if (item.time == null) return item.date;
    return '${item.date} · ${item.time}${zone(item.zoned)}';
  }
  if (a != null && b != null && a.date == b.date &&
      a.time != null && b.time != null && a.zoned == b.zoned) {
    return '${a.date} · ${a.time}–${b.time}${zone(a.zoned)}';
  }
  if (first.isEmpty) return show(last, b);
  if (last.isEmpty) return show(first, a);
  return '${show(first, a)} → ${show(last, b)}';
}

List<String> _parseCrewNames(String? raw) {
  if (raw == null || raw.trim().isEmpty) return const [];
  final seen = <String>{};
  final names = <String>[];
  for (final part in raw.split(',')) {
    final trimmed = part.trim();
    if (trimmed.isEmpty) continue;
    final key = trimmed.toLowerCase();
    if (seen.add(key)) names.add(trimmed);
  }
  return names;
}

String _formatCompactCrew(List<String> names) {
  if (names.isEmpty) return '';
  if (names.length <= 2) return names.join(', ');
  return '${names[0]}, ${names[1]} +${names.length - 2}';
}

/// Result returned from [TechnicianJobsScreen] / [TechnicianJobDetailScreen].
class TechnicianJobSelectionResult {
  const TechnicianJobSelectionResult._({this.job, this.cleared = false});

  factory TechnicianJobSelectionResult.selected(TechnicianJob job) =>
      TechnicianJobSelectionResult._(job: job);

  factory TechnicianJobSelectionResult.cleared() =>
      const TechnicianJobSelectionResult._(cleared: true);

  final TechnicianJob? job;
  final bool cleared;
}

/// Full-page list of all Job Codes for Technician / Admin mode.
/// Jobs assigned to the logged-in user (`isMine == true`) are highlighted and
/// pinned at the top; tapping any job opens [TechnicianJobDetailScreen].
class TechnicianJobsScreen extends StatefulWidget {
  const TechnicianJobsScreen({
    super.key,
    required this.jobs,
    this.selectedJobId,
    this.activeJobIds = const <String>{},
    this.alreadyClockedIn,
    this.nowProvider,
  });

  final List<TechnicianJob> jobs;
  final String? selectedJobId;
  final Set<String> activeJobIds;
  final bool? alreadyClockedIn;
  final DateTime Function()? nowProvider;

  @override
  State<TechnicianJobsScreen> createState() => _TechnicianJobsScreenState();
}

class _TechnicianJobsScreenState extends State<TechnicianJobsScreen> with WidgetsBindingObserver {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';
  String _statusFilter = 'all'; // 'all' | 'in_progress' | 'scheduled'
  bool _navigating = false;
  List<Map<String, dynamic>> _returnedReports = const [];
  Timer? _returnedTimer;
  bool _loadingReturned = false;
  bool _returnedError = false;
  bool _awaitingFirstReports = true;
  bool _appResumed = true;
  bool _reloadReturned = false;
  int _returnedGeneration = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadReturnedReports();
    _returnedTimer = Timer.periodic(const Duration(seconds: 10), (_) => _loadReturnedReports());
  }

  Future<void> _loadReturnedReports() async {
    if (!_appResumed) return;
    if (_loadingReturned) {
      _reloadReturned = true;
      return;
    }
    _loadingReturned = true;
    final generation = _returnedGeneration;
    try {
      final reports = await TechnicianService.getReturnedReportsWithJobCodes();
      if (mounted && generation == _returnedGeneration) setState(() { _returnedReports = reports; _returnedError = false; });
    } catch (_) {
      if (mounted && generation == _returnedGeneration) setState(() => _returnedError = true);
    } finally {
      _loadingReturned = false;
      if (mounted && generation == _returnedGeneration) _awaitingFirstReports = false;
      if (mounted && _reloadReturned) {
        _reloadReturned = false;
        unawaited(_loadReturnedReports());
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _appResumed = state == AppLifecycleState.resumed;
    if (_appResumed) _loadReturnedReports();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _returnedTimer?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  List<TechnicianJob> get _filtered {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return widget.jobs;
    return widget.jobs
        .where((j) {
          return j.jobCode.toLowerCase().contains(q) ||
              j.title.toLowerCase().contains(q) ||
              j.description.toLowerCase().contains(q) ||
              (j.vesselName?.toLowerCase().contains(q) ?? false) ||
              (j.projectName?.toLowerCase().contains(q) ?? false) ||
              (j.assignedToName?.toLowerCase().contains(q) ?? false);
        })
        .toList(growable: false);
  }

  Future<bool> _confirmSelectJob(
    BuildContext context,
    TechnicianJob job,
  ) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        key: const Key('confirm-job-selection-dialog'),
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        titlePadding: const EdgeInsets.fromLTRB(22, 16, 12, 8),
        actionsPadding: const EdgeInsets.fromLTRB(20, 4, 20, 18),
        title: Row(
          children: [
            Expanded(
              child: Text(
                AppStrings.t(
                  'Confirm Job Selection',
                  'ยืนยันการเลือกงาน',
                  'Sahkan Pilihan Kerja',
                ),
                style: TextStyle(
                  color: AppColors.neutral,
                  fontWeight: FontWeight.w800,
                  fontSize: 18,
                ),
              ),
            ),
            IconButton(
              key: const Key('close-select-job-dialog-button'),
              icon: Icon(Icons.close_rounded, color: AppColors.textSecondary),
              visualDensity: VisualDensity.compact,
              onPressed: () => Navigator.of(dialogCtx).pop(false),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              AppStrings.t(
                'Are you sure you want to work on this job?',
                'ท่านต้องการเลือกทำงานนี้ใช่ไหม?',
                'Adakah anda pasti mahu memilih kerja ini?',
              ),
              style: TextStyle(fontSize: 14, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.primary,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.cardBorder),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    job.jobCode,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: AppColors.neutral,
                    ),
                  ),
                  if (job.vesselName != null && job.vesselName!.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.secondary.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.directions_boat_rounded,
                            size: 14,
                            color: AppColors.neutral,
                          ),
                          const SizedBox(width: 5),
                          Flexible(
                            child: Text(
                              job.vesselName!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800,
                                color: AppColors.neutral,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (job.title.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      job.title,
                      style: TextStyle(
                        fontSize: 13.5,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
        actions: [
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 46,
                  child: OutlinedButton(
                    key: const Key('cancel-select-job-button'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.neutral,
                      side: BorderSide(color: AppColors.cardBorder, width: 1.3),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                      ),
                    ),
                    onPressed: () => Navigator.of(dialogCtx).pop(false),
                    child: Text(
                      AppStrings.t('No', 'ไม่ใช่', 'Tidak'),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: SizedBox(
                  height: 46,
                  child: FilledButton(
                    key: const Key('confirm-select-job-button'),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.neutral,
                      foregroundColor: AppColors.onNeutral,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                      ),
                    ),
                    onPressed: () => Navigator.of(dialogCtx).pop(true),
                    child: Text(
                      AppStrings.t(
                        'Yes, Select',
                        'ใช่, เลือกงานนี้',
                        'Ya, Pilih',
                      ),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
    return result == true;
  }

  Future<void> _openDetail(TechnicianJob job, BuildContext cardContext) async {
    if (_navigating) return;
    _navigating = true;
    HapticFeedback.selectionClick();
    try {
      final navigator = Navigator.of(context);
      final card = cardContext.findRenderObject() as RenderBox;
      final overlay = navigator.overlay!.context.findRenderObject() as RenderBox;
      final origin = card.localToGlobal(Offset.zero, ancestor: overlay) & card.size;
      final reduceMotion = MediaQuery.disableAnimationsOf(context);
      final result = await navigator
          .push<TechnicianJobSelectionResult>(
            PageRouteBuilder(
              transitionDuration: reduceMotion ? Duration.zero : const Duration(milliseconds: 340),
              reverseTransitionDuration: reduceMotion ? Duration.zero : const Duration(milliseconds: 240),
              transitionsBuilder: (context, animation, _, child) =>
                  MediaQuery.disableAnimationsOf(context) ? child : ClipRRect(
                    clipper: _JobCardReveal(origin, animation),
                    child: child,
                  ),
              pageBuilder: (_, _, _) => TechnicianJobDetailScreen(
                job: job,
                isSelected: widget.selectedJobId == job.id,
                isActive: widget.activeJobIds.contains(job.id),
                alreadyClockedIn: widget.alreadyClockedIn,
                nowProvider: widget.nowProvider,
                returnedReportId: _returnedReportIdForJob(job.id),
              ),
            ),
          );
      if (result != null && mounted) {
        Navigator.of(context).pop(result);
      }
    } finally {
      if (mounted) _navigating = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final returned = _returnedReports.where((report) {
      final q = _query.trim().toLowerCase();
      if (q.isEmpty) return true;
      return [report['displayJobCode'], report['jobCode'], report['displayJobTitle'], report['workDescription']]
          .any((value) => value?.toString().toLowerCase().contains(q) ?? false);
    }).toList();
    final returnedJobIds = <String>{
      for (final report in _returnedReports)
        for (final key in const [
          'workOrderId',
          'work_order_id',
          'scheduledJobId',
          'scheduled_job_id',
          'jobId',
        ])
          if ((report[key]?.toString().trim() ?? '').isNotEmpty)
            report[key].toString().trim(),
    };
    final openMatchingQuery = _filtered
        .where(
          (j) =>
              !j.isSubmittedAwaitingClose &&
              !j.isClosedOnBackend &&
              !j.hasReturnedRevision &&
              !returnedJobIds.contains(j.id),
        )
        .toList(growable: false);
    final allCount = openMatchingQuery.length + returned.length;
    final inProgressCount = openMatchingQuery
        .where((j) => j.status.trim().toLowerCase() == 'in_progress')
        .length;
    final scheduledCount = openMatchingQuery
        .where((j) => j.status.trim().toLowerCase() == 'scheduled')
        .length;

    final filteredByStatus = _statusFilter == 'all'
        ? openMatchingQuery
        : openMatchingQuery
              .where((j) => j.status.trim().toLowerCase() == _statusFilter)
              .toList(growable: false);

    final myJobs = filteredByStatus
        .where((j) => j.isMine)
        .toList(growable: false);
    final myActiveJobs = myJobs
        .where((j) => widget.activeJobIds.contains(j.id))
        .toList(growable: false);
    final myAvailableJobs = myJobs
        .where((j) => !widget.activeJobIds.contains(j.id))
        .toList(growable: false);
    final otherJobs = filteredByStatus
        .where((j) => !j.isMine)
        .toList(growable: false);
    final refNow = widget.nowProvider?.call();
    final upcomingJobs = myAvailableJobs
        .where((j) => j.isUpcoming(now: refNow))
        .toList(growable: false);
    final upcomingIds = {for (final j in upcomingJobs) j.id};
    final scheduledTodayJobs = myAvailableJobs
        .where(
          (j) => !upcomingIds.contains(j.id) && j.isScheduledToday(now: refNow),
        )
        .toList(growable: false);
    final scheduledTodayIds = {for (final j in scheduledTodayJobs) j.id};
    final inProgressJobs = myAvailableJobs
        .where(
          (j) =>
              !upcomingIds.contains(j.id) &&
              !scheduledTodayIds.contains(j.id) &&
              j.status.trim().toLowerCase() == 'in_progress',
        )
        .toList(growable: false);
    final scheduledJobs = myAvailableJobs
        .where(
          (j) =>
              !upcomingIds.contains(j.id) &&
              !scheduledTodayIds.contains(j.id) &&
              j.status.trim().toLowerCase() == 'scheduled',
        )
        .toList(growable: false);
    final otherAssignedJobs = myAvailableJobs
        .where(
          (j) =>
              !upcomingIds.contains(j.id) &&
              !scheduledTodayIds.contains(j.id) &&
              !{'in_progress', 'scheduled'}
                  .contains(j.status.trim().toLowerCase()),
        )
        .toList(growable: false);

    return Scaffold(
      backgroundColor: AppColors.primary,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        elevation: 0,
        title: Text(
          AppStrings.t(
            'All Job Codes',
            'รายการ Job Code ทั้งหมด',
            'Semua Kod Kerja',
          ),
          style: TextStyle(
            color: AppColors.neutral,
            fontWeight: FontWeight.w800,
          ),
        ),
        actions: [
          IconButton(
            key: const Key('jobs-open-schedule-button'),
            tooltip: AppStrings.t('Work Schedule', 'ตารางงานช่าง', 'Jadual Kerja'),
            onPressed: () async {
              if (_navigating) return;
              _navigating = true;
              try {
                final nav = Navigator.of(context);
                final picked = await nav.push<TechnicianJob>(
                  MaterialPageRoute(
                    builder: (_) => TechnicianScheduleScreen(
                      jobs: widget.jobs,
                      activeJobId: widget.selectedJobId,
                      alreadyClockedIn: widget.alreadyClockedIn ?? false,
                    ),
                  ),
                );
                if (picked != null && mounted) {
                  nav.pop(TechnicianJobSelectionResult.selected(picked));
                }
              } finally {
                if (mounted) _navigating = false;
              }
            },
            icon: Icon(Icons.calendar_month_rounded, color: AppColors.neutral),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              child: TextField(
                controller: _searchController,
                onChanged: (v) => setState(() => _query = v),
                decoration: InputDecoration(
                  hintText: AppStrings.t(
                    'Search job code, vessel, title, or technician...',
                    'ค้นหารหัสงาน ชื่อเรือ ชื่องาน หรือชื่อช่าง...',
                    'Cari kod kerja, kapal, tajuk, atau juruteknik...',
                  ),
                  prefixIcon: Icon(
                    Icons.search,
                    color: AppColors.textSecondary,
                  ),
                  suffixIcon: _query.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.close, size: 18),
                          onPressed: () {
                            _searchController.clear();
                            setState(() => _query = '');
                          },
                        )
                      : null,
                  filled: true,
                  fillColor: AppColors.surface,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppRadius.input),
                    borderSide: BorderSide(color: AppColors.cardBorder),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppRadius.input),
                    borderSide: BorderSide(color: AppColors.cardBorder),
                  ),
                ),
              ),
            ),
            SizedBox(
              width: double.infinity,
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                child: Row(
                children: [
                  _statusFilterChip(
                    key: const Key('job-filter-all'),
                    value: 'all',
                    label: AppStrings.t(
                      'All ($allCount)',
                      'ทั้งหมด ($allCount)',
                      'Semua ($allCount)',
                    ),
                    activeBg: AppColors.neutral,
                    activeFg: AppColors.onNeutral,
                  ),
                  const SizedBox(width: 8),
                  _statusFilterChip(
                    key: const Key('job-filter-in-progress'),
                    value: 'in_progress',
                    label: AppStrings.t(
                      'In Progress ($inProgressCount)',
                      'กำลังทำ ($inProgressCount)',
                      'Sedang berjalan ($inProgressCount)',
                    ),
                    dotColor: AppColors.secondary,
                    activeBg: AppColors.secondary,
                    activeFg: const Color(0xFF0A2433),
                  ),
                  const SizedBox(width: 8),
                  _statusFilterChip(
                    key: const Key('job-filter-scheduled'),
                    value: 'scheduled',
                    label: AppStrings.t(
                      'Scheduled ($scheduledCount)',
                      'ตามกำหนดการ ($scheduledCount)',
                      'Dijadualkan ($scheduledCount)',
                    ),
                    dotColor: AppColors.info,
                    activeBg: AppColors.infoContainer,
                    activeFg: AppColors.onInfoContainer,
                  ),
                  const SizedBox(width: 8),
                  _statusFilterChip(
                    key: const Key('job-filter-returned'), value: 'returned',
                    label: AppStrings.t('Needs revision (${returned.length})', 'ตีกลับแก้ไข (${returned.length})', 'Perlu pembetulan (${returned.length})'),
                    dotColor: AppColors.warning, activeBg: AppColors.warningContainer,
                    activeFg: AppColors.onWarningContainer,
                  ),
                ],
              ),
              ),
            ),
            Expanded(
              child: TweenAnimationBuilder<double>(
                key: ValueKey(_statusFilter),
                duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 220),
                tween: Tween(begin: 12, end: 0),
                curve: Curves.easeOutCubic,
                builder: (_, offset, child) => Transform.translate(offset: Offset(0, offset), child: child),
                child: ListView(
                key: PageStorageKey('jobs-$_statusFilter'),
                cacheExtent: 600,
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                children: [
                  if (_returnedError)
                    TextButton.icon(onPressed: _loadReturnedReports, icon: const Icon(Icons.refresh), label: Text(AppStrings.t('Could not load returned reports. Retry', 'โหลดงานตีกลับไม่ได้ กดเพื่อลองใหม่', 'Tidak dapat memuatkan laporan. Cuba lagi'))),
                  if ((_statusFilter == 'all' || _statusFilter == 'returned') && returned.isNotEmpty) ...[
                    _statusGroupHeader(
                      AppStrings.t(
                        'NEEDS REVISION (${returned.length})',
                        'งานเก่ารอแก้ไขรายงาน (${returned.length})',
                        'PERLU PEMBETULAN (${returned.length})',
                      ),
                      color: AppColors.warning,
                      icon: Icons.edit_note_rounded,
                    ),
                    const SizedBox(height: 4),
                    Padding(
                      padding: const EdgeInsets.only(left: 2, bottom: 8),
                      child: Text(
                        AppStrings.t(
                          'No need to check in again — edit and resubmit the existing report below.',
                          'ไม่ต้องกด Check-in ใหม่ — แตะแก้ไขและส่งรายงานเดิมด้านล่างได้เลย',
                          'Tidak perlu daftar masuk semula — edit dan hantar semula laporan sedia ada di bawah.',
                        ),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                    for (final report in returned)
                      Card(
                        color: AppColors.warningContainer,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(AppRadius.surface),
                          side: BorderSide(color: AppColors.warning.withValues(alpha: 0.45)),
                        ),
                        child: InkWell(
                          key: Key('returned-report-${report['id']}'),
                          borderRadius: BorderRadius.circular(AppRadius.surface),
                          onTap: () => _openReturnedReportEditor(report),
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Icon(
                                      Icons.assignment_late_outlined,
                                      color: AppColors.onWarningContainer,
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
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
                                              color:
                                                  AppColors.onWarningContainer,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            _revisionPreview(report),
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              color:
                                                  AppColors.onWarningContainer,
                                              fontSize: 13,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Icon(
                                      Icons.chevron_right,
                                      color: AppColors.onWarningContainer,
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        AppStrings.t(
                                          'Do not check in again',
                                          'ไม่ต้องกด Check-in ใหม่',
                                          'Tidak perlu daftar masuk semula',
                                        ),
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.onWarningContainer
                                              .withValues(alpha: 0.85),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    FilledButton.icon(
                                      key: Key(
                                        'returned-report-edit-btn-${report['id']}',
                                      ),
                                      style: FilledButton.styleFrom(
                                        backgroundColor: AppColors.neutral,
                                        foregroundColor: AppColors.onNeutral,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 8,
                                        ),
                                        minimumSize: const Size(0, 36),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            AppRadius.pill,
                                          ),
                                        ),
                                      ),
                                      onPressed: () =>
                                          _openReturnedReportEditor(report),
                                      icon: const Icon(
                                        Icons.edit_outlined,
                                        size: 15,
                                      ),
                                      label: Text(
                                        AppStrings.t(
                                          'Edit returned report',
                                          'แก้ไขรายงานที่ถูกตีกลับ',
                                          'Edit laporan dipulangkan',
                                        ),
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    const SizedBox(height: 16),
                  ],
                  if (myJobs.isNotEmpty) ...[
                    _sectionHeader(
                      AppStrings.t(
                        'ASSIGNED TO YOU (${myJobs.length})',
                        'งานที่มอบหมายให้คุณ (${myJobs.length})',
                        'TUGASAN ANDA (${myJobs.length})',
                      ),
                      accent: true,
                    ),
                    const SizedBox(height: 8),
                    if (scheduledTodayJobs.isNotEmpty) ...[
                      _statusGroupHeader(
                        AppStrings.t(
                          "TODAY'S JOBS (${scheduledTodayJobs.length})",
                          'งานวันนี้ (${scheduledTodayJobs.length})',
                          'KERJA HARI INI (${scheduledTodayJobs.length})',
                        ),
                        color: AppColors.secondary,
                        icon: Icons.today_rounded,
                      ),
                      const SizedBox(height: 8),
                      for (final job in scheduledTodayJobs) _jobTile(job),
                    ],
                    if (inProgressJobs.isNotEmpty) ...[
                      _statusGroupHeader(
                        AppStrings.t('IN PROGRESS (${inProgressJobs.length})', 'งานที่กำลังทำ (${inProgressJobs.length})', 'SEDANG BERJALAN (${inProgressJobs.length})'),
                        color: const Color(0xFF0F766E),
                        icon: Icons.play_circle_filled_rounded,
                      ),
                      const SizedBox(height: 8),
                      for (final job in inProgressJobs) _jobTile(job),
                    ],
                    if (scheduledJobs.isNotEmpty) ...[
                      _statusGroupHeader(
                        AppStrings.t('SCHEDULED (${scheduledJobs.length})', 'งานตามกำหนดการ (${scheduledJobs.length})', 'DIJADUALKAN (${scheduledJobs.length})'),
                        color: AppColors.info,
                        icon: Icons.schedule_rounded,
                      ),
                      const SizedBox(height: 8),
                      for (final job in scheduledJobs) _jobTile(job),
                    ],
                    if (otherAssignedJobs.isNotEmpty) ...[
                      _statusGroupHeader(
                        AppStrings.t('OTHER ASSIGNED JOBS (${otherAssignedJobs.length})', 'งานอื่นที่มอบหมาย (${otherAssignedJobs.length})', 'TUGASAN LAIN (${otherAssignedJobs.length})'),
                        color: AppColors.textSecondary,
                        icon: Icons.work_outline_rounded,
                      ),
                      const SizedBox(height: 8),
                      for (final job in otherAssignedJobs) _jobTile(job),
                    ],
                    if (upcomingJobs.isNotEmpty) ...[
                      _statusGroupHeader(
                        AppStrings.t(
                          'UPCOMING · NOT YET OPEN (${upcomingJobs.length})',
                          'งานล่วงหน้า · ยังไม่ถึงกำหนด (${upcomingJobs.length})',
                          'AKAN DATANG · BELUM DIBUKA (${upcomingJobs.length})',
                        ),
                        color: AppColors.textSecondary,
                        icon: Icons.lock_clock_rounded,
                      ),
                      const SizedBox(height: 8),
                      for (final job in upcomingJobs) _jobTile(job),
                    ],
                    const SizedBox(height: 16),
                  ],
                  if (myActiveJobs.isNotEmpty) ...[
                    _statusGroupHeader(
                      AppStrings.t(
                        'CURRENTLY ON SITE (${myActiveJobs.length})',
                        'กำลังปฏิบัติงานอยู่ (${myActiveJobs.length})',
                        'SEDANG AKTIF (${myActiveJobs.length})',
                      ),
                      color: AppColors.secondary,
                      icon: Icons.play_circle_filled_rounded,
                    ),
                    const SizedBox(height: 8),
                    for (final job in myActiveJobs) _jobTile(job),
                    const SizedBox(height: 16),
                  ],
                  if (otherJobs.isNotEmpty) ...[
                    _sectionHeader(
                      AppStrings.t(
                        'OTHER JOBS (${otherJobs.length})',
                        'งานอื่นในระบบ (${otherJobs.length})',
                        'KERJA LAIN (${otherJobs.length})',
                      ),
                    ),
                    const SizedBox(height: 8),
                    for (final job in otherJobs) _jobTile(job),
                    const SizedBox(height: 16),
                  ],
                  if (_awaitingFirstReports && myJobs.isEmpty && otherJobs.isEmpty &&
                      {'returned', 'all'}.contains(_statusFilter))
                    const ShimmerCardSkeleton(height: 88)
                  else if (myJobs.isEmpty && otherJobs.isEmpty && (returned.isEmpty || !{'all', 'returned'}.contains(_statusFilter)))
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 28),
                      child: Container(
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          border: Border.all(color: AppColors.cardBorder),
                          borderRadius: BorderRadius.circular(AppRadius.surface),
                        ),
                        child: Column(
                          children: [
                            Icon(
                              _query.trim().isNotEmpty
                                  ? Icons.search_off_rounded
                                  : _statusFilter == 'returned'
                                      ? Icons.assignment_turned_in_outlined
                                      : Icons.work_outline_rounded,
                              size: 32,
                              color: AppColors.textSecondary,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              _query.trim().isNotEmpty
                                  ? AppStrings.t('No matching jobs found.', 'ไม่พบงานที่ค้นหา', 'Tiada kerja yang sepadan.')
                                  : _statusFilter == 'returned'
                                      ? (_returnedError
                                          ? AppStrings.t('Returned reports could not be loaded.', 'โหลดรายงานตีกลับไม่ได้', 'Laporan yang dipulangkan tidak dapat dimuatkan.')
                                          : AppStrings.t('No reports need revision.', 'ไม่มีรายงานที่รอแก้ไข', 'Tiada laporan yang perlu dibetulkan.'))
                                      : _statusFilter != 'all'
                                          ? AppStrings.t('No jobs with this status.', 'ไม่มีงานในสถานะนี้', 'Tiada kerja dengan status ini.')
                                          : AppStrings.t(
                                              'No open jobs right now. Completed jobs are in Job & Report History.',
                                              'ไม่มีงานค้างในตอนนี้ ดูงานที่ทำเสร็จแล้วได้ในประวัติงานและรายงาน',
                                              'Tiada kerja terbuka buat masa ini. Kerja selesai ada di Sejarah Kerja & Laporan.',
                                            ),
                              textAlign: TextAlign.center,
                              style: TextStyle(color: AppColors.textSecondary),
                            ),
                            if (_query.trim().isNotEmpty || _statusFilter != 'all') ...[
                              const SizedBox(height: 8),
                              TextButton(
                                onPressed: () {
                                  _searchController.clear();
                                  setState(() {
                                    _query = '';
                                    _statusFilter = 'all';
                                  });
                                },
                                child: Text(AppStrings.t('Show all jobs', 'แสดงงานทั้งหมด', 'Tunjukkan semua kerja')),
                              ),
                            ],
                          ],
                        ),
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
  }

  String? _returnedReportIdForJob(String jobId) {
    for (final report in _returnedReports) {
      for (final key in const [
        'workOrderId',
        'work_order_id',
        'scheduledJobId',
        'scheduled_job_id',
        'jobId',
      ]) {
        if (report[key]?.toString().trim() == jobId) {
          final id = report['id']?.toString().trim();
          if (id != null && id.isNotEmpty) return id;
        }
      }
    }
    return null;
  }

  Future<void> _openReturnedReportEditor(Map<String, dynamic> report) async {
    final submitted = await Navigator.of(context).push(
      MaterialPageRoute<bool>(
        builder: (_) =>
            TechnicianHistoryScreen(revisionReportId: report['id'].toString()),
      ),
    );
    if (!mounted) return;
    if (submitted == true) {
      setState(() {
        _returnedGeneration++;
        _returnedReports = _returnedReports
            .where((entry) => entry['id'] != report['id'])
            .toList();
      });
    }
    _loadReturnedReports();
  }

  String _revisionPreview(Map<String, dynamic> report) {
    final description = report['workDescription']?.toString() ?? '';
    final marker = TechnicianService.revisionFeedbackMarker;
    final index = description.lastIndexOf(marker);
    if (index >= 0) {
      final feedback = description.substring(index + marker.length).trim();
      if (feedback.isNotEmpty) return feedback;
    }
    return report['displayJobTitle']?.toString() ??
        AppStrings.t('Tap to review and edit', 'แตะเพื่อดูและแก้ไขรายงาน', 'Ketik untuk menyemak dan mengedit');
  }

  Widget _statusFilterChip({
    required Key key,
    required String value,
    required String label,
    Color? dotColor,
    required Color activeBg,
    required Color activeFg,
  }) {
    final selected = _statusFilter == value;
    return Semantics(
      selected: selected,
      button: true,
      child: InkWell(
      key: key,
      borderRadius: BorderRadius.circular(AppRadius.pill),
      onTap: () {
        HapticFeedback.selectionClick();
        setState(() => _statusFilter = selected ? 'all' : value);
      },
      child: AnimatedContainer(
        duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 160),
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? activeBg : AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.pill),
          border: Border.all(
            color: selected ? activeBg : AppColors.cardBorder,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (dotColor != null && !selected) ...[
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: dotColor,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
            ],
            Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
                color: selected ? activeFg : AppColors.neutral,
              ),
            ),
          ],
        ),
      ),
      ),
    );
  }

  Widget _statusGroupHeader(
    String title, {
    required Color color,
    required IconData icon,
  }) {
    return Padding(
      padding: const EdgeInsets.only(top: 6, bottom: 2),
      child: Row(
        children: [
          Icon(icon, size: 15, color: color),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: color,
                letterSpacing: 0.4,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _priorityPill(String priority, {bool onDark = true}) {
    final p = priority.trim().toLowerCase();
    final Color tint;
    final Color textColor;
    switch (p) {
      case 'urgent':
      case 'critical':
        tint = const Color(0xFFEF4444);
        textColor = onDark ? Colors.red.shade100 : const Color(0xFFB91C1C);
        break;
      case 'high':
        tint = const Color(0xFFF97316);
        textColor = onDark ? Colors.orange.shade100 : const Color(0xFFC2410C);
        break;
      case 'medium':
        tint = const Color(0xFF38BDF8);
        textColor = onDark ? Colors.lightBlue.shade100 : const Color(0xFF0369A1);
        break;
      default:
        tint = onDark ? Colors.white : AppColors.neutral;
        textColor = onDark
            ? Colors.white.withValues(alpha: 0.9)
            : AppColors.textSecondary;
    }
    final hasAccent =
        p == 'urgent' || p == 'critical' || p == 'high' || p == 'medium';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: tint.withValues(alpha: hasAccent ? (onDark ? 0.24 : 0.14) : 0.10),
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: hasAccent
            ? Border.all(color: tint.withValues(alpha: onDark ? 0.85 : 0.55))
            : null,
      ),
      child: Text(
        priority.toUpperCase(),
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w800,
          color: textColor,
        ),
      ),
    );
  }

  Widget _sectionHeader(String title, {bool accent = false}) => Row(
    children: [
      if (accent) ...[
        Icon(Icons.star_rounded, size: 16, color: AppColors.secondary),
        const SizedBox(width: 6),
      ],
      Text(
        title,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.5,
          color: accent ? AppColors.neutral : AppColors.textSecondary,
        ),
      ),
    ],
  );

  Widget _jobTile(TechnicianJob job) => Builder(
    key: ValueKey((job.jobSource, job.id)),
    builder: (cardContext) => _buildJobTile(job, cardContext),
  );

  Widget _buildJobTile(TechnicianJob job, BuildContext cardContext) {
    final isSelected = widget.selectedJobId == job.id;
    final isMine = job.isMine;

    if (!isMine) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 7),
        child: Material(
          color: AppColors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: AppColors.cardBorder),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            key: Key('job-item-${job.jobCode}'),
            onTap: () => _openDetail(job, cardContext),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: AppColors.neutral.withValues(alpha: 0.06),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      Icons.assignment_outlined,
                      size: 16,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              job.jobCode,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: AppColors.neutral,
                              ),
                            ),
                            if (job.assignedToName != null &&
                                job.assignedToName!.isNotEmpty) ...[
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  '· ${_formatCompactCrew(_parseCrewNames(job.assignedToName))}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        if (job.title.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            job.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                        if (job.vesselName != null &&
                            job.vesselName!.isNotEmpty) ...[
                          const SizedBox(height: 5),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.neutral,
                              borderRadius: BorderRadius.circular(
                                AppRadius.pill,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.directions_boat_rounded,
                                  size: 14,
                                  color: AppColors.secondary,
                                ),
                                const SizedBox(width: 5),
                                Flexible(
                                  child: Text(
                                    job.vesselName!,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.onNeutral,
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
                  const SizedBox(width: 4),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 18,
                    color: AppColors.textSecondary,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    final isAlreadyActive = widget.activeJobIds.contains(job.id);
    final isUpcomingJob = job.isUpcoming(now: widget.nowProvider?.call());
    final isInProgress = job.status.trim().toLowerCase() == 'in_progress';
    final isScheduled = job.status.trim().toLowerCase() == 'scheduled';

    Future<void> handleJobTap() async {
      if (_navigating) return;
      if (isUpcomingJob) {
        await _openDetail(job, cardContext);
        return;
      }
      if (isAlreadyActive) {
        ScaffoldMessenger.of(context)
          ..clearSnackBars()
          ..showSnackBar(
            SnackBar(
              behavior: SnackBarBehavior.floating,
              content: Text(
                AppStrings.t(
                  '${job.jobCode} is already active on site.',
                  'งาน ${job.jobCode} กำลังปฏิบัติงานอยู่แล้ว',
                  '${job.jobCode} sedang aktif bertugas.',
                ),
              ),
            ),
          );
        await _openDetail(job, cardContext);
        return;
      }
      if (isSelected && job.jobSource != 'scheduled_job') {
        _navigating = true;
        HapticFeedback.selectionClick();
        Navigator.of(context).pop(TechnicianJobSelectionResult.cleared());
        return;
      }
      if (isInProgress || job.jobSource == 'scheduled_job') {
        await _openDetail(job, cardContext);
        return;
      }
      _navigating = true;
      HapticFeedback.selectionClick();
      try {
        final confirmed = await _confirmSelectJob(context, job);
        if (confirmed && mounted) {
          Navigator.of(context)
              .pop(TechnicianJobSelectionResult.selected(job));
        }
      } finally {
        if (mounted) _navigating = false;
      }
    }

    Future<void> handleDetailsTap() async {
      await _openDetail(job, cardContext);
    }

    final statusLabel = switch (job.status.trim().toLowerCase()) {
      'in_progress' => AppStrings.t('In progress', 'กำลังทำ', 'Sedang berjalan'),
      'scheduled' => AppStrings.t('Scheduled', 'ตามกำหนดการ', 'Dijadualkan'),
      _ => job.status.replaceAll('_', ' '),
    }.toUpperCase();
    final headerGradient = isInProgress
        ? const LinearGradient(colors: [Color(0xFF103F49), Color(0xFF0F716C)])
        : isScheduled
            ? LinearGradient(
                colors: [AppColors.infoContainer, AppColors.surface],
              )
            : LinearGradient(
                colors: [
                  AppColors.neutral.withValues(alpha: 0.10),
                  AppColors.neutral.withValues(alpha: 0.06),
                ],
              );
    final headerFg = isInProgress
        ? Colors.white
        : isScheduled
            ? AppColors.onInfoContainer
            : AppColors.neutral;
    final statusIcon = isInProgress
        ? Icons.play_arrow_rounded
        : isScheduled
            ? Icons.schedule_rounded
            : Icons.work_outline_rounded;
    final outerBorder = isSelected
        ? AppColors.secondary
        : isInProgress
            ? const Color(0xFF0F766E).withValues(alpha: 0.35)
            : isScheduled
                ? AppColors.info.withValues(alpha: 0.45)
                : AppColors.cardBorder;

    final startMoment = job.scheduleStart != null
        ? _parseScheduleMoment(job.scheduleStart!)
        : null;
    final endMoment = job.scheduleEnd != null
        ? _parseScheduleMoment(job.scheduleEnd!)
        : null;
    final timeBlockLabel = (startMoment?.time != null)
        ? (endMoment?.time != null
              ? '${startMoment!.time}–${endMoment!.time}'
              : startMoment!.time!)
        : null;
    final timeTint = isInProgress
        ? const Color(0xFF0F766E)
        : isScheduled
            ? AppColors.info
            : AppColors.neutral;

    return RepaintBoundary(
      child: Padding(
        padding: const EdgeInsets.only(bottom: 12),
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: outerBorder,
            width: isSelected ? 2.2 : 1.0,
          ),
          boxShadow: [
            BoxShadow(
              color: (isInProgress
                      ? const Color(0xFF0F766E)
                      : AppColors.neutral)
                  .withValues(alpha: 0.08),
              blurRadius: 14,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(19),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              key: Key('job-item-${job.jobCode}'),
              onTap: handleJobTap,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(gradient: headerGradient),
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              isAlreadyActive
                                  ? Icons.radio_button_checked_rounded
                                  : statusIcon,
                              size: 15,
                              color: headerFg,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              isAlreadyActive
                                  ? AppStrings.t(
                                      'ON SITE',
                                      'กำลังปฏิบัติงาน',
                                      'BERTUGAS',
                                    )
                                  : statusLabel,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: headerFg,
                                letterSpacing: 0.4,
                              ),
                            ),
                          ],
                        ),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            if (isAlreadyActive)
                              Container(
                                key: Key('job-active-badge-${job.jobCode}'),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2.5,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.secondary,
                                  borderRadius: BorderRadius.circular(
                                    AppRadius.pill,
                                  ),
                                ),
                                child: Text(
                                  AppStrings.t(
                                    'ACTIVE',
                                    'กำลังทำอยู่',
                                    'AKTIF',
                                  ),
                                  style: const TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    color: Color(0xFF0A2433),
                                    letterSpacing: 0.3,
                                  ),
                                ),
                              )
                            else if (isUpcomingJob)
                              Container(
                                key: Key('job-upcoming-badge-${job.jobCode}'),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2.5,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.neutral.withValues(
                                    alpha: 0.14,
                                  ),
                                  borderRadius: BorderRadius.circular(
                                    AppRadius.pill,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.lock_outline_rounded,
                                      size: 11,
                                      color: AppColors.textSecondary,
                                    ),
                                    const SizedBox(width: 3),
                                    Text(
                                      AppStrings.t(
                                        'UPCOMING',
                                        'ยังไม่ถึงกำหนด',
                                        'AKAN DATANG',
                                      ),
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w800,
                                        color: AppColors.textSecondary,
                                        letterSpacing: 0.3,
                                      ),
                                    ),
                                  ],
                                ),
                              )
                            else
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2.5,
                                ),
                                decoration: BoxDecoration(
                                  color: isInProgress
                                      ? Colors.white.withValues(alpha: 0.20)
                                      : Colors.white.withValues(alpha: 0.72),
                                  borderRadius: BorderRadius.circular(
                                    AppRadius.pill,
                                  ),
                                ),
                                child: Text(
                                  AppStrings.t(
                                    'YOUR JOB',
                                    'งานของคุณ',
                                    'KERJA ANDA',
                                  ),
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    color: isInProgress
                                        ? Colors.white
                                        : const Color(0xFF193D56),
                                  ),
                                ),
                              ),
                            _priorityPill(job.priority, onDark: isInProgress),
                            if (isSelected)
                              Icon(
                                Icons.check_circle_rounded,
                                size: 18,
                                color: isInProgress
                                    ? Colors.white
                                    : AppColors.secondary,
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 12, 14, 11),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    job.jobCode,
                                    style: TextStyle(
                                      fontSize: 18.5,
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.neutral,
                                      letterSpacing: 0.3,
                                    ),
                                  ),
                                  if (job.vesselName != null &&
                                      job.vesselName!.isNotEmpty) ...[
                                    const SizedBox(height: 4),
                                    Row(
                                      children: [
                                        Icon(
                                          Icons.directions_boat_rounded,
                                          size: 14,
                                          color: AppColors.secondary,
                                        ),
                                        const SizedBox(width: 5),
                                        Expanded(
                                          child: Text(
                                            job.vesselName!,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.w700,
                                              color: AppColors.neutral,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                  if (job.title.isNotEmpty) ...[
                                    const SizedBox(height: 3),
                                    Text(
                                      job.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.neutral.withValues(
                                          alpha: 0.85,
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            if (timeBlockLabel != null) ...[
                              const SizedBox(width: 10),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: timeTint.withValues(alpha: 0.08),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: timeTint.withValues(alpha: 0.25),
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(
                                      startMoment!.date.toUpperCase(),
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w700,
                                        color: timeTint,
                                      ),
                                    ),
                                    const SizedBox(height: 1),
                                    Text(
                                      timeBlockLabel,
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w800,
                                        color: AppColors.neutral,
                                        fontFeatures: const [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ],
                        ),
                        if (job.scheduleStart != null ||
                            job.scheduleEnd != null ||
                            (job.assignedToName != null &&
                                job.assignedToName!.isNotEmpty) ||
                            (job.location != null &&
                                job.location!.isNotEmpty)) ...[
                          const SizedBox(height: 8),
                          if (job.scheduleStart != null ||
                              job.scheduleEnd != null)
                            _compactLightMetaRow(
                              Icons.calendar_today_outlined,
                              _formatJobSchedule(
                                job.scheduleStart,
                                job.scheduleEnd,
                              ),
                            ),
                          if (job.assignedToName != null &&
                              job.assignedToName!.isNotEmpty)
                            _compactLightMetaRow(
                              Icons.people_outline_rounded,
                              _formatCompactCrew(
                                _parseCrewNames(job.assignedToName),
                              ),
                            ),
                          if (job.location != null && job.location!.isNotEmpty)
                            _compactLightMetaRow(
                              Icons.location_on_outlined,
                              job.location!,
                            ),
                        ],
                        Divider(
                          height: 16,
                          thickness: 0.8,
                          color: AppColors.cardBorder.withValues(alpha: 0.75),
                        ),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                isAlreadyActive
                                    ? AppStrings.t(
                                        'Already active · Tap to view',
                                        'กำลังทำอยู่แล้ว · แตะดูรายละเอียด',
                                        'Sudah aktif · Ketik untuk lihat',
                                      )
                                    : isUpcomingJob
                                    ? AppStrings.t(
                                        'Not open yet · Opens at scheduled time',
                                        'ยังไม่ถึงกำหนดรับงาน · เปิดให้เริ่มเมื่อถึงเวลากำหนด',
                                        'Belum dibuka · Dibuka pada masa dijadualkan',
                                      )
                                    : job.jobSource == 'scheduled_job'
                                    ? AppStrings.t(
                                        'Tap for shift details',
                                        'แตะดูรายละเอียดกะงาน',
                                        'Ketik untuk butiran syif',
                                      )
                                    : isSelected
                                        ? AppStrings.t(
                                            'Selected · Tap to unselect',
                                            'เลือกไว้แล้ว · แตะเพื่อยกเลิก',
                                            'Dipilih · Ketik untuk nyahpilih',
                                          )
                                        : AppStrings.t(
                                            'Tap to select for check-in',
                                            'แตะเพื่อเลือกเช็คอินทันที',
                                            'Ketik untuk pilih daftar masuk',
                                          ),
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: job.jobSource == 'scheduled_job'
                                      ? const Color(0xFF0F766E)
                                      : AppColors.textSecondary,
                                ),
                              ),
                            ),
                            InkWell(
                              key: Key('job-details-${job.jobCode}'),
                              borderRadius: BorderRadius.circular(
                                AppRadius.pill,
                              ),
                              onTap: handleDetailsTap,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 9,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.neutral.withValues(
                                    alpha: 0.07,
                                  ),
                                  borderRadius: BorderRadius.circular(
                                    AppRadius.pill,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.info_outline_rounded,
                                      size: 12.5,
                                      color: AppColors.neutral,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      AppStrings.t(
                                        'Details',
                                        'รายละเอียด',
                                        'Butiran',
                                      ),
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.neutral,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(width: 4),
                            Icon(
                              Icons.chevron_right_rounded,
                              size: 18,
                              color: AppColors.textSecondary,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      ),
    );
  }

  Widget _compactLightMetaRow(IconData icon, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Row(
        children: [
          Icon(icon, size: 13, color: AppColors.textSecondary),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: AppColors.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Dedicated detail screen showing full job information and allowing the owner
/// to select the job for Check-In.
class TechnicianJobDetailScreen extends StatefulWidget {
  const TechnicianJobDetailScreen({
    super.key,
    required this.job,
    this.isSelected = false,
    this.isActive = false,
    this.alreadyClockedIn,
    this.nowProvider,
    this.readOnly = false,
    this.returnedReportId,
  });

  final TechnicianJob job;
  final bool isSelected;
  final bool isActive;
  final bool? alreadyClockedIn;
  final DateTime Function()? nowProvider;
  final bool readOnly;
  final String? returnedReportId;

  @override
  State<TechnicianJobDetailScreen> createState() =>
      _TechnicianJobDetailScreenState();
}

class _TechnicianJobDetailScreenState extends State<TechnicianJobDetailScreen> {
  late TechnicianJob _job = widget.job;
  String? _currentUserName;
  bool _popped = false;

  void _safePop(TechnicianJobSelectionResult result) {
    if (_popped || !mounted) return;
    _popped = true;
    Navigator.of(context).pop(result);
  }

  TechnicianJob get job => _job;
  bool get isSelected => widget.isSelected;

  @override
  void initState() {
    super.initState();
    _loadCurrentUser();
    _loadFullDetail();
  }

  Future<void> _loadCurrentUser() async {
    final user = await AuthService.getSavedUser();
    if (!mounted) return;
    final name = AuthService.preferredDisplayName(user);
    if (name.isNotEmpty) {
      setState(() => _currentUserName = name);
    }
  }

  Future<void> _loadFullDetail() async {
    if (_job.jobSource == 'scheduled_job') return;
    final full = await TechnicianService.getJobDetail(_job.id, fallback: _job);
    if (!mounted || full == null) return;
    setState(() => _job = full);
  }

  @override
  Widget build(BuildContext context) {
    final scheduleText = _formatJobSchedule(job.scheduleStart, job.scheduleEnd);

    return Scaffold(
      backgroundColor: AppColors.primary,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        elevation: 0,
        title: Text(
          AppStrings.t('Job Details', 'รายละเอียดงาน', 'Butiran Kerja'),
          style: TextStyle(
            color: AppColors.neutral,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AmbientPanel(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            children: [
                              if (job.isMine)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.secondary.withValues(
                                      alpha: 0.22,
                                    ),
                                    borderRadius: BorderRadius.circular(
                                      AppRadius.pill,
                                    ),
                                    border: Border.all(
                                      color: AppColors.secondary,
                                    ),
                                  ),
                                  child: Text(
                                    AppStrings.t(
                                      'YOUR JOB',
                                      'งานของคุณ',
                                      'KERJA ANDA',
                                    ),
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.secondary,
                                    ),
                                  ),
                                ),
                              Builder(
                                builder: (_) {
                                  final st = job.status.trim().toLowerCase();
                                  final isProg = st == 'in_progress';
                                  final isSched = st == 'scheduled';
                                  final Color bg = job.isSubmittedAwaitingClose
                                      ? AppColors.success.withValues(alpha: 0.24)
                                      : isProg
                                          ? AppColors.secondary
                                          : isSched
                                              ? AppColors.infoContainer
                                              : Colors.white.withValues(alpha: 0.12);
                                  final Color fg = job.isSubmittedAwaitingClose
                                      ? Colors.white
                                      : isProg
                                          ? const Color(0xFF0A2433)
                                          : isSched
                                              ? AppColors.onInfoContainer
                                              : Colors.white;
                                  final String label = job.isSubmittedAwaitingClose
                                      ? AppStrings.t(
                                          'REPORT SUBMITTED ✓',
                                          'ส่งรายงานแล้ว ✓',
                                          'LAPORAN DIHANTAR ✓',
                                        )
                                      : isProg
                                          ? AppStrings.t('In progress', 'กำลังทำ', 'Sedang berjalan').toUpperCase()
                                          : isSched
                                              ? AppStrings.t('Scheduled', 'ตามกำหนดการ', 'Dijadualkan').toUpperCase()
                                              : job.status.replaceAll('_', ' ').toUpperCase();
                                  return Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: bg,
                                      borderRadius: BorderRadius.circular(
                                        AppRadius.pill,
                                      ),
                                      border: job.isSubmittedAwaitingClose
                                          ? Border.all(
                                              color: AppColors.success.withValues(
                                                alpha: 0.85,
                                              ),
                                            )
                                          : null,
                                    ),
                                    child: Text(
                                      label,
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w800,
                                        color: fg,
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Text(
                            job.jobCode,
                            style: const TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                              letterSpacing: 0.5,
                            ),
                          ),
                          if (job.vesselName != null &&
                              job.vesselName!.isNotEmpty) ...[
                            const SizedBox(height: 10),
                            _VesselHeroBanner(vesselName: job.vesselName!),
                          ],
                          if (job.title.isNotEmpty) ...[
                            const SizedBox(height: 10),
                            Text(
                              job.title,
                              style: TextStyle(
                                fontSize: 15.5,
                                color: Colors.white.withValues(alpha: 0.92),
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    _infoCard(
                      title: AppStrings.t(
                        'JOB DESCRIPTION',
                        'รายละเอียดงาน',
                        'PENERANGAN KERJA',
                      ),
                      child: Text(
                        job.description.isNotEmpty
                            ? job.description
                            : AppStrings.t(
                                'No additional description provided.',
                                'ไม่มีรายละเอียดเพิ่มเติม',
                                'Tiada penerangan tambahan.',
                              ),
                        style: TextStyle(
                          fontSize: 14.5,
                          height: 1.5,
                          color: AppColors.neutral,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    _infoCard(
                      title: AppStrings.t(
                        'INFORMATION',
                        'ข้อมูลเพิ่มเติม',
                        'MAKLUMAT',
                      ),
                      child: Column(
                        children: [
                          if (job.vesselName != null &&
                              job.vesselName!.isNotEmpty) ...[
                            _metaRow(
                              Icons.directions_boat_outlined,
                              AppStrings.t('Vessel', 'เรือ', 'Kapal'),
                              job.vesselName!,
                            ),
                            const Divider(height: 20),
                          ],
                          if (job.projectName != null &&
                              job.projectName!.isNotEmpty) ...[
                            _metaRow(
                              Icons.folder_outlined,
                              AppStrings.t('Project', 'โปรเจกต์', 'Projek'),
                              job.projectName!,
                            ),
                            const Divider(height: 20),
                          ],
                          _metaRow(
                            Icons.calendar_today_outlined,
                            AppStrings.t('Schedule', 'กำหนดการ', 'Jadual'),
                            scheduleText,
                          ),
                          if (job.location != null &&
                              job.location!.isNotEmpty) ...[
                            const Divider(height: 20),
                            _metaRow(
                              Icons.location_on_outlined,
                              AppStrings.t('Location', 'สถานที่', 'Lokasi'),
                              job.location!,
                            ),
                          ],
                          const Divider(height: 20),
                          _metaRow(
                            Icons.flag_outlined,
                            AppStrings.t('Priority', 'ความสำคัญ', 'Keutamaan'),
                            job.priority.toUpperCase(),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    _assignedCrewCard(),
                    if (job.hasVesselOrEquipmentDetails) ...[
                      const SizedBox(height: 12),
                      KeyedSubtree(
                        key: const Key('job-vessel-equipment-card'),
                        child: _infoCard(
                          title: AppStrings.t(
                            'VESSEL & EQUIPMENT',
                            'ข้อมูลเรือและอุปกรณ์',
                            'KAPAL & PERALATAN',
                          ),
                          child: _vesselEquipmentRows(job),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            if (!widget.readOnly)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                child: job.isSubmittedAwaitingClose
                  ? Container(
                      key: const Key('job-submitted-awaiting-close-banner'),
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.success.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(AppRadius.input),
                        border: Border.all(
                          color: AppColors.success.withValues(alpha: 0.4),
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.check_circle_outline_rounded,
                            size: 18,
                            color: AppColors.success,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              AppStrings.t(
                                'Work report submitted — awaiting supervisor to close this work order.',
                                'ส่งรายงานการทำงานเรียบร้อยแล้ว — รอแอดมินปิดใบงานในระบบ',
                                'Laporan kerja telah dihantar — menunggu penyelia menutup arahan kerja ini.',
                              ),
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: AppColors.neutral,
                              ),
                            ),
                          ),
                        ],
                      ),
                    )
                  : job.hasReturnedRevision
                  ? Container(
                      key: const Key('job-returned-revision-banner'),
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.warningContainer,
                        borderRadius: BorderRadius.circular(AppRadius.input),
                        border: Border.all(
                          color: AppColors.warning.withValues(alpha: 0.45),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Icon(
                                Icons.assignment_late_outlined,
                                size: 18,
                                color: AppColors.onWarningContainer,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  AppStrings.t(
                                    'This job is awaiting report revision — no need to check in again.',
                                    'งานนี้อยู่ระหว่างรอแก้ไขรายงานเดิม — ไม่ต้องกด Check-in ใหม่',
                                    'Kerja ini menunggu pembetulan laporan sedia ada — tidak perlu daftar masuk semula.',
                                  ),
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.onWarningContainer,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          FilledButton.icon(
                            key: const Key(
                              'job-detail-edit-returned-report-button',
                            ),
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
                            onPressed: () {
                              Navigator.of(context).push(
                                MaterialPageRoute<bool>(
                                  builder: (_) => TechnicianHistoryScreen(
                                    revisionReportId: widget.returnedReportId,
                                  ),
                                ),
                              );
                            },
                            icon: const Icon(Icons.edit_outlined, size: 16),
                            label: Text(
                              AppStrings.t(
                                'Edit returned report',
                                'แก้ไขรายงานที่ถูกตีกลับ',
                                'Edit laporan dipulangkan',
                              ),
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    )
                  : widget.isActive
                  ? Container(
                      key: const Key('job-already-active-banner'),
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 14,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.secondary.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(AppRadius.input),
                        border: Border.all(
                          color: AppColors.secondary.withValues(alpha: 0.55),
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.radio_button_checked_rounded,
                            size: 18,
                            color: AppColors.secondary,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              AppStrings.t(
                                'Already active on site — you are currently working on this job.',
                                'กำลังปฏิบัติงานนี้อยู่แล้ว — ไม่ต้องกดรับงานซ้ำ',
                                'Sudah aktif bertugas — tidak perlu daftar masuk semula.',
                              ),
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: AppColors.neutral,
                              ),
                            ),
                          ),
                        ],
                      ),
                    )
                  : job.isUpcoming(now: widget.nowProvider?.call())
                  ? Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Container(
                          key: const Key('job-upcoming-banner'),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.primary,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: AppColors.cardBorder),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.lock_clock_rounded,
                                size: 18,
                                color: AppColors.textSecondary,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  AppStrings.t(
                                    'Upcoming job — not open for check-in yet. You still have this job scheduled ahead.',
                                    'ยังไม่ถึงกำหนดรับงาน — คุณยังมีงานนี้ที่ต้องทำตามกำหนดการ',
                                    'Kerja akan datang — belum dibuka untuk daftar masuk.',
                                  ),
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),
                        SizedBox(
                          width: double.infinity,
                          height: 50,
                          child: FilledButton.icon(
                            style: FilledButton.styleFrom(
                              disabledBackgroundColor: AppColors.neutral
                                  .withValues(alpha: 0.16),
                              disabledForegroundColor: AppColors.textSecondary,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(
                                  AppRadius.pill,
                                ),
                              ),
                            ),
                            onPressed: null,
                            icon: const Icon(Icons.lock_outline_rounded, size: 18),
                            label: Text(
                              AppStrings.t(
                                'Not Open Yet',
                                'ยังไม่ถึงกำหนดรับงาน',
                                'Belum Dibuka',
                              ),
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ],
                    )
                  : job.isSelectableForCheckIn
                  ? (isSelected
                        ? SizedBox(
                            width: double.infinity,
                            height: 50,
                            child: OutlinedButton.icon(
                              key: const Key('unselect-job-button'),
                              style: OutlinedButton.styleFrom(
                                backgroundColor: AppColors.surface,
                                foregroundColor: AppColors.error,
                                side: BorderSide(
                                  color: AppColors.error.withValues(
                                    alpha: 0.45,
                                  ),
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(
                                    AppRadius.pill,
                                  ),
                                ),
                              ),
                              icon: const Icon(
                                Icons.remove_circle_outline_rounded,
                                size: 18,
                              ),
                              label: Text(
                                AppStrings.t(
                                  'Unselect This Job',
                                  'ยกเลิกการเลือกงานนี้',
                                  'Nyahpilih Kerja Ini',
                                ),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              onPressed: () =>
                                  _safePop(TechnicianJobSelectionResult.cleared()),
                            ),
                          )
                        : Builder(
                            builder: (_) {
                              final isInProgress =
                                  job.status.trim().toLowerCase() ==
                                  'in_progress';
                              final bkk = widget.nowProvider != null
                                  ? widget.nowProvider!()
                                  : DateTime.now().toUtc().add(
                                      const Duration(hours: 7),
                                    );
                              final needsCheckInFirst =
                                  isInProgress &&
                                  widget.alreadyClockedIn == false;
                              final beforeEightAm =
                                  isInProgress && bkk.hour < 8;
                              final canContinue =
                                  !needsCheckInFirst && !beforeEightAm;
                              final isOtBonus =
                                  isInProgress && canContinue && bkk.hour >= 17;

                              final String? noticeText;
                              final Color noticeBg;
                              final Color noticeBorder;
                              final Color noticeFg;
                              final IconData noticeIcon;
                              if (beforeEightAm) {
                                noticeText = AppStrings.t(
                                  'Available after 08:00 (Bangkok time).',
                                  'เริ่มทำงานนี้ต่อได้หลัง 08:00 น. (เวลาไทย)',
                                  'Boleh disambung selepas 08:00.',
                                );
                                noticeBg = const Color(
                                  0xFFF59E0B,
                                ).withValues(alpha: 0.14);
                                noticeBorder = const Color(
                                  0xFFF59E0B,
                                ).withValues(alpha: 0.50);
                                noticeFg = const Color(0xFFB45309);
                                noticeIcon = Icons.schedule_rounded;
                              } else if (needsCheckInFirst) {
                                noticeText = AppStrings.t(
                                  'Please check in attendance first before continuing this job.',
                                  'กรุณาเช็คอินลงเวลาเข้างานก่อนเริ่มทำงานนี้ต่อ',
                                  'Sila daftar masuk kehadiran dahulu sebelum meneruskan kerja ini.',
                                );
                                noticeBg = AppColors.error.withValues(
                                  alpha: 0.10,
                                );
                                noticeBorder = AppColors.error.withValues(
                                  alpha: 0.40,
                                );
                                noticeFg = AppColors.error;
                                noticeIcon = Icons.login_rounded;
                              } else if (isOtBonus) {
                                noticeText = AppStrings.t(
                                  'After 17:00 — hours will be counted as OT Bonus.',
                                  'หลัง 17:00 น. — นับเป็นช่วง OT Bonus',
                                  'Selepas 17:00 — dikira sebagai Bonus OT.',
                                );
                                noticeBg = const Color(
                                  0xFFF59E0B,
                                ).withValues(alpha: 0.14);
                                noticeBorder = const Color(
                                  0xFFF59E0B,
                                ).withValues(alpha: 0.50);
                                noticeFg = const Color(0xFFB45309);
                                noticeIcon = Icons.bolt_rounded;
                              } else {
                                noticeText = null;
                                noticeBg = Colors.transparent;
                                noticeBorder = Colors.transparent;
                                noticeFg = Colors.transparent;
                                noticeIcon = Icons.info_outline_rounded;
                              }

                              return Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  if (noticeText != null) ...[
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 9,
                                      ),
                                      decoration: BoxDecoration(
                                        color: noticeBg,
                                        borderRadius: BorderRadius.circular(14),
                                        border: Border.all(color: noticeBorder),
                                      ),
                                      child: Row(
                                        children: [
                                          Icon(
                                            noticeIcon,
                                            size: 16,
                                            color: noticeFg,
                                          ),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: Text(
                                              noticeText,
                                              style: TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w700,
                                                color: noticeFg,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                  ],
                                  SizedBox(
                                    width: double.infinity,
                                    height: 50,
                                    child: FilledButton.icon(
                                      key: const Key(
                                        'select-job-for-checkin-button',
                                      ),
                                      style: FilledButton.styleFrom(
                                        backgroundColor: isOtBonus
                                            ? const Color(0xFFD97706)
                                            : AppColors.neutral,
                                        foregroundColor: isOtBonus
                                            ? Colors.white
                                            : AppColors.onNeutral,
                                        disabledBackgroundColor: AppColors
                                            .neutral
                                            .withValues(alpha: 0.28),
                                        disabledForegroundColor: AppColors
                                            .onNeutral
                                            .withValues(alpha: 0.72),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            AppRadius.pill,
                                          ),
                                        ),
                                      ),
                                      icon: Icon(
                                        isOtBonus
                                            ? Icons.bolt_rounded
                                            : isInProgress
                                                ? Icons.play_arrow_rounded
                                                : Icons.check_circle_outline,
                                        size: 18,
                                      ),
                                      label: Text(
                                        isOtBonus
                                            ? AppStrings.t(
                                                'Continue This Job (OT Bonus)',
                                                'เลือกทำงานนี้ต่อ (OT Bonus)',
                                                'Sambung Kerja Ini (Bonus OT)',
                                              )
                                            : isInProgress
                                                ? AppStrings.t(
                                                    'Continue This Job',
                                                    'เลือกเพื่อทำงานนี้ต่อ',
                                                    'Sambung Kerja Ini',
                                                  )
                                                : AppStrings.t(
                                                    'Select This Job for Check-In',
                                                    'เลือกงานนี้เพื่อเช็คอิน',
                                                    'Pilih Kerja Ini untuk Daftar Masuk',
                                                  ),
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      onPressed: canContinue
                                          ? () => _safePop(
                                              TechnicianJobSelectionResult.selected(
                                                job,
                                              ),
                                            )
                                          : null,
                                    ),
                                  ),
                                ],
                              );
                            },
                          ))
                  : Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(AppRadius.input),
                        border: Border.all(color: AppColors.cardBorder),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.info_outline,
                            size: 18,
                            color: AppColors.textSecondary,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              AppStrings.t(
                                'This job is assigned to another technician (view only).',
                                'งานนี้มอบหมายให้ช่างคนอื่น (ดูรายละเอียดได้อย่างเดียว)',
                                'Kerja ini ditugaskan kepada juruteknik lain (paparan sahaja).',
                              ),
                              style: TextStyle(
                                fontSize: 12.5,
                                color: AppColors.textSecondary,
                              ),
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
  }

  Widget _infoCard({required String title, required Widget child}) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(AppRadius.surface),
      border: Border.all(color: AppColors.cardBorder),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        Container(
          width: 32,
          height: 3,
          decoration: BoxDecoration(
            color: AppColors.secondary,
            borderRadius: BorderRadius.circular(AppRadius.pill),
          ),
        ),
        const SizedBox(height: 10),
        child,
      ],
    ),
  );

  Widget _assignedCrewCard() {
    final parsed = _parseCrewNames(job.assignedToName);
    final crew = parsed.isNotEmpty
        ? parsed
        : (job.isMine
              ? <String>[_currentUserName ?? AppStrings.t('You', 'คุณ', 'Anda')]
              : const <String>[]);
    final title = crew.isNotEmpty
        ? AppStrings.t(
            'ASSIGNED CREW (${crew.length})',
            'ทีมช่างที่รับผิดชอบ (${crew.length} คน)',
            'PASUKAN DITUGASKAN (${crew.length})',
          )
        : AppStrings.t(
            'ASSIGNED CREW',
            'ทีมช่างที่รับผิดชอบ',
            'PASUKAN DITUGASKAN',
          );

    bool isMe(String name) {
      if (crew.length == 1 && job.isMine) return true;
      final me = _currentUserName?.trim().toLowerCase();
      if (me == null || me.isEmpty) return false;
      final n = name.trim().toLowerCase();
      return n == me || n.contains(me) || me.contains(n);
    }

    return Container(
      key: const Key('job-assigned-crew-card'),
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
              Icon(Icons.groups_rounded, size: 16, color: AppColors.secondary),
              const SizedBox(width: 6),
              Text(
                title,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.5,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (crew.isEmpty)
            Text(
              AppStrings.t('Unassigned', 'ยังไม่ระบุช่าง', 'Belum ditetapkan'),
              style: TextStyle(fontSize: 13.5, color: AppColors.textSecondary),
            )
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final member in crew)
                  Builder(
                    builder: (_) {
                      final mine = isMe(member);
                      final initial = member.isNotEmpty
                          ? member.characters.first.toUpperCase()
                          : '?';
                      return Container(
                        padding: const EdgeInsets.fromLTRB(6, 5, 10, 5),
                        decoration: BoxDecoration(
                          color: mine
                              ? AppColors.secondary.withValues(alpha: 0.14)
                              : AppColors.primary,
                          borderRadius: BorderRadius.circular(AppRadius.pill),
                          border: Border.all(
                            color: mine
                                ? AppColors.secondary
                                : AppColors.cardBorder,
                            width: mine ? 1.3 : 1.0,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            CircleAvatar(
                              radius: 12,
                              backgroundColor: mine
                                  ? AppColors.avatarBackground
                                  : AppColors.secondary.withValues(alpha: 0.2),
                              child: Text(
                                initial,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  color: mine
                                      ? AppColors.avatarForeground
                                      : AppColors.neutral,
                                ),
                              ),
                            ),
                            const SizedBox(width: 7),
                            Text(
                              member,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: mine
                                    ? FontWeight.w800
                                    : FontWeight.w600,
                                color: AppColors.neutral,
                              ),
                            ),
                            if (mine) ...[
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 1.5,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.neutral,
                                  borderRadius: BorderRadius.circular(
                                    AppRadius.pill,
                                  ),
                                ),
                                child: Text(
                                  AppStrings.t('YOU', 'คุณ', 'ANDA'),
                                  style: TextStyle(
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.onNeutral,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      );
                    },
                  ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _metaRow(IconData icon, String label, String value) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Padding(
        padding: const EdgeInsets.only(top: 1),
        child: Icon(icon, size: 18, color: AppColors.textSecondary),
      ),
      const SizedBox(width: 10),
      Expanded(
        child: Text(
          label,
          style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
        ),
      ),
      const SizedBox(width: 12),
      Flexible(
        child: Text(
          value,
          textAlign: TextAlign.end,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
            color: AppColors.neutral,
          ),
        ),
      ),
    ],
  );

  Widget _vesselEquipmentRows(TechnicianJob job) {
    final rows = <Widget>[];
    void addRow(IconData icon, String label, String value) {
      if (rows.isNotEmpty) rows.add(const Divider(height: 20));
      rows.add(_metaRow(icon, label, value));
    }

    if (job.vesselType != null && job.vesselType!.isNotEmpty) {
      addRow(
        Icons.sailing_outlined,
        AppStrings.t('Vessel Type', 'ประเภทเรือ', 'Jenis Kapal'),
        job.vesselType!,
      );
    }
    if (job.vesselModel != null && job.vesselModel!.isNotEmpty) {
      addRow(
        Icons.directions_boat_filled_outlined,
        AppStrings.t(
          'Vessel Model / Builder',
          'รุ่น / ผู้ต่อเรือ',
          'Model Kapal',
        ),
        job.vesselModel!,
      );
    }
    if (job.vesselRegistration != null && job.vesselRegistration!.isNotEmpty) {
      addRow(
        Icons.badge_outlined,
        AppStrings.t('Registration / IMO', 'ทะเบียน / รหัสเรือ', 'Pendaftaran'),
        job.vesselRegistration!,
      );
    }
    if (job.assetName != null && job.assetName!.isNotEmpty) {
      final cat = (job.assetCategory != null && job.assetCategory!.isNotEmpty)
          ? ' (${job.assetCategory})'
          : '';
      addRow(
        Icons.precision_manufacturing_outlined,
        AppStrings.t('Equipment / Asset', 'อุปกรณ์ / เครื่องจักร', 'Peralatan'),
        '${job.assetName!}$cat',
      );
    } else if (job.assetCategory != null && job.assetCategory!.isNotEmpty) {
      addRow(
        Icons.category_outlined,
        AppStrings.t('Equipment Type', 'ประเภทอุปกรณ์', 'Jenis Peralatan'),
        job.assetCategory!,
      );
    }
    if (job.assetModel != null && job.assetModel!.isNotEmpty) {
      addRow(
        Icons.build_outlined,
        AppStrings.t('Equipment Model', 'รุ่นอุปกรณ์', 'Model Peralatan'),
        job.assetModel!,
      );
    }
    if (job.assetSerial != null && job.assetSerial!.isNotEmpty) {
      addRow(
        Icons.qr_code_2_rounded,
        AppStrings.t('Serial / Code', 'หมายเลขเครื่อง / รหัส', 'No. Siri'),
        job.assetSerial!,
      );
    }

    return Column(children: rows);
  }
}

/// High-contrast Vessel badge used inside dark navy hero cards.
/// Animate only the clip. The detail page keeps a stable layout while opening.
class _JobCardReveal extends CustomClipper<RRect> {
  _JobCardReveal(this.origin, this.animation) : super(reclip: animation);

  final Rect origin;
  final Animation<double> animation;

  @override
  RRect getClip(Size size) {
    final t = Curves.easeOutCubic.transform(animation.value);
    return RRect.fromRectAndRadius(
      Rect.lerp(origin, Offset.zero & size, t)!,
      Radius.circular(20 * (1 - t)),
    );
  }

  @override
  bool shouldReclip(_JobCardReveal old) => old.origin != origin || old.animation != animation;
}

class _VesselHeroBanner extends StatelessWidget {
  const _VesselHeroBanner({required this.vesselName});

  final String vesselName;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.secondary,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: AppColors.secondary.withValues(alpha: 0.28),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.directions_boat_rounded,
            size: 18,
            color: Color(0xFF0A2233),
          ),
          const SizedBox(width: 7),
          Flexible(
            child: Text(
              vesselName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.4,
                color: Color(0xFF0A2233),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
