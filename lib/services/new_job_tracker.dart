import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'technician_service.dart';

/// Tracks known selectable job IDs per user so newly assigned jobs
/// (including existing work orders reassigned from another technician or
/// unassigned -> mine) are reliably detected across reloads and app restarts.
class NewJobTracker {
  NewJobTracker._();

  static const String _prefsPrefix = 'ems.knownJobIds.';
  static const String _dismissedPrefix = 'ems.dismissedReviewJobIds.';

  static String _prefsKey(String userId) => '$_prefsPrefix$userId';
  static String _dismissedKey(String userId) => '$_dismissedPrefix$userId';

  /// Loads job IDs whose "job to review" pop-up the user already dismissed.
  static Future<Set<String>> loadDismissedReviewIds(String userId) async {
    final uid = userId.trim();
    if (uid.isEmpty) return const <String>{};
    final prefs = await SharedPreferences.getInstance();
    final stored = prefs.getStringList(_dismissedKey(uid));
    return stored?.where((id) => id.trim().isNotEmpty).toSet() ?? <String>{};
  }

  /// Marks [jobIds] as dismissed/seen so returning to the app will not pop up
  /// the same "You have job(s) to review" dialog repeatedly.
  static Future<void> markReviewDismissed(
    String userId,
    Iterable<String> jobIds,
  ) async {
    final uid = userId.trim();
    if (uid.isEmpty) return;
    final cleanIds = jobIds.map((e) => e.trim()).where((e) => e.isNotEmpty);
    if (cleanIds.isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    final current =
        prefs.getStringList(_dismissedKey(uid))?.toSet() ?? <String>{};
    current.addAll(cleanIds);
    await prefs.setStringList(_dismissedKey(uid), current.toList(growable: false));
  }

  /// Drops dismissed IDs that are no longer open so persisted storage stays small.
  static Future<void> pruneDismissedReviewIds(
    String userId,
    Set<String> openJobIds,
  ) async {
    final uid = userId.trim();
    if (uid.isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    final current = prefs.getStringList(_dismissedKey(uid));
    if (current == null || current.isEmpty) return;
    final kept = current.where(openJobIds.contains).toList(growable: false);
    if (kept.length != current.length) {
      await prefs.setStringList(_dismissedKey(uid), kept);
    }
  }

  /// Returns the IDs of open assigned jobs (including upcoming future-dated
  /// jobs) so new-job alerts fire as soon as a job is assigned.
  static Set<String> selectableJobIds(List<TechnicianJob> jobs) => jobs
      .where((j) => j.isAssignedOpenJob && j.id.trim().isNotEmpty)
      .map((j) => j.id)
      .toSet();

  /// Compares [jobs] against the last known open assigned job IDs for [userId],
  /// persists the latest set, and returns newly added jobs.
  ///
  /// On the first observation for [userId] (no in-memory or persisted
  /// baseline), stores the baseline and returns an empty list to avoid
  /// false-positive alerts on initial login or existing job lists.
  static Future<List<TechnicianJob>> detectAndRecord({
    required String userId,
    required List<TechnicianJob> jobs,
  }) async {
    final uid = userId.trim();
    if (uid.isEmpty) return const <TechnicianJob>[];

    final selectable = jobs
        .where((j) => j.isAssignedOpenJob && j.id.trim().isNotEmpty)
        .toList(growable: false);
    final selectableIds = selectable.map((j) => j.id).toSet();

    final prefs = await SharedPreferences.getInstance();
    final stored = prefs.getStringList(_prefsKey(uid));
    final baseline = stored?.toSet();

    await prefs.setStringList(
      _prefsKey(uid),
      selectableIds.toList(growable: false),
    );

    if (baseline == null) {
      return const <TechnicianJob>[];
    }

    return selectable
        .where((j) => !baseline.contains(j.id))
        .toList(growable: false);
  }

  /// Clears in-memory baseline cache (e.g. on sign-out or account switch).
  static void clearInMemory() {}

  @visibleForTesting
  static void debugReset() {}
}
