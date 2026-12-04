import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'technician_service.dart';

/// Tracks known selectable job IDs per user so newly assigned jobs
/// (including existing work orders reassigned from another technician or
/// unassigned -> mine) are reliably detected across reloads and app restarts.
class NewJobTracker {
  NewJobTracker._();

  static const String _prefsPrefix = 'ems.knownJobIds.';

  static String _prefsKey(String userId) => '$_prefsPrefix$userId';

  /// Returns the IDs of jobs currently selectable for technician check-in.
  static Set<String> selectableJobIds(List<TechnicianJob> jobs) => jobs
      .where((j) => j.isSelectableForCheckIn && j.id.trim().isNotEmpty)
      .map((j) => j.id)
      .toSet();

  /// Compares [jobs] against the last known selectable job IDs for [userId],
  /// persists the latest set, and returns newly added selectable jobs.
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
        .where((j) => j.isSelectableForCheckIn && j.id.trim().isNotEmpty)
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
