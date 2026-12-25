import 'dart:convert';

import 'package:cirrus_app/screens/changelog_screen.dart';
import 'package:cirrus_app/services/app_update_service.dart';
import 'package:cirrus_app/widgets/app_update_dialog.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    AppUpdateService.checkedThisSession = false;
    AppUpdateService.debugSupportedAbisOverride = const ['x86_64', 'arm64-v8a'];
    AppUpdateService.debugOverrideClient = null;
    AppUpdateService.debugCanInstallOverride = null;
    AppUpdateService.debugOpenInstallSettingsOverride = null;
    AppUpdateService.debugDownloadApkOverride = null;
    AppUpdateService.debugInstallApkOverride = null;
  });

  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    AppUpdateService.debugOverrideClient = null;
    AppUpdateService.debugSupportedAbisOverride = null;
    AppUpdateService.checkedThisSession = false;
    AppUpdateService.debugCanInstallOverride = null;
    AppUpdateService.debugOpenInstallSettingsOverride = null;
    AppUpdateService.debugDownloadApkOverride = null;
    AppUpdateService.debugInstallApkOverride = null;
  });

  test('checkForUpdate returns matching ABI entry when remote versionCode is newer', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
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
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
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
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    AppUpdateService.debugOverrideClient = MockClient((req) async {
      return http.Response('Not found', 404);
    });
    expect(await AppUpdateService.checkForUpdate(force: true), isNull);
  });

  AppUpdateInfo sampleInfo() => AppUpdateInfo(
        version: '1.0.1',
        versionCode: AppUpdateService.currentBuildCode + 1,
        mandatory: false,
        releaseNotes: const ['Bug fixes'],
        downloadUrl: 'https://atten-install.vercel.app/downloads/app-arm64-v8a-release.apk',
        abi: 'arm64-v8a',
        sizeBytes: 24000000,
        sha256: 'abc',
      );

  testWidgets('opens install settings and stays open when permission missing', (tester) async {
    var openSettingsCalls = 0;
    var downloadCalls = 0;
    AppUpdateService.debugCanInstallOverride = () async => false;
    AppUpdateService.debugOpenInstallSettingsOverride = () async {
      openSettingsCalls++;
    };
    AppUpdateService.debugDownloadApkOverride = (info, onProgress) async {
      downloadCalls++;
      return '/tmp/cirrus-ems-2008.apk';
    };

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: AppUpdateDialog(info: sampleInfo())),
      ),
    );

    await tester.tap(find.text('Update Now'));
    await tester.pumpAndSettle();

    expect(openSettingsCalls, 1);
    expect(downloadCalls, 0);
    expect(find.text('Open Settings Again'), findsOneWidget);
    expect(
      find.textContaining('Allow from this source'),
      findsOneWidget,
    );
  });

  testWidgets('auto-continues download and install on resume once permission granted', (tester) async {
    var canInstall = false;
    var downloadCalls = 0;
    var installCalls = 0;
    String? installedPath;

    AppUpdateService.debugCanInstallOverride = () async => canInstall;
    AppUpdateService.debugOpenInstallSettingsOverride = () async {};
    AppUpdateService.debugDownloadApkOverride = (info, onProgress) async {
      downloadCalls++;
      onProgress?.call(1.0);
      return '/tmp/cirrus-ems-2008.apk';
    };
    AppUpdateService.debugInstallApkOverride = (path) async {
      installCalls++;
      installedPath = path;
      return true;
    };

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: AppUpdateDialog(info: sampleInfo())),
      ),
    );

    await tester.tap(find.text('Update Now'));
    await tester.pumpAndSettle();
    expect(downloadCalls, 0);
    expect(installCalls, 0);

    // User enables permission in Settings and presses Back
    canInstall = true;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();

    expect(downloadCalls, 1);
    expect(installCalls, 1);
    expect(installedPath, '/tmp/cirrus-ems-2008.apk');
    expect(find.text('Install Now'), findsOneWidget);
  });

  testWidgets('tapping Install Now reuses downloaded APK without re-downloading', (tester) async {
    var downloadCalls = 0;
    var installCalls = 0;

    AppUpdateService.debugCanInstallOverride = () async => true;
    AppUpdateService.debugDownloadApkOverride = (info, onProgress) async {
      downloadCalls++;
      onProgress?.call(1.0);
      return '/tmp/cirrus-ems-2008.apk';
    };
    AppUpdateService.debugInstallApkOverride = (path) async {
      installCalls++;
      return true;
    };

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: AppUpdateDialog(info: sampleInfo())),
      ),
    );

    await tester.tap(find.text('Update Now'));
    await tester.pumpAndSettle();
    expect(downloadCalls, 1);
    expect(installCalls, 1);
    expect(find.text('Install Now'), findsOneWidget);

    await tester.tap(find.text('Install Now'));
    await tester.pumpAndSettle();
    expect(downloadCalls, 1);
    expect(installCalls, 2);
  });

  test('fetchChangelog parses multilingual entries from version.json', () async {
    AppUpdateService.debugOverrideClient = MockClient((req) async {
      return http.Response.bytes(
        utf8.encode(
          jsonEncode({
            'version': '1.0.0',
            'versionCode': 2009,
            'changelog': [
              {
                'date': '2026-12-22',
                'build': 'Build 2009',
                'items': {
                  'th': ['เพิ่มหน้าประวัติการอัปเดตใน Settings'],
                  'en': ['Added in-app changelog screen in Settings'],
                  'ms': ['Menambah skrin log perubahan dalam Tetapan'],
                },
              },
            ],
          }),
        ),
        200,
        headers: const {'content-type': 'application/json; charset=utf-8'},
      );
    });

    final entries = await AppUpdateService.fetchChangelog();
    expect(entries, hasLength(1));
    expect(entries.first.build, 'Build 2009');
    expect(entries.first.date, '2026-12-22');
    expect(
      entries.first.itemsFor(isThai: true, isMalay: false),
      ['เพิ่มหน้าประวัติการอัปเดตใน Settings'],
    );
    expect(
      entries.first.itemsFor(isThai: false, isMalay: true),
      ['Menambah skrin log perubahan dalam Tetapan'],
    );
    expect(
      entries.first.itemsFor(isThai: false, isMalay: false),
      ['Added in-app changelog screen in Settings'],
    );
  });

  testWidgets('ChangelogScreen renders fetched entries', (tester) async {
    AppUpdateService.debugOverrideClient = MockClient((req) async {
      return http.Response.bytes(
        utf8.encode(
          jsonEncode({
            'version': '1.0.0',
            'versionCode': 2009,
            'changelog': [
              {
                'date': '2026-12-22',
                'build': 'Build 2009',
                'items': {
                  'en': ['Added in-app changelog screen in Settings'],
                  'th': ['เพิ่มหน้าประวัติการอัปเดตใน Settings'],
                  'ms': ['Menambah skrin log perubahan dalam Tetapan'],
                },
              },
            ],
          }),
        ),
        200,
        headers: const {'content-type': 'application/json; charset=utf-8'},
      );
    });

    await tester.pumpWidget(
      const MaterialApp(home: ChangelogScreen()),
    );
    await tester.pumpAndSettle();

    expect(find.text('Build 2009'), findsOneWidget);
    expect(find.text('2026-12-22'), findsOneWidget);
    expect(
      find.text('Added in-app changelog screen in Settings'),
      findsOneWidget,
    );
  });

  test('checkForUpdate forces mandatory=true even when remote sets mandatory=false', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    AppUpdateService.dismissedVersionCode = AppUpdateService.currentBuildCode + 5;
    AppUpdateService.debugOverrideClient = MockClient((req) async {
      expect(req.headers['Cache-Control'], 'no-cache, no-store');
      expect(req.headers['Pragma'], 'no-cache');
      return http.Response(
        jsonEncode({
          'version': '1.0.2',
          'versionCode': AppUpdateService.currentBuildCode + 5,
          'mandatory': false,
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

    final info = await AppUpdateService.checkForUpdate();
    expect(info, isNotNull);
    expect(info!.mandatory, isTrue);
  });

  testWidgets('mandatory AppUpdateDialog hides Later button and blocks pop', (tester) async {
    final mandatoryInfo = AppUpdateInfo(
      version: '1.0.2',
      versionCode: AppUpdateService.currentBuildCode + 5,
      mandatory: true,
      releaseNotes: const ['Required update'],
      downloadUrl:
          'https://atten-install.vercel.app/downloads/app-arm64-v8a-release.apk',
      abi: 'arm64-v8a',
      sizeBytes: 24000000,
      sha256: 'abc',
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: AppUpdateDialog(info: mandatoryInfo)),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Update Required'), findsOneWidget);
    expect(find.text('Later'), findsNothing);
    expect(find.text('Update Now'), findsOneWidget);
    expect(
      find.textContaining('must update to the latest version'),
      findsOneWidget,
    );
    final popScope = tester.widget<PopScope>(
      find.byWidgetPredicate((w) => w is PopScope),
    );
    expect(popScope.canPop, isFalse);
  });
}
