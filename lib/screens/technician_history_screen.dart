import 'dart:convert';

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
import '../widgets/shimmer_box.dart';
import '../widgets/status_banner.dart';
import '../widgets/status_chip.dart';
import '../widgets/job_completed_dialog.dart';
import 'attendance_camera_screen.dart';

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
  String? _authToken;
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
      final results = await Future.wait<dynamic>([
        TechnicianService.getHistory(),
        AuthService.getToken(),
      ]);
      final res = results[0] as TechnicianHistoryResponse;
      final token = results[1] as String?;
      if (!mounted) return;
      setState(() {
        _isAdmin = res.isAdmin;
        _items = res.items;
        _authToken = token;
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
      var pickingPhoto = false;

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
                      Text(AppStrings.t('Photos (${workPhotoCount()}/4)', 'รูปภาพการทำงาน (${workPhotoCount()}/4)', 'Foto kerja (${workPhotoCount()}/4)')),
                      Wrap(spacing: 8, runSpacing: 8, children: [
                        for (final photo in existingPhotos)
                          Stack(children: [
                            SizedBox(width: 104, height: 104, child: Image.network(
                              TechnicianService.reportPhotoUrl(photo['url'] as String), fit: BoxFit.cover,
                              headers: TechnicianService.reportPhotoUrl(photo['url'] as String).startsWith('${AuthService.baseUrl}/storage/files/') && token != null ? {'Authorization': 'Bearer $token'} : null,
                              errorBuilder: (_, _, _) => const Icon(Icons.broken_image_outlined),
                            )),
                            if (attendancePhotoLabel(photo) != null)
                              Positioned(left: 0, right: 0, bottom: 0, child: Container(
                                color: Colors.black87,
                                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                                child: Text(attendancePhotoLabel(photo)!, textAlign: TextAlign.center,
                                  maxLines: 1, overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(color: Colors.white, fontSize: 11)),
                              )),
                            if (!sending) Positioned(right: 0, top: 0, child: IconButton.filledTonal(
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
                          ]),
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
                      if (workPhotoCount() < 4 && !sending)
                        Wrap(children: [
                          TextButton.icon(onPressed: () async {
                            if (pickingPhoto || sending) return;
                            pickingPhoto = true;
                            try {
                              final photo = await Navigator.of(dialogContext).push<CapturedPhoto>(MaterialPageRoute(builder: (_) => const AttendanceCameraScreen()));
                              if (dialogContext.mounted && photo != null && workPhotoCount() < 4) {
                                setDialogState(() { newPhotos.add(photo); validationError = null; });
                              }
                            } finally {
                              pickingPhoto = false;
                            }
                          }, icon: const Icon(Icons.camera_alt_outlined), label: Text(AppStrings.t('Camera', 'ถ่ายรูป', 'Kamera'))),
                          TextButton.icon(onPressed: () async {
                            if (pickingPhoto || sending) return;
                            pickingPhoto = true;
                            try {
                              final file = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 85, maxWidth: 1600);
                              if (file == null) return;
                              final bytes = await file.readAsBytes();
                              if (!dialogContext.mounted || bytes.isEmpty || workPhotoCount() >= 4) return;
                              final name = file.name.toLowerCase();
                              setDialogState(() { newPhotos.add(CapturedPhoto(bytes: bytes, fileName: file.name, mimeType: name.endsWith('.png') ? 'image/png' : name.endsWith('.webp') ? 'image/webp' : 'image/jpeg')); validationError = null; });
                            } catch (e) {
                              if (dialogContext.mounted) ScaffoldMessenger.of(dialogContext).showSnackBar(SnackBar(content: Text(AppStrings.friendlyError(e))));
                            } finally {
                              pickingPhoto = false;
                            }
                          }, icon: const Icon(Icons.photo_library_outlined), label: Text(AppStrings.t('Choose photo', 'เลือกรูป', 'Pilih foto'))),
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
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(AppStrings.friendlyError(e))));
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
                    TextField(
                      controller: _searchController,
                      onChanged: (v) => setState(() => _query = v),
                      decoration: InputDecoration(
                        hintText: AppStrings.t(
                          'Search job code, report, or technician...',
                          'ค้นหารหัสงาน รายงาน หรือชื่อช่าง...',
                          'Cari kod kerja, laporan, atau juruteknik...',
                        ),
                        prefixIcon: Icon(
                          Icons.search,
                          color: AppColors.textSecondary,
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
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        ChoiceChip(
                          label: Text(AppStrings.t('All', 'ทั้งหมด', 'Semua')),
                          selected: _statusFilter == 'all',
                          onSelected: (_) =>
                              setState(() => _statusFilter = 'all'),
                        ),
                        ChoiceChip(
                          label: Text(
                            AppStrings.t('Completed', 'เสร็จสิ้น', 'Selesai'),
                          ),
                          selected: _statusFilter == 'completed',
                          onSelected: (_) => setState(
                            () => _statusFilter = _statusFilter == 'completed'
                                ? 'all'
                                : 'completed',
                          ),
                        ),
                        ChoiceChip(
                          label: Text(
                            AppStrings.t(
                              'In Progress',
                              'กำลังทำต่อ',
                              'Berjalan',
                            ),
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
                          ChoiceChip(
                            label: Text(
                              AppStrings.t(
                                'All Technicians',
                                'ช่างทุกคน',
                                'Semua Juruteknik',
                              ),
                            ),
                            selected: !_onlyMine,
                            onSelected: (_) =>
                                setState(() => _onlyMine = false),
                          ),
                          ChoiceChip(
                            label: Text(
                              AppStrings.t(
                                'My Jobs Only',
                                'เฉพาะงานของฉัน',
                                'Kerja Saya',
                              ),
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

  Widget _historyCard(TechnicianHistoryItem item) {
    final isCompleted = item.jobStatusAtCheckout == 'completed';
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.surface),
        border: Border.all(color: AppColors.cardBorder),
        boxShadow: [
          BoxShadow(
            color: AppColors.neutral.withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: Key('history-card-${item.sessionId}'),
          borderRadius: BorderRadius.circular(AppRadius.surface),
          onTap: item.hasReport ? () => _openHistoryDetail(item) : null,
          child: Padding(
            padding: const EdgeInsets.all(16),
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
                      Text(
                        '${item.durationMinutes!.round()} min',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textSecondary,
                        ),
                      ),
                  ],
                ),
                if (item.jobTitle.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    item.jobTitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.neutral.withValues(alpha: 0.9),
                    ),
                  ),
                ],
                const SizedBox(height: 6),
                Wrap(
                  spacing: 10,
                  runSpacing: 4,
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
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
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
                            style: TextStyle(
                              fontSize: 11.5,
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
                    style: TextStyle(
                      fontSize: 12.5,
                      fontStyle: FontStyle.italic,
                      color: AppColors.warning,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Map<String, String>? _photoHeaders(String resolvedUrl) {
    final token = _authToken;
    if (token != null &&
        token.isNotEmpty &&
        resolvedUrl.startsWith('${AuthService.baseUrl}/storage/files/')) {
      return {'Authorization': 'Bearer $token'};
    }
    return null;
  }

  String? _historyPhotoLabel(TechnicianHistoryItem item, String rawUrl) {
    final key = TechnicianService.attendancePhotoStorageKey(rawUrl);
    if (key == null) return null;
    if (key ==
        TechnicianService.attendancePhotoStorageKey(
          item.checkInSelfieStorageKey,
        )) {
      return AppStrings.t('Check-in', 'เช็กอิน', 'Daftar masuk');
    }
    if (key ==
        TechnicianService.attendancePhotoStorageKey(
          item.checkOutSelfieStorageKey,
        )) {
      return AppStrings.t('Check-out', 'เช็กเอาต์', 'Daftar keluar');
    }
    return AppStrings.t('Attendance', 'ลงเวลา', 'Kehadiran');
  }

  void _openPhotoViewer(
    TechnicianHistoryItem item, {
    required int initialIndex,
  }) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => _HistoryPhotoViewerScreen(
          jobCode: item.jobCode,
          photos: item.photoUrls,
          initialIndex: initialIndex,
          labelFor: (rawUrl) => _historyPhotoLabel(item, rawUrl),
          headersFor: _photoHeaders,
        ),
      ),
    );
  }

  void _openHistoryDetail(TechnicianHistoryItem item) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => TechnicianHistoryDetailScreen(
          item: item,
          isAdmin: _isAdmin,
          displayReportLabel: _displayReportLabel(item.reportNumber),
          timeRangeText:
              '${_fmtDateTime(item.checkInAt)} → ${_fmtTime(item.checkOutAt)}',
          photoLabelFor: (rawUrl) => _historyPhotoLabel(item, rawUrl),
          headersFor: _photoHeaders,
          onOpenPhoto: (index) => _openPhotoViewer(item, initialIndex: index),
        ),
      ),
    );
  }

  Widget _metaChip(IconData icon, String text) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: 13, color: AppColors.textSecondary),
      const SizedBox(width: 4),
      Text(
        text,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
          color: AppColors.textSecondary,
        ),
      ),
    ],
  );
}

class TechnicianHistoryDetailScreen extends StatelessWidget {
  const TechnicianHistoryDetailScreen({
    super.key,
    required this.item,
    required this.isAdmin,
    required this.displayReportLabel,
    required this.timeRangeText,
    required this.photoLabelFor,
    required this.headersFor,
    required this.onOpenPhoto,
  });

  final TechnicianHistoryItem item;
  final bool isAdmin;
  final String displayReportLabel;
  final String timeRangeText;
  final String? Function(String rawUrl) photoLabelFor;
  final Map<String, String>? Function(String resolvedUrl) headersFor;
  final void Function(int index) onOpenPhoto;

  @override
  Widget build(BuildContext context) {
    final isCompleted = item.jobStatusAtCheckout == 'completed';
    final hasDescription = (item.workDescription ?? '').trim().isNotEmpty;
    final hasFindings = (item.findings ?? '').trim().isNotEmpty;
    final hasRecommendations = (item.recommendations ?? '').trim().isNotEmpty;

    return Scaffold(
      key: const Key('history-detail-screen'),
      backgroundColor: AppColors.primary,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.neutral,
        elevation: 0,
        title: Row(
          children: [
            Flexible(
              child: Text(
                item.jobCode,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: AppColors.neutral,
                ),
              ),
            ),
            IconButton(
              tooltip: AppStrings.t(
                'Copy job code',
                'คัดลอกรหัสงาน',
                'Salin kod kerja',
              ),
              icon: Icon(
                Icons.copy_rounded,
                size: 17,
                color: AppColors.textSecondary,
              ),
              onPressed: () {
                HapticFeedback.selectionClick();
                Clipboard.setData(ClipboardData(text: item.jobCode));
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
            ),
          ],
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(AppRadius.surface),
              border: Border.all(color: AppColors.cardBorder),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    StatusChip(
                      label: isCompleted
                          ? AppStrings.t('COMPLETED', 'เสร็จสิ้น', 'SELESAI')
                          : AppStrings.t(
                              'IN PROGRESS',
                              'กำลังทำต่อ',
                              'BERJALAN',
                            ),
                      variant: isCompleted
                          ? ChipVariant.success
                          : ChipVariant.active,
                    ),
                    if (item.reportStatus == 'draft')
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.warning.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(AppRadius.pill),
                        ),
                        child: Text(
                          AppStrings.t(
                            'Draft report',
                            'รายงานฉบับร่าง',
                            'Laporan draf',
                          ),
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: AppColors.warning,
                          ),
                        ),
                      ),
                  ],
                ),
                if (item.jobTitle.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(
                    item.jobTitle,
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: AppColors.neutral,
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                Row(
                  children: [
                    Icon(
                      Icons.description_outlined,
                      size: 16,
                      color: AppColors.secondary,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        item.workType != null && item.workType!.isNotEmpty
                            ? '$displayReportLabel · ${item.workType!.toUpperCase()}'
                            : displayReportLabel,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.neutral,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 12,
                  runSpacing: 6,
                  children: [
                    _detailMeta(Icons.schedule_rounded, timeRangeText),
                    if (item.durationMinutes != null)
                      _detailMeta(
                        Icons.timer_outlined,
                        '${item.durationMinutes!.round()} min',
                      ),
                    if (isAdmin)
                      _detailMeta(Icons.person_outline, item.technicianName),
                    if (item.hasGps)
                      _detailMeta(Icons.location_on_outlined, 'GPS ✓'),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(AppRadius.surface),
              border: Border.all(color: AppColors.cardBorder),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppStrings.t(
                    'Work Details',
                    'รายละเอียดงานที่ส่ง',
                    'Butiran kerja',
                  ),
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  hasDescription
                      ? item.workDescription!
                      : AppStrings.t(
                          'No work description provided.',
                          'ไม่มีข้อความรายละเอียดงาน',
                          'Tiada butiran kerja.',
                        ),
                  style: TextStyle(
                    fontSize: 14.5,
                    height: 1.5,
                    color: hasDescription
                        ? AppColors.neutral
                        : AppColors.textSecondary,
                  ),
                ),
                if (hasFindings) ...[
                  const SizedBox(height: 14),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.warning.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: AppColors.warning.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          AppStrings.t('Problems', 'ปัญหาที่พบ', 'Masalah'),
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: AppColors.warning,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          item.findings!,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            height: 1.4,
                            color: AppColors.neutral,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                if (hasRecommendations) ...[
                  const SizedBox(height: 12),
                  Text(
                    AppStrings.t('Next steps', 'งานค้างต่อ', 'Cadangan'),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    item.recommendations!,
                    style: TextStyle(
                      fontSize: 13.5,
                      height: 1.45,
                      color: AppColors.neutral,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (item.photoUrls.isNotEmpty) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(AppRadius.surface),
                border: Border.all(color: AppColors.cardBorder),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    AppStrings.t(
                      'Submitted Photos (${item.photoUrls.length})',
                      'รูปภาพที่ส่ง (${item.photoUrls.length})',
                      'Foto dihantar (${item.photoUrls.length})',
                    ),
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    key: Key('history-report-photos-${item.sessionId}'),
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      for (var i = 0; i < item.photoUrls.length; i++)
                        _buildPhotoThumb(i),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPhotoThumb(int index) {
    final rawUrl = item.photoUrls[index];
    final resolvedUrl = TechnicianService.reportPhotoUrl(rawUrl);
    final label = photoLabelFor(rawUrl);
    return GestureDetector(
      key: Key('history-photo-thumb-${item.sessionId}-$index'),
      onTap: () => onOpenPhoto(index),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: Container(
          width: 104,
          height: 104,
          color: AppColors.primary,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Image.network(
                resolvedUrl,
                fit: BoxFit.cover,
                headers: headersFor(resolvedUrl),
                errorBuilder: (_, _, _) => Center(
                  child: Icon(
                    Icons.broken_image_outlined,
                    size: 28,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
              if (label != null)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: Container(
                    color: Colors.black.withValues(alpha: 0.72),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 3,
                    ),
                    child: Text(
                      label,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _detailMeta(IconData icon, String text) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: 14, color: AppColors.textSecondary),
      const SizedBox(width: 4),
      Text(
        text,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: AppColors.textSecondary,
        ),
      ),
    ],
  );
}

class _HistoryPhotoViewerScreen extends StatefulWidget {
  const _HistoryPhotoViewerScreen({
    required this.jobCode,
    required this.photos,
    required this.initialIndex,
    required this.labelFor,
    required this.headersFor,
  });

  final String jobCode;
  final List<String> photos;
  final int initialIndex;
  final String? Function(String rawUrl) labelFor;
  final Map<String, String>? Function(String resolvedUrl) headersFor;

  @override
  State<_HistoryPhotoViewerScreen> createState() =>
      _HistoryPhotoViewerScreenState();
}

class _HistoryPhotoViewerScreenState extends State<_HistoryPhotoViewerScreen> {
  late final PageController _pageController;
  late int _currentIndex;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex.clamp(0, widget.photos.length - 1);
    _pageController = PageController(initialPage: _currentIndex);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final currentRaw = widget.photos[_currentIndex];
    final currentLabel = widget.labelFor(currentRaw);
    final headerTitle = currentLabel ?? widget.jobCode;

    return Scaffold(
      key: const Key('history-photo-viewer'),
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        leading: IconButton(
          key: const Key('history-photo-viewer-close'),
          icon: const Icon(Icons.close_rounded),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Row(
          children: [
            Expanded(
              child: Text(
                headerTitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Text(
              '${_currentIndex + 1} / ${widget.photos.length}',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: Colors.white.withValues(alpha: 0.78),
              ),
            ),
          ],
        ),
      ),
      body: PageView.builder(
        controller: _pageController,
        itemCount: widget.photos.length,
        onPageChanged: (index) => setState(() => _currentIndex = index),
        itemBuilder: (_, index) {
          final resolved = TechnicianService.reportPhotoUrl(
            widget.photos[index],
          );
          return InteractiveViewer(
            minScale: 1.0,
            maxScale: 4.0,
            child: Center(
              child: Image.network(
                resolved,
                fit: BoxFit.contain,
                headers: widget.headersFor(resolved),
                errorBuilder: (_, _, _) => Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.broken_image_outlined,
                      size: 48,
                      color: Colors.white.withValues(alpha: 0.6),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      AppStrings.t(
                        'Unable to load photo',
                        'ไม่สามารถโหลดรูปภาพได้',
                        'Tidak dapat memuatkan foto',
                      ),
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.7),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
