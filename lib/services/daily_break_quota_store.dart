import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Immutable snapshot of a technician's daily break quota (1 hour / day).
class DailyBreakQuotaState {
  const DailyBreakQuotaState({
    required this.usedSeconds,
    this.activeBreakSessionId,
    this.activeBreakStartedAt,
  });

  final int usedSeconds;
  final String? activeBreakSessionId;
  final DateTime? activeBreakStartedAt;

  /// Total seconds remaining in today's 1-hour break allowance.
  int remainingSeconds([DateTime? now]) {
    final activeElapsed = _activeElapsedSeconds(now);
    final totalUsed = usedSeconds + activeElapsed;
    final rem = DailyBreakQuotaStore.dailyLimitSeconds - totalUsed;
    return rem < 0 ? 0 : rem;
  }

  /// Whether today's 1-hour break allowance has been completely used.
  bool isExhausted([DateTime? now]) => remainingSeconds(now) <= 0;

  int _activeElapsedSeconds([DateTime? now]) {
    final started = activeBreakStartedAt;
    if (started == null) return 0;
    final current = (now ?? DailyBreakQuotaStore.nowProvider()).toUtc();
    final diff = current.difference(started.toUtc()).inSeconds;
    if (diff <= 0) return 0;
    return diff > DailyBreakQuotaStore.dailyLimitSeconds
        ? DailyBreakQuotaStore.dailyLimitSeconds
        : diff;
  }

  Map<String, dynamic> toJson() => {
        'usedSeconds': usedSeconds,
        'activeBreakSessionId': activeBreakSessionId,
        'activeBreakStartedAt': activeBreakStartedAt?.toUtc().toIso8601String(),
      };

  factory DailyBreakQuotaState.fromJson(Map<String, dynamic> json) {
    final usedRaw = json['usedSeconds'];
    final used = usedRaw is num ? usedRaw.toInt() : 0;
    final startedRaw = json['activeBreakStartedAt']?.toString();
    final started =
        startedRaw != null && startedRaw.isNotEmpty
            ? DateTime.tryParse(startedRaw)?.toUtc()
            : null;
    return DailyBreakQuotaState(
      usedSeconds: used.clamp(0, DailyBreakQuotaStore.dailyLimitSeconds),
      activeBreakSessionId: json['activeBreakSessionId']?.toString(),
      activeBreakStartedAt: started,
    );
  }
}

/// Persists a technician's daily 1-hour break quota per user per Bangkok day
/// (UTC+7) in `SharedPreferences`.
class DailyBreakQuotaStore {
  static const int dailyLimitSeconds = 3600;
  static const String _keyPrefix = 'ems.techBreakQuota';

  /// Overridable clock for deterministic unit and widget testing.
  static DateTime Function() nowProvider = DateTime.now;

  static String storageKey({required String userId, DateTime? now}) {
    final bkk = (now ?? nowProvider()).toUtc().add(const Duration(hours: 7));
    final y = bkk.year.toString().padLeft(4, '0');
    final m = bkk.month.toString().padLeft(2, '0');
    final d = bkk.day.toString().padLeft(2, '0');
    return '$_keyPrefix.$userId.$y-$m-$d';
  }

  static DailyBreakQuotaState? _decodeRaw(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        return DailyBreakQuotaState.fromJson(
          Map<String, dynamic>.from(decoded),
        );
      }
    } catch (_) {}
    return null;
  }

  static Future<DailyBreakQuotaState> load({
    required String userId,
    DateTime? now,
  }) async {
    final current = (now ?? nowProvider()).toUtc();
    final prefs = await SharedPreferences.getInstance();
    final todayState =
        _decodeRaw(prefs.getString(storageKey(userId: userId, now: current))) ??
        const DailyBreakQuotaState(usedSeconds: 0);
    if (todayState.activeBreakStartedAt != null) {
      return todayState;
    }
    // Check yesterday's Bangkok key in case an active break spanned midnight.
    final yesterday = current.subtract(const Duration(days: 1));
    final yestState = _decodeRaw(
      prefs.getString(storageKey(userId: userId, now: yesterday)),
    );
    if (yestState?.activeBreakStartedAt != null) {
      return DailyBreakQuotaState(
        usedSeconds: todayState.usedSeconds,
        activeBreakSessionId: yestState!.activeBreakSessionId,
        activeBreakStartedAt: yestState.activeBreakStartedAt,
      );
    }
    return todayState;
  }

  static Future<void> save({
    required String userId,
    required DailyBreakQuotaState state,
    DateTime? now,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      storageKey(userId: userId, now: now),
      jsonEncode(state.toJson()),
    );
  }

  static Future<DailyBreakQuotaState> markBreakStarted({
    required String userId,
    required String sessionId,
    DateTime? now,
  }) async {
    final current = (now ?? nowProvider()).toUtc();
    final existing = await load(userId: userId, now: current);
    if (existing.activeBreakSessionId == sessionId &&
        existing.activeBreakStartedAt != null) {
      return existing;
    }
    final next = DailyBreakQuotaState(
      usedSeconds: existing.usedSeconds,
      activeBreakSessionId: sessionId,
      activeBreakStartedAt: current,
    );
    await save(userId: userId, state: next, now: current);
    return next;
  }

  static Future<DailyBreakQuotaState> markBreakEnded({
    required String userId,
    DateTime? now,
  }) async {
    final current = (now ?? nowProvider()).toUtc();
    final existing = await load(userId: userId, now: current);
    var elapsed = 0;
    final started = existing.activeBreakStartedAt;
    if (started != null) {
      final diff = current.difference(started.toUtc()).inSeconds;
      if (diff > 0) {
        elapsed = diff > dailyLimitSeconds ? dailyLimitSeconds : diff;
      }
    }
    final nextUsed = (existing.usedSeconds + elapsed).clamp(
      0,
      dailyLimitSeconds,
    );
    final next = DailyBreakQuotaState(usedSeconds: nextUsed);
    await save(userId: userId, state: next, now: current);
    // Clear any unclosed activeBreakStartedAt on yesterday's key if inherited.
    final yesterday = current.subtract(const Duration(days: 1));
    final prefs = await SharedPreferences.getInstance();
    final yestKey = storageKey(userId: userId, now: yesterday);
    final yestState = _decodeRaw(prefs.getString(yestKey));
    if (yestState?.activeBreakStartedAt != null) {
      await prefs.setString(
        yestKey,
        jsonEncode(
          DailyBreakQuotaState(usedSeconds: yestState!.usedSeconds).toJson(),
        ),
      );
    }
    return next;
  }
}
