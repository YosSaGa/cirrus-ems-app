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
  final Set<String> _expandedSessionIds = <String>{};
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

      const maxWorkPhotos = 20;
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
                            SizedBox(width: 104, height: 104, child: Image.memory(newPhotos[i].bytes, fit: BoxFit.cover)),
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
                              try {
                                final file = kIsWeb
                                    ? await ImagePicker().pickImage(source: ImageSource.gallery)
                                    : await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 85, maxWidth: 1600);
                                if (file == null) return;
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
                              } catch (e) {
                                if (dialogContext.mounted) ScaffoldMessenger.of(dialogContext).showSnackBar(SnackBar(content: Text(AppStrings.friendlyError(e))));
                              } finally {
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
    final dt = DateTime.tryParse(iso)?.toLocal();
    if (dt == null) return '-';
    final d =
        '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year}';
    final t =
        '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
    return '$d · $t';
  }

  String _fmtTime(String? iso) {
    if (iso == null || iso.isEmpty) return '--:--';
    final dt = DateTime.tryParse(iso)?.toLocal();
    if (dt == null) return '--:--';
    return '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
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
    final isExpanded = _expandedSessionIds.contains(item.sessionId);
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
          onTap: item.hasReport
              ? () => setState(() {
                  if (isExpanded) {
                    _expandedSessionIds.remove(item.sessionId);
                  } else {
                    _expandedSessionIds.add(item.sessionId);
                  }
                })
              : null,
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
                                Text(
                                  item.jobCode,
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.neutral,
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
                    maxLines: isExpanded ? null : 2,
                    overflow: isExpanded
                        ? TextOverflow.visible
                        : TextOverflow.ellipsis,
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
                            isExpanded
                                ? AppStrings.t('Hide', 'ซ่อน', 'Sembunyi')
                                : AppStrings.t(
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
                          AnimatedRotation(
                            turns: isExpanded ? 0.5 : 0.0,
                            duration: const Duration(milliseconds: 200),
                            curve: Curves.easeOutCubic,
                            child: Icon(
                              Icons.keyboard_arrow_down_rounded,
                              size: 18,
                              color: AppColors.secondary,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  AnimatedSize(
                    duration: const Duration(milliseconds: 200),
                    curve: Curves.easeOutCubic,
                    alignment: Alignment.topCenter,
                    child: isExpanded
                        ? Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const SizedBox(height: 8),
                              Text(
                                item.workDescription ?? '',
                                style: TextStyle(
                                  fontSize: 13.5,
                                  height: 1.4,
                                  color: AppColors.neutral,
                                ),
                              ),
                              if (!_isAdmin &&
                                  item.isMine &&
                                  item.reportStatus == 'draft')
                                TextButton.icon(
                                  onPressed: () => _revise(item),
                                  icon: const Icon(Icons.edit_note),
                                  label: Text(
                                    AppStrings.t(
                                      'Edit draft',
                                      'แก้ไขรายงานฉบับร่าง',
                                      'Edit draf',
                                    ),
                                  ),
                                ),
                              if (item.findings != null &&
                                  item.findings!.isNotEmpty) ...[
                                const SizedBox(height: 8),
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.warning.withValues(
                                      alpha: 0.08,
                                    ),
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: AppColors.warning.withValues(
                                        alpha: 0.3,
                                      ),
                                    ),
                                  ),
                                  child: Text(
                                    '${AppStrings.t('Problems', 'ปัญหาที่พบ', 'Masalah')}: ${item.findings}',
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.neutral,
                                    ),
                                  ),
                                ),
                              ],
                              if (item.recommendations != null &&
                                  item.recommendations!.isNotEmpty) ...[
                                const SizedBox(height: 4),
                                Text(
                                  '${AppStrings.t('Next steps', 'งานค้างต่อ', 'Cadangan')}: ${item.recommendations}',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ],
                          )
                        : const SizedBox.shrink(),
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
