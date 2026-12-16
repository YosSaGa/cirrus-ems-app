import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import 'api_client_factory.dart';

class AppUpdateInfo {
  const AppUpdateInfo({
    required this.version,
    required this.versionCode,
    required this.mandatory,
    required this.releaseNotes,
    required this.downloadUrl,
    required this.abi,
    required this.sizeBytes,
    required this.sha256,
  });

  final String version;
  final int versionCode;
  final bool mandatory;
  final List<String> releaseNotes;
  final String downloadUrl;
  final String abi;
  final int sizeBytes;
  final String sha256;
}

class AppUpdateService {
  AppUpdateService._();

  static const int currentBuildCode = 2006;
  static const String portalBaseUrl = 'https://atten-install.vercel.app';
  static const String versionJsonUrl = '$portalBaseUrl/downloads/version.json';

  static const MethodChannel _channel = MethodChannel(
    'com.cirrusgroup.ems/app_update',
  );

  @visibleForTesting
  static http.Client? debugOverrideClient;

  @visibleForTesting
  static List<String>? debugSupportedAbisOverride;

  @visibleForTesting
  static bool checkedThisSession = false;

  static Future<List<String>> getSupportedAbis() async {
    if (debugSupportedAbisOverride != null) {
      return debugSupportedAbisOverride!;
    }
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return const ['arm64-v8a'];
    }
    try {
      final raw = await _channel.invokeMethod<List<dynamic>>('getSupportedAbis');
      if (raw != null && raw.isNotEmpty) {
        return raw.map((e) => e.toString()).toList(growable: false);
      }
    } catch (_) {}
    return const ['arm64-v8a'];
  }

  static Future<AppUpdateInfo?> checkForUpdate({bool force = false}) async {
    if (!force && checkedThisSession) return null;
    if (kIsWeb) return null;
    if (!force && defaultTargetPlatform != TargetPlatform.android) {
      return null;
    }

    final client = debugOverrideClient ?? createApiClient();
    final shouldClose = debugOverrideClient == null;
    try {
      final res = await client
          .get(
            Uri.parse(versionJsonUrl),
            headers: const {'Cache-Control': 'no-cache'},
          )
          .timeout(const Duration(seconds: 10));

      if (res.statusCode < 200 || res.statusCode >= 300) {
        return null;
      }

      final dynamic decoded = jsonDecode(res.body);
      if (decoded is! Map) return null;
      final map = Map<String, dynamic>.from(decoded);

      final remoteCode = (map['versionCode'] as num?)?.toInt() ?? 0;
      checkedThisSession = true;
      if (remoteCode <= currentBuildCode) return null;

      final rawDownloads = map['downloads'];
      if (rawDownloads is! List || rawDownloads.isEmpty) return null;
      final downloads = rawDownloads
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList(growable: false);
      if (downloads.isEmpty) return null;

      final abis = await getSupportedAbis();
      Map<String, dynamic>? chosen;
      for (final abi in abis) {
        for (final entry in downloads) {
          if (entry['abi']?.toString() == abi) {
            chosen = entry;
            break;
          }
        }
        if (chosen != null) break;
      }
      chosen ??= downloads.firstWhere(
        (e) => e['abi']?.toString() == 'arm64-v8a',
        orElse: () => downloads.first,
      );

      final filePath = (chosen['file'] ?? '').toString().trim();
      if (filePath.isEmpty) return null;
      final downloadUrl = filePath.startsWith('http')
          ? filePath
          : '$portalBaseUrl/${filePath.replaceFirst(RegExp(r'^/+'), '')}';

      final notesRaw = map['releaseNotes'];
      final notes = notesRaw is List
          ? notesRaw
              .map((e) => e.toString().trim())
              .where((s) => s.isNotEmpty)
              .toList(growable: false)
          : const <String>[];

      return AppUpdateInfo(
        version: (map['version'] ?? '1.0.0').toString(),
        versionCode: remoteCode,
        mandatory: map['mandatory'] == true,
        releaseNotes: notes,
        downloadUrl: downloadUrl,
        abi: (chosen['abi'] ?? 'arm64-v8a').toString(),
        sizeBytes: (chosen['sizeBytes'] as num?)?.toInt() ?? 0,
        sha256: (chosen['sha256'] ?? '').toString(),
      );
    } catch (_) {
      return null;
    } finally {
      if (shouldClose) client.close();
    }
  }

  static Future<void> downloadAndInstall(
    AppUpdateInfo info, {
    void Function(double progress)? onProgress,
  }) async {
    final client = debugOverrideClient ?? createApiClient();
    final shouldClose = debugOverrideClient == null;
    try {
      final req = http.Request('GET', Uri.parse(info.downloadUrl));
      final streamed = await client.send(req).timeout(
            const Duration(seconds: 60),
          );
      if (streamed.statusCode < 200 || streamed.statusCode >= 300) {
        throw Exception('Download failed (HTTP ${streamed.statusCode})');
      }

      final tempBase = await getTemporaryDirectory();
      final updateDir = Directory('${tempBase.path}${Platform.pathSeparator}updates');
      if (!await updateDir.exists()) {
        await updateDir.create(recursive: true);
      }
      final apkFile = File(
        '${updateDir.path}${Platform.pathSeparator}cirrus-ems-${info.versionCode}.apk',
      );
      final sink = apkFile.openWrite();
      final total = streamed.contentLength ?? info.sizeBytes;
      var received = 0;

      try {
        await for (final chunk in streamed.stream) {
          sink.add(chunk);
          received += chunk.length;
          if (total > 0 && onProgress != null) {
            onProgress((received / total).clamp(0.0, 1.0));
          }
        }
        await sink.flush();
      } finally {
        await sink.close();
      }

      onProgress?.call(1.0);
      await _channel.invokeMethod<bool>('installApk', {'path': apkFile.path});
    } finally {
      if (shouldClose) client.close();
    }
  }
}
