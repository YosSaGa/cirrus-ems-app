import 'dart:async';
import 'dart:convert';

import 'package:camera/camera.dart' show CameraLensDirection;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import '../widgets/marine_motion_loaders.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:uuid/uuid.dart';

import '../l10n/app_strings.dart';
import '../models/captured_photo.dart';
import '../services/attendance_service.dart';
import '../services/auth_service.dart';
import '../services/technician_service.dart';
import '../theme/app_theme.dart';
import '../widgets/ambient_panel.dart';
import '../widgets/shimmer_box.dart';
import '../widgets/status_banner.dart';
import '../widgets/status_chip.dart';
import '../widgets/job_completed_dialog.dart';
import '../widgets/web_photo_picker_overlay.dart';
import 'attendance_camera_screen.dart';

const TextStyle _historyBodyStyle = TextStyle(
  fontFamily: 'IBMPlexSansThai',
  letterSpacing: 0.0,
);

/// Displays past Technician work sessions and their submitted work reports.
/// Accessible from Settings strictly for `Technician` and `Admin` roles.
class TechnicianHistoryScreen extends StatefulWidget {
  const TechnicianHistoryScreen({super.key, this.revisionReportId});

  final String? revisionReportId;

  @override
  State<TechnicianHistoryScreen> createState() =>
      _TechnicianHistoryScreenState();
}

class _TechnicianHistoryScreenState extends State<TechnicianHistoryScreen> {
  bool _loading = true;
  bool _revising = false;
  String? _error;
  bool _isAdmin = false;
  bool _onlyMine = false;
  String _statusFilter = 'all';
  List<TechnicianHistoryItem> _items = const [];
  final _searchController = TextEditingController();
  String _query = '';

  static final RegExp _uuidPattern = RegExp(
    r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
  );

  String _displayReportLabel(String? reportNumber) {
    final trimmed = reportNumber?.trim() ?? '';
    if (trimmed.isEmpty) {
      return AppStrings.t('WORK REPORT', 'รายงานการทำงาน', 'LAPORAN KERJA');
    }
    if (_uuidPattern.hasMatch(trimmed)) {
      return '#${trimmed.substring(0, 8).toUpperCase()}';
    }
    return trimmed;
  }

  @override
  void initState() {
    super.initState();
    _load();
    final reportId = widget.revisionReportId;
    if (reportId != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _revise(TechnicianHistoryItem(
            sessionId: '', technicianName: '', isMine: true, jobCode: '',
            jobTitle: '', sessionStatus: '', checkInAt: '', reportId: reportId,
          ));
        }
      });
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await TechnicianService.getHistory();
      if (!mounted) return;
      setState(() {
        _isAdmin = res.isAdmin;
        _items = res.items;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = AppStrings.friendlyError(e);
        _loading = false;
      });
    }
  }

  Future<void> _revise(TechnicianHistoryItem item) async {
    if (_revising) return;
    _revising = true;
    try {
      final report = await TechnicianService.getReportForRevision(
        item.reportId!,
      );
      if (!mounted) return;
      if (report['status'] != 'draft') {
        throw const TechnicianApiException(
          statusCode: 409,
          message: 'Report is no longer a draft. Refresh and try again.',
        );
      }
      final originalDescription = report['workDescription']?.toString() ?? '';
      final feedback = originalDescription
          .split(RegExp(r'\r?\n'))
          .where((line) => line.contains(TechnicianService.revisionFeedbackMarker))
          .join('\n');
      final controller = TextEditingController(
        text: TechnicianService.cleanRevisionDescription(originalDescription),
      );
      final initialDescription = controller.text.trim();
      final rawPhotos = report['photos'];
      final canEditPhotos = report.containsKey('photos') && (rawPhotos == null ||
          (rawPhotos is List && rawPhotos.every((p) => p is Map && p['url'] is String &&
              (p['caption'] == null || p['caption'] is String) &&
              p.keys.every((key) => key == 'url' || key == 'caption'))));
      final existingPhotos = rawPhotos is List && canEditPhotos
          ? rawPhotos.map((p) => Map<String, dynamic>.from(p as Map)).toList()
          : <Map<String, dynamic>>[];
      final originalPhotos = jsonEncode(existingPhotos);
      final newPhotos = <CapturedPhoto>[];
      final uploaded = <CapturedPhoto, String>{};
      String? validationError;
      final token = await AuthService.getToken();
      final sessionId = (report['workSessionId'] ?? report['work_session_id'] ?? item.sessionId).toString();
      TechnicianWorkSession? reportSession;
      if (sessionId.isNotEmpty && existingPhotos.any((photo) => TechnicianService.attendancePhotoStorageKey(photo['url'] as String) != null)) {
        try {
          reportSession = await TechnicianService.getSessionForReport(sessionId);
        } catch (_) {}
      }
      if (!mounted) { controller.dispose(); return; }
      var sending = false;
      var deletedDuringEdit = false;
      var pickingPhoto = false;

      const maxWorkPhotos = 50;
      int workPhotoCount() => existingPhotos.where(
        (photo) => TechnicianService.attendancePhotoStorageKey(photo['url'] as String) == null,
      ).length + newPhotos.length;

      String? attendancePhotoLabel(Map<String, dynamic> photo) {
        final key = TechnicianService.attendancePhotoStorageKey(photo['url'] as String);
        if (key == null) return null;
        if (key == TechnicianService.attendancePhotoStorageKey(reportSession?.checkInSelfieStorageKey)) {
          return AppStrings.t('Check-in', 'เช็กอิน', 'Daftar masuk');
        }
        if (key == TechnicianService.attendancePhotoStorageKey(reportSession?.checkOutSelfieStorageKey)) {
          return AppStrings.t('Check-out', 'เช็กเอาต์', 'Daftar keluar');
        }
        return AppStrings.t('Attendance', 'ลงเวลา', 'Kehadiran');
      }

      bool hasUnsavedChanges() {
        final currentDesc = TechnicianService.cleanRevisionDescription(
          controller.text,
        );
        final photosChanged =
            newPhotos.isNotEmpty || jsonEncode(existingPhotos) != originalPhotos;
        return currentDesc != initialDescription || photosChanged;
      }

      Future<void> handleExit(BuildContext routeCtx) async {
        if (sending) return;
        if (!hasUnsavedChanges()) {
          Navigator.pop(routeCtx, false);
          return;
        }
        final discard = await showDialog<bool>(
          context: routeCtx,
          builder: (ctx) => AlertDialog(
            key: const Key('revision-discard-dialog'),
            backgroundColor: AppColors.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.surface),
            ),
            title: Text(
              AppStrings.t(
                'Discard unsaved edits?',
                'ยกเลิกการแก้ไขที่ยังไม่ส่ง?',
                'Buang perubahan belum dihantar?',
              ),
              style: TextStyle(
                fontWeight: FontWeight.w800,
                color: AppColors.neutral,
              ),
            ),
            content: Text(
              AppStrings.t(
                'Your edited work details or photos will be lost.',
                'รายละเอียดงานหรือรูปภาพที่แก้ไขไว้จะไม่ถูกบันทึก',
                'Butiran kerja atau foto yang diubah akan hilang.',
              ),
              style: TextStyle(color: AppColors.textSecondary),
            ),
            actions: [
              TextButton(
                key: const Key('revision-discard-keep-button'),
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(
                  AppStrings.t('Keep editing', 'แก้ไขต่อ', 'Terus edit'),
                ),
              ),
              FilledButton(
                key: const Key('revision-discard-confirm-button'),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.error,
                  foregroundColor: Colors.white,
                ),
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(
                  AppStrings.t('Discard', 'ยกเลิกการแก้ไข', 'Buang'),
                ),
              ),
            ],
          ),
        );
        if (discard == true && routeCtx.mounted) {
          Navigator.pop(routeCtx, false);
        }
      }

      try {
        final route = MaterialPageRoute<bool>(
          fullscreenDialog: true,
          builder: (dialogContext) => StatefulBuilder(
            builder: (context, setDialogState) => PopScope(
              canPop: false,
              onPopInvokedWithResult: (didPop, _) {
                if (!didPop && !sending) {
                  handleExit(dialogContext);
                }
              },
              child: Scaffold(
              backgroundColor: AppColors.primary,
              appBar: AppBar(
              backgroundColor: AppColors.primary,
              automaticallyImplyLeading: false,
              leading: sending
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () => handleExit(dialogContext),
                    ),
              title: Text(
                AppStrings.t(
                  'Edit returned report',
                  'แก้ไขรายงานที่ส่งกลับ',
                  'Edit laporan dikembalikan',
                ),
              )),
              body: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (feedback.isNotEmpty) ...[
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: AppColors.warning.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(AppRadius.input),
                          border: Border.all(color: AppColors.warning.withValues(alpha: 0.5)),
                        ),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(AppStrings.t('Revision feedback', 'เหตุผลที่ขอแก้ไข', 'Maklum balas pembetulan'), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.neutral)),
                          const SizedBox(height: 8),
                          Text(feedback, key: const Key('revision-feedback'), style: TextStyle(color: AppColors.neutral, height: 1.4)),
                        ]),
                      ),
                      const SizedBox(height: 20),
                    ],
                    Text(AppStrings.t('Work details', 'รายละเอียดงาน', 'Butiran kerja'), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.neutral)),
                    const SizedBox(height: 10),
                    TextField(
                      controller: controller,
                      minLines: 8,
                      maxLines: 16,
                      enabled: !sending,
                      onChanged: (_) { if (validationError != null) setDialogState(() => validationError = null); },
                    ),
                    const SizedBox(height: 16),
                    if (!canEditPhotos)
                      Text(AppStrings.t('Existing photos cannot be edited here and will be kept.', 'ไม่สามารถแก้รูปเดิมในแอปได้ รูปเดิมจะยังอยู่', 'Foto sedia ada akan dikekalkan.'))
                    else ...[
                      Text(AppStrings.t('Photos (${workPhotoCount()}/$maxWorkPhotos)', 'รูปภาพการทำงาน (${workPhotoCount()}/$maxWorkPhotos)', 'Foto kerja (${workPhotoCount()}/$maxWorkPhotos)')),
                      Wrap(spacing: 8, runSpacing: 8, children: [
                        for (final photo in existingPhotos) ...[
                          () {
                            final photoLabel = attendancePhotoLabel(photo);
                            final isAttendancePhoto = photoLabel != null;
                            return Stack(children: [
                              SizedBox(width: 104, height: 104, child: Image.network(
                                TechnicianService.reportPhotoUrl(photo['url'] as String), fit: BoxFit.cover,
                                headers: TechnicianService.reportPhotoUrl(photo['url'] as String).startsWith('${AuthService.baseUrl}/storage/files/') && token != null ? {'Authorization': 'Bearer $token'} : null,
                                errorBuilder: (_, _, _) => const Icon(Icons.broken_image_outlined),
                              )),
                              if (isAttendancePhoto)
                                Positioned(left: 0, right: 0, bottom: 0, child: Container(
                                  color: Colors.black87,
                                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                                  child: Text(photoLabel, textAlign: TextAlign.center,
                                    maxLines: 1, overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(color: Colors.white, fontSize: 11)),
                                )),
                              if (isAttendancePhoto)
                                Positioned(
                                  right: 4,
                                  top: 4,
                                  child: Container(
                                    key: const Key('locked-attendance-photo-badge'),
                                    padding: const EdgeInsets.all(4),
                                    decoration: const BoxDecoration(
                                      color: Colors.black54,
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(
                                      Icons.lock_rounded,
                                      size: 13,
                                      color: Colors.white,
                                    ),
                                  ),
                                )
                              else if (!sending) Positioned(right: 0, top: 0, child: IconButton.filledTonal(
                                tooltip: AppStrings.t('Remove photo', 'ลบรูป', 'Buang foto'),
                                onPressed: () async {
                                  final remove = await showDialog<bool>(
                                    context: dialogContext,
                                    builder: (context) => AlertDialog(
                                      title: Text(AppStrings.t('Remove photo?', 'ลบรูปนี้หรือไม่?', 'Buang foto?')),
                                      content: Text(AppStrings.t('This photo will be removed from the report when you send it.', 'รูปนี้จะถูกลบออกจากรายงานเมื่อกดส่ง', 'Foto ini akan dibuang daripada laporan apabila dihantar.')),
                                      actions: [
                                        TextButton(onPressed: () => Navigator.pop(context, false), child: Text(AppStrings.t('Keep photo', 'เก็บรูปไว้', 'Simpan foto'))),
                                        TextButton(onPressed: () => Navigator.pop(context, true), child: Text(AppStrings.t('Remove', 'ลบรูป', 'Buang'))),
                                      ],
                                    ),
                                  );
                                  if (remove == true && dialogContext.mounted) setDialogState(() { existingPhotos.remove(photo); validationError = null; });
                                },
                                icon: const Icon(Icons.close, size: 16),
                              )),
                            ]);
                          }(),
                        ],
                        for (var i = 0; i < newPhotos.length; i++)
                          Stack(children: [
                            SizedBox(width: 104, height: 104, child: Image.memory(newPhotos[i].bytes, fit: BoxFit.cover, cacheWidth: 240)),
                            if (!sending) Positioned(right: 0, top: 0, child: IconButton.filledTonal(
                              tooltip: AppStrings.t('Remove photo', 'ลบรูป', 'Buang foto'),
                              onPressed: () => setDialogState(() { newPhotos.removeAt(i); validationError = null; }),
                              icon: const Icon(Icons.close, size: 16),
                            )),
                          ]),
                      ]),
                      if (workPhotoCount() < maxWorkPhotos && !sending)
                        Wrap(children: [
                          TextButton.icon(onPressed: () async {
                            if (pickingPhoto || sending) return;
                            pickingPhoto = true;
                            try {
                              final photo = await Navigator.of(dialogContext).push<CapturedPhoto>(
                                MaterialPageRoute(
                                  builder: (_) => const AttendanceCameraScreen(
                                    initialLensDirection: CameraLensDirection.back,
                                    allowGallery: true,
                                  ),
                                ),
                              );
                              if (dialogContext.mounted && photo != null && workPhotoCount() < maxWorkPhotos) {
                                setDialogState(() { newPhotos.add(photo); validationError = null; });
                              }
                            } finally {
                              pickingPhoto = false;
                            }
                          }, icon: const Icon(Icons.camera_alt_outlined), label: Text(AppStrings.t('Camera', 'ถ่ายรูป', 'Kamera'))),
                          WebPhotoPickerOverlay(
                            enabled: !sending && !pickingPhoto && workPhotoCount() < maxWorkPhotos,
                            multiple: false,
                            maxCount: maxWorkPhotos - workPhotoCount(),
                            onPhotosPicked: (picked) {
                              if (!dialogContext.mounted || picked.isEmpty || workPhotoCount() >= maxWorkPhotos) return;
                              setDialogState(() { newPhotos.add(picked.first); validationError = null; });
                            },
                            onError: (e) {
                              if (dialogContext.mounted) ScaffoldMessenger.of(dialogContext).showSnackBar(SnackBar(content: Text(AppStrings.friendlyError(e))));
                            },
                            child: TextButton.icon(onPressed: () async {
                              if (pickingPhoto || sending) return;
                              pickingPhoto = true;
                              var loadingOpen = true;
                              void closeLoading() {
                                if (loadingOpen && dialogContext.mounted) {
                                  loadingOpen = false;
                                  final nav = Navigator.of(dialogContext, rootNavigator: true);
                                  if (nav.canPop()) nav.pop();
                                } else {
                                  loadingOpen = false;
                                }
                              }
                              unawaited(
                                showDialog<void>(
                                  context: dialogContext,
                                  barrierDismissible: false,
                                  useRootNavigator: true,
                                  builder: (_) => PopScope(
                                    canPop: false,
                                    child: AlertDialog(
                                      key: const Key('revision-photo-loading-dialog'),
                                      backgroundColor: AppColors.surface,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(AppRadius.surface),
                                      ),
                                      contentPadding: const EdgeInsets.fromLTRB(22, 24, 22, 22),
                                      content: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          SizedBox(
                                            width: 36,
                                            height: 36,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 3,
                                              color: AppColors.secondary,
                                            ),
                                          ),
                                          const SizedBox(height: 14),
                                          Text(
                                            AppStrings.t(
                                              'Loading photo...',
                                              'กำลังโหลดรูป...',
                                              'Memuatkan foto...',
                                            ),
                                            style: TextStyle(
                                              fontSize: 15,
                                              fontWeight: FontWeight.w800,
                                              color: AppColors.neutral,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              );
                              try {
                                final file = kIsWeb
                                    ? await ImagePicker().pickImage(source: ImageSource.gallery)
                                    : await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 85, maxWidth: 1600);
                                if (file == null || !dialogContext.mounted) return;
                                final bytes = await file.readAsBytes();
                                if (!dialogContext.mounted || bytes.isEmpty || workPhotoCount() >= maxWorkPhotos) return;
                                final rawMime = file.mimeType?.trim().toLowerCase() ?? '';
                                final name = file.name.toLowerCase();
                                final mimeType = rawMime.startsWith('image/')
                                    ? rawMime
                                    : name.endsWith('.png')
                                        ? 'image/png'
                                        : name.endsWith('.webp')
                                            ? 'image/webp'
                                            : 'image/jpeg';
                                setDialogState(() { newPhotos.add(CapturedPhoto(bytes: bytes, fileName: file.name.trim().isNotEmpty ? file.name.trim() : 'gallery_${DateTime.now().millisecondsSinceEpoch}.jpg', mimeType: mimeType)); validationError = null; });
                                if (dialogContext.mounted) {
                                  await WidgetsBinding.instance.endOfFrame.timeout(
                                    const Duration(milliseconds: 120),
                                    onTimeout: () {},
                                  );
                                }
                              } catch (e) {
                                if (dialogContext.mounted) ScaffoldMessenger.of(dialogContext).showSnackBar(SnackBar(content: Text(AppStrings.friendlyError(e))));
                              } finally {
                                closeLoading();
                                pickingPhoto = false;
                              }
                            }, icon: const Icon(Icons.photo_library_outlined), label: Text(AppStrings.t('Choose photo', 'เลือกรูป', 'Pilih foto'))),
                          ),
                        ]),
                    ],
                  ],
                ),
              ),
              bottomNavigationBar: SafeArea(child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                if (validationError != null) ...[
                  Text(validationError!, key: const Key('revision-validation-error'), style: TextStyle(color: Theme.of(context).colorScheme.error, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 8),
                ],
                Row(children: [
                Expanded(child: OutlinedButton(
                  onPressed: sending
                      ? null
                      : () => handleExit(dialogContext),
                  child: Text(AppStrings.t('Cancel', 'ยกเลิก', 'Batal')),
                )),
                const SizedBox(width: 12),
                Expanded(flex: 2, child: FilledButton(
                  onPressed: sending
                      ? null
                      : () async {
                          final description = TechnicianService.cleanRevisionDescription(controller.text);
                          final photosChanged = newPhotos.isNotEmpty || jsonEncode(existingPhotos) != originalPhotos;
                          if (description.isEmpty || (description == initialDescription && !photosChanged)) {
                            setDialogState(() => validationError = description.isEmpty
                              ? AppStrings.t('Please enter work details.', 'กรุณากรอกรายละเอียดงาน', 'Sila isi butiran kerja.')
                              : AppStrings.t('Edit the work details or photos before sending.', 'กรุณาแก้ไขรายละเอียดงานหรือรูปภาพก่อนส่ง', 'Sila ubah butiran atau foto sebelum menghantar.'));
                            return;
                          }
                          setDialogState(() => sending = true);
                          try {
                            final photoPayload = <Map<String, dynamic>>[...existingPhotos];
                            if (photosChanged) {
                              for (final photo in newPhotos) {
                                final key = uploaded[photo] ?? await AttendanceService.uploadAttendancePhoto(photo, const Uuid().v4(), technicianReport: true);
                                uploaded[photo] = key;
                                photoPayload.add({'url': '${AuthService.baseUrl}/storage/files/${key.split('/').map(Uri.encodeComponent).join('/')}'});
                              }
                            }
                            await TechnicianService.submitReportRevision(
                              reportId: item.reportId!,
                              originalUpdatedAt:
                                  (report['updatedAt'] ?? report['updated_at'])
                                      ?.toString() ??
                                  '',
                              description: description,
                              photos: photosChanged ? photoPayload : null,
                            );
                            if (dialogContext.mounted) {
                              Navigator.pop(dialogContext, true);
                            }
                          } catch (e) {
                            if (dialogContext.mounted) {
                              if (e is TechnicianApiException &&
                                  e.statusCode == 404) {
                                deletedDuringEdit = true;
                                Navigator.pop(dialogContext, false);
                                return;
                              }
                              setDialogState(() => sending = false);
                              ScaffoldMessenger.of(dialogContext).showSnackBar(
                                SnackBar(
                                  content: Text(AppStrings.friendlyError(e)),
                                ),
                              );
                            }
                          }
                        },
                  child: Row(mainAxisAlignment: MainAxisAlignment.center, mainAxisSize: MainAxisSize.min, children: [
                    if (sending) ...[
                      MarineWaveBarsLoader(color: Theme.of(dialogContext).colorScheme.onSurface),
                      const SizedBox(width: 8),
                    ],
                    Flexible(child: Text(sending ? AppStrings.t('Sending...', 'กำลังส่ง...', 'Menghantar...') : AppStrings.t('Send again', 'ส่งรายงานอีกครั้ง', 'Hantar semula'))),
                  ]),
                )),
              ]),
              ]))),
            )),
          ),
        );
        final submitted = await Navigator.of(context, rootNavigator: true).push(route);
        await route.completed;
        if (deletedDuringEdit && mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                AppStrings.t(
                  'This report was deleted and is no longer available.',
                  'รายงานนี้ถูกลบออกจากระบบแล้ว',
                  'Laporan ini telah dipadam dan tidak lagi tersedia.',
                ),
              ),
            ),
          );
          if (widget.revisionReportId != null) {
            Navigator.of(context).pop(false);
          } else {
            await _load();
          }
          return;
        }
        if (submitted == true && mounted) {
          await showDialog<void>(
            context: context,
            builder: (_) => const JobCompletedDialog(jobCode: '', isRevision: true),
          );
          if (mounted && widget.revisionReportId != null) {
            Navigator.of(context).pop(true);
          } else if (mounted) {
            await _load();
          }
        }
      } finally {
        controller.dispose();
      }
    } catch (e) {
      if (mounted) {
        final isDeleted = e is TechnicianApiException && e.statusCode == 404;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isDeleted
                  ? AppStrings.t(
                      'This report was deleted and is no longer available.',
                      'รายงานนี้ถูกลบออกจากระบบแล้ว',
                      'Laporan ini telah dipadam dan tidak lagi tersedia.',
                    )
                  : AppStrings.friendlyError(e),
            ),
          ),
        );
        if (isDeleted) {
          if (widget.revisionReportId != null) {
            Navigator.of(context).pop(false);
          } else {
            await _load();
          }
        }
      }
    } finally {
      _revising = false;
    }
  }

  List<TechnicianHistoryItem> get _filtered {
    final q = _query.trim().toLowerCase();
    return _items
        .where((item) {
          if (_isAdmin && _onlyMine && !item.isMine) return false;
          if (_statusFilter == 'completed' &&
              item.jobStatusAtCheckout != 'completed') {
            return false;
          }
          if (_statusFilter == 'in_progress' &&
              item.jobStatusAtCheckout == 'completed') {
            return false;
          }
          if (q.isEmpty) return true;
          return item.jobCode.toLowerCase().contains(q) ||
              item.jobTitle.toLowerCase().contains(q) ||
              item.technicianName.toLowerCase().contains(q) ||
              (item.workDescription?.toLowerCase().contains(q) ?? false) ||
              (item.reportNumber?.toLowerCase().contains(q) ?? false);
        })
        .toList(growable: false);
  }

  String _fmtDateTime(String? iso) {
    if (iso == null || iso.isEmpty) return '-';
    final dt = DateTime.tryParse(iso)?.toUtc().add(const Duration(hours: 7));
    if (dt == null) return '-';
    final d =
        '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year}';
    final t =
        '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
    return '$d · $t';
  }

  String _fmtTime(String? iso) {
    if (iso == null || iso.isEmpty) return '--:--';
    final dt = DateTime.tryParse(iso)?.toUtc().add(const Duration(hours: 7));
    if (dt == null) return '--:--';
    return '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
  }

  Future<void> _openDetail(TechnicianHistoryItem item) async {
    HapticFeedback.selectionClick();
    final shouldEditDraft = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => TechnicianReportDetailScreen(
          item: item,
          isAdmin: _isAdmin,
          reportLabel: _displayReportLabel(item.reportNumber),
        ),
      ),
    );
    if (shouldEditDraft == true && mounted && item.hasReport) {
      await _revise(item);
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = _filtered;

    return Scaffold(
      backgroundColor: AppColors.primary,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.neutral,
        elevation: 0,
        title: Text(
          AppStrings.t(
            'Job & Report History',
            'ประวัติงานและรายงานช่าง',
            'Sejarah Kerja & Laporan',
          ),
          style: TextStyle(
            color: AppColors.neutral,
            fontWeight: FontWeight.w800,
          ),
        ),
        actions: [
          IconButton(
            tooltip: AppStrings.t('Refresh', 'รีเฟรช', 'Muat semula'),
            onPressed: _loading ? null : _load,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: SafeArea(
        child: RefreshIndicator(
          color: AppColors.secondary,
          onRefresh: _load,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_items.isNotEmpty) ...[
                      AmbientPanel(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: _summaryMetric(
                                value: '${_items.length}',
                                label: AppStrings.t(
                                  'Total Jobs',
                                  'งานทั้งหมด',
                                  'Jumlah Kerja',
                                ),
                              ),
                            ),
                            Container(
                              width: 1,
                              height: 28,
                              color: Colors.white.withValues(alpha: 0.16),
                            ),
                            Expanded(
                              child: _summaryMetric(
                                value:
                                    '${_items.where((e) => e.jobStatusAtCheckout == 'completed').length}',
                                label: AppStrings.t(
                                  'Completed',
                                  'เสร็จสิ้น',
                                  'Selesai',
                                ),
                              ),
                            ),
                            Container(
                              width: 1,
                              height: 28,
                              color: Colors.white.withValues(alpha: 0.16),
                            ),
                            Expanded(
                              child: _summaryMetric(
                                value:
                                    '${_items.where((e) => e.hasReport).length}',
                                label: AppStrings.t(
                                  'Reports',
                                  'ส่งรายงานแล้ว',
                                  'Laporan',
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    TextField(
                      controller: _searchController,
                      onChanged: (v) => setState(() => _query = v),
                      style: _historyBodyStyle.copyWith(
                        fontSize: 13.5,
                        color: AppColors.neutral,
                      ),
                      decoration: InputDecoration(
                        hintText: AppStrings.t(
                          'Search job code, report, or technician...',
                          'ค้นหารหัสงาน รายงาน หรือชื่อช่าง...',
                          'Cari kod kerja, laporan, atau juruteknik...',
                        ),
                        hintStyle: _historyBodyStyle.copyWith(
                          fontSize: 13,
                          color: AppColors.textSecondary.withValues(alpha: 0.8),
                        ),
                        prefixIcon: Icon(
                          Icons.search_rounded,
                          color: AppColors.textSecondary,
                          size: 20,
                        ),
                        suffixIcon: _query.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.close, size: 18),
                                onPressed: () {
                                  _searchController.clear();
                                  setState(() => _query = '');
                                },
                              )
                            : null,
                        filled: true,
                        fillColor: AppColors.surface,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(AppRadius.input),
                          borderSide: BorderSide(color: AppColors.cardBorder),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(AppRadius.input),
                          borderSide: BorderSide(color: AppColors.cardBorder),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(AppRadius.input),
                          borderSide: BorderSide(
                            color: AppColors.secondary,
                            width: 1.5,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        _styledFilterChip(
                          label: AppStrings.t('All', 'ทั้งหมด', 'Semua'),
                          selected: _statusFilter == 'all',
                          onSelected: (_) =>
                              setState(() => _statusFilter = 'all'),
                        ),
                        _styledFilterChip(
                          label: AppStrings.t(
                            'Completed',
                            'เสร็จสิ้น',
                            'Selesai',
                          ),
                          selected: _statusFilter == 'completed',
                          onSelected: (_) => setState(
                            () => _statusFilter = _statusFilter == 'completed'
                                ? 'all'
                                : 'completed',
                          ),
                        ),
                        _styledFilterChip(
                          label: AppStrings.t(
                            'In Progress',
                            'กำลังทำต่อ',
                            'Berjalan',
                          ),
                          selected: _statusFilter == 'in_progress',
                          onSelected: (_) => setState(
                            () => _statusFilter = _statusFilter == 'in_progress'
                                ? 'all'
                                : 'in_progress',
                          ),
                        ),
                      ],
                    ),
                    if (_isAdmin) ...[
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          _styledFilterChip(
                            label: AppStrings.t(
                              'All Technicians',
                              'ช่างทุกคน',
                              'Semua Juruteknik',
                            ),
                            selected: !_onlyMine,
                            onSelected: (_) =>
                                setState(() => _onlyMine = false),
                          ),
                          _styledFilterChip(
                            label: AppStrings.t(
                              'My Jobs Only',
                              'เฉพาะงานของฉัน',
                              'Kerja Saya',
                            ),
                            selected: _onlyMine,
                            onSelected: (_) =>
                                setState(() => _onlyMine = !_onlyMine),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              Expanded(
                child: _loading
                    ? ListView(
                        padding: const EdgeInsets.all(16),
                        children: const [
                          ShimmerCardSkeleton(height: 120),
                          SizedBox(height: 12),
                          ShimmerCardSkeleton(height: 120),
                        ],
                      )
                    : _error != null
                    ? ListView(
                        padding: const EdgeInsets.all(16),
                        children: [
                          StatusBanner(
                            variant: StatusVariant.error,
                            message: _error!,
                          ),
                          const SizedBox(height: 12),
                          Center(
                            child: OutlinedButton.icon(
                              onPressed: _load,
                              icon: const Icon(Icons.refresh_rounded, size: 18),
                              label: Text(
                                AppStrings.t('Retry', 'ลองใหม่', 'Cuba lagi'),
                              ),
                            ),
                          ),
                        ],
                      )
                    : items.isEmpty
                    ? ListView(
                        padding: const EdgeInsets.all(32),
                        children: [
                          Icon(
                            Icons.history_toggle_off_rounded,
                            size: 48,
                            color: AppColors.textSecondary.withValues(
                              alpha: 0.5,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            _items.isNotEmpty
                                ? AppStrings.t(
                                    'No matching reports.',
                                    'ไม่พบรายงานที่ตรงกับตัวกรอง',
                                    'Tiada laporan yang sepadan.',
                                  )
                                : AppStrings.t(
                                    'No job reports recorded yet.',
                                    'ยังไม่มีประวัติงานและรายงานช่างในระบบ',
                                    'Tiada sejarah kerja dan laporan lagi.',
                                  ),
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 14,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          if (_items.isNotEmpty) ...[
                            const SizedBox(height: 14),
                            Center(
                              child: OutlinedButton.icon(
                                key: const Key('history-reset-filters-button'),
                                onPressed: () => setState(() {
                                  _searchController.clear();
                                  _query = '';
                                  _onlyMine = false;
                                  _statusFilter = 'all';
                                }),
                                icon: const Icon(Icons.filter_alt_off_rounded),
                                label: Text(
                                  AppStrings.t(
                                    'Reset filters',
                                    'ล้างตัวกรอง',
                                    'Tetapkan semula penapis',
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ],
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                        itemCount: items.length,
                        itemBuilder: (_, i) => _historyCard(items[i]),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _summaryMetric({required String value, required String label}) =>
      Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.w800,
              height: 1.05,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: _historyBodyStyle.copyWith(
              color: Colors.white70,
              fontSize: 11.5,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      );

  Widget _styledFilterChip({
    required String label,
    required bool selected,
    required ValueChanged<bool> onSelected,
  }) => ChoiceChip(
    label: Text(label),
    selected: selected,
    onSelected: onSelected,
    selectedColor: AppColors.neutral,
    backgroundColor: AppColors.surface,
    checkmarkColor: AppColors.secondary,
    showCheckmark: selected,
    side: BorderSide(
      color: selected ? AppColors.neutral : AppColors.cardBorder,
    ),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadius.pill),
    ),
    labelStyle: _historyBodyStyle.copyWith(
      fontSize: 12.5,
      fontWeight: FontWeight.w600,
      color: selected ? AppColors.onNeutral : AppColors.neutral,
    ),
  );

  Widget _historyCard(TechnicianHistoryItem item) {
    final isCompleted = item.jobStatusAtCheckout == 'completed';
    final accentColor = isCompleted ? AppColors.secondary : AppColors.warning;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.surface),
        border: Border.all(color: AppColors.cardBorder),
        boxShadow: [
          BoxShadow(
            color: AppColors.neutral.withValues(alpha: 0.04),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: Key('history-card-${item.sessionId}'),
          borderRadius: BorderRadius.circular(AppRadius.surface),
          onTap: item.hasReport ? () => _openDetail(item) : null,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    width: 3.5,
                    decoration: BoxDecoration(
                      color: accentColor,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                Row(
                  children: [
                    Expanded(
                      child: Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          InkWell(
                            borderRadius: BorderRadius.circular(8),
                            onTap: () {
                              HapticFeedback.selectionClick();
                              Clipboard.setData(
                                ClipboardData(text: item.jobCode),
                              );
                              ScaffoldMessenger.of(context)
                                ..clearSnackBars()
                                ..showSnackBar(
                                  SnackBar(
                                    behavior: SnackBarBehavior.floating,
                                    duration: const Duration(seconds: 2),
                                    content: Text(
                                      AppStrings.t(
                                        'Copied ${item.jobCode}',
                                        'คัดลอก ${item.jobCode} แล้ว',
                                        'Disalin ${item.jobCode}',
                                      ),
                                    ),
                                  ),
                                );
                            },
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Flexible(
                                  child: Text(
                                    item.jobCode,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.neutral,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 4),
                                Icon(
                                  Icons.copy_rounded,
                                  size: 13,
                                  color: AppColors.textSecondary,
                                ),
                              ],
                            ),
                          ),
                          StatusChip(
                            label: isCompleted
                                ? AppStrings.t(
                                    'COMPLETED',
                                    'เสร็จสิ้น',
                                    'SELESAI',
                                  )
                                : AppStrings.t(
                                    'IN PROGRESS',
                                    'กำลังทำต่อ',
                                    'BERJALAN',
                                  ),
                            variant: isCompleted
                                ? ChipVariant.success
                                : ChipVariant.active,
                          ),
                        ],
                      ),
                    ),
                    if (item.durationMinutes != null)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.primary,
                          borderRadius: BorderRadius.circular(AppRadius.pill),
                          border: Border.all(color: AppColors.cardBorder),
                        ),
                        child: Text(
                          '${item.durationMinutes!.round()} min',
                          style: _historyBodyStyle.copyWith(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.neutral,
                          ),
                        ),
                      ),
                  ],
                ),
                if (item.jobTitle.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    item.jobTitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: _historyBodyStyle.copyWith(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      height: 1.35,
                      color: AppColors.neutral.withValues(alpha: 0.92),
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    _metaChip(
                      Icons.schedule_rounded,
                      '${_fmtDateTime(item.checkInAt)} → ${_fmtTime(item.checkOutAt)}',
                    ),
                    if (_isAdmin)
                      _metaChip(Icons.person_outline, item.technicianName),
                    if (item.hasGps)
                      _metaChip(Icons.location_on_outlined, 'GPS ✓'),
                    if (item.photoCount > 0)
                      _metaChip(
                        Icons.photo_camera_outlined,
                        AppStrings.t(
                          '${item.photoCount} ${item.photoCount == 1 ? 'photo' : 'photos'}',
                          '${item.photoCount} รูป',
                          '${item.photoCount} foto',
                        ),
                      ),
                  ],
                ),
                Divider(height: 20, color: AppColors.cardBorder),
                if (item.hasReport) ...[
                  if (item.reportStatus == 'draft')
                    Text(
                      AppStrings.t('Draft report', 'รายงานฉบับร่าง', 'Laporan draf'),
                      style: TextStyle(color: AppColors.warning, fontWeight: FontWeight.w700),
                    ),
                  Row(
                    children: [
                      Icon(
                        Icons.description_outlined,
                        size: 15,
                        color: AppColors.secondary,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text.rich(
                          TextSpan(
                            children: [
                              TextSpan(
                                text: _displayReportLabel(item.reportNumber),
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.neutral,
                                ),
                              ),
                              if (item.workType != null &&
                                  item.workType!.isNotEmpty)
                                TextSpan(
                                  text: ' · ${item.workType!.toUpperCase()}',
                                  style: _historyBodyStyle.copyWith(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                            ],
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            AppStrings.t(
                              'Details',
                              'ดูรายละเอียด',
                              'Butiran',
                            ),
                            style: _historyBodyStyle.copyWith(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: AppColors.secondary,
                            ),
                          ),
                          const SizedBox(width: 2),
                          Icon(
                            Icons.chevron_right_rounded,
                            size: 18,
                            color: AppColors.secondary,
                          ),
                        ],
                      ),
                    ],
                  ),
                ] else
                  Text(
                    AppStrings.t(
                      'Report pending submission',
                      'ยังไม่ได้ส่งรายงานสำหรับรอบนี้',
                      'Laporan belum dihantar',
                    ),
                    style: _historyBodyStyle.copyWith(
                      fontSize: 12.5,
                      fontStyle: FontStyle.italic,
                      color: AppColors.warning,
                    ),
                  ),
              ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _metaChip(IconData icon, String text) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: AppColors.primary.withValues(alpha: 0.75),
      borderRadius: BorderRadius.circular(AppRadius.pill),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 12.5, color: AppColors.textSecondary),
        const SizedBox(width: 4),
        Text(
          text,
          style: _historyBodyStyle.copyWith(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: AppColors.textSecondary,
          ),
        ),
      ],
    ),
  );
}

/// Full-page viewer for a submitted Technician work report, showing full text,
/// metadata (in Bangkok UTC+7 time), and a zoomable gallery of submitted photos.
class TechnicianReportDetailScreen extends StatefulWidget {
  const TechnicianReportDetailScreen({
    super.key,
    required this.item,
    required this.isAdmin,
    required this.reportLabel,
  });

  final TechnicianHistoryItem item;
  final bool isAdmin;
  final String reportLabel;

  @override
  State<TechnicianReportDetailScreen> createState() =>
      _TechnicianReportDetailScreenState();
}

class _TechnicianReportDetailScreenState
    extends State<TechnicianReportDetailScreen> {
  String? _token;
  List<({String url, String? caption})> _photos = const [];
  String? _description;
  String? _findings;
  String? _recommendations;
  bool _loadingDetail = false;

  @override
  void initState() {
    super.initState();
    _description = widget.item.workDescription;
    _findings = widget.item.findings;
    _recommendations = widget.item.recommendations;
    _photos = widget.item.photoUrls
        .map((u) => (url: u, caption: null as String?))
        .toList(growable: false);
    _loadExtras();
  }

  Future<void> _loadExtras() async {
    final token = await AuthService.getToken();
    if (!mounted) return;
    setState(() => _token = token);

    final reportId = widget.item.reportId;
    if (reportId == null || reportId.isEmpty) return;

    setState(() => _loadingDetail = true);
    try {
      final report = await TechnicianService.getReportForRevision(reportId);
      if (!mounted) return;
      final parsedPhotos = <({String url, String? caption})>[];
      final rawPhotos = report['photos'];
      if (rawPhotos is List) {
        for (final p in rawPhotos) {
          if (p is Map) {
            final u = p['url']?.toString().trim() ?? '';
            if (u.isEmpty) continue;
            final c = p['caption']?.toString().trim();
            parsedPhotos.add((
              url: u,
              caption: (c != null && c.isNotEmpty) ? c : null,
            ));
          } else if (p != null) {
            final u = p.toString().trim();
            if (u.isNotEmpty) {
              parsedPhotos.add((url: u, caption: null));
            }
          }
        }
      }
      setState(() {
        if (parsedPhotos.isNotEmpty) _photos = parsedPhotos;
        final desc = report['workDescription']?.toString().trim();
        if (desc != null && desc.isNotEmpty) _description = desc;
        final f = report['findings']?.toString().trim();
        if (f != null && f.isNotEmpty) _findings = f;
        final r = report['recommendations']?.toString().trim();
        if (r != null && r.isNotEmpty) _recommendations = r;
      });
    } catch (_) {
      // Keep cached summary data when detail fetch fails or is unavailable.
    } finally {
      if (mounted) setState(() => _loadingDetail = false);
    }
  }

  String _fmtDateTime(String? iso) {
    if (iso == null || iso.isEmpty) return '-';
    final dt = DateTime.tryParse(iso)?.toUtc().add(const Duration(hours: 7));
    if (dt == null) return '-';
    final d =
        '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year}';
    final t =
        '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
    return '$d · $t';
  }

  String _fmtTime(String? iso) {
    if (iso == null || iso.isEmpty) return '--:--';
    final dt = DateTime.tryParse(iso)?.toUtc().add(const Duration(hours: 7));
    if (dt == null) return '--:--';
    return '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
  }

  Map<String, String>? _headersFor(String resolvedUrl) {
    if (_token != null &&
        _token!.isNotEmpty &&
        resolvedUrl.startsWith('${AuthService.baseUrl}/storage/files/')) {
      return {'Authorization': 'Bearer $_token'};
    }
    return null;
  }

  Future<void> _openPhotoViewer(int initialIndex) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => _FullScreenReportPhotoViewer(
          photos: _photos,
          initialIndex: initialIndex,
          headersFor: _headersFor,
        ),
      ),
    );
  }

  Widget _sectionCard({
    required IconData icon,
    required String title,
    required Widget child,
    Color? accentColor,
  }) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(AppRadius.surface),
      border: Border.all(
        color: accentColor?.withValues(alpha: 0.4) ?? AppColors.cardBorder,
      ),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 17, color: accentColor ?? AppColors.secondary),
            const SizedBox(width: 8),
            Text(
              title,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.4,
                color: AppColors.neutral,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        child,
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final isCompleted = item.jobStatusAtCheckout == 'completed';
    final canEditDraft =
        !widget.isAdmin && item.isMine && item.reportStatus == 'draft';

    return Scaffold(
      key: const Key('report-detail-screen'),
      backgroundColor: AppColors.primary,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        elevation: 0,
        title: Text(
          AppStrings.t(
            'Report Details',
            'รายละเอียดรายงาน',
            'Butiran Laporan',
          ),
          style: TextStyle(
            fontWeight: FontWeight.w800,
            color: AppColors.neutral,
          ),
        ),
      ),
      bottomNavigationBar: canEditDraft
          ? SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                child: SizedBox(
                  height: 50,
                  child: FilledButton.icon(
                    key: const Key('report-detail-edit-draft-button'),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.neutral,
                      foregroundColor: AppColors.onNeutral,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                      ),
                    ),
                    onPressed: () => Navigator.of(context).pop(true),
                    icon: const Icon(Icons.edit_note_rounded, size: 20),
                    label: Text(
                      AppStrings.t(
                        'Edit Draft Report',
                        'แก้ไขรายงานฉบับร่าง',
                        'Edit Draf Laporan',
                      ),
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
              ),
            )
          : null,
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF0E2939), Color(0xFF144B57)],
              ),
              borderRadius: BorderRadius.circular(AppRadius.hero),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.secondary.withValues(alpha: 0.22),
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                      ),
                      child: Text(
                        widget.reportLabel,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    StatusChip(
                      label: isCompleted
                          ? AppStrings.t('COMPLETED', 'เสร็จสิ้น', 'SELESAI')
                          : AppStrings.t('IN PROGRESS', 'กำลังทำต่อ', 'BERJALAN'),
                      variant: isCompleted
                          ? ChipVariant.success
                          : ChipVariant.active,
                    ),
                    if (item.reportStatus == 'draft')
                      StatusChip(
                        label: AppStrings.t('DRAFT', 'ฉบับร่าง', 'DRAF'),
                        variant: ChipVariant.warning,
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  item.jobCode,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                  ),
                ),
                if (item.jobTitle.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    item.jobTitle,
                    style: _historyBodyStyle.copyWith(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: Colors.white.withValues(alpha: 0.9),
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                Wrap(
                  spacing: 12,
                  runSpacing: 6,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.schedule_rounded,
                          size: 14,
                          color: Colors.white70,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          '${_fmtDateTime(item.checkInAt)} → ${_fmtTime(item.checkOutAt)}',
                          style: _historyBodyStyle.copyWith(
                            fontSize: 12,
                            color: Colors.white70,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    if (item.durationMinutes != null)
                      Text(
                        '· ${item.durationMinutes!.round()} min',
                        style: _historyBodyStyle.copyWith(
                          fontSize: 12,
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    if (item.hasGps)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.location_on_outlined,
                            size: 14,
                            color: AppColors.secondary,
                          ),
                          const SizedBox(width: 3),
                          Text(
                            'GPS ✓',
                            style: _historyBodyStyle.copyWith(
                              fontSize: 12,
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
                if (item.technicianName.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Icon(
                        Icons.person_outline_rounded,
                        size: 14,
                        color: Colors.white70,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        item.technicianName,
                        style: _historyBodyStyle.copyWith(
                          fontSize: 12,
                          color: Colors.white70,
                        ),
                      ),
                      if (item.workType != null &&
                          item.workType!.isNotEmpty) ...[
                        const SizedBox(width: 8),
                        Text(
                          '· ${item.workType!.toUpperCase()}',
                          style: _historyBodyStyle.copyWith(
                            fontSize: 11.5,
                            color: AppColors.secondary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),
          _sectionCard(
            icon: Icons.description_outlined,
            title: AppStrings.t(
              'WORK DETAILS',
              'รายละเอียดงานที่ส่ง',
              'BUTIRAN KERJA',
            ),
            child: SelectableText(
              (_description != null && _description!.trim().isNotEmpty)
                  ? _description!.trim()
                  : AppStrings.t(
                      'No work description provided.',
                      'ไม่มีข้อความรายละเอียด',
                      'Tiada penerangan kerja.',
                    ),
              style: _historyBodyStyle.copyWith(
                fontSize: 14,
                height: 1.5,
                color: AppColors.neutral,
              ),
            ),
          ),
          if (_findings != null && _findings!.trim().isNotEmpty) ...[
            const SizedBox(height: 12),
            _sectionCard(
              icon: Icons.warning_amber_rounded,
              title: AppStrings.t(
                'PROBLEMS / ISSUES',
                'ปัญหาที่พบ',
                'MASALAH',
              ),
              accentColor: AppColors.warning,
              child: SelectableText(
                _findings!.trim(),
                style: _historyBodyStyle.copyWith(
                  fontSize: 13.5,
                  height: 1.45,
                  color: AppColors.neutral,
                ),
              ),
            ),
          ],
          if (_recommendations != null &&
              _recommendations!.trim().isNotEmpty) ...[
            const SizedBox(height: 12),
            _sectionCard(
              icon: Icons.flag_outlined,
              title: AppStrings.t(
                'NEXT STEPS',
                'งานค้างต่อ / ข้อเสนอแนะ',
                'LANGKAH SETERUSNYA',
              ),
              child: SelectableText(
                _recommendations!.trim(),
                style: _historyBodyStyle.copyWith(
                  fontSize: 13.5,
                  height: 1.45,
                  color: AppColors.neutral,
                ),
              ),
            ),
          ],
          const SizedBox(height: 12),
          _sectionCard(
            icon: Icons.photo_library_outlined,
            title: AppStrings.t(
              'SUBMITTED PHOTOS (${_photos.isNotEmpty ? _photos.length : item.photoCount})',
              'รูปภาพที่ส่ง (${_photos.isNotEmpty ? _photos.length : item.photoCount})',
              'FOTO DIHANTAR (${_photos.isNotEmpty ? _photos.length : item.photoCount})',
            ),
            child: _loadingDetail && _photos.isEmpty
                ? const Padding(
                    padding: EdgeInsets.symmetric(vertical: 24),
                    child: Center(child: CircularProgressIndicator()),
                  )
                : _photos.isEmpty
                ? Text(
                    AppStrings.t(
                      'No photos attached to this report.',
                      'ไม่มีรูปภาพแนบในรายงานนี้',
                      'Tiada foto dilampirkan.',
                    ),
                    style: _historyBodyStyle.copyWith(
                      fontSize: 13,
                      color: AppColors.textSecondary,
                    ),
                  )
                : GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: _photos.length,
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          crossAxisSpacing: 10,
                          mainAxisSpacing: 10,
                          childAspectRatio: 1.12,
                        ),
                    itemBuilder: (_, index) {
                      final entry = _photos[index];
                      final resolvedUrl = TechnicianService.reportPhotoUrl(
                        entry.url,
                      );
                      final caption = entry.caption;
                      return GestureDetector(
                        key: Key('report-detail-photo-$index'),
                        onTap: () => _openPhotoViewer(index),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(14),
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              Container(
                                color: AppColors.primary,
                                child: Image.network(
                                  resolvedUrl,
                                  headers: _headersFor(resolvedUrl),
                                  fit: BoxFit.cover,
                                  loadingBuilder: (_, child, progress) =>
                                      progress == null
                                      ? child
                                      : const Center(
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2.2,
                                          ),
                                        ),
                                  errorBuilder: (_, _, _) => Center(
                                    child: Icon(
                                      Icons.broken_image_outlined,
                                      size: 28,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ),
                              ),
                              if (caption != null && caption.isNotEmpty)
                                Positioned(
                                  left: 0,
                                  right: 0,
                                  bottom: 0,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 4,
                                    ),
                                    color: Colors.black.withValues(alpha: 0.68),
                                    child: Text(
                                      caption,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w700,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _FullScreenReportPhotoViewer extends StatefulWidget {
  const _FullScreenReportPhotoViewer({
    required this.photos,
    required this.initialIndex,
    required this.headersFor,
  });

  final List<({String url, String? caption})> photos;
  final int initialIndex;
  final Map<String, String>? Function(String resolvedUrl) headersFor;

  @override
  State<_FullScreenReportPhotoViewer> createState() =>
      _FullScreenReportPhotoViewerState();
}

class _FullScreenReportPhotoViewerState
    extends State<_FullScreenReportPhotoViewer> {
  late final PageController _controller = PageController(
    initialPage: widget.initialIndex,
  );
  late int _currentIndex = widget.initialIndex;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final currentCaption = widget.photos[_currentIndex].caption;
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        elevation: 0,
        title: Text(
          '${_currentIndex + 1} / ${widget.photos.length}',
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: PageView.builder(
              controller: _controller,
              itemCount: widget.photos.length,
              onPageChanged: (i) => setState(() => _currentIndex = i),
              itemBuilder: (_, index) {
                final resolvedUrl = TechnicianService.reportPhotoUrl(
                  widget.photos[index].url,
                );
                return InteractiveViewer(
                  minScale: 1.0,
                  maxScale: 4.0,
                  child: Center(
                    child: Image.network(
                      resolvedUrl,
                      headers: widget.headersFor(resolvedUrl),
                      fit: BoxFit.contain,
                      errorBuilder: (_, _, _) => const Icon(
                        Icons.broken_image_outlined,
                        color: Colors.white54,
                        size: 48,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          if (currentCaption != null && currentCaption.isNotEmpty)
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 18),
                child: Text(
                  currentCaption,
                  textAlign: TextAlign.center,
                  style: _historyBodyStyle.copyWith(
                    color: Colors.white,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
