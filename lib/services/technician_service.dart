import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import 'api_client_factory.dart';
import 'attendance_service.dart';
import 'auth_service.dart';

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
  }.contains(status.toLowerCase());

  bool get isSubmittedAwaitingClose =>
      isMine && reportSubmitted && lastCheckoutStatus != 'in_progress';

  bool get isSelectableForCheckIn =>
      isMine && !isClosedOnBackend && !isSubmittedAwaitingClose;

  TechnicianJob copyWith({
    String? status,
    bool? reportSubmitted,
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
    this.breakSession,
    this.pendingReportSession,
    this.unassignedSession,
    this.nextWindowCode,
  });

  final String workDate;
  final List<TechnicianJob> jobs;
  final TechnicianWorkSession? activeSession;
  final TechnicianWorkSession? breakSession;
  final TechnicianWorkSession? pendingReportSession;
  final TechnicianWorkSession? unassignedSession;
  final List<TechnicianWorkSession> todaySessions;
  final Set<String> completedWindows;
  final String? nextWindowCode;

  bool get hasPendingReport => pendingReportSession != null;
  bool get isOnBreak => breakSession != null && activeSession == null;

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

    final rawCompleted = json['completedWindows'];
    final completed = rawCompleted is List
        ? rawCompleted.map((e) => e.toString()).toSet()
        : <String>{};

    return TechnicianDashboardData(
      workDate: (json['workDate'] ?? '').toString(),
      jobs: jobs,
      activeSession: active,
      breakSession: breakSess,
      pendingReportSession: pendingRep,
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
    this.checkInSelfieStorageKey,
    this.checkOutSelfieStorageKey,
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
  final String? checkInSelfieStorageKey;
  final String? checkOutSelfieStorageKey;
  final String? reportStatus;
  final double? hoursWorked;

  bool get hasReport => reportId != null && reportId!.isNotEmpty;

  static List<String> extractPhotoUrls(dynamic rawPhotos) {
    if (rawPhotos is! List) return const [];
    final urls = <String>[];
    for (final entry in rawPhotos) {
      if (entry is String) {
        final s = entry.trim();
        if (s.isNotEmpty) urls.add(s);
      } else if (entry is Map) {
        final map = Map<String, dynamic>.from(entry);
        final raw =
            (map['url'] ??
                    map['storageKey'] ??
                    map['storage_key'] ??
                    map['path'])
                ?.toString()
                .trim();
        if (raw != null && raw.isNotEmpty) urls.add(raw);
      }
    }
    return List<String>.unmodifiable(urls);
  }

  factory TechnicianHistoryItem.fromJson(Map<String, dynamic> json) {
    final parsedUrls = extractPhotoUrls(json['photoUrls'] ?? json['photos']);
    final rawCount = json['photoCount'] is num
        ? (json['photoCount'] as num).toInt()
        : 0;
    return TechnicianHistoryItem(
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
      photoCount: rawCount > 0 ? rawCount : parsedUrls.length,
      photoUrls: parsedUrls,
      checkInSelfieStorageKey:
          (json['checkInSelfieStorageKey'] ??
                  json['check_in_selfie_storage_key'] ??
                  json['selfieStorageKey'] ??
                  json['selfie_storage_key'])
              ?.toString(),
      checkOutSelfieStorageKey:
          (json['checkOutSelfieStorageKey'] ??
                  json['check_out_selfie_storage_key'])
              ?.toString(),
      reportStatus: json['reportStatus']?.toString(),
      hoursWorked: json['hoursWorked'] is num
          ? (json['hoursWorked'] as num).toDouble()
          : double.tryParse(json['hoursWorked']?.toString() ?? ''),
    );
  }
}

class TechnicianHistoryResponse {
  const TechnicianHistoryResponse({required this.isAdmin, required this.items});

  final bool isAdmin;
  final List<TechnicianHistoryItem> items;
}

/// REST client for Technician field-job attendance (`GET /technician/my-jobs`,
/// `POST /technician/check-in`, `POST /technician/check-out`).
/// Strictly restricted to accounts carrying the `Technician` role.
class TechnicianService {
  @visibleForTesting
  static Future<TechnicianDashboardData> Function()? getMyJobsOverride;

  /// True when a test override is active (used to disable live background polling in tests).
  static bool get isUsingMockOverride => getMyJobsOverride != null;

  static http.Client _client = createApiClient();

  @visibleForTesting
  static void debugOverrideClient(http.Client client) {
    _client = client;
  }

  @visibleForTesting
  static void debugResetClient() {
    _client = createApiClient();
  }

  static const Duration _referenceCacheTtl = Duration(minutes: 5);
  static String? _nestFallbackBaseUrl;
  static DateTime? _refCacheLoadedAt;
  static List<Map<String, dynamic>>? _cachedProjects;
  static List<Map<String, dynamic>>? _cachedVessels;
  static List<Map<String, dynamic>>? _cachedAssets;

  static TechnicianDashboardData? lastDashboardData;
  static final ValueNotifier<int> returnedReportCount = ValueNotifier<int>(0);
  static final Set<String> _returnedReportIds = {};
  static final Map<String, String> _submittedRevisionVersions = {};

  static void clearCachedDashboard() {
    _returnedReportIds.clear();
    _submittedRevisionVersions.clear();
    returnedReportCount.value = 0;
    lastDashboardData = null;
    _nestFallbackBaseUrl = null;
    _refCacheLoadedAt = null;
    _cachedProjects = null;
    _cachedVessels = null;
    _cachedAssets = null;
  }

  // [Flutter-Backend API contract alignment, Phase 4/6] `GET /team-members`
  // used to be fetched here too and cached alongside projects/vessels/
  // assets, but its only consumer was _resolveTeamMemberFromList -- a
  // function that matched the signed-in user against this list to learn
  // their `hr.team_members.id` "even when it differs from core.users.id".
  // That premise is no longer true: hr.team_members was merged into
  // core.users (confirmed this session), so TeamMember.id === User.id
  // always now, and the match it performed was already fully redundant
  // with the direct core.users.id comparisons done elsewhere. Removed
  // both the dead consumer and this now-unnecessary API call -- per
  // Phase 4 ("Do not assume that every module requires the Team Member
  // API to resolve identity") and Phase 6 ("avoid unnecessary API calls
  // and redundant identity resolution").
  static Future<
    ({
      List<Map<String, dynamic>> projects,
      List<Map<String, dynamic>> vessels,
      List<Map<String, dynamic>> assets,
    })
  >
  _getReferenceData(
    http.Client client,
    Map<String, String> headers, {
    bool forceRefresh = false,
  }) async {
    final loadedAt = _refCacheLoadedAt;
    if (!forceRefresh &&
        loadedAt != null &&
        DateTime.now().difference(loadedAt) < _referenceCacheTtl &&
        _cachedProjects != null &&
        _cachedVessels != null &&
        _cachedAssets != null) {
      return (
        projects: _cachedProjects!,
        vessels: _cachedVessels!,
        assets: _cachedAssets!,
      );
    }
    final res = await Future.wait<List<Map<String, dynamic>>>([
      _safeGetList(client, headers, '/projects'),
      _safeGetList(client, headers, '/vessels'),
      _safeGetList(client, headers, '/assets'),
    ]);
    _cachedProjects = res[0];
    _cachedVessels = res[1];
    _cachedAssets = res[2];
    _refCacheLoadedAt = DateTime.now();
    return (projects: res[0], vessels: res[1], assets: res[2]);
  }

  @visibleForTesting
  static Future<Map<String, dynamic>> Function({
    required String jobId,
    required String jobSource,
    required String windowCode,
    double? latitude,
    double? longitude,
    double? accuracy,
    String? photoStorageKey,
    String? notes,
  })?
  checkInOverride;

  @visibleForTesting
  static Future<Map<String, dynamic>> Function({
    required String sessionId,
    required String windowCode,
    required String jobStatus,
    double? latitude,
    double? longitude,
    double? accuracy,
    String? photoStorageKey,
    String? notes,
  })?
  checkOutOverride;

  @visibleForTesting
  static Future<Map<String, dynamic>> Function({
    required String sessionId,
    required String workDescription,
    required String workType,
    String? findings,
    String? recommendations,
    List<String> photos,
  })?
  submitReportOverride;

  @visibleForTesting
  static Future<TechnicianHistoryResponse> Function()? getHistoryOverride;

  @visibleForTesting
  static Future<Map<String, dynamic>> Function({
    required String sessionId,
    double? latitude,
    double? longitude,
    double? accuracy,
    String? photoStorageKey,
  })?
  startBreakOverride;

  @visibleForTesting
  static Future<Map<String, dynamic>> Function({
    required String sessionId,
    required String jobStatus,
  })?
  endFromBreakOverride;

  static Future<Map<String, String>> _authHeaders() async {
    final token = await AuthService.getToken();
    return {
      'Content-Type': 'application/json',
      if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
    };
  }

  static Map<String, dynamic> _decodeJson(http.Response res) {
    try {
      final decoded = jsonDecode(res.body);
      if (decoded is Map<String, dynamic>) return decoded;
    } catch (_) {}
    return <String, dynamic>{};
  }

  static List<Map<String, dynamic>> _extractList(String body) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is List) {
        return decoded
            .whereType<Map>()
            .map((m) => Map<String, dynamic>.from(m))
            .toList(growable: false);
      }
      if (decoded is Map) {
        for (final key in const [
          'data',
          'items',
          'workOrders',
          'work_orders',
          'workAssignments',
          'work_assignments',
          'workSessions',
          'work_sessions',
          'sessions',
          'reports',
          'technicianReports',
          'rows',
          'results',
        ]) {
          final v = decoded[key];
          if (v is List) {
            return v
                .whereType<Map>()
                .map((m) => Map<String, dynamic>.from(m))
                .toList(growable: false);
          }
          if (v is Map) {
            for (final nested in const ['items', 'data', 'rows']) {
              if (v[nested] is List) {
                return (v[nested] as List)
                    .whereType<Map>()
                    .map((m) => Map<String, dynamic>.from(m))
                    .toList(growable: false);
              }
            }
          }
        }
      }
    } catch (_) {}
    return const <Map<String, dynamic>>[];
  }

  static String? _pickStr(Map<String, dynamic> map, List<String> keys) {
    for (final k in keys) {
      final v = map[k];
      if (v != null && v.toString().trim().isNotEmpty) {
        return v.toString().trim();
      }
    }
    return null;
  }

  static double? _pickDouble(Map<String, dynamic> map, List<String> keys) {
    for (final k in keys) {
      final v = map[k];
      if (v is num) return v.toDouble();
      if (v != null) {
        final parsed = double.tryParse(v.toString());
        if (parsed != null) return parsed;
      }
    }
    return null;
  }

  // [Flutter-Backend API contract alignment, Phase 4] There is exactly one
  // canonical identity value in this Backend: core.users.id, obtained from
  // `/auth/me` (AuthService.getSavedUser()['id']) or the JWT subject.
  // Every module that scopes data to "me" -- WorkSession.userId,
  // WorkAssignment.teamMemberId, TechnicianReport.technicianId,
  // DeviceScan.teamMemberId -- resolves directly to that same UUID (just
  // under different field names per module, handled on the response side
  // by _pickStr's per-call candidate lists, which is legitimate and
  // unrelated to this). This set used to also include `employeeCode`/
  // `employee_code` and a nested `employee.id` as "candidate self ids" --
  // removed: employeeCode is a human-readable code, not the canonical
  // UUID the Backend's own relationships use, and a nested employee
  // object's own id is a different table's PK, not necessarily
  // core.users.id. Kept `id`/`userId`/`user_id` only, since those are
  // just different spellings of the one real value on the cached
  // `/auth/me` user object, not different identities.
  static Future<Set<String>> _currentUserIds() async {
    final user = await AuthService.getSavedUser();
    if (user == null) return const {};
    final ids = <String>{};
    for (final k in const ['id', 'userId', 'user_id']) {
      final v = user[k]?.toString().trim();
      if (v != null && v.isNotEmpty) ids.add(v);
    }
    return ids;
  }

  /// Parses the `technicians: [{id, name}]` array that the EMS API embeds in
  /// each work order. Returns all technician names and whether the signed-in
  /// user is one of them, matched by user id only. [Flutter-Backend API
  /// contract alignment, Phase 4] Previously also matched by lower-cased
  /// username/display-name/email as a fallback -- removed: the Backend has
  /// exactly one canonical identity (core.users.id) and every technician
  /// entry here carries a real id field resolving to it, so name/email
  /// matching was solving an identity-aliasing problem this Backend
  /// doesn't have, while risking a false match between two technicians
  /// with similar display names.
  static ({List<String> names, bool isMine}) _parseTechnicians(
    Map<String, dynamic> raw,
    Set<String> userIds,
  ) {
    final names = <String>[];
    var mine = false;
    for (final key in const [
      'technicians',
      'assignedTechnicians',
      'assigned_technicians',
      'assignees',
    ]) {
      final list = raw[key];
      if (list is! List) continue;
      for (final item in list) {
        if (item is Map) {
          final m = Map<String, dynamic>.from(item);
          final nested = m['user'] ?? m['employee'];
          final id =
              _pickStr(m, const ['userId', 'user_id', 'id']) ??
              (nested is Map ? nested['id']?.toString() : null);
          final name =
              _pickStr(m, const [
                'name',
                'fullName',
                'full_name',
                'displayName',
                'username',
              ]) ??
              (nested is Map
                  ? _pickStr(Map<String, dynamic>.from(nested), const [
                      'name',
                      'username',
                    ])
                  : null);
          if (name != null && !names.contains(name)) names.add(name);
          if (id != null && userIds.contains(id)) {
            mine = true;
          }
        } else if (item != null) {
          final s = item.toString().trim();
          if (s.isEmpty) continue;
          if (userIds.contains(s)) {
            mine = true;
          }
        }
      }
    }
    return (names: names, isMine: mine);
  }

  static String _todayDateStr() {
    final now = DateTime.now();
    return '${now.year.toString().padLeft(4, '0')}-'
        '${now.month.toString().padLeft(2, '0')}-'
        '${now.day.toString().padLeft(2, '0')}';
  }

  static bool _isTodayIso(String? iso) {
    if (iso == null || iso.isEmpty) return false;
    final dt = DateTime.tryParse(iso)?.toLocal();
    if (dt == null) return false;
    final now = DateTime.now();
    return dt.year == now.year && dt.month == now.month && dt.day == now.day;
  }

  static Uri _paginatedUri(String path, int page, int limit) {
    final baseUri = Uri.parse('${AuthService.baseUrl}$path');
    final params = Map<String, String>.from(baseUri.queryParameters);
    params.putIfAbsent('limit', () => '$limit');
    if (page > 1) {
      params['page'] = '$page';
    }
    return baseUri.replace(queryParameters: params);
  }

  static int? _extractTotalPages(String body) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map) {
        final direct = decoded['totalPages'] ?? decoded['total_pages'];
        if (direct is num) return direct.toInt();
        final meta = decoded['meta'] ?? decoded['pagination'];
        if (meta is Map) {
          final mTotal = meta['totalPages'] ?? meta['total_pages'];
          if (mTotal is num) return mTotal.toInt();
        }
        if (decoded['hasNextPage'] == true ||
            decoded['has_next_page'] == true) {
          return 2;
        }
      }
    } catch (_) {}
    return null;
  }

  static Future<List<Map<String, dynamic>>> _getPaginatedList(
    http.Client client,
    Map<String, String> headers,
    String path, {
    bool throwOnError = false,
  }) async {
    const pageSize = 200;
    const maxPages = 5;
    final all = <Map<String, dynamic>>[];

    for (var page = 1; page <= maxPages; page++) {
      final res = await client
          .get(_paginatedUri(path, page, pageSize), headers: headers)
          .timeout(const Duration(seconds: 15));
      if (res.statusCode < 200 || res.statusCode >= 300) {
        if (res.statusCode == 401 || (throwOnError && page == 1)) {
          final errBody = _decodeJson(res);
          throw TechnicianApiException(
            statusCode: res.statusCode,
            message:
                errBody['message']?.toString() ??
                'Request failed (${res.statusCode}).',
          );
        }
        break;
      }
      final items = _extractList(res.body);
      all.addAll(items);
      final totalPages = _extractTotalPages(res.body);
      if (totalPages != null) {
        if (page >= totalPages) break;
      } else if (items.length < pageSize) {
        break;
      }
      if (items.isEmpty) break;
    }
    return all;
  }

  static int _compareIsoTimestamps(String a, String b) {
    final dtA = DateTime.tryParse(a)?.toUtc();
    final dtB = DateTime.tryParse(b)?.toUtc();
    if (dtA != null && dtB != null) return dtA.compareTo(dtB);
    return a.compareTo(b);
  }

  static Future<List<Map<String, dynamic>>> _safeGetList(
    http.Client client,
    Map<String, String> headers,
    String path,
  ) async {
    try {
      return await _getPaginatedList(client, headers, path);
    } on TechnicianApiException catch (e) {
      if (e.statusCode == 401) rethrow;
    } catch (_) {}
    return const <Map<String, dynamic>>[];
  }

  // [Flutter-Backend API contract alignment] `GET /work-sessions/active`
  // does NOT return a list -- its response is a single wrapped object,
  // `{activeSession: WorkSession | null}` (work-sessions.controller.ts).
  // _safeGetList/_extractList only ever recognize a List under known keys
  // (data/items/workSessions/...), so even once the required `userId`
  // query param is supplied, feeding this response through _safeGetList
  // would still silently yield nothing. Parsed here directly instead, as
  // a 0-or-1-item list so it still composes with the rest of this file's
  // "list of raw session maps" plumbing.
  static Future<List<Map<String, dynamic>>> _getActiveSessionAsList(
    http.Client client,
    Map<String, String> headers,
    String selfUserId,
  ) async {
    try {
      final res = await client
          .get(
            Uri.parse(
              '${AuthService.baseUrl}/work-sessions/active?userId=${Uri.encodeQueryComponent(selfUserId)}',
            ),
            headers: headers,
          )
          .timeout(const Duration(seconds: 15));
      if (res.statusCode == 401) {
        throw TechnicianApiException(statusCode: 401, message: 'Unauthorized');
      }
      if (res.statusCode >= 200 && res.statusCode < 300) {
        final decoded = jsonDecode(res.body);
        final activeSession = decoded is Map ? decoded['activeSession'] : null;
        if (activeSession is Map) {
          return [Map<String, dynamic>.from(activeSession)];
        }
      }
    } on TechnicianApiException catch (e) {
      if (e.statusCode == 401) rethrow;
    } catch (_) {}
    return const <Map<String, dynamic>>[];
  }

  static Future<List<Map<String, dynamic>>?> _tryGetAssignments(
    http.Client client,
    Map<String, String> headers,
    String? selfUserId,
  ) async {
    try {
      // [Flutter-Backend API contract alignment] `GET /work-assignments`
      // requires `?teamMemberId=<self>` for a non-elevated caller (the
      // Backend's own self-service exception on this route -- see
      // work-assignments.controller.ts: an unscoped query is rejected with
      // a 403 "You can only view your own Work Assignments" unless the
      // caller holds the elevated `work_assignments.read` permission).
      // `teamMemberId` is this route's own, un-renamed query param name,
      // but the value it expects is the same canonical core.users.id as
      // every other module -- not a separate Team Member identity.
      final path = selfUserId == null || selfUserId.isEmpty
          ? '/work-assignments'
          : '/work-assignments?teamMemberId=${Uri.encodeQueryComponent(selfUserId)}';
      return await _getPaginatedList(client, headers, path, throwOnError: true);
    } on TechnicianApiException catch (e) {
      if (e.statusCode == 401) rethrow;
    } catch (_) {}
    return null;
  }

  static Future<List<Map<String, dynamic>>> _getReports(
    http.Client client,
    Map<String, String> headers,
  ) async {
    try {
      final res = await client
          .get(
            Uri.parse('${AuthService.baseUrl}/technician-reports'),
            headers: headers,
          )
          .timeout(const Duration(seconds: 15));
      if (res.statusCode == 401) {
        throw TechnicianApiException(statusCode: 401, message: 'Unauthorized');
      }
      if (res.statusCode >= 200 && res.statusCode < 300) {
        return _extractList(res.body);
      }
    } on TechnicianApiException catch (e) {
      if (e.statusCode == 401) rethrow;
    } catch (_) {}
    return const <Map<String, dynamic>>[];
  }

  static Future<TechnicianDashboardData> _getMyJobsFromNestApi(
    http.Client client,
    Map<String, String> headers, {
    bool forceRefreshReference = false,
    Map<String, dynamic>? prefetchedAttendanceStatus,
  }) async {
    final rawOrders = await _getPaginatedList(
      client,
      headers,
      '/work-orders',
      throwOnError: true,
    );

    final user = await AuthService.getSavedUser();
    final currentUserName = user?['name']?.toString().trim();
    final selfUserId = user?['id']?.toString();
    final userIds = await _currentUserIds();
    final results = await Future.wait<dynamic>([
      _tryGetAssignments(client, headers, selfUserId),
      _safeGetList(client, headers, '/work-sessions'),
      _getReports(client, headers),
      if (prefetchedAttendanceStatus != null)
        Future<Map<String, dynamic>>.value(prefetchedAttendanceStatus)
      else
        AttendanceService.getAttendanceStatus().catchError(
          (_) => <String, dynamic>{},
        ),
      _getReferenceData(client, headers, forceRefresh: forceRefreshReference),
      // [Flutter-Backend API contract alignment] `GET /work-sessions/active`
      // requires `?userId=...` -- the Backend throws a 404
      // "userId query param is required" without it, so this call used to
      // 404 on every single invocation (silently swallowed by
      // _safeGetList), making `activeSessions` always empty.
      selfUserId == null || selfUserId.isEmpty
          ? Future.value(const <Map<String, dynamic>>[])
          : _getActiveSessionAsList(client, headers, selfUserId),
      _safeGetList(client, headers, '/work-orders/scheduling'),
    ]);

    final loadedAssignments = results[0] as List<Map<String, dynamic>>?;
    final rawAssignments = loadedAssignments ?? const <Map<String, dynamic>>[];
    final baseSessions = results[1] as List<Map<String, dynamic>>;
    final activeSessions = results[5] as List<Map<String, dynamic>>;
    final seenSessionIds = <String>{
      for (final s in baseSessions)
        if ((s['id'] ?? '').toString().trim().isNotEmpty)
          s['id'].toString().trim(),
    };
    final rawSessions = <Map<String, dynamic>>[
      ...baseSessions,
      for (final s in activeSessions)
        if (!seenSessionIds.contains((s['id'] ?? '').toString().trim())) s,
    ];
    final rawReports = results[2] as List<Map<String, dynamic>>;
    final scheduledJobs = results[6] as List<Map<String, dynamic>>;
    final attStatus = results[3] as Map<String, dynamic>;
    final refs =
        results[4]
            as ({
              List<Map<String, dynamic>> projects,
              List<Map<String, dynamic>> vessels,
              List<Map<String, dynamic>> assets,
            });
    final rawProjects = refs.projects;
    final rawVessels = refs.vessels;
    final rawAssets = refs.assets;

    final vesselNameById = <String, String>{};
    for (final v in rawVessels) {
      final id = _pickStr(v, const ['id']);
      final name = _pickStr(v, const [
        'name',
        'vesselName',
        'vessel_name',
        'title',
      ]);
      if (id != null && name != null) vesselNameById[id] = name;
    }

    final assetById = <String, Map<String, dynamic>>{};
    for (final a in rawAssets) {
      final id = _pickStr(a, const ['id']);
      if (id != null) assetById[id] = a;
    }

    final projectById = <String, Map<String, dynamic>>{};
    for (final p in rawProjects) {
      final id = _pickStr(p, const ['id']);
      if (id != null) projectById[id] = p;
    }

    // Map assignments -> which workOrderIds belong to current user +
    // forward-compatible 004_db_first_alignment dispatch metadata.
    final myAssignedOrderIds = <String>{};
    final assignedNameByOrder = <String, String>{};
    final assignMetaByOrder = <String, Map<String, String>>{};
    final assignMetaFromMine = <String>{};
    void registerAssignment(Map<String, dynamic> a, {String? fallbackOrderId}) {
      final woId =
          _pickStr(a, const ['workOrderId', 'work_order_id', 'jobId']) ??
          fallbackOrderId;
      if (woId == null) return;
      final empObj =
          a['user'] ?? a['employee'] ?? a['technician'] ?? a['assignee'];
      final empId =
          _pickStr(a, const [
            'userId',
            'user_id',
            'teamMemberId',
            'team_member_id',
            'employeeId',
            'employee_id',
            'technicianId',
            'technician_id',
          ]) ??
          (empObj is Map ? empObj['id']?.toString() : null);
      final empName =
          _pickStr(a, const [
            'userName',
            'user_name',
            'employeeName',
            'employee_name',
            'technicianName',
            'technician_name',
            'assigneeName',
            'assignedToName',
            'assigned_to_name',
          ]) ??
          (empObj is Map
              ? _pickStr(Map<String, dynamic>.from(empObj), const [
                  'name',
                  'fullName',
                  'full_name',
                  'displayName',
                  'username',
                ])
              : null);
      if (empName != null && !assignedNameByOrder.containsKey(woId)) {
        assignedNameByOrder[woId] = empName;
      }
      final isForCurrentUser = empId != null && userIds.contains(empId);
      if (isForCurrentUser) {
        myAssignedOrderIds.add(woId);
        if (currentUserName != null &&
            currentUserName.isNotEmpty &&
            !assignedNameByOrder.containsKey(woId)) {
          assignedNameByOrder[woId] = currentUserName;
        }
      }

      if (isForCurrentUser || !assignMetaFromMine.contains(woId)) {
        final meta = Map<String, String>.from(
          assignMetaByOrder[woId] ?? const <String, String>{},
        );
        final aJobCode = _pickStr(a, const ['jobCode', 'job_code']);
        final aShiftDate = _pickStr(a, const ['shiftDate', 'shift_date']);
        final aStartTime = _pickStr(a, const ['startTime', 'start_time']);
        final aEndTime = _pickStr(a, const ['endTime', 'end_time']);
        final aLocation = _pickStr(a, const [
          'location',
          'siteName',
          'site_name',
        ]);
        final aTaskDesc = _pickStr(a, const [
          'taskDescription',
          'task_description',
        ]);
        if (aJobCode != null) meta['jobCode'] = aJobCode;
        if (aShiftDate != null) meta['shiftDate'] = aShiftDate;
        if (aStartTime != null) meta['startTime'] = aStartTime;
        if (aEndTime != null) meta['endTime'] = aEndTime;
        if (aLocation != null) meta['location'] = aLocation;
        if (aTaskDesc != null) meta['taskDescription'] = aTaskDesc;
        if (meta.isNotEmpty) {
          assignMetaByOrder[woId] = meta;
          if (isForCurrentUser) assignMetaFromMine.add(woId);
        }
      }
    }

    for (final a in rawAssignments) {
      registerAssignment(a);
    }

    // Build jobs list from /work-orders
    final orderById = <String, TechnicianJob>{};
    final jobs = <TechnicianJob>[];
    for (final wo in rawOrders) {
      final id = _pickStr(wo, const ['id']);
      if (id == null) continue;

      // Also check embedded assignments inside the work order object
      for (final embedKey in const [
        'assignments',
        'workAssignments',
        'work_assignments',
      ]) {
        final embedded = wo[embedKey];
        if (embedded is List) {
          for (final item in embedded.whereType<Map>()) {
            registerAssignment(
              Map<String, dynamic>.from(item),
              fallbackOrderId: id,
            );
          }
        }
      }

      final woNumber = _pickStr(wo, const [
        'number',
        'workOrderNumber',
        'work_order_number',
        'jobCode',
        'job_code',
        'woNumber',
        'wo_number',
        'code',
        'orderNumber',
        'order_number',
      ]);
      final title =
          _pickStr(wo, const [
            'title',
            'name',
            'subject',
            'workTitle',
            'work_title',
          ]) ??
          '';
      final desc =
          _pickStr(wo, const [
            'description',
            'notes',
            'details',
            'scope',
            'summary',
            'remarks',
          ]) ??
          '';
      final status = (_pickStr(wo, const ['status']) ?? 'open').toLowerCase();
      final priority =
          (_pickStr(wo, const [
                    'priority',
                    'priorityLevel',
                    'priority_level',
                    'urgency',
                  ]) ??
                  'medium')
              .toLowerCase();
      final projectId = _pickStr(wo, const ['projectId', 'project_id']);
      final assetId = _pickStr(wo, const ['assetId', 'asset_id']);
      final vesselId = _pickStr(wo, const ['vesselId', 'vessel_id']);
      final projMap = projectId != null ? projectById[projectId] : null;
      final assetMap = assetId != null ? assetById[assetId] : null;

      final projectObj = wo['project'];
      final projectName =
          _pickStr(wo, const ['projectName', 'project_name']) ??
          (projectObj is Map
              ? _pickStr(Map<String, dynamic>.from(projectObj), const [
                  'name',
                  'title',
                  'projectName',
                ])
              : null) ??
          (projMap != null
              ? _pickStr(projMap, const ['name', 'title', 'projectName'])
              : null);

      final directVesselObj = wo['vessel'];
      final projVesselObj = projMap?['vessel'];
      final projVesselId = projMap != null
          ? _pickStr(projMap, const ['vesselId', 'vessel_id'])
          : null;
      final assetVesselObj = assetMap?['vessel'];
      final assetVesselId = assetMap != null
          ? _pickStr(assetMap, const ['vesselId', 'vessel_id'])
          : null;

      final vesselName =
          _pickStr(wo, const [
            'vesselName',
            'vessel_name',
            'boatName',
            'boat_name',
          ]) ??
          (directVesselObj is Map
              ? _pickStr(Map<String, dynamic>.from(directVesselObj), const [
                  'name',
                  'vesselName',
                  'title',
                ])
              : null) ??
          (vesselId != null ? vesselNameById[vesselId] : null) ??
          (projMap != null
              ? _pickStr(projMap, const ['vesselName', 'vessel_name'])
              : null) ??
          (projVesselObj is Map
              ? _pickStr(Map<String, dynamic>.from(projVesselObj), const [
                  'name',
                  'vesselName',
                ])
              : null) ??
          (projVesselId != null ? vesselNameById[projVesselId] : null) ??
          (assetVesselObj is Map
              ? _pickStr(Map<String, dynamic>.from(assetVesselObj), const [
                  'name',
                  'vesselName',
                ])
              : null) ??
          (assetVesselId != null ? vesselNameById[assetVesselId] : null) ??
          (assetMap != null
              ? _pickStr(assetMap, const ['name', 'assetName', 'title'])
              : null);

      final location = _pickStr(wo, const [
        'location',
        'siteName',
        'site_name',
      ]);

      final rawAssignedTo = wo['assignedTo'] ?? wo['assigned_to'];
      final techInfo = _parseTechnicians(wo, userIds);
      final assignedObj =
          (rawAssignedTo is Map ? rawAssignedTo : null) ??
          wo['assignedToUser'] ??
          wo['assigned_to_user'] ??
          wo['assignee'] ??
          wo['assignedUser'] ??
          wo['technician'] ??
          wo['user'];
      final directAssigneeId =
          (rawAssignedTo is String && rawAssignedTo.trim().isNotEmpty
              ? rawAssignedTo.trim()
              : null) ??
          _pickStr(wo, const [
            'assignedToId',
            'assigned_to_id',
            'assigneeId',
            'assignee_id',
            'technicianId',
            'technician_id',
          ]) ??
          (assignedObj is Map ? assignedObj['id']?.toString() : null);

      final isMine =
          myAssignedOrderIds.contains(id) ||
          techInfo.isMine ||
          (directAssigneeId != null && userIds.contains(directAssigneeId));

      final directAssigneeName =
          (techInfo.names.isNotEmpty ? techInfo.names.join(', ') : null) ??
          _pickStr(wo, const [
            'assignedToName',
            'assigned_to_name',
            'assigneeName',
            'assignee_name',
            'technicianName',
            'technician_name',
            'userName',
            'user_name',
          ]) ??
          (assignedObj is Map
              ? _pickStr(Map<String, dynamic>.from(assignedObj), const [
                  'name',
                  'fullName',
                  'full_name',
                  'displayName',
                  'username',
                ])
              : null) ??
          assignedNameByOrder[id] ??
          (isMine && currentUserName != null && currentUserName.isNotEmpty
              ? currentUserName
              : null);

      final assignMeta = assignMetaByOrder[id];
      final effectiveCode =
          woNumber ??
          assignMeta?['jobCode'] ??
          'WO-${id.length >= 6 ? id.substring(0, 6).toUpperCase() : id}';
      final effectiveDesc = desc.isNotEmpty
          ? desc
          : (assignMeta?['taskDescription'] ?? '');
      final effectiveLocation = location ?? assignMeta?['location'];
      final woScheduleStart = _pickStr(wo, const [
        'scheduleStart',
        'schedule_start',
        'scheduledStart',
        'scheduled_start',
        'startDate',
        'start_date',
        'scheduledDate',
        'scheduled_date',
        'dueDate',
        'due_date',
      ]);
      final woScheduleEnd = _pickStr(wo, const [
        'scheduleEnd',
        'schedule_end',
        'scheduledEnd',
        'scheduled_end',
        'endDate',
        'end_date',
      ]);
      final shiftDate = assignMeta?['shiftDate'];
      final startTime = assignMeta?['startTime'];
      final endTime = assignMeta?['endTime'];
      final effectiveScheduleStart =
          woScheduleStart ??
          (shiftDate != null
              ? '$shiftDate${startTime != null ? ' $startTime' : ''}'
              : null);
      final effectiveScheduleEnd =
          woScheduleEnd ??
          (shiftDate != null && endTime != null ? '$shiftDate $endTime' : null);

      final job = TechnicianJob(
        id: id,
        jobCode: effectiveCode,
        title: title,
        description: effectiveDesc,
        status: status,
        priority: priority,
        jobSource: 'work_order',
        projectId: projectId,
        projectName: projectName,
        vesselName: vesselName,
        location: effectiveLocation,
        isMine: isMine,
        assignedToName: directAssigneeName,
        scheduleStart: effectiveScheduleStart,
        scheduleEnd: effectiveScheduleEnd,
      );
      orderById[id] = job;
      jobs.add(job);
    }

    // A scheduled job has its own ID and assignment, even when multiple
    // shifts share the same Work Order number. Initials are not identity.
    final myScheduledIds = <String>{};
    for (final assignment in rawAssignments) {
      final scheduledId = _pickStr(assignment, const [
        'scheduledJobId',
        'scheduled_job_id',
      ]);
      final assigneeId = _pickStr(assignment, const [
        'userId',
        'user_id',
        'teamMemberId',
        'team_member_id',
        'employeeId',
        'employee_id',
      ]);
      if (scheduledId != null &&
          assigneeId != null &&
          userIds.contains(assigneeId)) {
        myScheduledIds.add(scheduledId);
      }
    }
    final seenScheduledIds = <String>{};
    for (final scheduled in scheduledJobs) {
      final id = _pickStr(scheduled, const ['id']);
      if (id == null ||
          !myScheduledIds.contains(id) ||
          !seenScheduledIds.add(id)) {
        continue;
      }
      final scheduledJob = TechnicianJob(
        id: id,
        jobCode:
            _pickStr(scheduled, const ['jobNumber', 'job_number']) ?? 'JOB',
        title: _pickStr(scheduled, const ['title']) ?? '',
        description: _pickStr(scheduled, const ['description']) ?? '',
        status: _pickStr(scheduled, const ['status']) ?? 'scheduled',
        priority: _pickStr(scheduled, const ['priority']) ?? 'medium',
        jobSource: 'scheduled_job',
        projectId: _pickStr(scheduled, const ['projectId', 'project_id']),
        location: _pickStr(scheduled, const ['location']),
        isMine: true,
        assignedToName: currentUserName,
        scheduleStart: _pickStr(scheduled, const [
          'scheduledStartTime',
          'scheduled_start_time',
          'scheduledDate',
          'scheduled_date',
        ]),
        scheduleEnd: _pickStr(scheduled, const [
          'scheduledEndTime',
          'scheduled_end_time',
        ]),
      );
      jobs.add(scheduledJob);
      orderById[id] = scheduledJob;
    }

    // Sort: user's open jobs first, then user's completed, then other jobs
    jobs.sort((a, b) {
      if (a.isMine != b.isMine) return a.isMine ? -1 : 1;
      final aDone = a.status == 'completed' || a.status == 'closed';
      final bDone = b.status == 'completed' || b.status == 'closed';
      if (aDone != bDone) return aDone ? 1 : -1;
      return a.jobCode.compareTo(b.jobCode);
    });

    // Map submitted report session IDs and workOrderIds
    final reportedSessionIds = <String>{};
    final reportedWorkOrderIds = <String>{};
    for (final r in rawReports) {
      final sid = _pickStr(r, const [
        'workSessionId',
        'work_session_id',
        'sessionId',
      ]);
      if (sid != null) reportedSessionIds.add(sid);
      final woid = _pickStr(r, const ['workOrderId', 'work_order_id', 'jobId']);
      if (woid != null) reportedWorkOrderIds.add(woid);
    }

    // Parse sessions belonging to current user
    TechnicianWorkSession? activeSession;
    TechnicianWorkSession? breakSession;
    TechnicianWorkSession? pendingReportSession;
    TechnicianWorkSession? unassignedSession;
    final todaySessions = <TechnicianWorkSession>[];
    final latestReportedByOrder = <String, TechnicianWorkSession>{};

    for (final s in rawSessions) {
      final sid = _pickStr(s, const ['id']);
      if (sid == null) continue;
      final sEmpId = _pickStr(s, const [
        'teamMemberId',
        'team_member_id',
        'employeeId',
        'employee_id',
        'userId',
        'user_id',
        'technicianId',
        'technician_id',
      ]);
      if (sEmpId != null && userIds.isNotEmpty && !userIds.contains(sEmpId)) {
        continue;
      }
      final scheduledId = _pickStr(s, const [
        'scheduledJobId',
        'scheduled_job_id',
      ]);
      final woId =
          scheduledId ??
          _pickStr(s, const ['workOrderId', 'work_order_id', 'jobId']) ??
          '';
      final woObj = s['workOrder'] ?? s['work_order'];
      final matchedJob = orderById[woId];
      final jobCode =
          matchedJob?.jobCode ??
          (woObj is Map
              ? _pickStr(Map<String, dynamic>.from(woObj), const [
                  'number',
                  'workOrderNumber',
                  'work_order_number',
                  'jobCode',
                  'code',
                ])
              : null) ??
          'JOB';
      final jobTitle =
          matchedJob?.title ??
          (woObj is Map
              ? _pickStr(Map<String, dynamic>.from(woObj), const [
                  'title',
                  'name',
                ])
              : null) ??
          '';
      final checkInAt =
          _pickStr(s, const [
            'checkInAt',
            'check_in_at',
            'startedAt',
            'createdAt',
          ]) ??
          '';
      final checkOutAt = _pickStr(s, const [
        'checkOutAt',
        'check_out_at',
        'endedAt',
      ]);
      final status =
          (_pickStr(s, const ['status']) ??
                  (checkOutAt == null ? 'active' : 'completed'))
              .toLowerCase();
      final jobStatusAtCheckout = _pickStr(s, const [
        'jobStatusAtCheckout',
        'job_status_at_checkout',
        'checkoutStatus',
      ]);
      final reportSubmitted = reportedSessionIds.contains(sid);

      final parsed = TechnicianWorkSession(
        id: sid,
        jobId: woId,
        jobSource: scheduledId == null ? 'work_order' : 'scheduled_job',
        jobCode: jobCode,
        jobTitle: jobTitle,
        vesselName: matchedJob?.vesselName,
        status: status,
        checkInAt: checkInAt,
        checkOutAt: checkOutAt,
        durationMinutes: _pickDouble(s, const [
          'durationMinutes',
          'duration_minutes',
        ]),
        checkInLatitude: _pickDouble(s, const [
          'checkInLatitude',
          'check_in_latitude',
          'latitude',
        ]),
        checkInLongitude: _pickDouble(s, const [
          'checkInLongitude',
          'check_in_longitude',
          'longitude',
        ]),
        checkOutLatitude: _pickDouble(s, const [
          'checkOutLatitude',
          'check_out_latitude',
        ]),
        checkOutLongitude: _pickDouble(s, const [
          'checkOutLongitude',
          'check_out_longitude',
        ]),
        checkInSelfieStorageKey: _pickStr(s, const [
          'checkInSelfieStorageKey', 'check_in_selfie_storage_key',
        ]),
        checkOutSelfieStorageKey: _pickStr(s, const [
          'checkOutSelfieStorageKey', 'check_out_selfie_storage_key',
        ]),
        jobStatusAtCheckout: jobStatusAtCheckout,
        currentSegmentType: _pickStr(s, const [
          'currentSegmentType',
          'current_segment_type',
        ]),
        notes: _pickStr(s, const ['notes']),
        reportSubmitted: reportSubmitted,
      );

      if (parsed.isOnBreak) {
        breakSession ??= parsed;
      } else if (parsed.isActive) {
        activeSession ??= parsed;
      } else if (reportSubmitted && woId.isNotEmpty) {
        final existing = latestReportedByOrder[woId];
        final currentStamp = checkOutAt ?? checkInAt;
        final existingStamp = existing == null
            ? ''
            : (existing.checkOutAt ?? existing.checkInAt);
        if (existing == null ||
            _compareIsoTimestamps(currentStamp, existingStamp) >= 0) {
          latestReportedByOrder[woId] = parsed;
        }
      }
      if (_isTodayIso(checkInAt)) {
        todaySessions.add(parsed);
        if (!parsed.isActive &&
            !parsed.isOnBreak &&
            !reportSubmitted &&
            scheduledId != null &&
            loadedAssignments != null &&
            loadedAssignments.length < 200 &&
            !myScheduledIds.contains(scheduledId)) {
          unassignedSession ??= parsed;
        }
        if (!parsed.isActive && jobStatusAtCheckout == 'on_break') {
          breakSession ??= parsed;
        } else if (!parsed.isActive &&
            !parsed.isOnBreak &&
            !reportSubmitted &&
            !(scheduledId != null &&
                loadedAssignments != null &&
                loadedAssignments.length < 200 &&
                !myScheduledIds.contains(scheduledId)) &&
            !(woId.isEmpty &&
                (s.containsKey('workOrderId') ||
                    s.containsKey('work_order_id')) &&
                (s.containsKey('scheduledJobId') ||
                    s.containsKey('scheduled_job_id')))) {
          pendingReportSession ??= parsed;
        }
      }
    }

    if (activeSession != null) {
      breakSession = null;
    }

    final visibleJobs = <TechnicianJob>[];
    for (final job in jobs) {
      if (job.isClosedOnBackend) continue;
      final latestReported = latestReportedByOrder[job.id];
      final hasReport =
          latestReported != null || reportedWorkOrderIds.contains(job.id);
      if (hasReport) {
        final checkoutStatus =
            latestReported?.jobStatusAtCheckout?.toLowerCase() ?? 'completed';
        final nextStatus =
            (checkoutStatus == 'in_progress' && job.status == 'open')
            ? 'in_progress'
            : job.status;
        visibleJobs.add(
          job.copyWith(
            status: nextStatus,
            reportSubmitted: true,
            lastCheckoutStatus: checkoutStatus,
          ),
        );
      } else {
        visibleJobs.add(job);
      }
    }

    visibleJobs.sort((a, b) {
      if (a.isSubmittedAwaitingClose != b.isSubmittedAwaitingClose) {
        return a.isSubmittedAwaitingClose ? 1 : -1;
      }
      if (a.isMine != b.isMine) return a.isMine ? -1 : 1;
      return a.jobCode.compareTo(b.jobCode);
    });

    final workDate =
        attStatus['currentWorkDate']?.toString() ?? _todayDateStr();
    final nextWindow =
        attStatus['currentWindowCode']?.toString() ??
        (todaySessions.isEmpty ? 'morning_in' : 'afternoon_in');

    return TechnicianDashboardData(
      workDate: workDate,
      jobs: visibleJobs,
      activeSession: activeSession,
      breakSession: breakSession,
      pendingReportSession: pendingReportSession,
      unassignedSession: unassignedSession,
      todaySessions: todaySessions,
      completedWindows: const <String>{},
      nextWindowCode: nextWindow,
    );
  }

  static Future<TechnicianJob?> getJobDetail(
    String jobId, {
    TechnicianJob? fallback,
  }) async {
    if (isUsingMockOverride || jobId.isEmpty) return fallback;
    final client = _client;
    try {
      final headers = await _authHeaders();
      final res = await client
          .get(
            Uri.parse('${AuthService.baseUrl}/work-orders/$jobId'),
            headers: headers,
          )
          .timeout(const Duration(seconds: 12));
      if (res.statusCode < 200 || res.statusCode >= 300) return fallback;
      final decoded = _decodeJson(res);
      final raw = decoded['data'] is Map
          ? Map<String, dynamic>.from(decoded['data'] as Map)
          : decoded;
      if (raw.isEmpty) return fallback;

      final user = await AuthService.getSavedUser();
      final currentUserName = user?['name']?.toString().trim();
      final userIds = await _currentUserIds();
      final techInfo = _parseTechnicians(raw, userIds);

      final rawAssignedTo = raw['assignedTo'] ?? raw['assigned_to'];
      final assignedObj =
          (rawAssignedTo is Map ? rawAssignedTo : null) ??
          raw['assignedToUser'] ??
          raw['assigned_to_user'] ??
          raw['assignee'] ??
          raw['assignedUser'] ??
          raw['technician'] ??
          raw['user'];

      String? embeddedAssigneeName;
      bool embeddedIsMine = false;
      for (final embedKey in const [
        'assignments',
        'workAssignments',
        'work_assignments',
      ]) {
        final list = raw[embedKey];
        if (list is List) {
          for (final item in list.whereType<Map>()) {
            final m = Map<String, dynamic>.from(item);
            final uObj = m['user'] ?? m['employee'] ?? m['technician'];
            final uid =
                _pickStr(m, const [
                  'userId',
                  'user_id',
                  'employeeId',
                  'employee_id',
                ]) ??
                (uObj is Map ? uObj['id']?.toString() : null);
            if (uid != null && userIds.contains(uid)) {
              embeddedIsMine = true;
            }
            embeddedAssigneeName ??=
                _pickStr(m, const [
                  'userName',
                  'user_name',
                  'employeeName',
                  'employee_name',
                  'technicianName',
                ]) ??
                (uObj is Map
                    ? _pickStr(Map<String, dynamic>.from(uObj), const [
                        'name',
                        'fullName',
                        'full_name',
                        'displayName',
                        'username',
                      ])
                    : null);
          }
        }
      }

      final directAssigneeId =
          (rawAssignedTo is String && rawAssignedTo.trim().isNotEmpty
              ? rawAssignedTo.trim()
              : null) ??
          _pickStr(raw, const [
            'assignedToId',
            'assigned_to_id',
            'assigneeId',
            'assignee_id',
            'technicianId',
            'technician_id',
          ]) ??
          (assignedObj is Map ? assignedObj['id']?.toString() : null);

      final isMine =
          (fallback?.isMine ?? false) ||
          embeddedIsMine ||
          techInfo.isMine ||
          (directAssigneeId != null && userIds.contains(directAssigneeId));

      final assignedToName =
          (techInfo.names.isNotEmpty ? techInfo.names.join(', ') : null) ??
          _pickStr(raw, const [
            'assignedToName',
            'assigned_to_name',
            'assigneeName',
            'assignee_name',
            'technicianName',
            'technician_name',
            'userName',
            'user_name',
          ]) ??
          (assignedObj is Map
              ? _pickStr(Map<String, dynamic>.from(assignedObj), const [
                  'name',
                  'fullName',
                  'full_name',
                  'displayName',
                  'username',
                ])
              : null) ??
          embeddedAssigneeName ??
          fallback?.assignedToName ??
          (isMine && currentUserName != null && currentUserName.isNotEmpty
              ? currentUserName
              : null);

      final vesselObj = raw['vessel'] ?? raw['site'] ?? raw['project'];
      final location =
          _pickStr(raw, const [
            'location',
            'siteName',
            'site_name',
            'vesselName',
            'vessel_name',
          ]) ??
          (vesselObj is Map
              ? _pickStr(Map<String, dynamic>.from(vesselObj), const [
                  'name',
                  'title',
                  'location',
                ])
              : null) ??
          fallback?.location;

      final desc =
          _pickStr(raw, const [
            'description',
            'notes',
            'details',
            'scope',
            'summary',
            'remarks',
          ]) ??
          fallback?.description ??
          '';

      final resolvedVesselName =
          _pickStr(raw, const [
            'vesselName',
            'vessel_name',
            'boatName',
            'boat_name',
          ]) ??
          (raw['vessel'] is Map
              ? _pickStr(
                  Map<String, dynamic>.from(raw['vessel'] as Map),
                  const ['name', 'vesselName', 'title'],
                )
              : null) ??
          fallback?.vesselName;

      final rawVesselMap = raw['vessel'] is Map
          ? Map<String, dynamic>.from(raw['vessel'] as Map)
          : <String, dynamic>{};
      final rawAssetMap = raw['asset'] is Map
          ? Map<String, dynamic>.from(raw['asset'] as Map)
          : (raw['equipment'] is Map
                ? Map<String, dynamic>.from(raw['equipment'] as Map)
                : <String, dynamic>{});
      final vesselId =
          _pickStr(raw, const ['vesselId', 'vessel_id']) ??
          _pickStr(rawVesselMap, const ['id']);
      final assetId =
          _pickStr(raw, const [
            'assetId',
            'asset_id',
            'equipmentId',
            'equipment_id',
          ]) ??
          _pickStr(rawAssetMap, const ['id']);

      final refs = await _getReferenceData(client, headers);
      final vessels = refs.vessels;
      final assets = refs.assets;

      Map<String, dynamic> matchedVessel = {...rawVesselMap};
      for (final v in vessels) {
        final vid = _pickStr(v, const ['id']);
        final vName = _pickStr(v, const ['name', 'vesselName', 'title']);
        final idMatch = vesselId != null && vid == vesselId;
        final nameMatch =
            resolvedVesselName != null &&
            vName != null &&
            vName.toLowerCase() == resolvedVesselName.toLowerCase();
        if (idMatch || nameMatch) {
          matchedVessel = {...v, ...matchedVessel};
          break;
        }
      }

      Map<String, dynamic> matchedAsset = {...rawAssetMap};
      for (final a in assets) {
        final aid = _pickStr(a, const ['id']);
        final aVesselId = _pickStr(a, const ['vesselId', 'vessel_id']);
        if (assetId != null && aid == assetId) {
          matchedAsset = {...a, ...matchedAsset};
          break;
        }
        if (assetId == null &&
            vesselId != null &&
            aVesselId == vesselId &&
            matchedAsset.isEmpty) {
          matchedAsset = {...a};
        }
      }

      return TechnicianJob(
        id: fallback?.id ?? jobId,
        jobCode:
            _pickStr(raw, const [
              'number',
              'workOrderNumber',
              'work_order_number',
              'jobCode',
              'job_code',
              'code',
            ]) ??
            fallback?.jobCode ??
            'JOB',
        title:
            _pickStr(raw, const ['title', 'name', 'subject']) ??
            fallback?.title ??
            '',
        description: desc,
        status: (_pickStr(raw, const ['status']) ?? fallback?.status ?? 'open')
            .toLowerCase(),
        priority:
            (_pickStr(raw, const [
                      'priority',
                      'priorityLevel',
                      'priority_level',
                      'urgency',
                    ]) ??
                    fallback?.priority ??
                    'medium')
                .toLowerCase(),
        jobSource: fallback?.jobSource ?? 'work_order',
        projectId:
            _pickStr(raw, const ['projectId', 'project_id']) ??
            fallback?.projectId,
        projectName:
            _pickStr(raw, const ['projectName', 'project_name']) ??
            (raw['project'] is Map
                ? _pickStr(
                    Map<String, dynamic>.from(raw['project'] as Map),
                    const ['name', 'title', 'projectName'],
                  )
                : null) ??
            fallback?.projectName,
        vesselName:
            resolvedVesselName ??
            _pickStr(matchedVessel, const ['name', 'vesselName', 'title']),
        location: location,
        isMine: isMine,
        assignedToName: assignedToName,
        scheduleStart:
            _pickStr(raw, const [
              'scheduleStart',
              'schedule_start',
              'scheduledStart',
              'scheduled_start',
              'startDate',
              'start_date',
              'scheduledDate',
              'scheduled_date',
              'dueDate',
              'due_date',
            ]) ??
            fallback?.scheduleStart,
        scheduleEnd:
            _pickStr(raw, const [
              'scheduleEnd',
              'schedule_end',
              'scheduledEnd',
              'scheduled_end',
              'endDate',
              'end_date',
            ]) ??
            fallback?.scheduleEnd,
        reportSubmitted: fallback?.reportSubmitted ?? false,
        lastCheckoutStatus: fallback?.lastCheckoutStatus,
        vesselType:
            _pickStr(matchedVessel, const [
              'vesselType',
              'vessel_type',
              'type',
              'category',
            ]) ??
            fallback?.vesselType,
        vesselRegistration:
            _pickStr(matchedVessel, const [
              'registrationNumber',
              'registration_number',
              'imoNumber',
              'imo_number',
              'hullNumber',
              'hull_number',
              'registration',
              'code',
            ]) ??
            fallback?.vesselRegistration,
        vesselModel:
            _pickStr(matchedVessel, const [
              'model',
              'make',
              'builder',
              'manufacturer',
            ]) ??
            fallback?.vesselModel,
        assetName:
            _pickStr(matchedAsset, const [
              'name',
              'title',
              'assetName',
              'asset_name',
            ]) ??
            fallback?.assetName,
        assetModel:
            _pickStr(matchedAsset, const [
              'model',
              'make',
              'manufacturer',
              'brand',
            ]) ??
            fallback?.assetModel,
        assetSerial:
            _pickStr(matchedAsset, const [
              'serialNumber',
              'serial_number',
              'assetCode',
              'asset_code',
              'code',
            ]) ??
            fallback?.assetSerial,
        assetCategory:
            _pickStr(matchedAsset, const [
              'category',
              'assetType',
              'asset_type',
              'type',
            ]) ??
            fallback?.assetCategory,
      );
    } catch (_) {
      return fallback;
    }
  }

  static Future<TechnicianDashboardData> getMyJobs({
    bool forceRefreshReference = false,
    Map<String, dynamic>? prefetchedAttendanceStatus,
  }) async {
    if (getMyJobsOverride != null) {
      final data = await getMyJobsOverride!();
      lastDashboardData = data;
      return data;
    }

    final client = _client;
    final headers = await _authHeaders();
    final baseUrl = AuthService.baseUrl;
    if (_nestFallbackBaseUrl == baseUrl) {
      final data = await _getMyJobsFromNestApi(
        client,
        headers,
        forceRefreshReference: forceRefreshReference,
        prefetchedAttendanceStatus: prefetchedAttendanceStatus,
      );
      lastDashboardData = data;
      return data;
    }

    final res = await client
        .get(Uri.parse('$baseUrl/technician/my-jobs'), headers: headers)
        .timeout(const Duration(seconds: 15));
    if (res.statusCode == 404) {
      _nestFallbackBaseUrl = baseUrl;
      final data = await _getMyJobsFromNestApi(
        client,
        headers,
        forceRefreshReference: forceRefreshReference,
        prefetchedAttendanceStatus: prefetchedAttendanceStatus,
      );
      lastDashboardData = data;
      return data;
    }
    final body = _decodeJson(res);
    if (res.statusCode >= 200 && res.statusCode < 300) {
      final data = TechnicianDashboardData.fromJson(body);
      lastDashboardData = data;
      return data;
    }
    throw TechnicianApiException(
      statusCode: res.statusCode,
      message: body['message']?.toString() ?? 'Failed to load assigned jobs.',
    );
  }

  static Future<Map<String, dynamic>> checkIn({
    required String jobId,
    required String jobSource,
    required String windowCode,
    double? latitude,
    double? longitude,
    double? accuracy,
    String? photoStorageKey,
    String? notes,
  }) async {
    if (jobSource != 'work_order' && jobSource != 'scheduled_job') {
      throw const TechnicianApiException(
        statusCode: 0,
        message: 'Unsupported job type. Refresh the job list and try again.',
      );
    }
    if (checkInOverride != null) {
      final res = await checkInOverride!(
        jobId: jobId,
        jobSource: jobSource,
        windowCode: windowCode,
        latitude: latitude,
        longitude: longitude,
        accuracy: accuracy,
        photoStorageKey: photoStorageKey,
        notes: notes,
      );
      AttendanceService.attendanceUpdatedNotifier.value++;
      return res;
    }

    return _checkInViaNestApi(
      client: _client,
      headers: await _authHeaders(),
      jobId: jobId,
      jobSource: jobSource,
      latitude: latitude,
      longitude: longitude,
      accuracy: accuracy,
      photoStorageKey: photoStorageKey,
      notes: notes,
    );
  }

  static Future<Map<String, dynamic>> _checkInViaNestApi({
    required http.Client client,
    required Map<String, String> headers,
    required String jobId,
    required String jobSource,
    double? latitude,
    double? longitude,
    double? accuracy,
    String? photoStorageKey,
    String? notes,
  }) async {
    String? attendanceError;
    try {
      final attRes = await client
          .post(
            Uri.parse('${AuthService.baseUrl}/app-attendance/events'),
            headers: headers,
            body: jsonEncode({
              'clientRequestId': const Uuid().v4(),
              'latitude': ?latitude,
              'longitude': ?longitude,
              'accuracy': ?accuracy,
              if (photoStorageKey != null && photoStorageKey.isNotEmpty)
                'selfieStorageKey': photoStorageKey,
              if (notes != null && notes.isNotEmpty) 'notes': notes,
            }),
          )
          .timeout(const Duration(seconds: 20));
      if (attRes.statusCode < 200 || attRes.statusCode >= 300) {
        final attBody = _decodeJson(attRes);
        attendanceError =
            'Attendance (${attRes.statusCode}): ${attBody['message'] ?? attRes.body}';
      }
    } catch (e) {
      attendanceError = 'Attendance error: $e';
    }

    final gpsNote = (latitude != null && longitude != null)
        ? 'GPS: ${latitude.toStringAsFixed(5)}, ${longitude.toStringAsFixed(5)}'
        : null;
    final combinedNotes = [
      if (notes != null && notes.trim().isNotEmpty) notes.trim(),
      ?gpsNote,
    ].join(' | ');

    final payload = <String, dynamic>{
      if (jobSource == 'scheduled_job')
        'scheduledJobId': jobId
      else
        'workOrderId': jobId,
      'latitude': ?latitude,
      'longitude': ?longitude,
      'accuracy': ?accuracy,
      if (photoStorageKey != null && photoStorageKey.isNotEmpty)
        'selfieStorageKey': photoStorageKey,
      'startNow': true,
      if (combinedNotes.isNotEmpty) 'notes': combinedNotes,
    };

    final res = await client
        .post(
          Uri.parse('${AuthService.baseUrl}/work-sessions/check-in'),
          headers: headers,
          body: jsonEncode(payload),
        )
        .timeout(const Duration(seconds: 20));
    final body = _decodeJson(res);
    if (res.statusCode < 200 || res.statusCode >= 300) {
      final sessionMsg =
          body['message']?.toString() ?? 'Failed to check in to work session.';
      throw TechnicianApiException(
        statusCode: res.statusCode,
        message: attendanceError != null
            ? '$attendanceError | $sessionMsg'
            : sessionMsg,
      );
    }

    AttendanceService.attendanceUpdatedNotifier.value++;
    return {'session': body['data'] ?? body};
  }

  static Future<Map<String, dynamic>> checkOut({
    required String sessionId,
    required String windowCode,
    String jobStatus = 'in_progress',
    double? latitude,
    double? longitude,
    double? accuracy,
    String? photoStorageKey,
    String? notes,
  }) async {
    if (checkOutOverride != null) {
      final res = await checkOutOverride!(
        sessionId: sessionId,
        windowCode: windowCode,
        jobStatus: jobStatus,
        latitude: latitude,
        longitude: longitude,
        accuracy: accuracy,
        photoStorageKey: photoStorageKey,
        notes: notes,
      );
      AttendanceService.attendanceUpdatedNotifier.value++;
      return res;
    }

    final client = _client;
    final headers = await _authHeaders();
    // [Flutter-Backend API contract alignment] `/technician/check-out` was
    // never a real Backend route (no `technician` controller exists --
    // only `technician-reports`) -- every call here used to 404 first and
    // only then fall back to the real `/work-sessions/:id/check-out` via
    // _closeSessionViaNestApi, costing one wasted round trip on every
    // single checkout. Calling the real implementation directly.
    return await _closeSessionViaNestApi(
      client: client,
      headers: headers,
      sessionId: sessionId,
      jobStatus: jobStatus,
      latitude: latitude,
      longitude: longitude,
      accuracy: accuracy,
      photoStorageKey: photoStorageKey,
      notes: notes,
      recordAttendance: true,
    );
  }

  static Future<Map<String, dynamic>> _closeSessionViaNestApi({
    required http.Client client,
    required Map<String, String> headers,
    required String sessionId,
    required String jobStatus,
    double? latitude,
    double? longitude,
    double? accuracy,
    String? photoStorageKey,
    String? notes,
    required bool recordAttendance,
  }) async {
    final trimmedNotes = notes?.trim();
    // [Flutter-Backend API contract alignment] CheckOutDto
    // (work-sessions/dto/check-out.dto.ts) accepts latitude/longitude/
    // accuracy/selfieStorageKey as their own structured fields -- this
    // used to fold lat/lng into a human-readable "GPS: ..." string inside
    // `notes` instead of actually submitting them, so the GPS coordinates
    // and checkout selfie captured by the UI were silently lost rather
    // than persisted to checkOutLatitude/checkOutLongitude/
    // checkOutAccuracy/checkOutSelfieStorageKey. Sent as real fields now.
    final actionPayload = <String, dynamic>{
      'latitude': ?latitude,
      'longitude': ?longitude,
      'accuracy': ?accuracy,
      if (photoStorageKey != null && photoStorageKey.isNotEmpty)
        'selfieStorageKey': photoStorageKey,
      if (trimmedNotes != null && trimmedNotes.isNotEmpty)
        'notes': trimmedNotes,
    };
    final actionPath = jobStatus == 'on_break'
        ? '/work-sessions/$sessionId/break'
        : '/work-sessions/$sessionId/check-out';

    var res = await client
        .post(
          Uri.parse('${AuthService.baseUrl}$actionPath'),
          headers: headers,
          body: jsonEncode(actionPayload),
        )
        .timeout(const Duration(seconds: 20));
    if (res.statusCode == 404 || res.statusCode == 405) {
      final nowIso = DateTime.now().toUtc().toIso8601String();
      final patchPayload = <String, dynamic>{
        'status': 'completed',
        'checkOutAt': nowIso,
        'jobStatusAtCheckout': jobStatus,
        'checkOutLatitude': ?latitude,
        'checkOutLongitude': ?longitude,
        'checkOutAccuracy': ?accuracy,
        if (photoStorageKey != null && photoStorageKey.isNotEmpty)
          'checkOutSelfieStorageKey': photoStorageKey,
        if (trimmedNotes != null && trimmedNotes.isNotEmpty)
          'notes': trimmedNotes,
      };
      res = await client
          .patch(
            Uri.parse('${AuthService.baseUrl}/work-sessions/$sessionId'),
            headers: headers,
            body: jsonEncode(patchPayload),
          )
          .timeout(const Duration(seconds: 20));
    }
    final body = _decodeJson(res);
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw TechnicianApiException(
        statusCode: res.statusCode,
        message:
            body['message']?.toString() ?? 'Failed to update work session.',
      );
    }

    if (jobStatus != 'on_break') {
      try {
        await _confirmJobStatusViaNestApi(
          client: client,
          headers: headers,
          sessionId: sessionId,
          jobStatus: jobStatus,
        );
      } catch (_) {}
    }

    if (recordAttendance) {
      try {
        await client
            .post(
              Uri.parse('${AuthService.baseUrl}/app-attendance/events'),
              headers: headers,
              body: jsonEncode({
                'clientRequestId': const Uuid().v4(),
                'latitude': ?latitude,
                'longitude': ?longitude,
                'accuracy': ?accuracy,
                if (photoStorageKey != null && photoStorageKey.isNotEmpty)
                  'selfieStorageKey': photoStorageKey,
                if (notes != null && notes.isNotEmpty) 'notes': notes,
              }),
            )
            .timeout(const Duration(seconds: 15));
      } catch (_) {}
    }

    AttendanceService.attendanceUpdatedNotifier.value++;
    return {'session': body['data'] ?? body};
  }

  static Future<void> _confirmJobStatusViaNestApi({
    required http.Client client,
    required Map<String, String> headers,
    required String sessionId,
    required String jobStatus,
  }) async {
    final uri = Uri.parse(
      '${AuthService.baseUrl}/work-sessions/$sessionId/confirm-job-status',
    );
    // [Flutter-Backend API contract alignment] ConfirmJobStatusDto
    // (work-sessions/dto/confirm-job-status.dto.ts) is simply
    // `{jobStatus: JobStatusOutcome}` -- the real contract was this
    // function's own first candidate all along. The other 5 guessed
    // shapes could never have matched (the Backend's `ValidationPipe` has
    // `forbidNonWhitelisted: true`, so an unrecognized field is a 400, not
    // a silent ignore) and only added wasted retries.
    final res = await client
        .post(uri, headers: headers, body: jsonEncode({'jobStatus': jobStatus}))
        .timeout(const Duration(seconds: 15));
    if (res.statusCode >= 200 && res.statusCode < 300) {
      return;
    }
    final body = _decodeJson(res);
    throw TechnicianApiException(
      statusCode: res.statusCode,
      message:
          'confirm-job-status (${res.statusCode}): ${body['message']?.toString() ?? 'Failed to confirm job status.'}',
    );
  }

  static Future<bool> hasPendingReportSubmission(String sessionId) async {
    final userId = (await AuthService.getSavedUser())?['id']?.toString().trim();
    if (userId == null || userId.isEmpty || sessionId.isEmpty) return false;
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool('ems.reportVerification.$userId.$sessionId') == true;
  }

  static Future<ReportVerificationStatus> checkReportSubmission({
    required String sessionId,
    required String scheduledJobId,
  }) async {
    try {
      final response = await _client.get(
        Uri.parse('${AuthService.baseUrl}/technician-reports'),
        headers: await _authHeaders(),
      ).timeout(const Duration(seconds: 15));
      if (response.statusCode != 200) return ReportVerificationStatus.unavailable;
      final decoded = jsonDecode(response.body);
      if (decoded is! List) return ReportVerificationStatus.unavailable;
      var hasOtherReport = false;
      for (final row in decoded.whereType<Map>()) {
        if ((row['workSessionId'] ?? row['work_session_id']) != sessionId ||
            (row['scheduledJobId'] ?? row['scheduled_job_id']) != scheduledJobId) {
          continue;
        }
        final status = row['status']?.toString().toLowerCase();
        if (const {'submitted', 'approved', 'rejected'}.contains(status)) {
          return ReportVerificationStatus.submitted;
        }
        hasOtherReport = true;
      }
      return hasOtherReport ? ReportVerificationStatus.otherReport : ReportVerificationStatus.notFound;
    } catch (_) {
      return ReportVerificationStatus.unavailable;
    }
  }

  static Future<bool> clearPendingReportAfterConfirmation({
    required String sessionId,
    required String scheduledJobId,
  }) async {
    try {
      if (await checkReportSubmission(sessionId: sessionId, scheduledJobId: scheduledJobId) !=
          ReportVerificationStatus.notFound) {
        return false;
      }
      final userId = (await AuthService.getSavedUser())?['id']?.toString().trim();
      if (userId == null || userId.isEmpty) return false;
      final prefs = await SharedPreferences.getInstance();
      return await prefs.remove('ems.reportVerification.$userId.$sessionId');
    } catch (_) {
      return false;
    }
  }

  static Future<Map<String, dynamic>> submitReport({
    required String sessionId,
    required String workDescription,
    String? jobStatusAtCheckout,
    String workType = 'service',
    String? findings,
    String? recommendations,
    List<String> photos = const [],
    String? workOrderId,
    String? scheduledJobId,
    String? projectId,
  }) async {
    if (scheduledJobId != null &&
        scheduledJobId.isNotEmpty &&
        sessionId.isEmpty) {
      throw const TechnicianApiException(
        statusCode: 0,
        message: 'Work session is required to submit a scheduled job report.',
      );
    }
    if (submitReportOverride != null) {
      return submitReportOverride!(
        sessionId: sessionId,
        workDescription: workDescription,
        workType: workType,
        findings: findings,
        recommendations: recommendations,
        photos: photos,
      );
    }

    final client = _client;
    final headers = await _authHeaders();
    final user = await AuthService.getSavedUser();
    final userId = user?['id']?.toString().trim();
    final needsVerification =
        scheduledJobId != null && scheduledJobId.isNotEmpty;
    if (needsVerification && (userId == null || userId.isEmpty)) {
      throw const TechnicianApiException(
        statusCode: 0,
        message: 'User identity unavailable.',
      );
    }
    final prefs = needsVerification
        ? await SharedPreferences.getInstance()
        : null;
    final verificationKey = 'ems.reportVerification.$userId.$sessionId';
    Future<bool> verified() async =>
        await checkReportSubmission(sessionId: sessionId, scheduledJobId: scheduledJobId!) ==
        ReportVerificationStatus.submitted;

    if (needsVerification && prefs!.getBool(verificationKey) == true) {
      if (await verified()) {
        return {'verified': true};
      }
      throw const ReportVerificationPendingException();
    }
    final res = needsVerification
        ? http.Response('', 404)
        : await client
              .post(
                Uri.parse('${AuthService.baseUrl}/technician/reports'),
                headers: headers,
                body: jsonEncode({
                  'sessionId': sessionId,
                  'workDescription': workDescription,
                  'workType': workType,
                  'findings': findings,
                  'recommendations': recommendations,
                  'photos': photos,
                }),
              )
              .timeout(const Duration(seconds: 20));
    if (res.statusCode == 404) {
      final formattedDesc = [
        workDescription.trim(),
        if (findings != null && findings.trim().isNotEmpty)
          '[ปัญหาที่พบ / Issues]\n${findings.trim()}',
        if (recommendations != null && recommendations.trim().isNotEmpty)
          '[งานค้างต่อ / Recommendations]\n${recommendations.trim()}',
      ].join('\n\n');

      final reportPayload = jsonEncode({
        if (sessionId.isNotEmpty) 'workSessionId': sessionId,
        if (workOrderId != null && workOrderId.isNotEmpty)
          'workOrderId': workOrderId,
        if (scheduledJobId != null && scheduledJobId.isNotEmpty)
          'scheduledJobId': scheduledJobId,
        if (userId != null && userId.isNotEmpty) 'technicianId': userId,
        'workDescription': formattedDesc,
        'workType': workType,
        'photos': photos
            .map(
              (key) => {
                'url':
                    '${AuthService.baseUrl}/storage/files/${key.split('/').map(Uri.encodeComponent).join('/')}',
              },
            )
            .toList(),
        'status': 'submitted',
      });

      if (needsVerification && !await prefs!.setBool(verificationKey, true)) {
        throw const TechnicianApiException(
          statusCode: 0,
          message: 'Unable to save report submission state.',
        );
      }
      Future<http.Response> postReport() async {
        try {
          return await client
              .post(
                Uri.parse('${AuthService.baseUrl}/technician-reports'),
                headers: headers,
                body: reportPayload,
              )
              .timeout(const Duration(seconds: 20));
        } catch (_) {
          if (needsVerification) {
            throw const ReportVerificationPendingException();
          }
          rethrow;
        }
      }

      var nestRes = await postReport();
      var nestBody = _decodeJson(nestRes);
      final errText = (nestBody['message'] ?? '').toString().toLowerCase();
      if (nestRes.statusCode >= 400 &&
          nestRes.statusCode < 500 &&
          sessionId.isNotEmpty &&
          errText.contains('confirm the job status')) {
        // The server explicitly rejected the report, so it was not created.
        // Clear the pending marker even if the status confirmation fails.
        if (needsVerification) await prefs!.remove(verificationKey);
        if (jobStatusAtCheckout != 'completed' &&
            jobStatusAtCheckout != 'in_progress') {
          throw TechnicianApiException(
            statusCode: nestRes.statusCode,
            message: 'Unable to confirm the job status. Refresh the session and try again.',
          );
        }
        await _confirmJobStatusViaNestApi(
          client: client,
          headers: headers,
          sessionId: sessionId,
          jobStatus: jobStatusAtCheckout!,
        );
        if (needsVerification && !await prefs!.setBool(verificationKey, true)) {
          throw const TechnicianApiException(
            statusCode: 0,
            message: 'Unable to save report submission state.',
          );
        }
        nestRes = await postReport();
        nestBody = _decodeJson(nestRes);
      }
      if (nestRes.statusCode >= 200 && nestRes.statusCode < 300) {
        if (needsVerification) {
          if (!await verified()) {
            throw const ReportVerificationPendingException();
          }
        }
        return {'report': nestBody['data'] ?? nestBody};
      }
      if (needsVerification &&
          nestRes.statusCode >= 400 &&
          nestRes.statusCode < 500 &&
          nestRes.statusCode != 409) {
        await prefs!.remove(verificationKey);
      }
      if (needsVerification &&
          (nestRes.statusCode == 409 || nestRes.statusCode >= 500)) {
        throw const ReportVerificationPendingException();
      }
      throw TechnicianApiException(
        statusCode: nestRes.statusCode,
        message:
            nestBody['message']?.toString() ?? 'Failed to submit work report.',
      );
    }
    final body = _decodeJson(res);
    if (res.statusCode >= 200 && res.statusCode < 300) {
      return body;
    }
    throw TechnicianApiException(
      statusCode: res.statusCode,
      message: body['message']?.toString() ?? 'Failed to submit work report.',
    );
  }

  static Future<http.Response> _getRevisionData(Uri uri, Map<String, String> headers) async {
    for (var attempt = 0; ; attempt++) {
      try {
        final response = await _client.get(uri, headers: headers).timeout(const Duration(seconds: 15));
        if (attempt == 0 && response.statusCode >= 500 && response.statusCode <= 599) continue;
        return response;
      } on http.ClientException {
        if (attempt != 0) rethrow;
      } on TimeoutException {
        if (attempt != 0) rethrow;
      }
    }
  }

  /// Resolves storage keys and older storage URLs against the current API.
  static String reportPhotoUrl(String raw) {
    final source = raw.trim();
    final uri = Uri.tryParse(source);
    if (uri == null) return source;
    final segments = uri.pathSegments;
    var start = -1;
    for (var i = 0; i + 1 < segments.length; i++) {
      if (segments[i] == 'storage' && (segments[i + 1] == 'files' || segments[i + 1] == 'download')) {
        start = i + 2;
        break;
      }
    }
    if (start == -1 && !uri.hasScheme && !source.startsWith('/') && segments.isNotEmpty &&
        (segments.first == 'technician-report' || segments.first == 'attendance')) {
      start = 0;
    }
    if (start < 0 || start >= segments.length) return source;
    final key = segments.sublist(start);
    if (key.any((s) => s.isEmpty || s == '.' || s == '..' || s.contains('/') || s.contains(r'\'))) return source;
    return '${AuthService.baseUrl}/storage/files/${key.map(Uri.encodeComponent).join('/')}';
  }

  /// Keeps attendance photos on the configured API and rejects unsafe keys.
  static String? attendancePhotoStorageKey(String? raw) {
    final source = raw?.trim();
    if (source == null || source.isEmpty) return null;
    final uri = Uri.tryParse(source);
    if (uri == null) return null;
    final segments = uri.pathSegments;
    var start = -1;
    if (!uri.hasScheme && !source.startsWith('/') && segments.isNotEmpty && segments.first == 'attendance') {
      start = 0;
    } else {
      for (var i = 0; i + 2 < segments.length; i++) {
        if (segments[i] == 'storage' &&
            (segments[i + 1] == 'files' || segments[i + 1] == 'download') &&
            segments[i + 2] == 'attendance') {
          start = i + 2;
          break;
        }
      }
    }
    if (start < 0) return null;
    final key = segments.sublist(start);
    if (key.length < 2 || key.any((s) => s.isEmpty || s == '.' || s == '..' || s.contains('/') || s.contains(r'\'))) {
      return null;
    }
    return key.join('/');
  }

  static Future<TechnicianWorkSession?> getSessionForReport(String sessionId) async {
    final response = await _client.get(
      Uri.parse('${AuthService.baseUrl}/work-sessions/${Uri.encodeComponent(sessionId)}'),
      headers: await _authHeaders(),
    ).timeout(const Duration(seconds: 15));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw TechnicianApiException(statusCode: response.statusCode, message: 'Unable to load work session photos.');
    }
    final body = jsonDecode(response.body);
    final data = body is Map && body['data'] is Map
        ? body['data']
        : body is Map && body['session'] is Map
            ? body['session']
            : body;
    if (data is! Map || data['id']?.toString() != sessionId) {
      throw const FormatException('Invalid work session response.');
    }
    return TechnicianWorkSession.fromJson(Map<String, dynamic>.from(data));
  }

  static Future<List<Map<String, dynamic>>> getReturnedReports() async {
    final userIds = await _currentUserIds();
    if (userIds.isEmpty) return [];
    final response = await _getRevisionData(
      Uri.parse('${AuthService.baseUrl}/technician-reports'),
      await _authHeaders(),
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw TechnicianApiException(statusCode: response.statusCode, message: 'Unable to load reports.');
    }
    final reports = _extractList(response.body).where((report) {
      final owner = _pickStr(report, const ['technicianId', 'technician_id']);
      final description = _pickStr(report, const ['workDescription', 'work_description']) ?? '';
      final reportId = _pickStr(report, const ['id']);
      final updatedAt = _pickStr(report, const ['updatedAt', 'updated_at']);
      return userIds.contains(owner) && report['status'] == 'draft' &&
          description.contains('[ขอแก้ไข / Revision Required]') &&
          reportId != null && updatedAt != null &&
          _submittedRevisionVersions[reportId] != updatedAt;
    }).toList();
    if (!setEquals(userIds, await _currentUserIds())) return [];
    _returnedReportIds
      ..clear()
      ..addAll(reports.map((report) => report['id'].toString()));
    returnedReportCount.value = _returnedReportIds.length;
    return reports;
  }

  static Future<List<Map<String, dynamic>>> getReturnedReportsWithJobCodes() async {
    final reports = await getReturnedReports();
    if (reports.isEmpty) return reports;
    final jobs = await _safeGetList(_client, await _authHeaders(), '/work-orders/scheduling');
    final byId = <String, Map<String, dynamic>>{};
    for (final job in jobs) {
      final id = _pickStr(job, const ['id']);
      if (id != null) byId[id] = job;
    }
    return reports.map((report) {
      final id = _pickStr(report, const ['scheduledJobId', 'scheduled_job_id']);
      final job = byId[id];
      return {
        ...report,
        if (job != null) 'displayJobCode': _pickStr(job, const ['jobNumber', 'job_number']),
        if (job != null) 'displayJobTitle': _pickStr(job, const ['title', 'name']),
      };
    }).toList();
  }

  static Future<Map<String, dynamic>> getReportForRevision(
    String reportId,
  ) async {
    final res = await _getRevisionData(
          Uri.parse(
            '${AuthService.baseUrl}/technician-reports/${Uri.encodeComponent(reportId)}',
          ),
          await _authHeaders(),
        );
    final body = _decodeJson(res);
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw TechnicianApiException(
        statusCode: res.statusCode,
        message: body['message']?.toString() ?? 'Unable to load report.',
      );
    }
    final data = body['data'];
    return data is Map<String, dynamic> ? data : body;
  }

  static const String revisionFeedbackMarker = '[ขอแก้ไข / Revision Required]';

  /// The reviewer feedback is display-only and should not remain on resubmit.
  static String cleanRevisionDescription(String description) => description
      .split(RegExp(r'\r?\n'))
      .where((line) => !line.contains(revisionFeedbackMarker))
      .join('\n')
      .trim();

  static Future<void> submitReportRevision({
    required String reportId,
    required String originalUpdatedAt,
    required String description,
    List<Map<String, dynamic>>? photos,
  }) async {
    final cleanedDescription = cleanRevisionDescription(description);
    if (cleanedDescription.isEmpty) {
      throw const TechnicianApiException(statusCode: 0, message: 'Work details are required.');
    }
    final latest = await getReportForRevision(reportId);
    if (latest['status'] != 'draft' ||
        latest['updatedAt']?.toString() != originalUpdatedAt ||
        originalUpdatedAt.isEmpty) {
      throw const TechnicianApiException(
        statusCode: 409,
        message: 'Report changed. Refresh and try again.',
      );
    }
    final res = await _client
        .patch(
          Uri.parse(
            '${AuthService.baseUrl}/technician-reports/${Uri.encodeComponent(reportId)}',
          ),
          headers: await _authHeaders(),
          body: jsonEncode({
            'workDescription': cleanedDescription,
            'status': 'submitted',
            'photos': ?photos,
          }),
        )
        .timeout(const Duration(seconds: 20));
    if (res.statusCode < 200 || res.statusCode >= 300) {
      final body = _decodeJson(res);
      throw TechnicianApiException(
        statusCode: res.statusCode,
        message: body['message']?.toString() ?? 'Unable to submit report.',
      );
    }
    _submittedRevisionVersions[reportId] = originalUpdatedAt;
    if (_returnedReportIds.remove(reportId)) returnedReportCount.value = _returnedReportIds.length;
  }

  static Future<TechnicianHistoryResponse> getHistory() async {
    if (getHistoryOverride != null) return getHistoryOverride!();

    final client = _client;
    final headers = await _authHeaders();
    // [Flutter-Backend API contract alignment] `/technician/history` is not
    // a real Backend route either -- same dead-route-then-fallback waste
    // (an extra network round trip every time the Job History screen is
    // opened). Call the real implementation directly.
    return await _getHistoryFromNestApi(client, headers);
  }

  static Future<TechnicianHistoryResponse> _getHistoryFromNestApi(
    http.Client client,
    Map<String, String> headers,
  ) async {
    final userIds = await _currentUserIds();
    final roles = await AuthService.getSavedRoles();
    final isAdmin = roles.any((r) => r.trim().toLowerCase() == 'admin');

    // [Flutter-Backend API contract alignment, Phase 6] This used to also
    // fetch _getReferenceData (projects/vessels/assets) here, but its only
    // consumer was the now-removed team-member name/id resolution below --
    // nothing in this function actually reads projects/vessels/assets.
    // Removed the unused fetch (3 fewer HTTP requests every time Job
    // History is opened).
    final results = await Future.wait<List<Map<String, dynamic>>>([
      _safeGetList(client, headers, '/work-sessions'),
      _getReports(client, headers),
      _safeGetList(client, headers, '/work-orders'),
      _safeGetList(client, headers, '/work-orders/scheduling'),
    ]);
    final rawSessions = results[0];
    final rawReports = results[1];
    final rawOrders = results[2];
    final rawScheduledJobs = results[3];

    final orderMap = <String, Map<String, dynamic>>{};
    for (final o in rawOrders) {
      final id = _pickStr(o, const ['id']);
      if (id != null) orderMap[id] = o;
    }
    final scheduledMap = <String, Map<String, dynamic>>{};
    for (final job in rawScheduledJobs) {
      final id = _pickStr(job, const ['id']);
      if (id != null) scheduledMap[id] = job;
    }

    final reportBySession = <String, Map<String, dynamic>>{};
    for (final r in rawReports) {
      final sid = _pickStr(r, const [
        'workSessionId',
        'work_session_id',
        'sessionId',
      ]);
      if (sid != null) reportBySession[sid] = r;
    }

    final deletedTargets = <String>{};
    final missingTargets = <String, String>{};
    for (final session in rawSessions) {
      final sid = _pickStr(session, const ['id']);
      final report = sid == null ? null : reportBySession[sid];
      final scheduledId =
          _pickStr(session, const ['scheduledJobId', 'scheduled_job_id']) ??
          (report == null
              ? null
              : _pickStr(report, const ['scheduledJobId', 'scheduled_job_id']));
      final orderId = _pickStr(session, const [
        'workOrderId',
        'work_order_id',
        'jobId',
      ]);
      if (scheduledId != null && !scheduledMap.containsKey(scheduledId)) {
        missingTargets['scheduled:$scheduledId'] =
            '/work-orders/scheduling/${Uri.encodeComponent(scheduledId)}';
      } else if (scheduledId == null &&
          orderId != null &&
          !orderMap.containsKey(orderId)) {
        missingTargets['order:$orderId'] =
            '/work-orders/${Uri.encodeComponent(orderId)}';
      }
    }
    await Future.wait(
      missingTargets.entries.map((entry) async {
        try {
          final response = await client
              .get(
                Uri.parse('${AuthService.baseUrl}${entry.value}'),
                headers: headers,
              )
              .timeout(const Duration(seconds: 15));
          if (response.statusCode == 404) deletedTargets.add(entry.key);
        } catch (_) {}
      }),
    );

    final items = <TechnicianHistoryItem>[];
    for (final s in rawSessions) {
      final sid = _pickStr(s, const ['id']);
      if (sid == null) continue;
      final sEmpId = _pickStr(s, const [
        'teamMemberId',
        'team_member_id',
        'employeeId',
        'employee_id',
        'userId',
        'user_id',
      ]);
      final isMine = sEmpId != null && userIds.contains(sEmpId);
      if (!isAdmin && !isMine) continue;

      final woId = _pickStr(s, const ['workOrderId', 'work_order_id', 'jobId']);
      final wo = woId != null ? orderMap[woId] : null;
      final rep = reportBySession[sid];
      final scheduledId =
          _pickStr(s, const ['scheduledJobId', 'scheduled_job_id']) ??
          (rep != null
              ? _pickStr(rep, const ['scheduledJobId', 'scheduled_job_id'])
              : null);
      final scheduled = scheduledId == null ? null : scheduledMap[scheduledId];
      if (scheduledId != null &&
          deletedTargets.contains('scheduled:$scheduledId')) {
        continue;
      }
      if (scheduledId == null &&
          woId != null &&
          deletedTargets.contains('order:$woId')) {
        continue;
      }
      final rawPhotos = rep?['photos'];
      final photoUrls = TechnicianHistoryItem.extractPhotoUrls(rawPhotos);
      final photoCount = photoUrls.isNotEmpty
          ? photoUrls.length
          : (rawPhotos is List ? rawPhotos.length : 0);

      items.add(
        TechnicianHistoryItem(
          sessionId: sid,
          technicianName:
              _pickStr(s, const ['employeeName', 'technicianName']) ??
              'Technician',
          isMine: isMine,
          jobCode:
              (scheduled != null
                  ? _pickStr(scheduled, const ['jobNumber', 'job_number'])
                  : null) ??
              (wo != null
                  ? _pickStr(wo, const [
                      'number',
                      'workOrderNumber',
                      'work_order_number',
                      'jobCode',
                      'code',
                    ])
                  : null) ??
              'JOB',
          jobTitle:
              (scheduled != null
                  ? _pickStr(scheduled, const ['title', 'name'])
                  : null) ??
              (wo != null ? _pickStr(wo, const ['title', 'name']) : null) ??
              '',
          sessionStatus: _pickStr(s, const ['status']) ?? 'completed',
          checkInAt:
              _pickStr(s, const ['checkInAt', 'check_in_at', 'createdAt']) ??
              '',
          checkOutAt: _pickStr(s, const ['checkOutAt', 'check_out_at']),
          durationMinutes: _pickDouble(s, const [
            'durationMinutes',
            'duration_minutes',
          ]),
          jobStatusAtCheckout: _pickStr(s, const [
            'jobStatusAtCheckout',
            'job_status_at_checkout',
          ]),
          hasGps:
              _pickDouble(s, const ['checkInLatitude', 'check_in_latitude']) !=
              null,
          reportId: rep != null ? _pickStr(rep, const ['id']) : null,
          reportNumber: rep != null
              ? _pickStr(rep, const ['reportNumber', 'report_number'])
              : null,
          workType: rep != null
              ? _pickStr(rep, const ['workType', 'work_type'])
              : null,
          workDescription: rep != null
              ? _pickStr(rep, const ['workDescription', 'work_description'])
              : null,
          findings: rep != null ? _pickStr(rep, const ['findings']) : null,
          recommendations: rep != null
              ? _pickStr(rep, const ['recommendations'])
              : null,
          photoCount: photoCount,
          photoUrls: photoUrls,
          checkInSelfieStorageKey: _pickStr(s, const [
            'checkInSelfieStorageKey',
            'check_in_selfie_storage_key',
            'selfieStorageKey',
            'selfie_storage_key',
          ]),
          checkOutSelfieStorageKey: _pickStr(s, const [
            'checkOutSelfieStorageKey',
            'check_out_selfie_storage_key',
          ]),
          reportStatus: rep != null ? _pickStr(rep, const ['status']) : null,
        ),
      );
    }

    items.sort((a, b) => _compareIsoTimestamps(b.checkInAt, a.checkInAt));
    return TechnicianHistoryResponse(isAdmin: isAdmin, items: items);
  }

  static Future<Map<String, dynamic>> startBreak({
    required String sessionId,
    double? latitude,
    double? longitude,
    double? accuracy,
    String? photoStorageKey,
  }) async {
    if (startBreakOverride != null) {
      final res = await startBreakOverride!(
        sessionId: sessionId,
        latitude: latitude,
        longitude: longitude,
        accuracy: accuracy,
        photoStorageKey: photoStorageKey,
      );
      AttendanceService.attendanceUpdatedNotifier.value++;
      return res;
    }

    final client = _client;
    final headers = await _authHeaders();
    final res = await client
        .post(
          Uri.parse(
            '${AuthService.baseUrl}/work-sessions/${Uri.encodeComponent(sessionId)}/break',
          ),
          headers: headers,
        )
        .timeout(const Duration(seconds: 20));
    final body = _decodeJson(res);
    if (res.statusCode >= 200 && res.statusCode < 300) {
      AttendanceService.attendanceUpdatedNotifier.value++;
      return body;
    }
    throw TechnicianApiException(
      statusCode: res.statusCode,
      message: body['message']?.toString() ?? 'Failed to start break.',
    );
  }

  static Future<void> resumeBreak(String sessionId) async {
    final res = await _client
        .post(
          Uri.parse(
            '${AuthService.baseUrl}/work-sessions/${Uri.encodeComponent(sessionId)}/resume',
          ),
          headers: await _authHeaders(),
        )
        .timeout(const Duration(seconds: 20));
    if (res.statusCode < 200 || res.statusCode >= 300) {
      final body = _decodeJson(res);
      throw TechnicianApiException(
        statusCode: res.statusCode,
        message: body['message']?.toString() ?? 'Failed to resume work.',
      );
    }
    AttendanceService.attendanceUpdatedNotifier.value++;
  }

  static Future<Map<String, dynamic>> endFromBreak({
    required String sessionId,
    String jobStatus = 'in_progress',
  }) async {
    if (endFromBreakOverride != null) {
      return endFromBreakOverride!(sessionId: sessionId, jobStatus: jobStatus);
    }

    final client = _client;
    final headers = await _authHeaders();
    // [Flutter-Backend API contract alignment] `/technician/end-from-break`
    // is not a real Backend route either -- same dead-route-then-fallback
    // waste as checkOut() above. Call the real implementation directly.
    return await _closeSessionViaNestApi(
      client: client,
      headers: headers,
      sessionId: sessionId,
      jobStatus: jobStatus,
      recordAttendance: false,
    );
  }
}
