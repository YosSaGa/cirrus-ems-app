class ReportVerificationPendingException implements Exception {
  const ReportVerificationPendingException();
}

enum ReportVerificationStatus { submitted, otherReport, notFound, unavailable }

class TechnicianApiException implements Exception {
  final int statusCode;
  final String message;

  const TechnicianApiException({
    required this.statusCode,
    required this.message,
  });

  @override
  String toString() => message;
}

class TechnicianJob {
  const TechnicianJob({
    required this.id,
    required this.jobCode,
    required this.title,
    this.description = '',
    this.status = 'open',
    this.priority = 'medium',
    this.jobSource = 'work_order',
    this.projectId,
    this.projectName,
    this.vesselName,
    this.location,
    this.isMine = true,
    this.assignedToName,
    this.scheduleStart,
    this.scheduleEnd,
    this.reportSubmitted = false,
    this.hasReturnedRevision = false,
    this.lastCheckoutStatus,
    this.vesselType,
    this.vesselRegistration,
    this.vesselModel,
    this.assetName,
    this.assetModel,
    this.assetSerial,
    this.assetCategory,
  });

  final String id;
  final String jobCode;
  final String title;
  final String description;
  final String status;
  final String priority;
  final String jobSource;
  final String? projectId;
  final String? projectName;
  final String? vesselName;
  final String? location;
  final bool isMine;
  final String? assignedToName;
  final String? scheduleStart;
  final String? scheduleEnd;
  final bool reportSubmitted;
  final bool hasReturnedRevision;
  final String? lastCheckoutStatus;
  final String? vesselType;
  final String? vesselRegistration;
  final String? vesselModel;
  final String? assetName;
  final String? assetModel;
  final String? assetSerial;
  final String? assetCategory;

  bool get hasVesselOrEquipmentDetails =>
      (vesselType != null && vesselType!.isNotEmpty) ||
      (vesselRegistration != null && vesselRegistration!.isNotEmpty) ||
      (vesselModel != null && vesselModel!.isNotEmpty) ||
      (assetName != null && assetName!.isNotEmpty) ||
      (assetModel != null && assetModel!.isNotEmpty) ||
      (assetSerial != null && assetSerial!.isNotEmpty) ||
      (assetCategory != null && assetCategory!.isNotEmpty);

  bool get isClosedOnBackend => const {
    'completed',
    'closed',
    'cancelled',
    'canceled',
    'under_qc',
  }.contains(status.toLowerCase());

  /// Returns true when [scheduleStart] (or the [scheduleStart]..[scheduleEnd]
  /// range) covers today's Bangkok (UTC+7) calendar date.
  bool isScheduledToday({DateTime? now}) {
    final startRaw = scheduleStart?.trim();
    if (startRaw == null || startRaw.isEmpty) return false;
    final start = DateTime.tryParse(startRaw);
    if (start == null) return false;
    final bkkNow = (now ?? DateTime.now()).toUtc().add(const Duration(hours: 7));
    final today = DateTime.utc(bkkNow.year, bkkNow.month, bkkNow.day);
    final bkkStart = start.isUtc
        ? start.add(const Duration(hours: 7))
        : start.toUtc().add(const Duration(hours: 7));
    final startDay = DateTime.utc(bkkStart.year, bkkStart.month, bkkStart.day);
    final endRaw = scheduleEnd?.trim();
    final end = (endRaw != null && endRaw.isNotEmpty)
        ? DateTime.tryParse(endRaw)
        : null;
    if (end == null) {
      return today == startDay;
    }
    final bkkEnd = end.isUtc
        ? end.add(const Duration(hours: 7))
        : end.toUtc().add(const Duration(hours: 7));
    final endDay = DateTime.utc(bkkEnd.year, bkkEnd.month, bkkEnd.day);
    final effectiveEnd = endDay.isBefore(startDay) ? startDay : endDay;
    return !today.isBefore(startDay) && !today.isAfter(effectiveEnd);
  }

  /// Returns true when [scheduleStart] is in the future in Bangkok time (UTC+7).
  ///
  /// - When [scheduleStart] includes a time (hour:minute), compares both date
  ///   and time so same-day shifts stay locked until their start time arrives.
  /// - When [scheduleStart] is date-only, compares the calendar date only.
  bool isUpcoming({DateTime? now}) {
    final startRaw = scheduleStart?.trim();
    if (startRaw == null || startRaw.isEmpty) return false;
    final start = DateTime.tryParse(startRaw);
    if (start == null) return false;
    final bkkNow = (now ?? DateTime.now()).toUtc().add(const Duration(hours: 7));
    final hasTime = RegExp(r'[Tt ]\d{2}:\d{2}').hasMatch(startRaw);
    if (!hasTime) {
      final today = DateTime.utc(bkkNow.year, bkkNow.month, bkkNow.day);
      final startDay = DateTime.utc(start.year, start.month, start.day);
      return startDay.isAfter(today);
    }
    final zoned = RegExp(r'(?:[zZ]|[+-]\d{2}:?\d{2})$').hasMatch(startRaw);
    final bkkStart = zoned ? start.toUtc().add(const Duration(hours: 7)) : start;
    final nowComparable = DateTime.utc(
      bkkNow.year,
      bkkNow.month,
      bkkNow.day,
      bkkNow.hour,
      bkkNow.minute,
      bkkNow.second,
    );
    final startComparable = DateTime.utc(
      bkkStart.year,
      bkkStart.month,
      bkkStart.day,
      bkkStart.hour,
      bkkStart.minute,
      bkkStart.second,
    );
    return startComparable.isAfter(nowComparable);
  }

  bool get isSubmittedAwaitingClose =>
      isMine && reportSubmitted && lastCheckoutStatus != 'in_progress';

  /// Returns true when the job is assigned to the technician and is still open
  /// (not closed, submitted awaiting close, or locked by a returned revision).
  /// Unlike [isSelectableForCheckIn], this includes upcoming future-dated jobs
  /// so new-job notifications still fire as soon as the job is assigned.
  bool get isAssignedOpenJob =>
      isMine &&
      !isClosedOnBackend &&
      !isSubmittedAwaitingClose &&
      !hasReturnedRevision;

  bool get isSelectableForCheckIn => isAssignedOpenJob && !isUpcoming();

  TechnicianJob copyWith({
    String? status,
    bool? reportSubmitted,
    bool? hasReturnedRevision,
    String? lastCheckoutStatus,
  }) => TechnicianJob(
    id: id,
    jobCode: jobCode,
    title: title,
    description: description,
    status: status ?? this.status,
    priority: priority,
    jobSource: jobSource,
    projectId: projectId,
    projectName: projectName,
    vesselName: vesselName,
    location: location,
    isMine: isMine,
    assignedToName: assignedToName,
    scheduleStart: scheduleStart,
    scheduleEnd: scheduleEnd,
    reportSubmitted: reportSubmitted ?? this.reportSubmitted,
    hasReturnedRevision: hasReturnedRevision ?? this.hasReturnedRevision,
    lastCheckoutStatus: lastCheckoutStatus ?? this.lastCheckoutStatus,
    vesselType: vesselType,
    vesselRegistration: vesselRegistration,
    vesselModel: vesselModel,
    assetName: assetName,
    assetModel: assetModel,
    assetSerial: assetSerial,
    assetCategory: assetCategory,
  );

  factory TechnicianJob.fromJson(Map<String, dynamic> json) => TechnicianJob(
    id: (json['id'] ?? '').toString(),
    jobCode: (json['jobCode'] ?? 'JOB').toString(),
    title: (json['title'] ?? '').toString(),
    description: (json['description'] ?? '').toString(),
    status: (json['status'] ?? 'open').toString(),
    priority: (json['priority'] ?? 'medium').toString(),
    jobSource: (json['jobSource'] ?? 'work_order').toString(),
    projectId: json['projectId']?.toString(),
    projectName: json['projectName']?.toString(),
    vesselName: json['vesselName']?.toString(),
    location: json['location']?.toString(),
    isMine: json['isMine'] == null ? true : json['isMine'] == true,
    assignedToName: json['assignedToName']?.toString(),
    scheduleStart: json['scheduleStart']?.toString(),
    scheduleEnd: json['scheduleEnd']?.toString(),
    reportSubmitted: json['reportSubmitted'] == true,
    hasReturnedRevision: json['hasReturnedRevision'] == true,
    lastCheckoutStatus: json['lastCheckoutStatus']?.toString(),
    vesselType: json['vesselType']?.toString(),
    vesselRegistration: json['vesselRegistration']?.toString(),
    vesselModel: json['vesselModel']?.toString(),
    assetName: json['assetName']?.toString(),
    assetModel: json['assetModel']?.toString(),
    assetSerial: json['assetSerial']?.toString(),
    assetCategory: json['assetCategory']?.toString(),
  );
}

class TechnicianWorkSession {
  const TechnicianWorkSession({
    required this.id,
    required this.jobId,
    required this.jobCode,
    required this.jobTitle,
    required this.status,
    required this.checkInAt,
    this.vesselName,
    this.jobSource = 'work_order',
    this.checkOutAt,
    this.durationMinutes,
    this.checkInLatitude,
    this.checkInLongitude,
    this.checkOutLatitude,
    this.checkOutLongitude,
    this.checkInSelfieStorageKey,
    this.checkOutSelfieStorageKey,
    this.jobStatusAtCheckout,
    this.currentSegmentType,
    this.notes,
    this.reportSubmitted = false,
  });

  final String id;
  final String jobId;
  final String jobSource;
  final String jobCode;
  final String jobTitle;
  final String? vesselName;
  final String status;
  final String checkInAt;
  final String? checkOutAt;
  final double? durationMinutes;
  final double? checkInLatitude;
  final double? checkInLongitude;
  final double? checkOutLatitude;
  final double? checkOutLongitude;
  final String? checkInSelfieStorageKey;
  final String? checkOutSelfieStorageKey;
  final String? jobStatusAtCheckout;
  final String? currentSegmentType;
  final String? notes;
  final bool reportSubmitted;

  bool get isActive =>
      status == 'active' &&
      (checkOutAt == null || checkOutAt!.isEmpty) &&
      currentSegmentType?.toLowerCase() != 'break';

  bool get isOnBreak =>
      status == 'active' &&
      (checkOutAt == null || checkOutAt!.isEmpty) &&
      currentSegmentType?.toLowerCase() == 'break';

  /// Work report deadline: 07:00 AM local time on the day after the work session.
  DateTime? get reportDeadlineLocal {
    final raw = (checkOutAt != null && checkOutAt!.isNotEmpty)
        ? checkOutAt!
        : checkInAt;
    final ref = DateTime.tryParse(raw)?.toLocal();
    if (ref == null) return null;
    return DateTime(ref.year, ref.month, ref.day + 1, 7, 0);
  }

  /// Overdue minutes past the 07:00 AM next-day deadline (0 if still on time).
  int reportLateMinutes([DateTime? now]) {
    final deadline = reportDeadlineLocal;
    if (deadline == null) return 0;
    final current = (now ?? DateTime.now()).toLocal();
    if (!current.isAfter(deadline)) return 0;
    final mins = current.difference(deadline).inMinutes;
    return mins < 1 ? 1 : mins;
  }

  /// Remaining duration until 07:00 AM next-day deadline, or null if overdue.
  Duration? reportRemainingTime([DateTime? now]) {
    final deadline = reportDeadlineLocal;
    if (deadline == null) return null;
    final current = (now ?? DateTime.now()).toLocal();
    if (current.isAfter(deadline)) return null;
    return deadline.difference(current);
  }

  /// Hour of the next day (Bangkok UTC+7) when an unclosed session is
  /// automatically ended so the technician can submit the report before 07:00.
  static const int overnightAutoCheckoutHourBkk = 5;

  /// Hour of the next day (Bangkok UTC+7) when an unsubmitted report is
  /// automatically closed/submitted as overdue and locked from late edits.
  static const int overnightReportCutoffHourBkk = 7;

  /// Returns `true` when [nowUtc] (defaults to current UTC time) is at or past
  /// **05:00 AM Bangkok time (UTC+7) on the calendar day after [checkInAt]**.
  bool isPastFiveAmCutoff({DateTime? nowUtc}) =>
      _isPastNextDayBangkokHour(overnightAutoCheckoutHourBkk, nowUtc: nowUtc);

  /// Returns `true` when [nowUtc] (defaults to current UTC time) is at or past
  /// **07:00 AM Bangkok time (UTC+7) on the calendar day after [checkInAt]**.
  bool isPastSevenAmReportCutoff({DateTime? nowUtc}) =>
      _isPastNextDayBangkokHour(overnightReportCutoffHourBkk, nowUtc: nowUtc);

  bool _isPastNextDayBangkokHour(int hourBkk, {DateTime? nowUtc}) {
    if (checkInAt.trim().isEmpty) return false;
    final parsed = DateTime.tryParse(checkInAt.trim());
    if (parsed == null) return false;
    final checkInBkk = parsed.toUtc().add(const Duration(hours: 7));
    final cutoffBkk = DateTime.utc(
      checkInBkk.year,
      checkInBkk.month,
      checkInBkk.day + 1,
      hourBkk,
      0,
    );
    final currentBkk = (nowUtc ?? DateTime.now().toUtc())
        .toUtc()
        .add(const Duration(hours: 7));
    return !currentBkk.isBefore(cutoffBkk);
  }

  factory TechnicianWorkSession.fromJson(Map<String, dynamic> json) =>
      TechnicianWorkSession(
        id: (json['id'] ?? '').toString(),
        jobId: (json['jobId'] ?? '').toString(),
        jobSource: (json['jobSource'] ?? 'work_order').toString(),
        jobCode: (json['jobCode'] ?? 'JOB').toString(),
        jobTitle: (json['jobTitle'] ?? '').toString(),
        vesselName: json['vesselName']?.toString(),
        status: (json['status'] ?? 'active').toString(),
        checkInAt: (json['checkInAt'] ?? '').toString(),
        checkOutAt: json['checkOutAt']?.toString(),
        durationMinutes: json['durationMinutes'] is num
            ? (json['durationMinutes'] as num).toDouble()
            : double.tryParse(json['durationMinutes']?.toString() ?? ''),
        checkInLatitude: json['checkInLatitude'] is num
            ? (json['checkInLatitude'] as num).toDouble()
            : null,
        checkInLongitude: json['checkInLongitude'] is num
            ? (json['checkInLongitude'] as num).toDouble()
            : null,
        checkOutLatitude: json['checkOutLatitude'] is num
            ? (json['checkOutLatitude'] as num).toDouble()
            : null,
        checkOutLongitude: json['checkOutLongitude'] is num
            ? (json['checkOutLongitude'] as num).toDouble()
            : null,
        checkInSelfieStorageKey: (json['checkInSelfieStorageKey'] ?? json['check_in_selfie_storage_key'])?.toString(),
        checkOutSelfieStorageKey: (json['checkOutSelfieStorageKey'] ?? json['check_out_selfie_storage_key'])?.toString(),
        jobStatusAtCheckout: json['jobStatusAtCheckout']?.toString(),
        currentSegmentType: json['currentSegmentType']?.toString(),
        notes: json['notes']?.toString(),
        reportSubmitted: json['reportSubmitted'] == true,
      );
}

class TechnicianDashboardData {
  const TechnicianDashboardData({
    required this.workDate,
    required this.jobs,
    required this.todaySessions,
    required this.completedWindows,
    this.activeSession,
    this.activeSessions = const <TechnicianWorkSession>[],
    this.breakSession,
    this.pendingReportSession,
    this.pendingReportSessions = const <TechnicianWorkSession>[],
    this.unassignedSession,
    this.cancelledSession,
    this.autoClosedSessions = const <TechnicianWorkSession>[],
    this.overdueAutoSubmittedSessions = const <TechnicianWorkSession>[],
    this.nextWindowCode,
  });

  final String workDate;
  final List<TechnicianJob> jobs;
  final TechnicianWorkSession? activeSession;
  final List<TechnicianWorkSession> activeSessions;
  final TechnicianWorkSession? breakSession;
  final TechnicianWorkSession? pendingReportSession;
  final List<TechnicianWorkSession> pendingReportSessions;
  final TechnicianWorkSession? unassignedSession;
  final TechnicianWorkSession? cancelledSession;
  final List<TechnicianWorkSession> autoClosedSessions;
  final List<TechnicianWorkSession> overdueAutoSubmittedSessions;
  final List<TechnicianWorkSession> todaySessions;
  final Set<String> completedWindows;
  final String? nextWindowCode;

  List<TechnicianWorkSession> get allActiveSessions =>
      activeSessions.isNotEmpty
      ? activeSessions
      : (activeSession != null ? <TechnicianWorkSession>[activeSession!] : const <TechnicianWorkSession>[]);

  List<TechnicianWorkSession> get allPendingReportSessions =>
      pendingReportSessions.isNotEmpty
      ? pendingReportSessions
      : (pendingReportSession != null
            ? <TechnicianWorkSession>[pendingReportSession!]
            : const <TechnicianWorkSession>[]);

  Set<String> get activeJobIds => {
    for (final s in allActiveSessions)
      if (s.jobId.isNotEmpty) s.jobId,
  };

  bool get hasActiveSession => allActiveSessions.isNotEmpty;
  bool get hasPendingReport => allPendingReportSessions.isNotEmpty;
  bool get isOnBreak => breakSession != null && !hasActiveSession;

  factory TechnicianDashboardData.fromJson(Map<String, dynamic> json) {
    final rawJobs = json['jobs'];
    final jobs = rawJobs is List
        ? rawJobs
              .whereType<Map>()
              .map((m) => TechnicianJob.fromJson(Map<String, dynamic>.from(m)))
              .toList(growable: false)
        : const <TechnicianJob>[];

    final rawSessions = json['todaySessions'];
    final sessions = rawSessions is List
        ? rawSessions
              .whereType<Map>()
              .map(
                (m) => TechnicianWorkSession.fromJson(
                  Map<String, dynamic>.from(m),
                ),
              )
              .toList(growable: false)
        : const <TechnicianWorkSession>[];

    final rawActive = json['activeSession'];
    final active = rawActive is Map
        ? TechnicianWorkSession.fromJson(Map<String, dynamic>.from(rawActive))
        : null;

    final rawActiveList = json['activeSessions'];
    final activeList = rawActiveList is List
        ? rawActiveList
              .whereType<Map>()
              .map(
                (m) => TechnicianWorkSession.fromJson(
                  Map<String, dynamic>.from(m),
                ),
              )
              .toList(growable: false)
        : (active != null ? <TechnicianWorkSession>[active] : const <TechnicianWorkSession>[]);

    final rawBreak = json['breakSession'];
    final breakSess = rawBreak is Map
        ? TechnicianWorkSession.fromJson(Map<String, dynamic>.from(rawBreak))
        : null;

    final rawPendingRep = json['pendingReportSession'];
    final pendingRep = rawPendingRep is Map
        ? TechnicianWorkSession.fromJson(
            Map<String, dynamic>.from(rawPendingRep),
          )
        : null;

    final rawPendingList = json['pendingReportSessions'];
    final pendingList = rawPendingList is List
        ? rawPendingList
              .whereType<Map>()
              .map(
                (m) => TechnicianWorkSession.fromJson(
                  Map<String, dynamic>.from(m),
                ),
              )
              .toList(growable: false)
        : (pendingRep != null
              ? <TechnicianWorkSession>[pendingRep]
              : const <TechnicianWorkSession>[]);

    final rawCompleted = json['completedWindows'];
    final completed = rawCompleted is List
        ? rawCompleted.map((e) => e.toString()).toSet()
        : <String>{};

    return TechnicianDashboardData(
      workDate: (json['workDate'] ?? '').toString(),
      jobs: jobs,
      activeSession: active ?? (activeList.isNotEmpty ? activeList.first : null),
      activeSessions: activeList,
      breakSession: breakSess,
      pendingReportSession:
          pendingRep ?? (pendingList.isNotEmpty ? pendingList.first : null),
      pendingReportSessions: pendingList,
      todaySessions: sessions,
      completedWindows: completed,
      nextWindowCode: json['nextWindowCode']?.toString(),
    );
  }
}

class TechnicianHistoryItem {
  const TechnicianHistoryItem({
    required this.sessionId,
    required this.technicianName,
    required this.isMine,
    required this.jobCode,
    required this.jobTitle,
    required this.sessionStatus,
    required this.checkInAt,
    this.checkOutAt,
    this.durationMinutes,
    this.jobStatusAtCheckout,
    this.hasGps = false,
    this.reportId,
    this.reportNumber,
    this.workType,
    this.workDescription,
    this.findings,
    this.recommendations,
    this.photoCount = 0,
    this.photoUrls = const [],
    this.reportStatus,
    this.hoursWorked,
  });

  final String sessionId;
  final String technicianName;
  final bool isMine;
  final String jobCode;
  final String jobTitle;
  final String sessionStatus;
  final String checkInAt;
  final String? checkOutAt;
  final double? durationMinutes;
  final String? jobStatusAtCheckout;
  final bool hasGps;
  final String? reportId;
  final String? reportNumber;
  final String? workType;
  final String? workDescription;
  final String? findings;
  final String? recommendations;
  final int photoCount;
  final List<String> photoUrls;
  final String? reportStatus;
  final double? hoursWorked;

  bool get hasReport => reportId != null && reportId!.isNotEmpty;

  factory TechnicianHistoryItem.fromJson(Map<String, dynamic> json) =>
      TechnicianHistoryItem(
        sessionId: (json['sessionId'] ?? '').toString(),
        technicianName: (json['technicianName'] ?? 'Technician').toString(),
        isMine: json['isMine'] == true,
        jobCode: (json['jobCode'] ?? 'JOB').toString(),
        jobTitle: (json['jobTitle'] ?? '').toString(),
        sessionStatus: (json['sessionStatus'] ?? 'completed').toString(),
        checkInAt: (json['checkInAt'] ?? '').toString(),
        checkOutAt: json['checkOutAt']?.toString(),
        durationMinutes: json['durationMinutes'] is num
            ? (json['durationMinutes'] as num).toDouble()
            : double.tryParse(json['durationMinutes']?.toString() ?? ''),
        jobStatusAtCheckout: json['jobStatusAtCheckout']?.toString(),
        hasGps: json['hasGps'] == true,
        reportId: json['reportId']?.toString(),
        reportNumber: json['reportNumber']?.toString(),
        workType: json['workType']?.toString(),
        workDescription: json['workDescription']?.toString(),
        findings: json['findings']?.toString(),
        recommendations: json['recommendations']?.toString(),
        photoCount: json['photoCount'] is num
            ? (json['photoCount'] as num).toInt()
            : 0,
        photoUrls: json['photoUrls'] is List
            ? (json['photoUrls'] as List)
                .map((e) => e.toString())
                .where((s) => s.trim().isNotEmpty)
                .toList(growable: false)
            : const [],
        reportStatus: json['reportStatus']?.toString(),
        hoursWorked: json['hoursWorked'] is num
            ? (json['hoursWorked'] as num).toDouble()
            : double.tryParse(json['hoursWorked']?.toString() ?? ''),
      );
}

class TechnicianHistoryResponse {
  const TechnicianHistoryResponse({required this.isAdmin, required this.items});

  final bool isAdmin;
  final List<TechnicianHistoryItem> items;
}
