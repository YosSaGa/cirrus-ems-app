import 'dart:convert';
import 'dart:io';

import 'package:cirrus_app/services/attendance_service.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  dotenv.loadFromString(envString: '', isOptional: true);

  group('isMissingUploadedPhotoError', () {
    test('matches server selfieStorageKey missing-file error', () {
      expect(
        AttendanceService.isMissingUploadedPhotoError(
          AttendanceApiException(
            message: 'selfieStorageKey does not reference an uploaded file.',
            statusCode: 400,
          ),
        ),
        isTrue,
      );
      expect(
        AttendanceService.isMissingUploadedPhotoError(
          AttendanceApiException(
            message: 'SELFIESTORAGEKEY DOES NOT REFERENCE AN UPLOADED FILE.',
            statusCode: 400,
          ),
        ),
        isTrue,
      );
      expect(
        AttendanceService.isMissingUploadedPhotoError(
          AttendanceApiException(message: 'Network timeout', statusCode: 500),
        ),
        isFalse,
      );
    });
  });

  group('recoverFromMissingUploadedPhoto', () {
    test('clears pending record and returns false when photo file is missing', () async {
      SharedPreferences.setMockInitialValues({
        'ems.user': jsonEncode({'id': 'u-1'}),
        'ems.pendingAttendanceRequest.u-1': jsonEncode({
          'userId': 'u-1',
          'clientRequestId': 'req-1',
          'uploadRequestId': 'up-1',
          'windowCode': 'MORNING_IN',
          'photoFilePath': null,
          'payload': {'selfieStorageKey': 'attendance/stale-key.jpg'},
          'createdAt': '2026-12-15T00:00:00Z',
          'status': 'pending',
        }),
      });

      final canReupload =
          await AttendanceService.recoverFromMissingUploadedPhoto();
      expect(canReupload, isFalse);

      final lookup = await AttendanceService.getPendingRequestForCurrentUser();
      expect(lookup.state, PendingAttendanceRequestState.absent);
    });

    test('strips stale selfieStorageKey and rotates uploadRequestId when local photo exists', () async {
      final tempDir = await Directory.systemTemp.createTemp('selfie_rec_');
      addTearDown(() => tempDir.delete(recursive: true));
      final photoFile = File('${tempDir.path}/selfie.jpg');
      await photoFile.writeAsBytes([1, 2, 3, 4]);

      SharedPreferences.setMockInitialValues({
        'ems.user': jsonEncode({'id': 'u-2'}),
        'ems.pendingAttendanceRequest.u-2': jsonEncode({
          'userId': 'u-2',
          'clientRequestId': 'req-2',
          'uploadRequestId': 'up-old',
          'windowCode': 'MORNING_IN',
          'photoFilePath': photoFile.path,
          'payload': {'selfieStorageKey': 'attendance/stale-key.jpg'},
          'createdAt': '2026-12-15T00:00:00Z',
          'status': 'pending',
        }),
      });

      final canReupload =
          await AttendanceService.recoverFromMissingUploadedPhoto();
      expect(canReupload, isTrue);

      final lookup = await AttendanceService.getPendingRequestForCurrentUser();
      expect(lookup.state, PendingAttendanceRequestState.valid);
      expect(lookup.record!['clientRequestId'], 'req-2');
      expect(lookup.record!['uploadRequestId'], isNot('up-old'));
      final payload = lookup.record!['payload'] as Map;
      expect(payload.containsKey('selfieStorageKey'), isFalse);
    });
  });
}
