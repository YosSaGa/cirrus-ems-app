import 'dart:async';
import 'dart:convert';

import 'package:camera/camera.dart' show CameraLensDirection;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../l10n/app_strings.dart';
import '../models/captured_photo.dart';
import '../services/attendance_service.dart';
import '../services/auth_service.dart';
import '../services/local_photo_store.dart';
import '../services/technician_service.dart';
import '../services/work_timer_notification_service.dart';
import '../theme/app_theme.dart';
import '../widgets/ambient_panel.dart';
import '../widgets/marine_motion_loaders.dart';
import '../widgets/status_banner.dart';
import '../widgets/app_logo.dart';
import '../widgets/web_photo_picker_overlay.dart';
import '../services/app_preferences_service.dart';
import 'attendance_camera_screen.dart';

/// Mandatory work report screen opened immediately after a Technician checks out
/// (Lunch Break Out or End of Day / Leave). Until submitted, the technician is
/// blocked from selecting or checking in to another job.
class TechnicianReportScreen extends StatefulWidget {
  const TechnicianReportScreen({
    super.key,
    this.session,
    this.job,
    this.mandatory = false,
  }) : assert(session != null || job != null);

  final TechnicianWorkSession? session;
  final TechnicianJob? job;
  final bool mandatory;

  static Future<List<CapturedPhoto>> Function(int remainingSlots)?
  debugPickGalleryPhotosOverride;

  @override
  State<TechnicianReportScreen> createState() => _TechnicianReportScreenState();
}

class _TechnicianReportScreenState extends State<TechnicianReportScreen>
    with WidgetsBindingObserver {
  final _descController = TextEditingController();
  final _findingsController = TextEditingController();
  final _recommendController = TextEditingController();
  final List<CapturedPhoto> _photos = [];
  final Map<CapturedPhoto, String> _uploadedPhotoKeys = {};
  final Map<CapturedPhoto, String> _photoPaths = {};

  static const int _minPhotos = 4;
  static const int _maxPhotos = 50;
  static const List<String> _dailyScanOrder = [
    'morning_in',
    'lunch_out',
    'afternoon_in',
    'leave',
  ];

  String _workType = 'service';
  bool _submitting = false;
  bool _reportVerificationPending = false;
  bool _attendancePhotosLoading = false;
  bool _attendancePhotosFailed = false;
  String? _checkInPhotoKey;
  String? _checkOutPhotoKey;
  final Map<String, String?> _dailyScanPhotoKeys = {
    'morning_in': null,
    'lunch_out': null,
    'afternoon_in': null,
    'leave': null,
  };
  String? _photoToken;

  int get _dailyScanPhotoCount =>
      _dailyScanPhotoKeys.values.where((k) => k != null && k.isNotEmpty).length;
  double _uploadProgress = 0.0;
  String? _submitStageLabel;
  String? _error;
  Timer? _draftDebounce;
  bool _draftRestored = false;

  String get _draftKey =>
      'ems.reportDraft.${widget.session?.id ?? widget.job?.id ?? 'default'}';

  static const _workTypes = <(String, String, String, String)>[
    ('service', 'Service', 'บริการ/ตรวจเช็ค', 'Servis'),
    ('repair', 'Repair', 'ซ่อมแซม', 'Baiki'),
    ('maintenance', 'Maintenance', 'บำรุงรักษา', 'Penyelenggaraan'),
    ('inspection', 'Inspection', 'ตรวจสอบ', 'Pemeriksaan'),
    ('installation', 'Installation', 'ติดตั้ง', 'Pemasangan'),
    ('other', 'Other', 'อื่นๆ', 'Lain-lain'),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _descController.addListener(_scheduleSaveDraft);
    _findingsController.addListener(_scheduleSaveDraft);
    _recommendController.addListener(_scheduleSaveDraft);
    _restoreDraft();
    _restorePendingReport();
    _loadAttendancePhotos();
  }

  Future<void> _loadAttendancePhotos() async {
    final session = widget.session;
    if (session == null) return;
    _checkInPhotoKey = TechnicianService.attendancePhotoStorageKey(session.checkInSelfieStorageKey);
    _checkOutPhotoKey = TechnicianService.attendancePhotoStorageKey(session.checkOutSelfieStorageKey);
    setState(() {
      _attendancePhotosLoading = true;
      _attendancePhotosFailed = false;
    });
    try {
      final token = await AuthService.getToken();
      if (!mounted) return;
      setState(() => _photoToken = token);
      TechnicianWorkSession? fresh;
      if (token != null && token.isNotEmpty && (_checkInPhotoKey == null || _checkOutPhotoKey == null)) {
        fresh = await TechnicianService.getSessionForReport(session.id);
      } else if ((token == null || token.isEmpty) && (_checkInPhotoKey == null || _checkOutPhotoKey == null)) {
        throw StateError('Sign in to check work session photos.');
      }
      if (!mounted) return;
      setState(() {
        _checkInPhotoKey ??= TechnicianService.attendancePhotoStorageKey(fresh?.checkInSelfieStorageKey);
        _checkOutPhotoKey ??= TechnicianService.attendancePhotoStorageKey(fresh?.checkOutSelfieStorageKey);
      });
    } catch (_) {
      // Known storage keys remain available for submission even if refresh fails.
      if (mounted) setState(() => _attendancePhotosFailed = true);
    }

    final token = _photoToken;
    if (mounted && token != null && token.isNotEmpty) {
      try {
        final parsedCheckIn = DateTime.tryParse(session.checkInAt);
        final bkkDay = (parsedCheckIn ?? DateTime.now()).toUtc().add(
          const Duration(hours: 7),
        );
        final scanDate = DateTime.utc(bkkDay.year, bkkDay.month, bkkDay.day);
        final scans = await AttendanceService.getMyScans(
          from: scanDate,
          to: scanDate,
        );
        final found = <String, String?>{
          for (final code in _dailyScanOrder) code: null,
        };
        for (final scan in scans) {
          final windowCode = scan['windowCode']?.toString();
          if (windowCode == null || !found.containsKey(windowCode)) continue;
          if (found[windowCode] != null) continue;
          final rawKey = (scan['photoStorageKey'] ??
                  scan['photo_storage_key'] ??
                  scan['selfieStorageKey'])
              ?.toString();
          found[windowCode] = TechnicianService.attendancePhotoStorageKey(
            rawKey,
          );
        }
        if (mounted) {
          setState(() {
            for (final entry in found.entries) {
              _dailyScanPhotoKeys[entry.key] = entry.value;
            }
          });
        }
      } catch (_) {
        // Daily scan photos are best-effort and do not affect session photos.
      }
    }
    if (mounted) setState(() => _attendancePhotosLoading = false);
  }

  Future<void> _restorePendingReport() async {
    final sessionId = widget.session?.id ?? '';
    if ((widget.job?.jobSource ?? widget.session?.jobSource) != 'scheduled_job') return;
    try {
      final pending = await TechnicianService.hasPendingReportSubmission(sessionId);
      if (!mounted || !pending) return;
      setState(() {
        _reportVerificationPending = true;
        _error = AppStrings.t(
          'Report status could not be confirmed. Check the status before submitting again.',
          'ยังยืนยันสถานะรายงานไม่ได้ กรุณาตรวจสอบสถานะก่อนส่งซ้ำ',
          'Status laporan belum dapat disahkan. Sila semak sebelum menghantar semula.',
        );
      });
    } catch (_) {}
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      _draftDebounce?.cancel();
      _saveDraftNow();
    }
  }

  Future<void> _restoreDraft() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_draftKey);
      if (raw == null || raw.isEmpty || !mounted) return;
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return;
      final desc = (decoded['desc'] ?? '').toString();
      final findings = (decoded['findings'] ?? '').toString();
      final recommend = (decoded['recommend'] ?? '').toString();
      final workType = (decoded['workType'] ?? 'service').toString();
      final restoredPhotos = <(CapturedPhoto, String)>[];
      final paths = decoded['photoPaths'];
      if (!kIsWeb && paths is List) {
        for (final path in paths.whereType<String>()) {
          final photo = await LocalPhotoStore.read(path);
          if (photo != null) restoredPhotos.add((photo, path));
        }
      }
      if (desc.isEmpty && findings.isEmpty && recommend.isEmpty && restoredPhotos.isEmpty) return;
      if (!mounted) return;
      setState(() {
        _workType = _workTypes.any((t) => t.$1 == workType)
            ? workType
            : 'service';
        _descController.text = desc;
        _findingsController.text = findings;
        _recommendController.text = recommend;
        for (final (photo, path) in restoredPhotos) {
          _photos.add(photo);
          _photoPaths[photo] = path;
          final uploaded = decoded['uploadedPhotoKeys'];
          if (uploaded is Map && uploaded[path] is String) {
            _uploadedPhotoKeys[photo] = uploaded[path] as String;
          }
        }
        _draftRestored = true;
      });
    } catch (_) {}
  }

  void _scheduleSaveDraft() {
    _draftDebounce?.cancel();
    _draftDebounce = Timer(const Duration(milliseconds: 400), _saveDraftNow);
  }

  Future<bool> _saveDraftNow() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final desc = _descController.text;
      final findings = _findingsController.text;
      final recommend = _recommendController.text;
      if (desc.trim().isEmpty &&
          findings.trim().isEmpty &&
          recommend.trim().isEmpty && _photoPaths.isEmpty) {
        return await prefs.remove(_draftKey);
      }
      return await prefs.setString(
        _draftKey,
        jsonEncode({
          'workType': _workType,
          'desc': desc,
          'findings': findings,
          'recommend': recommend,
          'photoPaths': _photos.map((photo) => _photoPaths[photo]).whereType<String>().toList(),
          'uploadedPhotoKeys': {
            for (final photo in _photos)
              if (_photoPaths[photo] != null && _uploadedPhotoKeys[photo] != null)
                _photoPaths[photo]!: _uploadedPhotoKeys[photo]!,
          },
        }),
      );
    } catch (_) {
      return false;
    }
  }

  Future<void> _clearDraft() async {
    _draftDebounce?.cancel();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_draftKey);
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _workType = 'service';
      _descController.clear();
      _findingsController.clear();
      _recommendController.clear();
      _draftRestored = false;
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _draftDebounce?.cancel();
    _descController.dispose();
    _findingsController.dispose();
    _recommendController.dispose();
    super.dispose();
  }

  String _fmtTime(String? iso) {
    if (iso == null || iso.isEmpty) return '--:--';
    final dt = DateTime.tryParse(iso)?.toLocal();
    if (dt == null) return '--:--';
    return '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
  }

  void Function(String stage) _showPhotoLoadingDialog({
    required String initialStage,
    required void Function(VoidCallback close) registerCloser,
  }) {
    final stageNotifier = ValueNotifier<String>(initialStage);
    var open = true;
    void close() {
      if (!open) return;
      open = false;
      if (mounted) {
        final nav = Navigator.of(context, rootNavigator: true);
        if (nav.canPop()) {
          nav.pop();
        }
      }
      stageNotifier.dispose();
    }

    registerCloser(close);
    unawaited(
      showDialog<void>(
        context: context,
        barrierDismissible: false,
        useRootNavigator: true,
        builder: (_) => PopScope(
          canPop: false,
          child: AlertDialog(
            key: const Key('report-photo-loading-dialog'),
            backgroundColor: AppColors.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.surface),
            ),
            contentPadding: const EdgeInsets.fromLTRB(22, 24, 22, 22),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: 38,
                  height: 38,
                  child: CircularProgressIndicator(
                    strokeWidth: 3,
                    color: AppColors.secondary,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  AppStrings.t(
                    'Loading photos...',
                    'กำลังโหลดรูป...',
                    'Memuatkan foto...',
                  ),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.neutral,
                  ),
                ),
                const SizedBox(height: 6),
                ValueListenableBuilder<String>(
                  valueListenable: stageNotifier,
                  builder: (_, stage, _) => Text(
                    stage,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    return (String nextStage) {
      if (open) stageNotifier.value = nextStage;
    };
  }

  Future<void> _addPhoto() async {
    if (_submitting || _photos.length >= _maxPhotos) return;
    HapticFeedback.lightImpact();
    final photo = await Navigator.of(context).push<CapturedPhoto>(
      MaterialPageRoute(
        builder: (_) => const AttendanceCameraScreen(
          initialLensDirection: CameraLensDirection.back,
          allowGallery: true,
        ),
      ),
    );
    if (!mounted || photo == null) return;
    VoidCallback? closeLoading;
    final updateLoading = _showPhotoLoadingDialog(
      initialStage: AppStrings.t(
        'Saving photo...',
        'กำลังบันทึกรูป...',
        'Menyimpan foto...',
      ),
      registerCloser: (close) => closeLoading = close,
    );
    String? path;
    try {
      if (!kIsWeb) {
        try {
          path = await LocalPhotoStore.save(const Uuid().v4(), photo);
        } catch (_) {
          if (mounted) {
            setState(() => _error = AppStrings.t(
              'Unable to save the photo. Please try again.',
              'บันทึกรูปไม่สำเร็จ กรุณาลองใหม่',
            ));
          }
          return;
        }
      }
      if (!mounted) return;
      setState(() {
        _photos.add(photo);
        if (path != null) {
          _photoPaths[photo] = path;
        }
        _error = null;
      });
      await _saveDraftNow();
      if (mounted) {
        updateLoading(
          AppStrings.t(
            'Rendering photo...',
            'กำลังแสดงผลรูปภาพ...',
            'Memaparkan foto...',
          ),
        );
        await WidgetsBinding.instance.endOfFrame.timeout(
          const Duration(milliseconds: 200),
          onTimeout: () {},
        );
      }
    } finally {
      closeLoading?.call();
      closeLoading = null;
    }
  }

  Future<void> _handleWebPickedPhotos(List<CapturedPhoto> picked) async {
    if (_submitting || _photos.length >= _maxPhotos || picked.isEmpty) return;
    VoidCallback? closeLoading;
    final updateLoading = _showPhotoLoadingDialog(
      initialStage: AppStrings.t(
        'Attaching ${picked.length} photo(s)...',
        'กำลังแนบรูป 1/${picked.length}...',
        'Melampirkan ${picked.length} foto...',
      ),
      registerCloser: (close) => closeLoading = close,
    );
    try {
      await _attachPickedPhotos(picked, onProgress: updateLoading);
      if (mounted) {
        updateLoading(
          AppStrings.t(
            'Rendering photos...',
            'กำลังแสดงผลรูปภาพ...',
            'Memaparkan foto...',
          ),
        );
        await WidgetsBinding.instance.endOfFrame.timeout(
          const Duration(milliseconds: 200),
          onTimeout: () {},
        );
      }
    } finally {
      closeLoading?.call();
      closeLoading = null;
    }
  }

  Future<void> _pickFromGallery() async {
    if (_submitting || _photos.length >= _maxPhotos) return;
    HapticFeedback.lightImpact();
    final remaining = _maxPhotos - _photos.length;
    List<CapturedPhoto> picked;
    VoidCallback? closeLoading;
    final updateLoading = _showPhotoLoadingDialog(
      initialStage: AppStrings.t(
        'Opening photo library...',
        'กำลังเปิดคลังรูปภาพ...',
        'Membuka galeri foto...',
      ),
      registerCloser: (close) => closeLoading = close,
    );
    try {
      if (TechnicianReportScreen.debugPickGalleryPhotosOverride != null) {
        picked = await TechnicianReportScreen.debugPickGalleryPhotosOverride!(
          remaining,
        );
      } else {
        final picker = ImagePicker();
        final List<XFile> files;
        if (kIsWeb) {
          if (remaining == 1) {
            final single = await picker.pickImage(source: ImageSource.gallery);
            files = single == null ? const [] : [single];
          } else {
            List<XFile> multi;
            try {
              multi = await picker.pickMultiImage();
            } catch (_) {
              final single = await picker.pickImage(source: ImageSource.gallery);
              multi = single == null ? const [] : [single];
            }
            files = multi;
          }
        } else if (remaining == 1) {
          final single = await picker.pickImage(
            source: ImageSource.gallery,
            imageQuality: 85,
            maxWidth: 1600,
          );
          files = single == null ? const [] : [single];
        } else {
          files = await picker.pickMultiImage(
            imageQuality: 85,
            maxWidth: 1600,
            limit: remaining,
          );
        }
        if (!mounted || files.isEmpty) return;
        final targets = files.take(remaining).toList(growable: false);
        updateLoading(
          AppStrings.t(
            'Preparing ${targets.length} photo(s)...',
            'กำลังโหลดรูป 1/${targets.length}...',
            'Menyediakan ${targets.length} foto...',
          ),
        );
        picked = <CapturedPhoto>[];
        for (var i = 0; i < targets.length; i++) {
          final file = targets[i];
          updateLoading(
            AppStrings.t(
              'Loading photo ${i + 1}/${targets.length}...',
              'กำลังโหลดรูป ${i + 1}/${targets.length}...',
              'Memuatkan foto ${i + 1}/${targets.length}...',
            ),
          );
          final bytes = await file.readAsBytes();
          if (bytes.isEmpty) continue;
          final rawMime = file.mimeType?.trim().toLowerCase() ?? '';
          final lower = file.name.toLowerCase();
          final mimeType = rawMime.startsWith('image/')
              ? rawMime
              : lower.endsWith('.png')
                  ? 'image/png'
                  : lower.endsWith('.webp')
                      ? 'image/webp'
                      : 'image/jpeg';
          final filename = file.name.trim().isNotEmpty
              ? file.name.trim()
              : 'gallery_${DateTime.now().millisecondsSinceEpoch}.jpg';
          picked.add(
            CapturedPhoto(
              bytes: bytes,
              fileName: filename,
              mimeType: mimeType,
            ),
          );
        }
      }
      if (!mounted || picked.isEmpty) return;
      updateLoading(
        AppStrings.t(
          'Attaching ${picked.length} photo(s)...',
          'กำลังแนบรูป 1/${picked.length}...',
          'Melampirkan ${picked.length} foto...',
        ),
      );
      await _attachPickedPhotos(picked, onProgress: updateLoading);
      if (mounted) {
        updateLoading(
          AppStrings.t(
            'Rendering photos...',
            'กำลังแสดงผลรูปภาพ...',
            'Memaparkan foto...',
          ),
        );
        await WidgetsBinding.instance.endOfFrame.timeout(
          const Duration(milliseconds: 200),
          onTimeout: () {},
        );
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _error = AppStrings.t(
            'Unable to load photo(s) from device. Please try again.',
            'ไม่สามารถเลือกรูปจากในเครื่องได้ กรุณาลองใหม่',
            'Tidak dapat memuatkan foto dari peranti. Sila cuba lagi.',
          );
        });
      }
    } finally {
      closeLoading?.call();
      closeLoading = null;
    }
  }

  Future<void> _attachPickedPhotos(
    List<CapturedPhoto> picked, {
    void Function(String stage)? onProgress,
  }) async {
    final remaining = _maxPhotos - _photos.length;
    if (!mounted || remaining <= 0 || picked.isEmpty) return;
    final batch = picked.take(remaining).toList(growable: false);
    final savedEntries = <(CapturedPhoto, String?)>[];
    for (var i = 0; i < batch.length; i++) {
      final photo = batch[i];
      onProgress?.call(
        AppStrings.t(
          'Saving photo ${i + 1}/${batch.length}...',
          'กำลังบันทึกรูป ${i + 1}/${batch.length}...',
          'Menyimpan foto ${i + 1}/${batch.length}...',
        ),
      );
      String? path;
      if (!kIsWeb) {
        try {
          path = await LocalPhotoStore.save(const Uuid().v4(), photo);
        } catch (_) {
          if (mounted) {
            setState(() {
              _error = AppStrings.t(
                'Unable to save the photo. Please try again.',
                'บันทึกรูปไม่สำเร็จ กรุณาลองใหม่',
                'Tidak dapat menyimpan foto. Sila cuba lagi.',
              );
            });
          }
          return;
        }
      }
      if (!mounted) return;
      savedEntries.add((photo, path));
    }
    if (!mounted || savedEntries.isEmpty) return;
    setState(() {
      for (final (photo, path) in savedEntries) {
        if (_photos.length < _maxPhotos) {
          _photos.add(photo);
          if (path != null) {
            _photoPaths[photo] = path;
          }
        }
      }
      _error = null;
    });
    await _saveDraftNow();
  }

  Future<void> _confirmClearDraft() async {
    if (_submitting) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        key: const Key('confirm-clear-draft-dialog'),
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.surface),
        ),
        title: Text(
          AppStrings.t(
            'Clear Saved Draft?',
            'ล้างข้อความที่พิมพ์ค้างไว้?',
            'Padam Draf Tersimpan?',
          ),
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: AppColors.neutral,
          ),
        ),
        content: Text(
          AppStrings.t(
            'This will erase all text entered in this work report.',
            'ข้อความที่พิมพ์ไว้ทั้งหมดในรายงานนี้จะถูกลบออก',
            'Semua teks yang ditaip dalam laporan ini akan dipadamkan.',
          ),
          style: TextStyle(fontSize: 13.5, color: AppColors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(AppStrings.t('Cancel', 'ยกเลิก', 'Batal')),
          ),
          FilledButton(
            key: const Key('confirm-clear-draft-button'),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.error,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(AppStrings.t('Clear', 'ล้างข้อความ', 'Padam')),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      await _clearDraft();
    }
  }

  Future<bool> _confirmLeaveWithPhotos() async {
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        key: const Key('confirm-leave-report-dialog'),
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.surface),
        ),
        title: Text(
          AppStrings.t(
            'Discard Attached Photos?',
            'ออกโดยไม่ส่งรูปที่แนบไว้?',
            'Buang Foto Dilampirkan?',
          ),
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: AppColors.neutral,
          ),
        ),
        content: Text(
          AppStrings.t(
            'You have ${_photos.length} attached photo(s). Your text is auto-saved, but photos will be lost if you leave now.',
            'คุณแนบรูปไว้ ${_photos.length} รูป ข้อความจะถูกบันทึกไว้ให้อัตโนมัติ แต่รูปถ่ายจะหายไปหากออกตอนนี้',
            'Anda mempunyai ${_photos.length} foto dilampirkan. Teks disimpan secara automatik, tetapi foto akan hilang jika anda keluar sekarang.',
          ),
          style: TextStyle(fontSize: 13.5, color: AppColors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(AppStrings.t('Stay', 'อยู่ต่อ', 'Kekal')),
          ),
          FilledButton(
            key: const Key('confirm-leave-report-button'),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.error,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(AppStrings.t('Leave', 'ออกเลย', 'Keluar')),
          ),
        ],
      ),
    );
    return result == true;
  }

  void _removePhoto(int index) {
    if (_submitting || index < 0 || index >= _photos.length) return;
    HapticFeedback.selectionClick();
    final path = _photoPaths.remove(_photos[index]);
    setState(() {
      final removed = _photos.removeAt(index);
      _uploadedPhotoKeys.remove(removed);
    });
    _saveDraftNow();
    if (path != null) LocalPhotoStore.delete(path);
  }

  Future<void> _previewPhoto(int index) async {
    if (index < 0 || index >= _photos.length) return;
    final photo = _photos[index];
    final count = _photos.length;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    await Navigator.of(context).push(PageRouteBuilder<void>(
      opaque: false,
      barrierDismissible: true,
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      barrierColor: Colors.black.withValues(alpha: 0.88),
      transitionDuration: reduceMotion ? Duration.zero : const Duration(milliseconds: 360),
      reverseTransitionDuration: reduceMotion ? Duration.zero : const Duration(milliseconds: 250),
      transitionsBuilder: (_, animation, _, child) =>
          FadeTransition(opacity: animation, child: child),
      pageBuilder: (dlgCtx, _, _) => SafeArea(child: Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.65),
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                  ),
                  child: Text(
                    '${index + 1} / $count',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                ),
                const Spacer(),
                IconButton(
                  key: const Key('preview-delete-photo-button'),
                  tooltip: AppStrings.t(
                    'Delete photo',
                    'ลบรูปภาพ',
                    'Padam foto',
                  ),
                  onPressed: _submitting
                      ? null
                      : () {
                          Navigator.of(dlgCtx).pop();
                          _removePhoto(index);
                        },
                  icon: const Icon(
                    Icons.delete_outline_rounded,
                    color: Colors.redAccent,
                  ),
                ),
                IconButton(
                  tooltip: AppStrings.t('Close', 'ปิด', 'Tutup'),
                  onPressed: () => Navigator.of(dlgCtx).pop(),
                  icon: const Icon(Icons.close_rounded, color: Colors.white),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(context).height * 0.72,
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: InteractiveViewer(
                  minScale: 0.8,
                  maxScale: 4.0,
                  child: Hero(
                    tag: photo,
                    child: Image.memory(
                    photo.bytes,
                    fit: BoxFit.contain,
                    cacheWidth:
                        (MediaQuery.sizeOf(context).width *
                                MediaQuery.devicePixelRatioOf(context))
                            .round()
                            .clamp(400, 2048),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      )),
    ));
  }

  Future<void> _submit() async {
    if (_submitting || _attendancePhotosLoading) return;
    final desc = _descController.text.trim();
    if (desc.length < 5) {
      setState(() {
        _error = AppStrings.t(
          'Please describe the work completed (at least 5 characters).',
          'กรุณากรอกรายละเอียดงานที่ทำอย่างน้อย 5 ตัวอักษร',
          'Sila nyatakan kerja yang dilakukan (sekurang-kurangnya 5 aksara).',
        );
      });
      return;
    }

    if (_photos.length < _minPhotos) {
      HapticFeedback.heavyImpact();
      setState(() {
        _error = AppStrings.t(
          'Please attach at least $_minPhotos work photos before submitting.',
          'กรุณาแนบรูปภาพการทำงานอย่างน้อย $_minPhotos รูปก่อนส่งรายงาน',
          'Sila lampirkan sekurang-kurangnya $_minPhotos foto kerja sebelum menghantar.',
        );
      });
      return;
    }

    final jobCode = widget.session?.jobCode ?? widget.job?.jobCode ?? '-';
    final workTypeTuple = _workTypes.firstWhere(
      (t) => t.$1 == _workType,
      orElse: () => _workTypes.first,
    );
    final workTypeLabel = AppStrings.t(
      workTypeTuple.$2,
      workTypeTuple.$3,
      workTypeTuple.$4,
    );
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        key: const Key('confirm-submit-report-dialog'),
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.surface),
        ),
        title: Text(
          AppStrings.t(
            'Submit Work Report?',
            'ยืนยันส่งรายงานการทำงาน?',
            'Hantar Laporan Kerja?',
          ),
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: AppColors.neutral,
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '$jobCode · $workTypeLabel',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: AppColors.neutral,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              AppStrings.t(
                'Work photos: ${_photos.length}/$_maxPhotos',
                'รูปภาพการทำงาน: ${_photos.length}/$_maxPhotos รูป',
                'Foto kerja: ${_photos.length}/$_maxPhotos',
              ),
              style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
            ),
            if (widget.session != null)
              Text(
                AppStrings.t(
                  'Attendance photos: ${(_checkInPhotoKey != null ? 1 : 0) + (_checkOutPhotoKey != null ? 1 : 0)}/2',
                  'รูปเช็กอินและเช็กเอาต์: ${(_checkInPhotoKey != null ? 1 : 0) + (_checkOutPhotoKey != null ? 1 : 0)}/2 รูป',
                  'Foto kehadiran: ${(_checkInPhotoKey != null ? 1 : 0) + (_checkOutPhotoKey != null ? 1 : 0)}/2',
                ),
                style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
              ),
            if (widget.session != null && _dailyScanPhotoCount > 0)
              Text(
                AppStrings.t(
                  'Daily scan photos: $_dailyScanPhotoCount/4',
                  'รูปลงเวลา 4 ช่วง: $_dailyScanPhotoCount/4 รูป',
                  'Foto imbas harian: $_dailyScanPhotoCount/4',
                ),
                style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
              ),
          ],
        ),
        actions: [
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.neutral,
                    side: BorderSide(color: AppColors.cardBorder),
                    minimumSize: const Size(0, 44),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                    ),
                  ),
                  onPressed: () => Navigator.of(ctx).pop(false),
                  child: Text(
                    AppStrings.t('Cancel', 'กลับไปแก้ไข', 'Batal'),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton(
                  key: const Key('confirm-submit-report-button'),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.neutral,
                    foregroundColor: AppColors.onNeutral,
                    minimumSize: const Size(0, 44),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                    ),
                  ),
                  onPressed: () => Navigator.of(ctx).pop(true),
                  child: Text(
                    AppStrings.t('Submit', 'ยืนยันส่ง', 'Hantar'),
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted || _submitting) return;

    HapticFeedback.mediumImpact();
    final submitSw = Stopwatch()..start();
    setState(() {
      _submitting = true;
      _uploadProgress = 0.20;
      _error = null;
      _submitStageLabel = AppStrings.t(
        'Preparing report…',
        'กำลังเตรียมรายงาน…',
        'Menyediakan laporan…',
      );
    });
    if (!await _saveDraftNow()) {
      if (mounted) {
        setState(() {
          _submitting = false;
          _uploadProgress = 0.0;
          _submitStageLabel = null;
          _error = AppStrings.t(
            'Could not save your draft. Please try again before submitting.',
            'บันทึกแบบร่างไม่สำเร็จ กรุณาลองใหม่ก่อนส่งรายงาน',
          );
        });
      }
      return;
    }
    if (!mounted) return;

    try {
      final seenKeys = <String>{};
      final uploadedPhotoKeys = <String>[];
      void addUniqueKey(String? key) {
        if (key != null && key.isNotEmpty && seenKeys.add(key)) {
          uploadedPhotoKeys.add(key);
        }
      }

      addUniqueKey(_checkInPhotoKey);
      addUniqueKey(_checkOutPhotoKey);
      for (final code in _dailyScanOrder) {
        addUniqueKey(_dailyScanPhotoKeys[code]);
      }
      for (var i = 0; i < _photos.length; i++) {
        final photo = _photos[i];
        final cached = _uploadedPhotoKeys[photo];
        if (cached == null && mounted) {
          setState(() {
            _submitStageLabel = AppStrings.t(
              'Uploading photo ${i + 1}/${_photos.length}...',
              'กำลังอัปโหลดรูป ${i + 1}/${_photos.length}...',
              'Memuat naik foto ${i + 1}/${_photos.length}...',
            );
          });
        }
        final storageKey =
            cached ??
            await AttendanceService.uploadAttendancePhoto(
              photo,
              const Uuid().v4(),
              technicianReport: true,
            );
        _uploadedPhotoKeys[photo] = storageKey;
        if (!await _saveDraftNow()) {
          throw StateError('Unable to save uploaded photo state.');
        }
        uploadedPhotoKeys.add(storageKey);
        if (mounted) {
          setState(() {
            _uploadProgress = 0.25 + 0.45 * ((i + 1) / _photos.length);
          });
        }
      }

      if (mounted) {
        setState(() {
          _uploadProgress = 0.72;
          _submitStageLabel = AppStrings.t(
            'Submitting report to server...',
            'กำลังส่งรายงานไปยังระบบ...',
            'Menghantar laporan ke pelayan...',
          );
        });
      }

      await TechnicianService.submitReport(
        sessionId: widget.session?.id ?? '',
        jobStatusAtCheckout: widget.session?.jobStatusAtCheckout,
        workOrderId: (widget.job?.jobSource ?? widget.session?.jobSource) == 'scheduled_job'
            ? null : (widget.job?.id ?? widget.session?.jobId),
        scheduledJobId: (widget.job?.jobSource ?? widget.session?.jobSource) == 'scheduled_job'
            ? (widget.job?.id ?? widget.session?.jobId) : null,
        projectId: widget.job?.projectId,
        workDescription: () {
          final lateMins = widget.session?.reportLateMinutes() ?? 0;
          if (lateMins <= 0) return desc;
          return '$desc\n\n[ส่งรายงานช้า / Late Report: +$lateMins min (เกินกำหนด 07:00 น.)]';
        }(),
        workType: _workType,
        findings: _findingsController.text.trim().isEmpty
            ? null
            : _findingsController.text.trim(),
        recommendations: _recommendController.text.trim().isEmpty
            ? null
            : _recommendController.text.trim(),
        photos: uploadedPhotoKeys,
      );
      if (!mounted) return;
      await _clearSubmittedDraft();
      if (!mounted) return;
      final animatePace =
          !MediaQuery.disableAnimationsOf(context) &&
          !WidgetsBinding.instance.runtimeType.toString().contains('Test');
      if (animatePace) {
        final minWaveMs = 900 - submitSw.elapsedMilliseconds;
        if (minWaveMs > 0) {
          await Future<void>.delayed(Duration(milliseconds: minWaveMs));
        }
      }
      if (!mounted) return;
      if (AppPreferencesService.hapticsEnabled) HapticFeedback.lightImpact();
      setState(() {
        _uploadProgress = 1.0;
        _submitStageLabel = AppStrings.t(
          'Report submitted ✓',
          'ส่งรายงานสำเร็จแล้ว ✓',
          'Laporan dihantar ✓',
        );
      });
      if (animatePace) {
        await Future<void>.delayed(const Duration(milliseconds: 1000));
      }
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _reportVerificationPending = e is ReportVerificationPendingException;
        _error = e is ReportVerificationPendingException
            ? AppStrings.t(
                'Report status could not be confirmed. Your draft is saved. Check the status before submitting again.',
                'ยังยืนยันสถานะรายงานไม่ได้ บันทึกแบบร่างไว้แล้ว กรุณาตรวจสอบสถานะก่อนส่งซ้ำ',
                'Status laporan belum dapat disahkan. Draf anda telah disimpan.',
              )
            : AppStrings.friendlyError(e);
        _submitting = false;
        _uploadProgress = 0.0;
        _submitStageLabel = null;
      });
    }
  }

  Future<void> _clearSubmittedDraft() async {
    unawaited(WorkTimerNotificationService.cancelPendingReportReminder());
    _draftDebounce?.cancel();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_draftKey);
      for (final path in _photoPaths.values) {
        await LocalPhotoStore.delete(path);
      }
    } catch (_) {}
  }

  Widget _attendancePhotoTile(
    String label,
    String? keyValue,
    Key key, {
    bool compact = false,
  }) {
    final token = _photoToken;
    final url = keyValue == null
        ? null
        : '${AuthService.baseUrl}/storage/files/${keyValue.split('/').map(Uri.encodeComponent).join('/')}';
    final imageChild = url == null || token == null || token.isEmpty
        ? _attendancePhotoPlaceholder(
            _attendancePhotosFailed || url != null
                ? AppStrings.t('Unable to load photo', 'โหลดรูปไม่สำเร็จ', 'Foto gagal dimuatkan')
                : AppStrings.t('Photo unavailable', 'ไม่มีรูปภาพ', 'Foto tidak tersedia'),
            compact: compact,
          )
        : Image.network(
            url,
            headers: {'Authorization': 'Bearer $token'},
            fit: BoxFit.cover,
            semanticLabel: label,
            errorBuilder: (_, _, _) => _attendancePhotoPlaceholder(
              AppStrings.t('Unable to load photo', 'โหลดรูปไม่สำเร็จ', 'Foto gagal dimuatkan'),
              compact: compact,
            ),
          );
    return Expanded(
      child: Column(
        key: key,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: compact ? 10 : 12.5,
              color: AppColors.neutral,
            ),
          ),
          SizedBox(height: compact ? 5 : 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(compact ? 10 : AppRadius.input),
            child: compact
                ? SizedBox(width: double.infinity, height: 74, child: imageChild)
                : AspectRatio(aspectRatio: 1.35, child: imageChild),
          ),
        ],
      ),
    );
  }

  Widget _attendancePhotoPlaceholder(String label, {bool compact = false}) => Container(
    color: AppColors.primary,
    padding: EdgeInsets.symmetric(horizontal: compact ? 4 : 8),
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(
          Icons.image_not_supported_outlined,
          size: compact ? 18 : 24,
          color: AppColors.textSecondary,
        ),
        SizedBox(height: compact ? 3 : 6),
        Text(
          compact ? '—' : label,
          maxLines: compact ? 1 : 2,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: AppColors.textSecondary,
            fontSize: compact ? 10 : 12,
          ),
        ),
      ],
    ),
  );

  Future<void> _checkPendingReport() async {
    final sessionId = widget.session?.id ?? '';
    final jobId = widget.job?.id ?? widget.session?.jobId ?? '';
    if (sessionId.isEmpty || jobId.isEmpty || _submitting) return;
    setState(() {
      _submitting = true;
      _submitStageLabel = AppStrings.t('Checking report status...', 'กำลังตรวจสอบสถานะรายงาน...', 'Menyemak status laporan...');
    });
    final status = await TechnicianService.checkReportSubmission(sessionId: sessionId, scheduledJobId: jobId);
    if (!mounted) return;
    setState(() {
      _submitting = false;
      _submitStageLabel = null;
    });
    if (status == ReportVerificationStatus.submitted) {
      final finish = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(AppStrings.t('Report found', 'พบรายงานแล้ว', 'Laporan ditemui')),
          content: Text(AppStrings.t(
            'The report is already submitted. Finish this report and remove the local draft?',
            'รายงานถูกส่งแล้ว ต้องการจบขั้นตอนและลบแบบร่างในเครื่องหรือไม่',
            'Laporan telah dihantar. Selesaikan laporan dan padam draf setempat?',
          )),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: Text(AppStrings.t('Cancel', 'ยกเลิก', 'Batal'))),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(AppStrings.t('Finish', 'จบขั้นตอน', 'Selesai'))),
          ],
        ),
      );
      if (finish != true || !mounted) return;
      await _clearSubmittedDraft();
      if (mounted) Navigator.of(context).pop(true);
      return;
    }
    if (status != ReportVerificationStatus.notFound) {
      setState(() => _error = status == ReportVerificationStatus.otherReport
          ? AppStrings.t('A report exists in another status. Please contact your administrator.', 'พบรายงานสถานะอื่น กรุณาติดต่อผู้ดูแลระบบ', 'Laporan berstatus lain ditemui. Hubungi pentadbir.')
          : AppStrings.t('Unable to check the report. Please try again later.', 'ตรวจสอบรายงานไม่สำเร็จ กรุณาลองอีกครั้งภายหลัง', 'Gagal menyemak laporan. Cuba lagi nanti.'));
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(AppStrings.t('Report not found', 'ไม่พบรายงาน', 'Laporan tidak ditemui')),
        content: Text(AppStrings.t(
          'The report is not visible yet. Ask the administrator to confirm it was not received before enabling another submission.',
          'ยังไม่พบรายงาน กรุณาให้ผู้ดูแลระบบยืนยันว่าไม่ได้รับรายงานก่อนเปิดให้ส่งอีกครั้ง',
          'Laporan belum ditemui. Sahkan dengan pentadbir bahawa laporan tidak diterima sebelum menghantar semula.',
        )),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(AppStrings.t('Cancel', 'ยกเลิก', 'Batal'))),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(AppStrings.t('Administrator confirmed', 'ผู้ดูแลยืนยันแล้ว', 'Pentadbir mengesahkan'))),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      _submitting = true;
      _submitStageLabel = AppStrings.t('Checking report status...', 'กำลังตรวจสอบสถานะรายงาน...', 'Menyemak status laporan...');
    });
    final cleared = await TechnicianService.clearPendingReportAfterConfirmation(sessionId: sessionId, scheduledJobId: jobId);
    if (!mounted) return;
    setState(() {
      _submitting = false;
      _submitStageLabel = null;
      _reportVerificationPending = !cleared;
      _error = cleared
          ? AppStrings.t('You can submit the report again.', 'สามารถส่งรายงานอีกครั้งได้แล้ว', 'Anda boleh menghantar laporan sekali lagi.')
          : AppStrings.t('The status changed or could not be checked. Please check again.', 'สถานะเปลี่ยนหรือยังตรวจสอบไม่ได้ กรุณาตรวจสอบอีกครั้ง', 'Status berubah atau tidak dapat disemak. Cuba lagi.');
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.session;
    final j = widget.job;
    final jobCode = s?.jobCode ?? j!.jobCode;
    final jobTitle = s?.jobTitle ?? j!.title;
    final vesselName = s?.vesselName ?? j?.vesselName;
    final hasDraftContent =
        _photos.isNotEmpty ||
        _descController.text.trim().isNotEmpty ||
        _findingsController.text.trim().isNotEmpty ||
        _recommendController.text.trim().isNotEmpty;

    final reportHeader = AmbientPanel(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (s != null)
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 10,
                vertical: 4,
              ),
              decoration: BoxDecoration(
                color: AppColors.warning.withValues(alpha: 0.25),
                borderRadius: BorderRadius.circular(AppRadius.pill),
                border: Border.all(
                  color: AppColors.warning.withValues(alpha: 0.8),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.assignment_late_outlined,
                    size: 13,
                    color: Colors.amber.shade200,
                  ),
                  const SizedBox(width: 5),
                  Flexible(
                    child: Text(
                    AppStrings.t(
                      'REQUIRED BEFORE NEXT JOB',
                      'ต้องส่งรายงานก่อนเริ่มงานถัดไป',
                      'WAJIB SEBELUM KERJA SETERUSNYA',
                    ),
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      color: Colors.amber.shade100,
                    ),
                    ),
                  ),
                ],
              ),
            )
          else
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 10,
                vertical: 4,
              ),
              decoration: BoxDecoration(
                color: AppColors.secondary.withValues(alpha: 0.22),
                borderRadius: BorderRadius.circular(AppRadius.pill),
                border: Border.all(color: AppColors.secondary),
              ),
              child: Text(
                AppStrings.t(
                  'WORK REPORT',
                  'รายงานการทำงาน',
                  'LAPORAN KERJA',
                ),
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  color: AppColors.secondary,
                ),
              ),
            ),
          const SizedBox(height: 10),
          Text(
            jobCode,
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: Colors.white,
            ),
          ),
          if (vesselName != null && vesselName.isNotEmpty) ...[
            const SizedBox(height: 4),
            Row(
              children: [
                Icon(
                  Icons.directions_boat_rounded,
                  size: 14,
                  color: AppColors.secondary,
                ),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(
                    vesselName,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.secondary,
                    ),
                  ),
                ),
              ],
            ),
          ],
          if (jobTitle.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              jobTitle,
              style: TextStyle(
                fontSize: 14,
                color: AppColors.onNeutralMuted,
              ),
            ),
          ],
          if (s != null) ...[
            const SizedBox(height: 8),
            Text(
              '${_fmtTime(s.checkInAt)} → ${_fmtTime(s.checkOutAt)}'
              '${s.durationMinutes != null ? ' · ${s.durationMinutes!.round()} min' : ''}',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: AppColors.secondary,
              ),
            ),
          ],
        ],
      ),
    );
    return PopScope(
      canPop: !_submitting && !hasDraftContent,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop || _submitting) return;
        final nav = Navigator.of(context);
        if (kIsWeb && _photos.isNotEmpty) {
          final leave = await _confirmLeaveWithPhotos();
          if (!leave || !mounted) return;
        }
        await _saveDraftNow();
        if (mounted) nav.pop(false);
      },
      child: Scaffold(
      backgroundColor: AppColors.primary,
      appBar: AppBar(
        automaticallyImplyLeading: true,
        backgroundColor: AppColors.primary,
        elevation: 0,
        title: Text(
          AppStrings.t(
            'Work Report',
            'เขียนรายงานการทำงาน',
            'Laporan Kerja',
          ),
          style: TextStyle(
            color: AppColors.neutral,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
      body: SafeArea(
        child: Stack(children: [Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (s != null && !MediaQuery.disableAnimationsOf(context))
                      Hero(
                        tag: 'work-report-header-${s.id}',
                        flightShuttleBuilder: (_, animation, direction, from, to) {
                          final panel = direction == HeroFlightDirection.push ? to : from;
                          return SingleChildScrollView(
                            primary: false,
                            physics: const NeverScrollableScrollPhysics(),
                            child: (panel.widget as Hero).child,
                          );
                        },
                        child: Material(color: Colors.transparent, child: reportHeader),
                      )
                    else
                      reportHeader,
                    const SizedBox(height: 16),
                    if (s != null) ...[
                      _ReportDeadlineBanner(session: s),
                      const SizedBox(height: 12),
                    ],
                    if (_error != null) ...[
                      StatusBanner(
                        variant: StatusVariant.error,
                        message: _error!,
                      ),
                      const SizedBox(height: 12),
                    ],
                    if (_reportVerificationPending)
                      TextButton(
                        onPressed: _submitting ? null : _checkPendingReport,
                        child: Text(AppStrings.t('Check report status', 'ตรวจสอบสถานะรายงาน', 'Semak status laporan')),
                      ),
                    if (_draftRestored) ...[
                      Container(
                        key: const Key('report-draft-restored-banner'),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.secondary.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(AppRadius.input),
                          border: Border.all(
                            color: AppColors.secondary.withValues(alpha: 0.45),
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.restore_rounded,
                              size: 18,
                              color: AppColors.neutral,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                AppStrings.t(
                                  'Restored your saved draft',
                                  'กู้คืนข้อความที่พิมพ์ค้างไว้แล้ว',
                                  'Draf tersimpan dipulihkan',
                                ),
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.neutral,
                                ),
                              ),
                            ),
                            TextButton(
                              onPressed: _submitting ? null : _confirmClearDraft,
                              style: TextButton.styleFrom(
                                minimumSize: const Size(0, 32),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                ),
                              ),
                              child: Text(
                                AppStrings.t('Clear', 'ล้าง', 'Padam'),
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.neutral,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    _sectionCard(
                      icon: Icons.category_outlined,
                      title: AppStrings.t(
                        'WORK TYPE',
                        'ประเภทงานที่ทำ',
                        'JENIS KERJA',
                      ),
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final t in _workTypes)
                            ChoiceChip(
                              label: Text(AppStrings.t(t.$2, t.$3, t.$4)),
                              selected: _workType == t.$1,
                              onSelected: _submitting
                                  ? null
                                  : (_) {
                                      setState(() => _workType = t.$1);
                                      _scheduleSaveDraft();
                                    },
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    _sectionCard(
                      icon: Icons.description_outlined,
                      title: AppStrings.t(
                        'WORK SUMMARY *',
                        'รายละเอียดงานที่ทำ *',
                        'RINGKASAN KERJA *',
                      ),
                      child: TextField(
                        key: const Key('report-description-field'),
                        controller: _descController,
                        enabled: !_submitting,
                        maxLines: 4,
                        textInputAction: TextInputAction.newline,
                        decoration: InputDecoration(
                          hintText: AppStrings.t(
                            'Describe what you inspected, repaired, or completed...',
                            'ระบุสิ่งที่ทำ ตรวจเช็ค ซ่อมแซม หรือความคืบหน้าของงาน...',
                            'Nyatakan apa yang diperiksa, dibaiki atau disiapkan...',
                          ),
                          filled: true,
                          fillColor: AppColors.primary,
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
                    ),
                    const SizedBox(height: 12),
                    if (widget.session != null) ...[
                      Builder(
                        builder: (_) {
                          final checkInKey =
                              _checkInPhotoKey ?? _dailyScanPhotoKeys['morning_in'];
                          final lunchOutKey = _dailyScanPhotoKeys['lunch_out'];
                          final afternoonInKey = _dailyScanPhotoKeys['afternoon_in'];
                          final checkOutKey =
                              _checkOutPhotoKey ?? _dailyScanPhotoKeys['leave'];
                          final slots =
                              <({String label, String? keyValue, Key widgetKey})>[
                            if ((checkInKey != null && checkInKey.isNotEmpty) ||
                                _attendancePhotosFailed)
                              (
                                label: AppStrings.t(
                                  'Check-in',
                                  'เช็กอิน',
                                  'Daftar masuk',
                                ),
                                keyValue: checkInKey,
                                widgetKey: const Key('report-check-in-photo'),
                              ),
                            if (lunchOutKey != null && lunchOutKey.isNotEmpty)
                              (
                                label: AppStrings.t(
                                  'Lunch Out',
                                  'พักเที่ยง',
                                  'Rehat Tengah Hari',
                                ),
                                keyValue: lunchOutKey,
                                widgetKey: const Key('report-scan-lunch_out'),
                              ),
                            if (afternoonInKey != null &&
                                afternoonInKey.isNotEmpty)
                              (
                                label: AppStrings.t(
                                  'Afternoon In',
                                  'เข้างานบ่าย',
                                  'Masuk Petang',
                                ),
                                keyValue: afternoonInKey,
                                widgetKey: const Key('report-scan-afternoon_in'),
                              ),
                            if ((checkOutKey != null && checkOutKey.isNotEmpty) ||
                                _attendancePhotosFailed)
                              (
                                label: AppStrings.t(
                                  'Check-out',
                                  'เช็กเอาต์',
                                  'Daftar keluar',
                                ),
                                keyValue: checkOutKey,
                                widgetKey: const Key('report-check-out-photo'),
                              ),
                          ];
                          final photoCount4 = [
                            checkInKey,
                            lunchOutKey,
                            afternoonInKey,
                            checkOutKey,
                          ].where((k) => k != null && k.isNotEmpty).length;
                          return _sectionCard(
                            icon: Icons.how_to_reg_outlined,
                            title: AppStrings.t(
                              'CHECK-IN & ATTENDANCE PHOTOS ($photoCount4/4)',
                              'รูปเช็กอิน-เช็กเอาต์และลงเวลา ($photoCount4/4)',
                              'FOTO DAFTAR MASUK & KEHADIRAN ($photoCount4/4)',
                            ),
                            child: Column(
                              key: const Key('report-daily-attendance-photos-section'),
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                if (_attendancePhotosLoading)
                                  const Center(child: CircularProgressIndicator())
                                else if (slots.isEmpty)
                                  Text(
                                    AppStrings.t(
                                      'No check-in or attendance photos recorded yet.',
                                      'ยังไม่มีรูปเช็กอินหรือรูปลงเวลาในช่วงนี้',
                                      'Tiada foto daftar masuk atau kehadiran lagi.',
                                    ),
                                    style: TextStyle(
                                      color: AppColors.textSecondary,
                                      fontSize: 12.5,
                                    ),
                                  )
                                else ...[
                                  for (var i = 0; i < slots.length; i += 2) ...[
                                    if (i > 0) const SizedBox(height: 10),
                                    Row(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        _attendancePhotoTile(
                                          slots[i].label,
                                          slots[i].keyValue,
                                          slots[i].widgetKey,
                                        ),
                                        const SizedBox(width: 12),
                                        if (i + 1 < slots.length)
                                          _attendancePhotoTile(
                                            slots[i + 1].label,
                                            slots[i + 1].keyValue,
                                            slots[i + 1].widgetKey,
                                          )
                                        else
                                          const Expanded(child: SizedBox()),
                                      ],
                                    ),
                                  ],
                                ],
                                if (!_attendancePhotosLoading &&
                                    (_checkInPhotoKey == null ||
                                        _checkOutPhotoKey == null))
                                  TextButton.icon(
                                    onPressed: _submitting
                                        ? null
                                        : _loadAttendancePhotos,
                                    icon: const Icon(Icons.refresh_rounded),
                                    label: Text(
                                      AppStrings.t(
                                        'Check photos again',
                                        'ตรวจสอบรูปอีกครั้ง',
                                        'Semak foto lagi',
                                      ),
                                    ),
                                  ),
                                const SizedBox(height: 8),
                                Text(
                                  AppStrings.t(
                                    'Only available photos are shown with their period label and attached to this report.',
                                    'แสดงเฉพาะรูปที่มีจริงพร้อมระบุช่วงเวลา และแนบส่งไปพร้อมรายงานนี้',
                                    'Hanya foto yang tersedia dipaparkan dengan label waktu dan dilampirkan pada laporan ini.',
                                  ),
                                  style: TextStyle(
                                    color: AppColors.textSecondary,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: 12),
                    ],
                    _sectionCard(
                      icon: Icons.photo_library_outlined,
                      title: AppStrings.t(
                        'WORK PHOTOS * (${_photos.length}/$_maxPhotos · MIN $_minPhotos)',
                        'รูปภาพการทำงาน * (${_photos.length}/$_maxPhotos · ขั้นต่ำ $_minPhotos รูป)',
                        'FOTO KERJA * (${_photos.length}/$_maxPhotos · MIN $_minPhotos)',
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (_photos.length < _minPhotos) ...[
                            Container(
                              key: const Key('report-photo-required-hint'),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 9,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.warningContainer,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: AppColors.warning.withValues(alpha: 0.4),
                                ),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.add_a_photo_outlined,
                                    size: 16,
                                    color: AppColors.warning,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      AppStrings.t(
                                        'Required: attach at least $_minPhotos photos before submitting (${_photos.length}/$_minPhotos).',
                                        'บังคับแนบรูปภาพอย่างน้อย $_minPhotos รูปก่อนส่งรายงาน (${_photos.length}/$_minPhotos)',
                                        'Wajib: lampirkan sekurang-kurangnya $_minPhotos foto (${_photos.length}/$_minPhotos).',
                                      ),
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.onWarningContainer,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 10),
                          ],
                          if (_photos.isNotEmpty) ...[
                            SizedBox(
                              height: 92,
                              child: ListView.separated(
                                scrollDirection: Axis.horizontal,
                                itemCount: _photos.length,
                                separatorBuilder: (_, _) =>
                                    const SizedBox(width: 10),
                                itemBuilder: (_, i) => TweenAnimationBuilder<double>(
                                  key: ValueKey(_photos[i]),
                                  tween: Tween<double>(begin: 0.82, end: 1.0),
                                  duration:
                                      (MediaQuery.maybeDisableAnimationsOf(
                                            context,
                                          ) ??
                                          false)
                                      ? Duration.zero
                                      : const Duration(milliseconds: 220),
                                  curve: Curves.easeOutBack,
                                  builder: (context, value, child) => Opacity(
                                    opacity: value.clamp(0.0, 1.0),
                                    child: Transform.scale(
                                      scale: value,
                                      child: child,
                                    ),
                                  ),
                                  child: Stack(
                                    clipBehavior: Clip.none,
                                    children: [
                                      GestureDetector(
                                        key: Key('report-photo-thumb-$i'),
                                        onTap: () => _previewPhoto(i),
                                        child: Hero(
                                          tag: _photos[i],
                                          child: ClipRRect(
                                          borderRadius:
                                              BorderRadius.circular(14),
                                          child: Image.memory(
                                            _photos[i].bytes,
                                            width: 92,
                                            height: 92,
                                            fit: BoxFit.cover,
                                            cacheWidth:
                                                (92 *
                                                        MediaQuery.devicePixelRatioOf(
                                                          context,
                                                        ))
                                                    .round()
                                                    .clamp(92, 400),
                                          ),
                                          ),
                                        ),
                                      ),
                                      Positioned(
                                        top: 4,
                                        right: 4,
                                        child: GestureDetector(
                                          onTap: () => _removePhoto(i),
                                          child: Container(
                                            width: 24,
                                            height: 24,
                                            decoration: BoxDecoration(
                                              color: Colors.black.withValues(
                                                alpha: 0.7,
                                              ),
                                              shape: BoxShape.circle,
                                            ),
                                            child: const Icon(
                                              Icons.close_rounded,
                                              size: 14,
                                              color: Colors.white,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                          ],
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton.icon(
                                  key: const Key('add-report-photo-button'),
                                  onPressed:
                                      (_submitting ||
                                          _photos.length >= _maxPhotos)
                                      ? null
                                      : _addPhoto,
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: AppColors.neutral,
                                    side: BorderSide(
                                      color: AppColors.secondary.withValues(
                                        alpha: 0.7,
                                      ),
                                    ),
                                    backgroundColor: AppColors.secondary
                                        .withValues(alpha: 0.08),
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 12,
                                      horizontal: 8,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(
                                        AppRadius.input,
                                      ),
                                    ),
                                  ),
                                  icon: Icon(
                                    Icons.add_a_photo_outlined,
                                    size: 18,
                                    color: AppColors.neutral,
                                  ),
                                  label: Text(
                                    _photos.length >= _maxPhotos
                                        ? AppStrings.t(
                                            'Max $_maxPhotos',
                                            'ครบ $_maxPhotos รูป',
                                            'Maks $_maxPhotos',
                                          )
                                        : AppStrings.t(
                                            'Take Photo',
                                            'ถ่ายรูป',
                                            'Ambil Foto',
                                          ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: WebPhotoPickerOverlay(
                                  enabled:
                                      !_submitting &&
                                      _photos.length < _maxPhotos,
                                  multiple: true,
                                  maxCount: _maxPhotos - _photos.length,
                                  onPhotosPicked: _handleWebPickedPhotos,
                                  onError: (_) {
                                    if (!mounted) return;
                                    setState(() {
                                      _error = AppStrings.t(
                                        'Unable to load photo(s) from device. Please try again.',
                                        'ไม่สามารถเลือกรูปจากในเครื่องได้ กรุณาลองใหม่',
                                        'Tidak dapat memuatkan foto dari peranti. Sila cuba lagi.',
                                      );
                                    });
                                  },
                                  child: OutlinedButton.icon(
                                    key: const Key('pick-report-gallery-button'),
                                    onPressed:
                                        (_submitting ||
                                            _photos.length >= _maxPhotos)
                                        ? null
                                        : _pickFromGallery,
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: AppColors.neutral,
                                      side: BorderSide(
                                        color: AppColors.cardBorder,
                                      ),
                                      backgroundColor: AppColors.surface,
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 12,
                                        horizontal: 8,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(
                                          AppRadius.input,
                                        ),
                                      ),
                                    ),
                                    icon: Icon(
                                      Icons.photo_library_outlined,
                                      size: 18,
                                      color: AppColors.neutral,
                                    ),
                                    label: Text(
                                      AppStrings.t(
                                        'From Device',
                                        'เลือกจากเครื่อง',
                                        'Dari Peranti',
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    _sectionCard(
                      icon: Icons.build_outlined,
                      title: AppStrings.t(
                        'PROBLEMS / ISSUES ENCOUNTERED',
                        'ปัญหาที่พบระหว่างทำงาน',
                        'MASALAH / ISU YANG DIHADAPI',
                      ),
                      child: TextField(
                        key: const Key('report-findings-field'),
                        controller: _findingsController,
                        enabled: !_submitting,
                        maxLines: 3,
                        textInputAction: TextInputAction.newline,
                        decoration: InputDecoration(
                          hintText: AppStrings.t(
                            'Describe any problems, faults, or missing parts encountered (leave blank if none)...',
                            'ระบุปัญหาที่เจอ อาการเสีย หรืออะไหล่ที่ขาดระหว่างทำงาน (เว้นว่างได้หากไม่มี)...',
                            'Nyatakan masalah, kerosakan atau alat ganti yang diperlukan (kosongkan jika tiada)...',
                          ),
                          filled: true,
                          fillColor: AppColors.primary,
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
                    ),
                    const SizedBox(height: 12),
                    _sectionCard(
                      icon: Icons.checklist_rounded,
                      title: AppStrings.t(
                        'NEXT STEPS / RECOMMENDATIONS (OPTIONAL)',
                        'งานค้างต่อ / ข้อเสนอแนะ (ไม่บังคับ)',
                        'CADANGAN / LANGKAH SETERUSNYA (PILIHAN)',
                      ),
                      child: TextField(
                        controller: _recommendController,
                        enabled: !_submitting,
                        maxLines: 2,
                        decoration: InputDecoration(
                          hintText: AppStrings.t(
                            'Remaining tasks for afternoon or next visit...',
                            'สิ่งที่ต้องทำต่อช่วงบ่ายหรือรอบถัดไป...',
                            'Tugasan berbaki untuk petang atau lawatan seterusnya...',
                          ),
                          filled: true,
                          fillColor: AppColors.primary,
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
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: SizedBox(
                width: double.infinity,
                height: 50,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      FilledButton.icon(
                        key: const Key('submit-technician-report-button'),
                        style: FilledButton.styleFrom(
                          backgroundColor: (_submitting && _uploadProgress >= 1.0)
                              ? AppColors.success
                              : AppColors.neutral,
                          foregroundColor: (_submitting && _uploadProgress >= 1.0)
                              ? Colors.white
                              : AppColors.onNeutral,
                          disabledBackgroundColor:
                              (_submitting && _uploadProgress >= 1.0)
                                  ? AppColors.success
                                  : null,
                          disabledForegroundColor:
                              (_submitting && _uploadProgress >= 1.0)
                                  ? Colors.white
                                  : null,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(AppRadius.pill),
                          ),
                        ),
                        onPressed: _submitting || _attendancePhotosLoading ? null : _submit,
                        icon: _submitting
                            ? (_uploadProgress >= 1.0
                                  ? const Icon(
                                      Icons.check_circle_rounded,
                                      size: 18,
                                      color: Colors.white,
                                    )
                                  : SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: AppColors.onNeutral,
                                      ),
                                    ))
                            : const Icon(Icons.send_rounded, size: 18),
                        label: Text(
                          _submitting
                              ? (_submitStageLabel ??
                                    AppStrings.t(
                                      'Submitting Report...',
                                      'กำลังส่งรายงาน...',
                                      'Menghantar Laporan...',
                                    ))
                              : AppStrings.t(
                                  'Submit Work Report',
                                  'ส่งรายงานการทำงาน',
                                  'Hantar Laporan Kerja',
                                ),
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                      if (_submitting)
                        IgnorePointer(
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: AnimatedFractionallySizedBox(
                              duration: const Duration(milliseconds: 260),
                              curve: Curves.easeOutCubic,
                              widthFactor: _uploadProgress.clamp(0.0, 1.0),
                              heightFactor: 1.0,
                              child: Container(
                                color: AppColors.secondary.withValues(
                                  alpha: 0.28,
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
        if (_submitting) ...[
          const ModalBarrier(dismissible: false, color: Color(0x990B1B25)),
          Center(
            child: Container(
              key: const Key('report-submitting-overlay'),
              margin: const EdgeInsets.symmetric(horizontal: 32),
              padding: const EdgeInsets.all(28),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(AppRadius.hero),
              ),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                SizedBox(
                  width: 72,
                  height: 72,
                  child: AnimatedSwitcher(
                    duration: MediaQuery.disableAnimationsOf(context)
                        ? Duration.zero
                        : const Duration(milliseconds: 260),
                    transitionBuilder: (child, anim) => FadeTransition(
                      opacity: anim,
                      child: ScaleTransition(
                        scale: Tween<double>(
                          begin: 0.82,
                          end: 1.0,
                        ).animate(anim),
                        child: child,
                      ),
                    ),
                    child: _uploadProgress >= 1
                        ? Icon(
                            Icons.check_circle_rounded,
                            key: const ValueKey('report-upload-done'),
                            size: 62,
                            color: AppColors.success,
                          )
                        : Stack(
                            key: const ValueKey('report-upload-wave'),
                            alignment: Alignment.center,
                            children: [
                              MarinePortholeLoader(size: 72, progress: _uploadProgress.clamp(0.18, 0.95)),
                              Positioned.fill(
                                child: CircularProgressIndicator(
                                  value: _uploadProgress,
                                  color: AppColors.secondary,
                                  strokeWidth: 3,
                                  strokeCap: StrokeCap.round,
                                ),
                              ),
                              const AppLogo(size: 30),
                            ],
                          ),
                  ),
                ),
                const SizedBox(height: 20),
                Semantics(
                  liveRegion: true,
                  child: AnimatedSwitcher(
                    duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 300),
                    transitionBuilder: (child, animation) => FadeTransition(opacity: animation, child: SlideTransition(position: Tween<Offset>(begin: const Offset(0, 0.12), end: Offset.zero).animate(animation), child: child)),
                    child: Text(
                      _submitStageLabel ?? AppStrings.t('Sending report...', 'กำลังส่งรายงาน...', 'Menghantar laporan...'),
                      key: ValueKey(_submitStageLabel),
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppColors.neutral, fontSize: 17, fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(AppStrings.t('Please keep this screen open.', 'กรุณารอสักครู่', 'Sila tunggu sebentar.'),
                  textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSecondary)),
                const SizedBox(height: 20),
                ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                  child: LinearProgressIndicator(value: _uploadProgress, minHeight: 6, color: AppColors.secondary, backgroundColor: AppColors.cardBorder),
                ),
              ]),
            ),
          ),
        ],
        ]),
      ),
    ),
    );
  }

  Widget _sectionCard({required IconData icon, required String title, required Widget child}) =>
      Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.surface),
          border: Border.all(color: AppColors.cardBorder),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: AppColors.infoContainer,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: Icon(icon, size: 18, color: AppColors.onInfoContainer),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(child: Text(title, style: Theme.of(context).textTheme.titleMedium)),
              ],
            ),
            const SizedBox(height: 10),
            child,
          ],
        ),
      );
}

/// Self-contained deadline banner so its 30s ticker never rebuilds the form.
class _ReportDeadlineBanner extends StatefulWidget {
  const _ReportDeadlineBanner({required this.session});

  final TechnicianWorkSession session;

  @override
  State<_ReportDeadlineBanner> createState() => _ReportDeadlineBannerState();
}

class _ReportDeadlineBannerState extends State<_ReportDeadlineBanner> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  String _formatLateDuration(int minutes) {
    if (minutes < 60) {
      return AppStrings.t('$minutes min', '$minutes นาที', '$minutes minit');
    }
    final h = minutes ~/ 60;
    final m = minutes % 60;
    return AppStrings.t(
      '${h}h ${m}m ($minutes min)',
      '$h ชม. $m นาที ($minutes นาที)',
      '${h}j ${m}m ($minutes minit)',
    );
  }

  @override
  Widget build(BuildContext context) {
    final lateMinutes = widget.session.reportLateMinutes();
    if (lateMinutes > 0) {
      return Container(
        key: const Key('report-late-banner'),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        decoration: BoxDecoration(
          color: AppColors.error.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(AppRadius.input),
          border: Border.all(color: AppColors.error.withValues(alpha: 0.45)),
        ),
        child: Row(
          children: [
            Icon(Icons.timer_off_outlined, size: 20, color: AppColors.error),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                AppStrings.t(
                  'Overdue by ${_formatLateDuration(lateMinutes)} (past 07:00 deadline)',
                  'ส่งรายงานเกินกำหนด 07:00 น. แล้ว ${_formatLateDuration(lateMinutes)}',
                  'Lewat ${_formatLateDuration(lateMinutes)} (melepasi had 07:00)',
                ),
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.error,
                  height: 1.3,
                ),
              ),
            ),
          ],
        ),
      );
    }
    final remaining = widget.session.reportRemainingTime();
    if (remaining == null) return const SizedBox.shrink();
    final h = remaining.inHours;
    final m = remaining.inMinutes % 60;
    return Container(
      key: const Key('report-deadline-banner'),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: AppColors.warningContainer,
        borderRadius: BorderRadius.circular(AppRadius.input),
        border: Border.all(color: AppColors.warning.withValues(alpha: 0.45)),
      ),
      child: Row(
        children: [
          Icon(Icons.schedule_rounded, size: 20, color: AppColors.warning),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              AppStrings.t(
                'Submit before 07:00 tomorrow (${h}h ${m}m left)',
                'กรุณาส่งรายงานก่อน 07:00 น. วันถัดไป (เหลือ $h ชม. $m นาที)',
                'Hantar sebelum 07:00 esok (baki ${h}j ${m}m)',
              ),
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: AppColors.onWarningContainer,
                height: 1.3,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
