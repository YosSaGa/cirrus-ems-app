import 'package:cirrus_app/l10n/app_strings.dart';
import 'package:cirrus_app/services/language_service.dart';
import 'package:cirrus_app/services/network_status_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  setUp(() {
    NetworkStatusService.resetForTest();
  });

  test('ResilientHttpClient retries GET once on ClientException and recovers online', () async {
    var calls = 0;
    final client = ResilientHttpClient(
      MockClient((req) async {
        calls++;
        if (calls == 1) {
          throw http.ClientException('Connection reset by peer', req.url);
        }
        return http.Response('{"ok":true}', 200);
      }),
      retryDelay: Duration.zero,
    );

    final res = await client.get(
      Uri.parse('https://example.test/api/v1/ems/auth/me?secret=abc'),
    );

    expect(calls, 2);
    expect(res.statusCode, 200);
    expect(NetworkStatusService.healthNotifier.value, NetworkHealth.online);
    final logs = NetworkStatusService.recentLogsNotifier.value;
    expect(logs, hasLength(1));
    expect(logs.first.retried, isTrue);
    expect(logs.first.path, '/api/v1/ems/auth/me');
    expect(logs.first.path.contains('secret=abc'), isFalse);
  });

  test('ResilientHttpClient retries GET once on HTTP 503', () async {
    var calls = 0;
    final client = ResilientHttpClient(
      MockClient((_) async {
        calls++;
        if (calls == 1) return http.Response('unavailable', 503);
        return http.Response('{"ok":true}', 200);
      }),
      retryDelay: Duration.zero,
    );

    final res = await client.get(Uri.parse('https://example.test/status'));
    expect(calls, 2);
    expect(res.statusCode, 200);
    expect(NetworkStatusService.recentLogsNotifier.value.first.retried, isTrue);
  });

  test('ResilientHttpClient never retries POST and updates healthNotifier', () async {
    var calls = 0;
    final client = ResilientHttpClient(
      MockClient((req) async {
        calls++;
        throw http.ClientException('Failed host lookup: api.cirrusmarine.site', req.url);
      }),
      retryDelay: Duration.zero,
    );

    await expectLater(
      client.post(Uri.parse('https://example.test/work-sessions/check-in')),
      throwsA(isA<http.ClientException>()),
    );

    expect(calls, 1);
    expect(NetworkStatusService.healthNotifier.value, NetworkHealth.offline);
    expect(NetworkStatusService.recentLogsNotifier.value.first.retried, isFalse);
  });

  test('NetworkStatusService caps logs at maxLogs and formats cleanly', () {
    for (var i = 1; i <= 35; i++) {
      NetworkStatusService.recordSuccess(
        method: 'GET',
        path: '/item/$i',
        statusCode: 200,
        latencyMs: i,
      );
    }
    expect(
      NetworkStatusService.recentLogsNotifier.value.length,
      NetworkStatusService.maxLogs,
    );
    expect(NetworkStatusService.formatForCopy(), contains('GET /item/35'));
    NetworkStatusService.clearLogs();
    expect(NetworkStatusService.recentLogsNotifier.value, isEmpty);
  });

  test('AppStrings.friendlyError maps socket, 429, and 500 errors cleanly', () async {
    await LanguageService.setLanguage(AppLanguage.en);
    expect(
      AppStrings.friendlyError(Exception('SocketException: Broken pipe')),
      contains('internet connection'),
    );
    expect(
      AppStrings.friendlyError(Exception('HTTP 429 Too Many Requests')),
      contains('Too many requests'),
    );
    expect(
      AppStrings.friendlyError(Exception('HTTP 500 Internal Server Error')),
      contains('Server error occurred'),
    );
  });
}
