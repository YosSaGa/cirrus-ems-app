import 'dart:convert';

import 'package:cirrus_app/services/app_update_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    AppUpdateService.checkedThisSession = false;
    AppUpdateService.debugSupportedAbisOverride = const ['x86_64', 'arm64-v8a'];
    AppUpdateService.debugOverrideClient = null;
  });

  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    AppUpdateService.debugOverrideClient = null;
    AppUpdateService.debugSupportedAbisOverride = null;
    AppUpdateService.checkedThisSession = false;
  });

  test('checkForUpdate returns matching ABI entry when remote versionCode is newer', () async {
    AppUpdateService.debugOverrideClient = MockClient((req) async {
      expect(req.url.toString(), AppUpdateService.versionJsonUrl);
      return http.Response(
        jsonEncode({
          'version': '1.0.1',
          'versionCode': AppUpdateService.currentBuildCode + 1,
          'mandatory': true,
          'releaseNotes': ['Updated API domain', 'Bug fixes'],
          'downloads': [
            {
              'abi': 'arm64-v8a',
              'file': 'downloads/app-arm64-v8a-release.apk',
              'sizeBytes': 24000000,
              'sha256': 'abc',
            },
            {
              'abi': 'x86_64',
              'file': 'downloads/app-x86_64-release.apk',
              'sizeBytes': 25000000,
              'sha256': 'def',
            },
          ],
        }),
        200,
      );
    });

    final info = await AppUpdateService.checkForUpdate();
    expect(info, isNotNull);
    expect(info!.version, '1.0.1');
    expect(info.versionCode, AppUpdateService.currentBuildCode + 1);
    expect(info.mandatory, isTrue);
    expect(info.abi, 'x86_64');
    expect(
      info.downloadUrl,
      'https://atten-install.vercel.app/downloads/app-x86_64-release.apk',
    );
    expect(info.releaseNotes, ['Updated API domain', 'Bug fixes']);

    // Second unforced call in same session returns null
    expect(await AppUpdateService.checkForUpdate(), isNull);
  });

  test('checkForUpdate returns null when remote versionCode <= currentBuildCode', () async {
    AppUpdateService.debugOverrideClient = MockClient((req) async {
      return http.Response(
        jsonEncode({
          'version': '1.0.0',
          'versionCode': AppUpdateService.currentBuildCode,
          'downloads': [
            {
              'abi': 'arm64-v8a',
              'file': 'downloads/app-arm64-v8a-release.apk',
              'sizeBytes': 24000000,
              'sha256': 'abc',
            },
          ],
        }),
        200,
      );
    });

    expect(await AppUpdateService.checkForUpdate(force: true), isNull);
  });

  test('checkForUpdate returns null on HTTP error or invalid JSON', () async {
    AppUpdateService.debugOverrideClient = MockClient((req) async {
      return http.Response('Not found', 404);
    });
    expect(await AppUpdateService.checkForUpdate(force: true), isNull);
  });
}
