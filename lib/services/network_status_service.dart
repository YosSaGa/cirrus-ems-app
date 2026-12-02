import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'api_client_factory.dart';
import 'auth_service.dart';
import 'error_log_service.dart';

enum NetworkHealth { online, degraded, offline }

class NetworkLogEntry {
  const NetworkLogEntry({
    required this.timestampIso,
    required this.method,
    required this.path,
    required this.latencyMs,
    this.statusCode,
    this.error,
    this.retried = false,
  });

  final String timestampIso;
  final String method;
  final String path;
  final int latencyMs;
  final int? statusCode;
  final String? error;
  final bool retried;
}

/// Tracks live API/internet health and keeps a sanitized ring buffer of recent
/// HTTP requests (paths only, never query strings or auth headers) for field
/// debugging.
class NetworkStatusService {
  NetworkStatusService._();

  static const int maxLogs = 30;
  static int _consecutiveFailures = 0;

  static final ValueNotifier<NetworkHealth> healthNotifier =
      ValueNotifier<NetworkHealth>(NetworkHealth.online);

  static final ValueNotifier<List<NetworkLogEntry>> recentLogsNotifier =
      ValueNotifier<List<NetworkLogEntry>>(const []);

  static bool isOfflineError(Object error) {
    final lower = error.toString().toLowerCase();
    return lower.contains('socketexception') ||
        lower.contains('failed host lookup') ||
        lower.contains('network is unreachable') ||
        lower.contains('connection refused') ||
        lower.contains('connection reset') ||
        lower.contains('connection closed') ||
        lower.contains('broken pipe') ||
        lower.contains('software caused connection abort');
  }

  static bool isTransientError(Object error) {
    if (isOfflineError(error)) return true;
    final lower = error.toString().toLowerCase();
    return lower.contains('timeoutexception') ||
        lower.contains('timed out') ||
        lower.contains('clientexception') ||
        lower.contains('handshakeexception');
  }

  static void recordSuccess({
    required String method,
    required String path,
    required int statusCode,
    required int latencyMs,
    bool retried = false,
  }) {
    if (statusCode >= 502 && statusCode <= 504) {
      recordFailure(
        method: method,
        path: path,
        statusCode: statusCode,
        error: 'HTTP $statusCode',
        latencyMs: latencyMs,
        retried: retried,
      );
      return;
    }
    _consecutiveFailures = 0;
    healthNotifier.value = NetworkHealth.online;
    _appendLog(
      NetworkLogEntry(
        timestampIso: DateTime.now().toUtc().toIso8601String(),
        method: method.toUpperCase(),
        path: path,
        statusCode: statusCode,
        latencyMs: latencyMs,
        retried: retried,
      ),
    );
  }

  static void recordFailure({
    required String method,
    required String path,
    required Object error,
    int? statusCode,
    required int latencyMs,
    bool retried = false,
  }) {
    _consecutiveFailures += 1;
    healthNotifier.value =
        (isOfflineError(error) || _consecutiveFailures >= 2)
            ? NetworkHealth.offline
            : NetworkHealth.degraded;
    _appendLog(
      NetworkLogEntry(
        timestampIso: DateTime.now().toUtc().toIso8601String(),
        method: method.toUpperCase(),
        path: path,
        statusCode: statusCode,
        latencyMs: latencyMs,
        error: ErrorLogService.sanitize('$error'),
        retried: retried,
      ),
    );
  }

  static void _appendLog(NetworkLogEntry entry) {
    final next = [entry, ...recentLogsNotifier.value].take(maxLogs).toList(
      growable: false,
    );
    recentLogsNotifier.value = next;
  }

  static Future<bool> probeConnectivity({http.Client? client}) async {
    final ownClient = client == null ? createApiClient() : null;
    final activeClient = client ?? ownClient!;
    final sw = Stopwatch()..start();
    try {
      final uri = Uri.parse('${AuthService.baseUrl}/auth/me');
      final res = await activeClient
          .get(uri, headers: const {'Accept': 'application/json'})
          .timeout(const Duration(seconds: 6));
      sw.stop();
      if (res.statusCode < 500) {
        _consecutiveFailures = 0;
        healthNotifier.value = NetworkHealth.online;
        return true;
      }
      return false;
    } catch (e) {
      sw.stop();
      recordFailure(
        method: 'GET',
        path: '/auth/me',
        error: e,
        latencyMs: sw.elapsedMilliseconds,
      );
      return false;
    } finally {
      ownClient?.close();
    }
  }

  static String formatForCopy() {
    final logs = recentLogsNotifier.value;
    if (logs.isEmpty) return 'No recorded network events.';
    return logs
        .map((e) {
          final status = e.statusCode != null ? 'HTTP ${e.statusCode}' : 'ERR';
          final retryTag = e.retried ? ' [RETRY]' : '';
          final errPart = e.error != null ? ' | ${e.error}' : '';
          return '[${e.timestampIso}] ${e.method} ${e.path} -> $status (${e.latencyMs}ms)$retryTag$errPart';
        })
        .join('\n');
  }

  static void clearLogs() {
    recentLogsNotifier.value = const [];
  }

  @visibleForTesting
  static void resetForTest() {
    _consecutiveFailures = 0;
    healthNotifier.value = NetworkHealth.online;
    recentLogsNotifier.value = const [];
  }
}

/// HTTP client wrapper that automatically retries idempotent GET/HEAD requests
/// once on transient network/502-504 errors and records latency & health into
/// [NetworkStatusService].
class ResilientHttpClient extends http.BaseClient {
  ResilientHttpClient(
    this._inner, {
    this.retryDelay = const Duration(milliseconds: 450),
  });

  final http.Client _inner;
  final Duration retryDelay;

  static http.Request _cloneRequest(http.Request req) {
    final copy = http.Request(req.method, req.url)
      ..followRedirects = req.followRedirects
      ..maxRedirects = req.maxRedirects
      ..persistentConnection = req.persistentConnection;
    copy.headers.addAll(req.headers);
    if (req.bodyBytes.isNotEmpty) {
      copy.bodyBytes = req.bodyBytes;
    }
    return copy;
  }

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final canRetry =
        (request.method == 'GET' || request.method == 'HEAD') &&
        request is http.Request;
    final path = request.url.path;
    final sw = Stopwatch()..start();

    Future<http.StreamedResponse> attempt(
      http.BaseRequest req, {
      required bool isRetry,
    }) async {
      final res = await _inner.send(req);
      if (isRetry ||
          !canRetry ||
          res.statusCode < 502 ||
          res.statusCode > 504) {
        return res;
      }
      await res.stream.drain<void>();
      if (retryDelay > Duration.zero) {
        await Future<void>.delayed(retryDelay);
      }
      return _inner.send(_cloneRequest(request));
    }

    var retried = false;
    try {
      var res = await _inner.send(request);
      if (canRetry && res.statusCode >= 502 && res.statusCode <= 504) {
        await res.stream.drain<void>();
        if (retryDelay > Duration.zero) {
          await Future<void>.delayed(retryDelay);
        }
        retried = true;
        res = await attempt(_cloneRequest(request), isRetry: true);
      }
      sw.stop();
      if (res.statusCode >= 500) {
        NetworkStatusService.recordFailure(
          method: request.method,
          path: path,
          statusCode: res.statusCode,
          error: 'HTTP ${res.statusCode}',
          latencyMs: sw.elapsedMilliseconds,
          retried: retried,
        );
      } else {
        NetworkStatusService.recordSuccess(
          method: request.method,
          path: path,
          statusCode: res.statusCode,
          latencyMs: sw.elapsedMilliseconds,
          retried: retried,
        );
      }
      return res;
    } catch (e) {
      if (canRetry && !retried && NetworkStatusService.isTransientError(e)) {
        retried = true;
        if (retryDelay > Duration.zero) {
          await Future<void>.delayed(retryDelay);
        }
        try {
          final res = await _inner.send(_cloneRequest(request));
          sw.stop();
          if (res.statusCode >= 500) {
            NetworkStatusService.recordFailure(
              method: request.method,
              path: path,
              statusCode: res.statusCode,
              error: 'HTTP ${res.statusCode}',
              latencyMs: sw.elapsedMilliseconds,
              retried: true,
            );
          } else {
            NetworkStatusService.recordSuccess(
              method: request.method,
              path: path,
              statusCode: res.statusCode,
              latencyMs: sw.elapsedMilliseconds,
              retried: true,
            );
          }
          return res;
        } catch (retryErr) {
          sw.stop();
          NetworkStatusService.recordFailure(
            method: request.method,
            path: path,
            error: retryErr,
            latencyMs: sw.elapsedMilliseconds,
            retried: true,
          );
          rethrow;
        }
      }
      sw.stop();
      NetworkStatusService.recordFailure(
        method: request.method,
        path: path,
        error: e,
        latencyMs: sw.elapsedMilliseconds,
        retried: retried,
      );
      rethrow;
    }
  }

  @override
  void close() {
    _inner.close();
  }
}
