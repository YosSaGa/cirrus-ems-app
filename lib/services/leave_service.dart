import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../models/payroll_calculator.dart';
import 'api_client_factory.dart';
import 'auth_service.dart';
import 'work_trial_store.dart';

class LeaveSubmissionPendingException implements Exception {
  const LeaveSubmissionPendingException();
}

/// Represents a live leave request record returned by `GET /leave` / `POST /leave`.
class LeaveRequestRecord {
  const LeaveRequestRecord({
    required this.id,
    required this.employeeId,
    required this.employeeName,
    this.employeeCode,
    required this.leaveType,
    required this.startDate,
    required this.endDate,
    required this.reason,
    required this.status,
    required this.createdAt,
    this.reviewNote,
    this.days,
    this.dayOption = LeaveDayOption.fullDay,
  });

  final String id;
  final String employeeId;
  final String employeeName;
  final String? employeeCode;
  final LeaveType leaveType;
  final DateTime startDate;
  final DateTime endDate;
  final String reason;
  final String status; // pending | approved | rejected | cancelled
  final DateTime createdAt;
  final String? reviewNote;
  final double? days;
  final LeaveDayOption dayOption;

  int get calendarDays =>
      DateTime.utc(endDate.year, endDate.month, endDate.day)
          .difference(
            DateTime.utc(startDate.year, startDate.month, startDate.day),
          )
          .inDays +
      1;

  double get effectiveDays =>
      days ?? (dayOption.isHalfDay ? 0.5 : calendarDays.toDouble());

  bool get isPending => status == 'pending';
  bool get isApproved => status == 'approved';
  bool get isRejected => status == 'rejected';
  bool get isCancelled => status == 'cancelled';

  /// Converts this live DB record into a [LeaveDraft] for TH/EN PDF export.
  LeaveDraft toLeaveDraft() => LeaveDraft(
    id: id,
    type: leaveType,
    start: startDate,
    end: endDate,
    reason: reason,
    createdAt: createdAt,
    cancelled: isCancelled || isRejected,
    dayOption: dayOption,
  );

  static String? _str(dynamic raw) {
    final s = raw?.toString().trim();
    return (s == null || s.isEmpty) ? null : s;
  }

  static LeaveType _parseLeaveType(String? raw) {
    final lower = (raw ?? '').toLowerCase().trim();
    if (lower.contains('sick')) return LeaveType.sick;
    if (lower.contains('annual') || lower.contains('vacation')) {
      return LeaveType.annual;
    }
    if (lower.contains('unpaid')) return LeaveType.unpaid;
    if (lower.contains('maternity')) return LeaveType.maternity;
    if (lower.contains('paternity')) return LeaveType.paternity;
    if (lower.contains('emergency')) return LeaveType.emergency;
    if (lower.contains('personal')) return LeaveType.personal;
    return LeaveType.other;
  }

  static DateTime _parseDate(dynamic raw, DateTime fallback) {
    final s = _str(raw);
    if (s == null) return fallback;
    final cal = parseCalendarDate(s.length >= 10 ? s.substring(0, 10) : s);
    if (cal != null) return cal;
    return DateTime.tryParse(s)?.toLocal() ?? fallback;
  }

  factory LeaveRequestRecord.fromJson(Map<String, dynamic> json) {
    final empObj = json['employee'] ?? json['user'] ?? json['teamMember'];
    final empMap = empObj is Map ? Map<String, dynamic>.from(empObj) : null;
    final now = DateTime.now();
    final start = _parseDate(
      json['startDate'] ??
          json['start_date'] ??
          json['fromDate'] ??
          json['from'],
      DateTime(now.year, now.month, now.day),
    );
    final end = _parseDate(
      json['endDate'] ?? json['end_date'] ?? json['toDate'] ?? json['to'],
      start,
    );
    final rawStatus = (_str(json['status']) ?? 'pending').toLowerCase();
    final parsedDays = json['days'] is num
        ? (json['days'] as num).toDouble()
        : double.tryParse(_str(json['days']) ?? '');
    final parsedReason =
        _str(json['reason'] ?? json['notes'] ?? json['description']) ?? '-';
    final inferredDayOption = _inferDayOption(parsedDays, parsedReason);
    return LeaveRequestRecord(
      id: _str(json['id']) ?? '',
      employeeId:
          _str(
            json['employeeId'] ??
                json['employee_id'] ??
                json['userId'] ??
                json['user_id'],
          ) ??
          (empMap != null ? _str(empMap['id']) : null) ??
          '',
      employeeName:
          AuthService.extractNickname(json) ??
          (empMap != null
              ? AuthService.extractNickname(
                  Map<String, dynamic>.from(empMap),
                )
              : null) ??
          _str(
            json['employeeName'] ?? json['employee_name'] ?? json['userName'],
          ) ??
          (empMap != null
              ? _str(empMap['name'] ?? empMap['fullName'] ?? empMap['username'])
              : null) ??
          'Employee',
      employeeCode:
          _str(json['employeeCode'] ?? json['employee_code']) ??
          (empMap != null
              ? _str(empMap['employeeCode'] ?? empMap['employee_code'])
              : null),
      leaveType: _parseLeaveType(
        _str(json['leaveType'] ?? json['leave_type'] ?? json['type']),
      ),
      startDate: start,
      endDate: end.isBefore(start) ? start : end,
      reason: parsedReason,
      status: rawStatus,
      createdAt:
          DateTime.tryParse(_str(json['createdAt'] ?? json['created_at']) ?? '')
              ?.toLocal() ??
          now,
      reviewNote: _str(
        json['reviewNote'] ??
            json['review_note'] ??
            json['rejectionReason'] ??
            json['rejection_reason'] ??
            json['approverNote'],
      ),
      days: parsedDays,
      dayOption: inferredDayOption,
    );
  }

  static LeaveDayOption _inferDayOption(double? days, String reason) {
    final lower = reason.toLowerCase();
    if (lower.startsWith('[half-day afternoon]') ||
        (days != null &&
            days > 0 &&
            days <= 0.5 &&
            (lower.contains('afternoon') || reason.contains('บ่าย')))) {
      return LeaveDayOption.halfAfternoon;
    }
    if (lower.startsWith('[half-day morning]') ||
        (days != null && days > 0 && days <= 0.5)) {
      return LeaveDayOption.halfMorning;
    }
    return LeaveDayOption.fullDay;
  }
}

/// REST client for live Leave Requests (`GET /leave`, `POST /leave`,
/// `POST /leave/:id/approve`, `POST /leave/:id/reject`).
class LeaveService {
  LeaveService._();

  static http.Client _client = createApiClient();
  static const Duration _timeout = Duration(seconds: 15);

  static Future<String> _pendingSubmissionKey() async {
    final userId = (await AuthService.getSavedUser())?['id']?.toString().trim();
    if (userId == null || userId.isEmpty) {
      throw StateError('Unable to identify the current user.');
    }
    return 'ems.leaveSubmissionPending.$userId';
  }

  static Future<bool> hasPendingSubmission() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(await _pendingSubmissionKey()) == true;
  }

  static Future<void> clearPendingSubmission() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(await _pendingSubmissionKey());
  }

  @visibleForTesting
  static void debugOverrideClient(http.Client client) {
    _client = client;
  }

  @visibleForTesting
  static void debugResetClient() {
    _client = createApiClient();
  }

  @visibleForTesting
  static Future<List<LeaveRequestRecord>> Function({bool onlyMine})?
  getLeavesOverride;

  @visibleForTesting
  static Future<LeaveRequestRecord> Function({
    required LeaveType type,
    required DateTime start,
    required DateTime end,
    required String reason,
  })?
  createLeaveOverride;

  @visibleForTesting
  static Future<void> Function(String id, {String? note})? approveLeaveOverride;

  @visibleForTesting
  static Future<void> Function(String id, {String? reason})?
  rejectLeaveOverride;

  static Future<Map<String, String>> _headers() async {
    final token = await AuthService.getToken();
    return {
      'Accept': 'application/json',
      'Content-Type': 'application/json',
      if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
    };
  }

  static List<Map<String, dynamic>> _extractList(String body) {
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
        'leaves',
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
      }
    }
    throw const FormatException('Invalid leave history response.');
  }

  static String? _errorMessage(String body) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map) {
        final msg = decoded['message'];
        if (msg is List) return msg.join(', ');
        if (msg != null) return msg.toString();
      }
    } catch (_) {}
    return null;
  }

  static Future<List<LeaveRequestRecord>> getLeaveRequests({
    bool onlyMine = false,
  }) async {
    if (getLeavesOverride != null) {
      return getLeavesOverride!(onlyMine: onlyMine);
    }

    final headers = await _headers();
    final baseUri = Uri.parse('${AuthService.baseUrl}/leave');
    final currentUserId = onlyMine
        ? await AuthService.getCurrentUserId()
        : null;
    if (onlyMine && currentUserId!.isEmpty) {
      throw StateError('Unable to identify the current user.');
    }
    final uri = currentUserId == null
        ? baseUri
        : baseUri.replace(queryParameters: {'employeeId': currentUserId});
    final res = await _client.get(uri, headers: headers).timeout(_timeout);
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception(
        _errorMessage(res.body) ??
            'Failed to load leave requests (${res.statusCode}).',
      );
    }
    var records = _extractList(res.body)
        .map(LeaveRequestRecord.fromJson)
        .where((r) => r.id.isNotEmpty)
        .toList();

    if (onlyMine) {
      records = records
          .where((r) => r.employeeId == currentUserId)
          .toList(growable: false);
    }

    records.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return records;
  }

  static String _toApiLeaveType(LeaveType type) {
    return type == LeaveType.personal ? LeaveType.other.name : type.name;
  }

  static String formatReasonForDayOption(
    String rawReason,
    LeaveDayOption dayOption,
  ) {
    final trimmed = rawReason.trim();
    switch (dayOption) {
      case LeaveDayOption.fullDay:
        return trimmed;
      case LeaveDayOption.halfMorning:
        if (trimmed.toLowerCase().startsWith('[half-day morning]')) {
          return trimmed;
        }
        return '[Half-day Morning] $trimmed';
      case LeaveDayOption.halfAfternoon:
        if (trimmed.toLowerCase().startsWith('[half-day afternoon]')) {
          return trimmed;
        }
        return '[Half-day Afternoon] $trimmed';
    }
  }

  static Future<LeaveRequestRecord> submitLeaveRequest({
    required LeaveType type,
    required DateTime start,
    required DateTime end,
    required String reason,
    LeaveDayOption dayOption = LeaveDayOption.fullDay,
  }) async {
    final effectiveEnd = dayOption.isHalfDay ? start : end;
    final formattedReason = formatReasonForDayOption(reason, dayOption);
    if (createLeaveOverride != null) {
      return createLeaveOverride!(
        type: type,
        start: start,
        end: effectiveEnd,
        reason: formattedReason,
      );
    }

    final headers = await _headers();
    final userId = await AuthService.getCurrentUserId();
    final num days;
    if (dayOption.isHalfDay) {
      days = 0.5;
    } else {
      final rawDays =
          DateTime.utc(
            effectiveEnd.year,
            effectiveEnd.month,
            effectiveEnd.day,
          ).difference(DateTime.utc(start.year, start.month, start.day)).inDays +
          1;
      days = rawDays < 1 ? 1 : rawDays;
    }
    final prefs = await SharedPreferences.getInstance();
    final pendingKey = await _pendingSubmissionKey();
    if (prefs.getBool(pendingKey) == true) {
      throw const LeaveSubmissionPendingException();
    }
    if (!await prefs.setBool(pendingKey, true)) {
      throw StateError('Unable to save leave submission state.');
    }
    late final http.Response res;
    try {
      res = await _client.post(
          Uri.parse('${AuthService.baseUrl}/leave'),
          headers: headers,
          body: jsonEncode({
            'employeeId': userId,
            'createdBy': userId,
            'type': _toApiLeaveType(type),
            'startDate': calendarDate(start),
            'endDate': calendarDate(effectiveEnd),
            'days': days,
            'reason': formattedReason,
          }),
        )
        .timeout(_timeout);
    } catch (_) {
      throw const LeaveSubmissionPendingException();
    }
    if (res.statusCode < 200 || res.statusCode >= 300) {
      if (res.statusCode >= 500 || res.statusCode == 408 || res.statusCode == 409) {
        throw const LeaveSubmissionPendingException();
      }
      await prefs.remove(pendingKey);
      throw Exception(
        _errorMessage(res.body) ??
            'Failed to submit leave request (${res.statusCode}).',
      );
    }
    dynamic decoded;
    try {
      decoded = jsonDecode(res.body);
    } catch (_) {
      throw const LeaveSubmissionPendingException();
    }
    final map = decoded is Map && decoded['data'] is Map
        ? Map<String, dynamic>.from(decoded['data'] as Map)
        : (decoded is Map
              ? Map<String, dynamic>.from(decoded)
              : <String, dynamic>{});
    final record = LeaveRequestRecord.fromJson(map);
    if (record.id.isEmpty) throw const LeaveSubmissionPendingException();
    await prefs.remove(pendingKey);
    return record;
  }

  static Future<void> approveLeave(
    String id, {
    String payrollTreatment = 'paid',
    String? note,
  }) async {
    if (approveLeaveOverride != null) {
      return approveLeaveOverride!(id, note: note);
    }
    final headers = await _headers();
    final reviewerId = await AuthService.getCurrentUserId();
    final res = await _client
        .post(
          Uri.parse('${AuthService.baseUrl}/leave/$id/approve'),
          headers: headers,
          body: jsonEncode({
            'payrollTreatment': payrollTreatment,
            'reviewedBy': reviewerId,
            if (note != null && note.trim().isNotEmpty)
              'reviewNote': note.trim(),
          }),
        )
        .timeout(_timeout);
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception(
        _errorMessage(res.body) ??
            'Failed to approve leave (${res.statusCode}).',
      );
    }
  }

  static Future<void> rejectLeave(String id, {String? reason}) async {
    if (rejectLeaveOverride != null) {
      return rejectLeaveOverride!(id, reason: reason);
    }
    final headers = await _headers();
    final reviewerId = await AuthService.getCurrentUserId();
    final res = await _client
        .post(
          Uri.parse('${AuthService.baseUrl}/leave/$id/reject'),
          headers: headers,
          body: jsonEncode({
            'reviewedBy': reviewerId,
            if (reason != null && reason.trim().isNotEmpty)
              'reviewNote': reason.trim(),
          }),
        )
        .timeout(_timeout);
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception(
        _errorMessage(res.body) ??
            'Failed to reject leave (${res.statusCode}).',
      );
    }
  }
}
