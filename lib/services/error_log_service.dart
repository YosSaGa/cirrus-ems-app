import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

class ErrorLogEntry {
  const ErrorLogEntry({
    required this.timestampIso,
    required this.source,
    required this.summary,
  });

  final String timestampIso;
  final String source;
  final String summary;

  Map<String, dynamic> toJson() => {
        'timestampIso': timestampIso,
        'source': source,
        'summary': summary,
      };

  factory ErrorLogEntry.fromJson(Map<String, dynamic> json) => ErrorLogEntry(
        timestampIso: json['timestampIso']?.toString() ?? '',
        source: json['source']?.toString() ?? 'app',
        summary: json['summary']?.toString() ?? '',
      );
}

/// Sanitized local ring buffer for uncaught Flutter/Platform errors so
/// field technicians can copy diagnostics without exposing JWTs or secrets.
class ErrorLogService {
  ErrorLogService._();

  static const String _key = 'ems.errorLogs';
  static const int maxEntries = 20;

  static final RegExp _bearerPattern = RegExp(
    r'Bearer\s+[A-Za-z0-9\-._~+/]+=*',
    caseSensitive: false,
  );
  static final RegExp _jwtPattern = RegExp(
    r'eyJ[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+',
  );

  static String sanitize(String raw) {
    var cleaned = raw
        .replaceAll(_bearerPattern, 'Bearer [REDACTED]')
        .replaceAll(_jwtPattern, '[REDACTED_JWT]')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (cleaned.length > 280) {
      cleaned = '${cleaned.substring(0, 277)}...';
    }
    return cleaned;
  }

  static Future<void> record({
    required String source,
    required Object error,
    StackTrace? stack,
  }) async {
    try {
      final firstFrame = stack == null
          ? ''
          : stack
              .toString()
              .split(RegExp(r'\r?\n'))
              .map((l) => l.trim())
              .firstWhere((l) => l.isNotEmpty, orElse: () => '');
      final rawSummary =
          firstFrame.isEmpty ? '$error' : '$error | $firstFrame';
      final entry = ErrorLogEntry(
        timestampIso: DateTime.now().toUtc().toIso8601String(),
        source: source.trim().isEmpty ? 'app' : source.trim(),
        summary: sanitize(rawSummary),
      );
      final current = await load();
      final updated = [entry, ...current].take(maxEntries).toList();
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _key,
        jsonEncode(updated.map((e) => e.toJson()).toList(growable: false)),
      );
    } catch (_) {
      // Never throw from a global error recorder.
    }
  }

  static Future<List<ErrorLogEntry>> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key);
      if (raw == null || raw.isEmpty) return const [];
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        return decoded
            .whereType<Map>()
            .map((m) => ErrorLogEntry.fromJson(Map<String, dynamic>.from(m)))
            .where((e) => e.summary.isNotEmpty)
            .toList(growable: false);
      }
    } catch (_) {}
    return const [];
  }

  static Future<void> clear() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_key);
    } catch (_) {}
  }

  static String formatForCopy(List<ErrorLogEntry> entries) {
    if (entries.isEmpty) return 'No recorded app errors.';
    return entries
        .map((e) => '[${e.timestampIso}] (${e.source}) ${e.summary}')
        .join('\n');
  }
}
