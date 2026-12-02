import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';
import '../services/technician_service.dart';
import '../theme/app_theme.dart';
import 'technician_jobs_screen.dart';

/// Class-timetable style weekly work schedule for Technicians showing which
/// jobs are scheduled on which days and hours (Bangkok UTC+7).
class TechnicianScheduleScreen extends StatefulWidget {
  const TechnicianScheduleScreen({
    super.key,
    required this.jobs,
    this.activeJobId,
    this.alreadyClockedIn = false,
    this.initialDate,
  });

  final List<TechnicianJob> jobs;
  final String? activeJobId;
  final bool alreadyClockedIn;
  final DateTime? initialDate;

  @override
  State<TechnicianScheduleScreen> createState() =>
      _TechnicianScheduleScreenState();
}

class _TechnicianScheduleScreenState extends State<TechnicianScheduleScreen> {
  late DateTime _selectedDate;
  bool _weekView = false;
  bool _mineOnly = true;
  bool _openingJob = false;

  static DateTime _bkkToday() {
    final bkk = DateTime.now().toUtc().add(const Duration(hours: 7));
    return DateTime(bkk.year, bkk.month, bkk.day);
  }

  @override
  void initState() {
    super.initState();
    final init = widget.initialDate;
    _selectedDate = init != null
        ? DateTime(init.year, init.month, init.day)
        : _bkkToday();
  }

  DateTime get _weekStart {
    final delta = _selectedDate.weekday - DateTime.monday;
    return _selectedDate.subtract(Duration(days: delta));
  }

  static ({DateTime dt, bool dateOnly})? _parseBkk(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    final trimmed = raw.trim();
    final parsed = DateTime.tryParse(trimmed);
    if (parsed == null) return null;
    final dateOnly = !trimmed.contains('T') && !trimmed.contains(':');
    final bkk = parsed.isUtc ? parsed.add(const Duration(hours: 7)) : parsed;
    return (
      dt: DateTime(bkk.year, bkk.month, bkk.day, bkk.hour, bkk.minute),
      dateOnly: dateOnly,
    );
  }

  static DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  static bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  Iterable<TechnicianJob> get _visibleJobs {
    final open = widget.jobs.where(
      (j) => !j.isClosedOnBackend && !j.isSubmittedAwaitingClose,
    );
    return _mineOnly ? open.where((j) => j.isMine) : open;
  }

  List<_ScheduledSlot> _slotsForDay(DateTime day) {
    final target = _dateOnly(day);
    final result = <_ScheduledSlot>[];
    for (final job in _visibleJobs) {
      final startParsed = _parseBkk(job.scheduleStart);
      if (startParsed == null) continue;
      final endParsed = _parseBkk(job.scheduleEnd);
      final startDay = _dateOnly(startParsed.dt);
      final endDay = endParsed != null && !endParsed.dt.isBefore(startParsed.dt)
          ? _dateOnly(endParsed.dt)
          : startDay;
      if (target.isBefore(startDay) || target.isAfter(endDay)) continue;
      final isMultiDaySpan = startDay != endDay;
      final isStartDay = target == startDay;
      final isEndDay = target == endDay;
      result.add(
        _ScheduledSlot(
          job: job,
          start: startParsed.dt,
          end: endParsed?.dt,
          allDay:
              startParsed.dateOnly ||
              (isMultiDaySpan && !isStartDay && !isEndDay),
          isMultiDayContinuation: isMultiDaySpan && !isStartDay,
          isEndDayOnly: isMultiDaySpan && isEndDay,
        ),
      );
    }
    result.sort((a, b) => a.start.compareTo(b.start));
    return result;
  }

  List<TechnicianJob> get _unscheduledJobs => _visibleJobs
      .where((j) => _parseBkk(j.scheduleStart) == null)
      .toList(growable: false);

  String _hhmm(DateTime dt) =>
      '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';

  String _slotTimeLabel(_ScheduledSlot slot, {bool compact = false}) {
    if (slot.allDay) {
      return AppStrings.t('All day', 'ทั้งวัน', 'Sepanjang hari');
    }
    if (slot.isMultiDayContinuation && slot.isEndDayOnly && slot.end != null) {
      final until = _hhmm(slot.end!);
      return compact ? '→ $until' : '→\n$until';
    }
    if (slot.end != null && _sameDay(slot.start, slot.end!)) {
      return compact
          ? '${_hhmm(slot.start)}–${_hhmm(slot.end!)}'
          : '${_hhmm(slot.start)}\n${_hhmm(slot.end!)}';
    }
    if (slot.end != null) {
      final start = _hhmm(slot.start);
      return compact ? '$start →' : '$start\n→';
    }
    return _hhmm(slot.start);
  }

  String _dayShort(int weekday) {
    const en = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    const th = ['จ.', 'อ.', 'พ.', 'พฤ.', 'ศ.', 'ส.', 'อา.'];
    const my = ['Isn', 'Sel', 'Rab', 'Kha', 'Jum', 'Sab', 'Ahd'];
    return AppStrings.t(en[weekday - 1], th[weekday - 1], my[weekday - 1]);
  }

  Future<void> _openJob(TechnicianJob job) async {
    if (_openingJob) return;
    _openingJob = true;
    try {
      final res = await Navigator.of(context).push<TechnicianJobSelectionResult>(
        MaterialPageRoute(
          builder: (_) => TechnicianJobDetailScreen(
            job: job,
            alreadyClockedIn: widget.alreadyClockedIn,
            isSelected: job.id == widget.activeJobId,
          ),
        ),
      );
      if (res != null && !res.cleared && res.job != null && mounted) {
        Navigator.of(context).pop(res.job);
      }
    } finally {
      if (mounted) _openingJob = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final weekStart = _weekStart;
    final weekEnd = weekStart.add(const Duration(days: 6));
    final weekDays = List.generate(7, (i) => weekStart.add(Duration(days: i)));
    final today = _bkkToday();
    final daySlots = _slotsForDay(_selectedDate);
    final unscheduled = _unscheduledJobs;

    return Scaffold(
      backgroundColor: AppColors.primary,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        elevation: 0,
        title: Text(
          AppStrings.t('Work Schedule', 'ตารางงานช่าง', 'Jadual Kerja'),
          style: TextStyle(
            color: AppColors.neutral,
            fontWeight: FontWeight.w800,
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: SegmentedButton<bool>(
              key: const Key('schedule-view-toggle'),
              showSelectedIcon: false,
              style: ButtonStyle(
                visualDensity: VisualDensity.compact,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              segments: [
                ButtonSegment<bool>(
                  value: false,
                  label: Text(AppStrings.t('Day', 'รายวัน', 'Hari')),
                ),
                ButtonSegment<bool>(
                  value: true,
                  label: Text(AppStrings.t('Week', 'สัปดาห์', 'Minggu')),
                ),
              ],
              selected: {_weekView},
              onSelectionChanged: (s) => setState(() => _weekView = s.first),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Week navigator bar
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: Row(
                children: [
                  IconButton(
                    key: const Key('schedule-prev-week'),
                    onPressed: () => setState(
                      () => _selectedDate =
                          _selectedDate.subtract(const Duration(days: 7)),
                    ),
                    icon: const Icon(Icons.chevron_left_rounded),
                  ),
                  Expanded(
                    child: Text(
                      '${weekStart.day}/${weekStart.month} – ${weekEnd.day}/${weekEnd.month}/${weekEnd.year}',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: AppColors.neutral,
                      ),
                    ),
                  ),
                  TextButton(
                    key: const Key('schedule-today-button'),
                    onPressed: () => setState(() => _selectedDate = today),
                    child: Text(
                      AppStrings.t('Today', 'วันนี้', 'Hari ini'),
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: AppColors.secondary,
                      ),
                    ),
                  ),
                  IconButton(
                    key: const Key('schedule-next-week'),
                    onPressed: () => setState(
                      () => _selectedDate =
                          _selectedDate.add(const Duration(days: 7)),
                    ),
                    icon: const Icon(Icons.chevron_right_rounded),
                  ),
                ],
              ),
            ),
            // Mon–Sun strip
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: weekDays.map((day) {
                  final selected = _sameDay(day, _selectedDate);
                  final isToday = _sameDay(day, today);
                  final count = _slotsForDay(day).length;
                  return Expanded(
                    child: GestureDetector(
                      key: Key('schedule-day-${day.year}-${day.month}-${day.day}'),
                      onTap: () => setState(() {
                        _selectedDate = day;
                        _weekView = false;
                      }),
                      child: Container(
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        decoration: BoxDecoration(
                          color: selected
                              ? AppColors.neutral
                              : (isToday
                                    ? AppColors.secondary.withValues(alpha: 0.14)
                                    : AppColors.surface),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: selected
                                ? AppColors.neutral
                                : (isToday
                                      ? AppColors.secondary
                                      : AppColors.cardBorder),
                          ),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              _dayShort(day.weekday),
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: selected
                                    ? AppColors.onNeutral.withValues(alpha: 0.78)
                                    : AppColors.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${day.day}',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: selected
                                    ? AppColors.onNeutral
                                    : AppColors.neutral,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Container(
                              width: 6,
                              height: 6,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: count > 0
                                    ? (selected
                                          ? AppColors.secondary
                                          : AppColors.warning)
                                    : Colors.transparent,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 8),
            // Mine / All scope chips
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Row(
                children: [
                  ChoiceChip(
                    key: const Key('schedule-filter-mine'),
                    label: Text(AppStrings.t('My Jobs', 'งานของฉัน', 'Kerja Saya')),
                    selected: _mineOnly,
                    onSelected: (_) => setState(() => _mineOnly = true),
                  ),
                  const SizedBox(width: 8),
                  ChoiceChip(
                    key: const Key('schedule-filter-all'),
                    label: Text(AppStrings.t('All Team', 'ทั้งหมด', 'Semua')),
                    selected: !_mineOnly,
                    onSelected: (_) => setState(() => _mineOnly = false),
                  ),
                ],
              ),
            ),
            // Timetable content
            Expanded(
              child: _weekView
                  ? _buildWeekList(weekDays)
                  : _buildDayTimetable(daySlots, unscheduled),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDayTimetable(
    List<_ScheduledSlot> daySlots,
    List<TechnicianJob> unscheduled,
  ) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        if (daySlots.isEmpty)
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(AppRadius.surface),
              border: Border.all(color: AppColors.cardBorder),
            ),
            child: Column(
              children: [
                Icon(
                  Icons.event_available_rounded,
                  size: 36,
                  color: AppColors.textSecondary.withValues(alpha: 0.55),
                ),
                const SizedBox(height: 8),
                Text(
                  AppStrings.t(
                    'No scheduled shifts on this day',
                    'ไม่มีกะงานที่นัดเวลาในวันนี้',
                    'Tiada syif dijadualkan pada hari ini',
                  ),
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: AppColors.neutral,
                  ),
                ),
              ],
            ),
          )
        else
          for (final slot in daySlots) ...[
            _TimetableBlock(
              timeRange: _slotTimeLabel(slot),
              job: slot.job,
              isActive: slot.job.id == widget.activeJobId,
              onTap: () => _openJob(slot.job),
            ),
            const SizedBox(height: 10),
          ],
        if (unscheduled.isNotEmpty) ...[
          const SizedBox(height: 14),
          Text(
            AppStrings.t(
              'ONGOING / UNSCHEDULED (${unscheduled.length})',
              'งานต่อเนื่อง / ยังไม่ระบุเวลา (${unscheduled.length})',
              'BERTERUSAN / TIADA MASA (${unscheduled.length})',
            ),
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.5,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 8),
          for (final job in unscheduled) ...[
            _TimetableBlock(
              timeRange: AppStrings.t('Open', 'ต่อเนื่อง', 'Terbuka'),
              job: job,
              isActive: job.id == widget.activeJobId,
              onTap: () => _openJob(job),
            ),
            const SizedBox(height: 8),
          ],
        ],
      ],
    );
  }

  Widget _buildWeekList(List<DateTime> weekDays) {
    return ListView.separated(
      key: const Key('schedule-week-list'),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      itemCount: weekDays.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final day = weekDays[index];
        final slots = _slotsForDay(day);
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
              Text(
                '${_dayShort(day.weekday)} · ${day.day}/${day.month}',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  color: AppColors.neutral,
                ),
              ),
              const SizedBox(height: 8),
              if (slots.isEmpty)
                Text(
                  AppStrings.t('No shifts', 'ไม่มีงาน', 'Tiada syif'),
                  style: TextStyle(
                    fontSize: 12.5,
                    color: AppColors.textSecondary,
                  ),
                )
              else
                for (final slot in slots)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: InkWell(
                      onTap: () => _openJob(slot.job),
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: (slot.job.status.toLowerCase() == 'in_progress'
                                  ? AppColors.secondary
                                  : AppColors.warning)
                              .withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          children: [
                            Text(
                              _slotTimeLabel(slot, compact: true),
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: AppColors.neutral,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                '${slot.job.jobCode} · ${slot.job.title}',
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
                      ),
                    ),
                  ),
            ],
          ),
        );
      },
    );
  }
}

class _ScheduledSlot {
  const _ScheduledSlot({
    required this.job,
    required this.start,
    this.end,
    this.allDay = false,
    this.isMultiDayContinuation = false,
    this.isEndDayOnly = false,
  });

  final TechnicianJob job;
  final DateTime start;
  final DateTime? end;
  final bool allDay;
  final bool isMultiDayContinuation;
  final bool isEndDayOnly;
}

class _TimetableBlock extends StatelessWidget {
  const _TimetableBlock({
    required this.timeRange,
    required this.job,
    required this.isActive,
    required this.onTap,
  });

  final String timeRange;
  final TechnicianJob job;
  final bool isActive;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isInProgress = job.status.trim().toLowerCase() == 'in_progress';
    final stripeColor = isInProgress ? AppColors.secondary : AppColors.warning;

    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(AppRadius.surface),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.surface),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.surface),
            border: Border.all(
              color: isActive ? AppColors.secondary : AppColors.cardBorder,
              width: isActive ? 1.6 : 1.0,
            ),
          ),
          child: Row(
            children: [
              SizedBox(
                width: 56,
                child: Text(
                  timeRange,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: AppColors.neutral,
                    height: 1.35,
                  ),
                ),
              ),
              Container(
                width: 4,
                height: 44,
                margin: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  color: stripeColor,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      job.jobCode,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: AppColors.neutral,
                      ),
                    ),
                    if (job.title.isNotEmpty)
                      Text(
                        job.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.5,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    if ((job.vesselName ?? '').isNotEmpty)
                      Text(
                        job.vesselName!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.secondary,
                        ),
                      ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: AppColors.textSecondary),
            ],
          ),
        ),
      ),
    );
  }
}
