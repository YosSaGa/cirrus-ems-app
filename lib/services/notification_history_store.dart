import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'technician_service.dart';

/// Single entry in the local notification history center.
class AppNotificationItem {
  const AppNotificationItem({
    required this.id,
    required this.type,
    required this.title,
    required this.subtitle,
    required this.timestampIso,
    this.read = false,
    this.jobCode,
    this.reportId,
  });

  final String id;

  /// `'new_job' | 'revision' | 'break' | 'leave' | 'info'`
  final String type;
  final String title;
  final String subtitle;
  final String timestampIso;
  final bool read;
  final String? jobCode;
  final String? reportId;

  AppNotificationItem copyWith({bool? read}) => AppNotificationItem(
        id: id,
        type: type,
        title: title,
        subtitle: subtitle,
        timestampIso: timestampIso,
        read: read ?? this.read,
        jobCode: jobCode,
        reportId: reportId,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type,
        'title': title,
        'subtitle': subtitle,
        'timestampIso': timestampIso,
        'read': read,
        if (jobCode != null) 'jobCode': jobCode,
        if (reportId != null) 'reportId': reportId,
      };

  factory AppNotificationItem.fromJson(Map<String, dynamic> json) {
    return AppNotificationItem(
      id: json['id']?.toString() ?? '',
      type: json['type']?.toString() ?? 'info',
      title: json['title']?.toString() ?? '',
      subtitle: json['subtitle']?.toString() ?? '',
      timestampIso: json['timestampIso']?.toString() ?? '',
      read: json['read'] == true,
      jobCode: json['jobCode']?.toString(),
      reportId: json['reportId']?.toString(),
    );
  }
}

/// Per-user local notification log persisted in [SharedPreferences].
class NotificationHistoryStore {
  static const String _keyPrefix = 'ems.notifications';
  static const int maxItems = 50;

  static final ValueNotifier<int> unreadCountNotifier = ValueNotifier<int>(0);

  static String _key(String userId) => '$_keyPrefix.$userId';

  static Future<List<AppNotificationItem>> load(String userId) async {
    if (userId.trim().isEmpty) return const [];
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key(userId));
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        return decoded
            .whereType<Map>()
            .map(
              (m) => AppNotificationItem.fromJson(Map<String, dynamic>.from(m)),
            )
            .where((item) => item.id.isNotEmpty)
            .toList(growable: false);
      }
    } catch (_) {}
    return const [];
  }

  static Future<void> _save(
    String userId,
    List<AppNotificationItem> items,
  ) async {
    final trimmed = items.take(maxItems).toList(growable: false);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _key(userId),
      jsonEncode(trimmed.map((e) => e.toJson()).toList(growable: false)),
    );
    unreadCountNotifier.value = trimmed.where((e) => !e.read).length;
  }

  static Future<void> refreshUnreadCount(String userId) async {
    if (userId.trim().isEmpty) {
      unreadCountNotifier.value = 0;
      return;
    }
    final items = await load(userId);
    unreadCountNotifier.value = items.where((e) => !e.read).length;
  }

  static Future<void> addIfNew(String userId, AppNotificationItem item) async {
    if (userId.trim().isEmpty || item.id.isEmpty) return;
    final current = await load(userId);
    if (current.any((e) => e.id == item.id)) {
      unreadCountNotifier.value = current.where((e) => !e.read).length;
      return;
    }
    await _save(userId, [item, ...current]);
  }

  static Future<void> markRead(String userId, String itemId) async {
    if (userId.trim().isEmpty) return;
    final current = await load(userId);
    final next = current
        .map((e) => e.id == itemId ? e.copyWith(read: true) : e)
        .toList(growable: false);
    await _save(userId, next);
  }

  static Future<void> markAllRead(String userId) async {
    if (userId.trim().isEmpty) return;
    final current = await load(userId);
    final next =
        current.map((e) => e.copyWith(read: true)).toList(growable: false);
    await _save(userId, next);
  }

  static Future<void> clear(String userId) async {
    if (userId.trim().isEmpty) return;
    await _save(userId, const []);
  }

  /// Records unseen assigned jobs and returned reports for [userId].
  ///
  /// When [reconcileJobs] is true, unread `new_job` items that are no longer
  /// selectable or are already in [resolvedJobIds] are marked as read.
  /// When [reconcileRevisions] is true, unread `revision` items whose report is
  /// no longer in [returnedReports] are marked as read.
  static Future<void> syncFromTechnicianData({
    required String userId,
    required List<TechnicianJob> jobs,
    List<Map<String, dynamic>> returnedReports = const [],
    Set<String> resolvedJobIds = const {},
    bool reconcileJobs = false,
    bool reconcileRevisions = false,
  }) async {
    if (userId.trim().isEmpty) return;
    final current = await load(userId);
    final existingIds = current.map((e) => e.id).toSet();
    final additions = <AppNotificationItem>[];
    final nowIso = DateTime.now().toUtc().toIso8601String();

    for (final job in jobs) {
      if (!job.isMine ||
          !job.isSelectableForCheckIn ||
          resolvedJobIds.contains(job.id)) {
        continue;
      }
      final nid = 'job:${job.id}';
      if (existingIds.add(nid)) {
        final vessel = (job.vesselName ?? '').trim();
        final subtitleParts = <String>[
          if (job.title.trim().isNotEmpty) job.title.trim(),
          if (vessel.isNotEmpty) vessel,
        ];
        additions.add(
          AppNotificationItem(
            id: nid,
            type: 'new_job',
            title: job.jobCode,
            subtitle: subtitleParts.isEmpty
                ? 'Assigned to you'
                : subtitleParts.join(' · '),
            timestampIso: nowIso,
            jobCode: job.jobCode,
          ),
        );
      }
    }

    for (final rep in returnedReports) {
      final rid = rep['id']?.toString().trim() ?? '';
      if (rid.isEmpty) continue;
      final updatedAt =
          (rep['updatedAt'] ?? rep['updated_at'])?.toString().trim() ?? '';
      final nid = 'rev:$rid:$updatedAt';
      if (existingIds.add(nid)) {
        final jobCode =
            (rep['jobCode'] ?? rep['displayJobCode'])?.toString().trim() ?? '';
        additions.add(
          AppNotificationItem(
            id: nid,
            type: 'revision',
            title: jobCode.isNotEmpty
                ? '$jobCode · Revision Required'
                : 'Report Revision Required',
            subtitle: 'Tap in Job & Report History to update and resubmit.',
            timestampIso: updatedAt.isNotEmpty ? updatedAt : nowIso,
            jobCode: jobCode.isEmpty ? null : jobCode,
            reportId: rid,
          ),
        );
      }
    }

    final openJobNids = reconcileJobs
        ? {
            for (final job in jobs)
              if (job.isMine &&
                  job.isSelectableForCheckIn &&
                  !resolvedJobIds.contains(job.id))
                'job:${job.id}',
          }
        : const <String>{};
    final openReportIds = reconcileRevisions
        ? {
            for (final rep in returnedReports)
              if ((rep['id']?.toString().trim() ?? '').isNotEmpty)
                rep['id'].toString().trim(),
          }
        : const <String>{};

    var changed = false;
    final updatedCurrent = current.map((item) {
      if (item.read) return item;
      if (reconcileJobs &&
          item.type == 'new_job' &&
          !openJobNids.contains(item.id)) {
        changed = true;
        return item.copyWith(read: true);
      }
      if (reconcileRevisions && item.type == 'revision') {
        final rid = item.reportId?.trim() ?? '';
        if (rid.isEmpty || !openReportIds.contains(rid)) {
          changed = true;
          return item.copyWith(read: true);
        }
      }
      return item;
    }).toList(growable: false);

    if (additions.isNotEmpty || changed) {
      await _save(userId, [...additions, ...updatedCurrent]);
    } else {
      unreadCountNotifier.value = updatedCurrent.where((e) => !e.read).length;
    }
  }
}
