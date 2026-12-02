import 'package:cirrus_app/services/error_log_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'ErrorLogService redacts tokens, caps at 20 entries, formats, and clears',
    () async {
      SharedPreferences.setMockInitialValues({});

      for (var i = 1; i <= 25; i++) {
        await ErrorLogService.record(
          source: 'flutter',
          error:
              'Request #$i failed Authorization: Bearer secret-token-$i eyJhbGciOiJIUzI1NiJ9.eyJzdWIiOiJ1MSJ9.sig$i',
          stack: StackTrace.fromString('#0 main (package:cirrus_app/main.dart:$i:1)'),
        );
      }

      final logs = await ErrorLogService.load();
      expect(logs.length, ErrorLogService.maxEntries);
      expect(logs.first.summary, contains('Request #25 failed'));
      expect(logs.first.summary, contains('Bearer [REDACTED]'));
      expect(logs.first.summary, contains('[REDACTED_JWT]'));
      expect(logs.first.summary.contains('secret-token-25'), isFalse);

      final formatted = ErrorLogService.formatForCopy(logs);
      expect(formatted, contains('(flutter)'));
      expect(formatted, contains('Request #25 failed'));

      await ErrorLogService.clear();
      expect(await ErrorLogService.load(), isEmpty);
      expect(ErrorLogService.formatForCopy(const []), 'No recorded app errors.');
    },
  );
}
