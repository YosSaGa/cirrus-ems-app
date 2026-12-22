import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'api_client_factory.dart';
import 'auth_service.dart';

class OfficeReportRecord {
  const OfficeReportRecord({
    required this.id,
    required this.userId,
    required this.workDate,
    required this.workDescription,
    required this.status,
    required this.reportKind,
    this.startTime,
    this.endTime,
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String userId;
  final String workDate;
  final String workDescription;
  final String status;
  final String reportKind;
  final String? startTime;
  final String? endTime;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  bool get isSubmitted => status.toLowerCase() == 'submitted';

  factory OfficeReportRecord.fromJson(Map<String, dynamic> json) {
    String? pickStr(List<String> keys) {
      for (final k in keys) {
        final v = json[k];
        if (v == null) continue;
        final s = v.toString().trim();
        if (s.isNotEmpty) return s;
      }
      return null;
    }

    final createdRaw = pickStr(const ['createdAt', 'created_at']);
    final updatedRaw = pickStr(const ['updatedAt', 'updated_at']);
    final createdAt = createdRaw != null ? DateTime.tryParse(createdRaw) : null;
    final updatedAt = updatedRaw != null ? DateTime.tryParse(updatedRaw) : null;

    var workDate =
        pickStr(const ['workDate', 'work_date', 'reportDate', 'report_date']) ??
            '';
    if (workDate.length >= 10) {
      workDate = workDate.substring(0, 10);
    } else if (createdAt != null) {
      final bkk = createdAt.toUtc().add(const Duration(hours: 7));
      workDate =
          '${bkk.year.toString().padLeft(4, '0')}-'
          '${bkk.month.toString().padLeft(2, '0')}-'
          '${bkk.day.toString().padLeft(2, '0')}';
    }

    return OfficeReportRecord(
      id: pickStr(const ['id']) ?? '',
      userId: pickStr(const ['userId', 'user_id', 'technicianId']) ?? '',
      workDate: workDate,
      workDescription:
          pickStr(const ['workDescription', 'work_description']) ?? '',
      status: (pickStr(const ['status']) ?? 'submitted').toLowerCase(),
      reportKind:
          (pickStr(const ['reportKind', 'report_kind']) ?? '').toLowerCase(),
      startTime: pickStr(const ['startTime', 'start_time']),
      endTime: pickStr(const ['endTime', 'end_time']),
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }
}

class OfficeReportException implements Exception {
  const OfficeReportException({
    required this.statusCode,
    required this.message,
  });

  final int statusCode;
  final String message;

  bool get isUnauthorized => statusCode == 401;
  bool get isForbidden => statusCode == 403;
  bool get isMissingAttendance => statusCode == 409;

  @override
  String toString() => message;
}

class OfficeReportSubmissionPendingException implements Exception {
  const OfficeReportSubmissionPendingException([
    this.message = 'Unable to confirm whether the report was saved.',
  ]);

  final String message;

  @override
  String toString() => message;
}

class OfficeReportService {
  OfficeReportService._();

  @visibleForTesting
  static http.Client? debugOverrideClient;

  @visibleForTesting
  static DateTime Function() debugNowProvider = DateTime.now;

  static const Duration _timeout = Duration(seconds: 20);
  static const String _draftPrefix = 'ems.officeReportDraft.';
  static const String _uncertainPrefix = 'ems.officeReportUncertain.';

  static http.Client _client() => debugOverrideClient ?? createApiClient();

  static DateTime nowBangkok({DateTime? nowUtc}) {
    final base = (nowUtc ?? debugNowProvider()).toUtc();
    return base.add(const Duration(hours: 7));
  }

  static String todayBangkokDate({DateTime? nowUtc}) {
    final bkk = nowBangkok(nowUtc: nowUtc);
    return '${bkk.year.toString().padLeft(4, '0')}-'
        '${bkk.month.toString().padLeft(2, '0')}-'
        '${bkk.day.toString().padLeft(2, '0')}';
  }

  /// Office daily reports unlock once Leave Check-Out has been recorded today.
  static bool isReportWindowOpen({
    DateTime? nowUtc,
    bool hasLeaveCheckout = false,
  }) =>
      hasLeaveCheckout;

  static Future<String> _userScopeKey({DateTime? nowUtc}) async {
    final user = await AuthService.getSavedUser();
    final uid = (user?['id'] ?? user?['userId'] ?? 'anon').toString().trim();
    final date = todayBangkokDate(nowUtc: nowUtc);
    return '${uid.isEmpty ? 'anon' : uid}.$date';
  }

  static Future<void> saveDraft(String text, {DateTime? nowUtc}) async {
    final prefs = await SharedPreferences.getInstance();
    final key = '$_draftPrefix${await _userScopeKey(nowUtc: nowUtc)}';
    if (text.trim().isEmpty) {
      await prefs.remove(key);
    } else {
      await prefs.setString(key, text);
    }
  }

  static Future<String> loadDraft({DateTime? nowUtc}) async {
    final prefs = await SharedPreferences.getInstance();
    final key = '$_draftPrefix${await _userScopeKey(nowUtc: nowUtc)}';
    return prefs.getString(key) ?? '';
  }

  static Future<void> clearDraft({DateTime? nowUtc}) async {
    final prefs = await SharedPreferences.getInstance();
    final key = '$_draftPrefix${await _userScopeKey(nowUtc: nowUtc)}';
    await prefs.remove(key);
  }

  static Future<bool> hasUncertainSubmission({DateTime? nowUtc}) async {
    final prefs = await SharedPreferences.getInstance();
    final key = '$_uncertainPrefix${await _userScopeKey(nowUtc: nowUtc)}';
    return prefs.getBool(key) ?? false;
  }

  static Future<void> _setUncertainSubmission(
    bool value, {
    DateTime? nowUtc,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final key = '$_uncertainPrefix${await _userScopeKey(nowUtc: nowUtc)}';
    if (value) {
      await prefs.setBool(key, true);
    } else {
      await prefs.remove(key);
    }
  }

  static Future<void> clearUncertainSubmission({DateTime? nowUtc}) =>
      _setUncertainSubmission(false, nowUtc: nowUtc);

  static Future<Map<String, String>> _headers() async {
    final token = await AuthService.getToken();
    return {
      'Accept': 'application/json',
      'Content-Type': 'application/json',
      if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
    };
  }

  static String _extractErrorMessage(http.Response res) {
    try {
      final decoded = jsonDecode(res.body);
      if (decoded is Map) {
        final msg = decoded['message'];
        if (msg is List && msg.isNotEmpty) {
          return msg.map((e) => e.toString()).join(', ');
        }
        if (msg != null && msg.toString().trim().isNotEmpty) {
          return msg.toString().trim();
        }
      }
    } catch (_) {}
    return 'Request failed (HTTP ${res.statusCode})';
  }

  static Future<List<OfficeReportRecord>> fetchMyOfficeReports() async {
    final client = _client();
    final shouldClose = debugOverrideClient == null;
    try {
      final res = await client
          .get(
            Uri.parse('${AuthService.baseUrl}/technician-reports'),
            headers: await _headers(),
          )
          .timeout(_timeout);

      if (res.statusCode < 200 || res.statusCode >= 300) {
        throw OfficeReportException(
          statusCode: res.statusCode,
          message: _extractErrorMessage(res),
        );
      }

      final dynamic decoded = jsonDecode(res.body);
      final List<dynamic> rawList;
      if (decoded is List) {
        rawList = decoded;
      } else if (decoded is Map) {
        final inner = decoded['data'] ?? decoded['items'] ?? decoded['reports'];
        rawList = inner is List ? inner : const [];
      } else {
        rawList = const [];
      }

      final user = await AuthService.getSavedUser();
      final selfId = (user?['id'] ?? user?['userId'] ?? '').toString().trim();

      final records = rawList
          .whereType<Map>()
          .map((m) => OfficeReportRecord.fromJson(Map<String, dynamic>.from(m)))
          .where((r) => r.reportKind == 'office')
          .where((r) => selfId.isEmpty || r.userId.isEmpty || r.userId == selfId)
          .toList();

      records.sort((a, b) {
        final da = a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        final db = b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        return db.compareTo(da);
      });
      return records;
    } on OfficeReportException {
      rethrow;
    } catch (e) {
      throw OfficeReportSubmissionPendingException(e.toString());
    } finally {
      if (shouldClose) client.close();
    }
  }

  static Future<OfficeReportRecord?> findTodayOfficeReport({
    DateTime? nowUtc,
  }) async {
    final today = todayBangkokDate(nowUtc: nowUtc);
    final list = await fetchMyOfficeReports();
    for (final r in list) {
      if (r.workDate == today) return r;
    }
    return null;
  }

  static Future<OfficeReportRecord> submitOfficeReport({
    required String workDescription,
    String status = 'submitted',
    List<String> photoKeys = const [],
    DateTime? nowUtc,
  }) async {
    final trimmed = workDescription.trim();
    if (trimmed.isEmpty) {
      throw const OfficeReportException(
        statusCode: 400,
        message: 'Work description is required.',
      );
    }

    if (await hasUncertainSubmission(nowUtc: nowUtc)) {
      final existing = await findTodayOfficeReport(nowUtc: nowUtc);
      if (existing != null && existing.isSubmitted) {
        await clearDraft(nowUtc: nowUtc);
        await clearUncertainSubmission(nowUtc: nowUtc);
        return existing;
      }
    }

    final payload = <String, dynamic>{
      'workDescription': trimmed,
      'status': status,
      if (photoKeys.isNotEmpty)
        'photos': photoKeys
            .map(
              (key) => {
                'url':
                    '${AuthService.baseUrl}/storage/files/${key.split('/').map(Uri.encodeComponent).join('/')}',
              },
            )
            .toList(),
    };

    final client = _client();
    final shouldClose = debugOverrideClient == null;
    try {
      final res = await client
          .post(
            Uri.parse('${AuthService.baseUrl}/technician-reports'),
            headers: await _headers(),
            body: jsonEncode(payload),
          )
          .timeout(_timeout);

      if (res.statusCode >= 200 && res.statusCode < 300) {
        final dynamic decoded = jsonDecode(res.body);
        final Map<String, dynamic> map = decoded is Map && decoded['data'] is Map
            ? Map<String, dynamic>.from(decoded['data'] as Map)
            : decoded is Map
                ? Map<String, dynamic>.from(decoded)
                : <String, dynamic>{};
        final record = OfficeReportRecord.fromJson({
          'workDescription': trimmed,
          'status': status,
          'reportKind': 'office',
          ...map,
        });
        await clearDraft(nowUtc: nowUtc);
        await clearUncertainSubmission(nowUtc: nowUtc);
        return record;
      }

      if (res.statusCode >= 500) {
        await _setUncertainSubmission(true, nowUtc: nowUtc);
        throw OfficeReportSubmissionPendingException(_extractErrorMessage(res));
      }

      await clearUncertainSubmission(nowUtc: nowUtc);
      throw OfficeReportException(
        statusCode: res.statusCode,
        message: _extractErrorMessage(res),
      );
    } on OfficeReportException {
      rethrow;
    } on OfficeReportSubmissionPendingException {
      rethrow;
    } catch (e) {
      await _setUncertainSubmission(true, nowUtc: nowUtc);
      throw OfficeReportSubmissionPendingException(e.toString());
    } finally {
      if (shouldClose) client.close();
    }
  }
}
