import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../l10n/app_strings.dart';
import '../models/captured_photo.dart';
import '../services/attendance_service.dart';
import '../services/language_service.dart';
import '../services/office_report_service.dart';
import '../services/theme_service.dart';
import '../theme/app_theme.dart';
import '../widgets/ambient_panel.dart';
import '../widgets/primary_action_button.dart';
import '../widgets/shimmer_box.dart';
import '../widgets/status_banner.dart';
import '../widgets/web_photo_picker_overlay.dart';

const TextStyle _readableTextStyle = TextStyle(
  fontFamily: 'IBMPlexSansThai',
  letterSpacing: 0.0,
);

class OfficeReportScreen extends StatefulWidget {
  const OfficeReportScreen({
    super.key,
    this.hasLeaveCheckout = false,
  });

  final bool hasLeaveCheckout;

  static const bool defaultEnabled = true;

  @visibleForTesting
  static bool? debugEnabledOverride;

  static bool get isEnabled => debugEnabledOverride ?? defaultEnabled;

  static DateTime Function() debugNowProvider = DateTime.now;

  @override
  State<OfficeReportScreen> createState() => _OfficeReportScreenState();
}

class _OfficeReportScreenState extends State<OfficeReportScreen> {
  static const int _maxPhotos = 5;

  final TextEditingController _controller = TextEditingController();
  final List<CapturedPhoto> _photos = [];
  final Map<CapturedPhoto, String> _uploadedPhotoKeys = {};

  bool _loading = true;
  bool _submitting = false;
  bool _checkingStatus = false;
  bool _uncertainPending = false;
  bool _hasLeaveCheckout = false;
  String? _errorMessage;
  String? _successMessage;
  List<OfficeReportRecord> _reports = const [];
  OfficeReportRecord? _todaySubmitted;

  @override
  void initState() {
    super.initState();
    _hasLeaveCheckout = widget.hasLeaveCheckout;
    if (OfficeReportScreen.isEnabled) {
      _loadInitial();
    } else {
      _loading = false;
    }
  }

  @override
  void didUpdateWidget(covariant OfficeReportScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.hasLeaveCheckout && !_hasLeaveCheckout) {
      _hasLeaveCheckout = true;
    }
  }

  Future<bool> _detectTodayLeaveCheckout(String todayYmd) async {
    try {
      final date = DateTime.tryParse(todayYmd);
      if (date != null) {
        final scans = await AttendanceService.getMyScans(from: date, to: date);
        final hasLeaveScan = scans.any((scan) {
          final code = (scan['windowCode'] ?? scan['window_code'] ?? '')
              .toString()
              .trim()
              .toLowerCase();
          return code == 'leave';
        });
        if (hasLeaveScan) return true;
      }
      final today = await AttendanceService.fetchTodayAttendance();
      if (today != null) {
        if (today['hasCheckedOut'] == true || today['checkedOut'] == true) {
          return true;
        }
        for (final key in const [
          'checkOutTime',
          'check_out_time',
          'checkOutAt',
          'check_out_at',
          'leaveAt',
          'leave_at',
        ]) {
          final val = today[key]?.toString().trim() ?? '';
          if (val.isNotEmpty) return true;
        }
      }
    } catch (_) {
      // Offline or unmocked in unit tests — fall back to passed flag.
    }
    return false;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _loadInitial() async {
    setState(() {
      _loading = true;
      _errorMessage = null;
    });

    final draft = await OfficeReportService.loadDraft();
    final uncertain = await OfficeReportService.hasUncertainSubmission();
    if (!mounted) return;

    if (draft.isNotEmpty && _controller.text.isEmpty) {
      _controller.text = draft;
    }

    List<OfficeReportRecord> reports = const [];
    String? loadError;
    try {
      reports = await OfficeReportService.fetchMyOfficeReports();
    } on OfficeReportException catch (e) {
      loadError = _friendlyError(e);
    } on OfficeReportSubmissionPendingException catch (e) {
      loadError = e.message;
    } catch (e) {
      loadError = e.toString();
    }

    if (!mounted) return;
    final today = OfficeReportService.todayBangkokDate();
    OfficeReportRecord? todayDone;
    for (final r in reports) {
      if (r.workDate == today && r.isSubmitted) {
        todayDone = r;
        break;
      }
    }

    var resolvedLeaveCheckout = _hasLeaveCheckout;
    if (!resolvedLeaveCheckout && todayDone == null) {
      resolvedLeaveCheckout = await _detectTodayLeaveCheckout(today);
      if (!mounted) return;
    }

    setState(() {
      _reports = reports;
      _todaySubmitted = todayDone;
      _hasLeaveCheckout = _hasLeaveCheckout || resolvedLeaveCheckout;
      _uncertainPending = uncertain && todayDone == null;
      _errorMessage = loadError;
      _loading = false;
    });
  }

  String _checkoutCountdownMessage() {
    final bkkNow = OfficeReportScreen.debugNowProvider().toUtc().add(
      const Duration(hours: 7),
    );
    final target = DateTime.utc(bkkNow.year, bkkNow.month, bkkNow.day, 17, 0);
    if (bkkNow.isBefore(target)) {
      final diff = target.difference(bkkNow);
      final hours = diff.inHours;
      final mins = diff.inMinutes % 60;
      return AppStrings.t(
        "Today's report unlocks after Leave Check-Out (~${hours}h ${mins}m until 17:00). You can draft now.",
        'ส่งรายงานวันนี้ได้หลังสแกนออกงาน (อีกประมาณ $hours ชม. $mins นาที ถึง 17:00 น.) — พิมพ์ร่างไว้ก่อนได้',
        'Laporan hari ini dibuka selepas Keluar (~${hours}j ${mins}m sebelum 17:00). Anda boleh simpan draf dahulu.',
      );
    }
    return AppStrings.t(
      "Work hours ended. Please complete Leave Check-Out first to submit today's report.",
      'ถึงเวลาเลิกงานแล้ว กรุณาสแกนออกงานก่อนส่งรายงานวันนี้',
      'Waktu kerja tamat. Sila daftar keluar dahulu untuk menghantar laporan hari ini.',
    );
  }

  double _workdayProgress() {
    final bkkNow = OfficeReportScreen.debugNowProvider().toUtc().add(
      const Duration(hours: 7),
    );
    final start = DateTime.utc(bkkNow.year, bkkNow.month, bkkNow.day, 8, 0);
    final end = DateTime.utc(bkkNow.year, bkkNow.month, bkkNow.day, 17, 0);
    if (!bkkNow.isAfter(start)) return 0.0;
    if (!bkkNow.isBefore(end)) return 1.0;
    return bkkNow.difference(start).inMinutes /
        end.difference(start).inMinutes;
  }

  String _friendlyError(OfficeReportException e) {
    if (e.isMissingAttendance) {
      return AppStrings.t(
        'Please record both Check-In and Check-Out attendance today before submitting an Office report.',
        'กรุณาลงเวลาเข้างานและออกงานของวันนี้ให้ครบก่อนส่งรายงานประจำวัน',
        'Sila rekod daftar masuk dan keluar hari ini sebelum menghantar laporan pejabat.',
      );
    }
    if (e.isForbidden) {
      return AppStrings.t(
        'Your account does not have permission to submit Office reports.',
        'บัญชีของคุณไม่มีสิทธิ์ส่งรายงานออฟฟิศ',
        'Akaun anda tidak mempunyai kebenaran untuk menghantar laporan pejabat.',
      );
    }
    if (e.isUnauthorized) {
      return AppStrings.t(
        'Session expired. Please sign in again.',
        'เซสชันหมดอายุ กรุณาเข้าสู่ระบบใหม่',
        'Sesi tamat tempoh. Sila log masuk semula.',
      );
    }
    return e.message;
  }

  void _insertTopic(String topic) {
    HapticFeedback.selectionClick();
    final current = _controller.text;
    final prefix = current.trim().isEmpty
        ? '• $topic: '
        : current.endsWith('\n')
            ? '• $topic: '
            : '\n• $topic: ';
    final next = '$current$prefix';
    _controller.value = TextEditingValue(
      text: next,
      selection: TextSelection.collapsed(offset: next.length),
    );
    OfficeReportService.saveDraft(next);
    setState(() {});
  }

  void _clearDraft() {
    HapticFeedback.selectionClick();
    _controller.clear();
    OfficeReportService.clearDraft();
    setState(() {});
  }

  Future<void> _checkPendingStatus() async {
    if (_checkingStatus) return;
    setState(() {
      _checkingStatus = true;
      _errorMessage = null;
    });
    try {
      final todayReport = await OfficeReportService.findTodayOfficeReport();
      if (!mounted) return;
      if (todayReport != null && todayReport.isSubmitted) {
        await OfficeReportService.clearDraft();
        await OfficeReportService.clearUncertainSubmission();
        await _loadInitial();
        if (!mounted) return;
        setState(() {
          _successMessage = AppStrings.t(
            'Your Office report was already received by the server.',
            'เซิร์ฟเวอร์ได้รับรายงาน Office ของวันนี้เรียบร้อยแล้ว',
            'Laporan pejabat anda telah diterima oleh pelayan.',
          );
        });
      } else {
        await OfficeReportService.clearUncertainSubmission();
        if (!mounted) return;
        setState(() {
          _uncertainPending = false;
        });
      }
    } on OfficeReportException catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = _friendlyError(e));
    } catch (_) {
      if (!mounted) return;
      setState(
        () => _errorMessage = AppStrings.t(
          'Unable to reach server. Your draft is safely saved.',
          'ไม่สามารถติดต่อเซิร์ฟเวอร์ได้ ระบบยังคงเก็บข้อความร่างของคุณไว้',
          'Tidak dapat menghubungi pelayan. Draf anda masih disimpan.',
        ),
      );
    } finally {
      if (mounted) setState(() => _checkingStatus = false);
    }
  }

  Future<void> _showPhotoSourceSheet() async {
    if (_submitting || _photos.length >= _maxPhotos) return;
    HapticFeedback.selectionClick();
    if (kIsWeb) {
      await _pickPhoto(ImageSource.gallery);
      return;
    }
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.cardBorder,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              const SizedBox(height: 12),
              ListTile(
                leading: Icon(Icons.camera_alt_outlined, color: AppColors.neutral),
                title: Text(
                  AppStrings.t('Take Photo', 'ถ่ายรูปใหม่', 'Ambil Foto'),
                  style: _readableTextStyle.copyWith(
                    fontWeight: FontWeight.w600,
                    color: AppColors.neutral,
                  ),
                ),
                onTap: () => Navigator.of(ctx).pop(ImageSource.camera),
              ),
              ListTile(
                leading: Icon(
                  Icons.photo_library_outlined,
                  color: AppColors.neutral,
                ),
                title: Text(
                  AppStrings.t(
                    'Choose from Gallery',
                    'เลือกจากคลังรูปภาพ',
                    'Pilih dari Galeri',
                  ),
                  style: _readableTextStyle.copyWith(
                    fontWeight: FontWeight.w600,
                    color: AppColors.neutral,
                  ),
                ),
                onTap: () => Navigator.of(ctx).pop(ImageSource.gallery),
              ),
            ],
          ),
        ),
      ),
    );
    if (source == null || !mounted) return;
    await _pickPhoto(source);
  }

  Future<void> _pickPhoto(ImageSource source) async {
    final remaining = _maxPhotos - _photos.length;
    if (remaining <= 0) return;
    try {
      final picker = ImagePicker();
      if (source == ImageSource.camera) {
        final file = await picker.pickImage(
          source: ImageSource.camera,
          imageQuality: 85,
          maxWidth: 1600,
        );
        if (file == null || !mounted) return;
        final bytes = await file.readAsBytes();
        if (!mounted) return;
        setState(() {
          _photos.add(
            CapturedPhoto(
              bytes: bytes,
              fileName: file.name,
              mimeType: 'image/jpeg',
            ),
          );
        });
        return;
      }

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
      if (files.isEmpty || !mounted) return;
      final added = <CapturedPhoto>[];
      for (final f in files.take(remaining)) {
        final bytes = await f.readAsBytes();
        if (bytes.isEmpty) continue;
        final rawMime = f.mimeType?.trim().toLowerCase() ?? '';
        final lower = f.name.toLowerCase();
        final mimeType = rawMime.startsWith('image/')
            ? rawMime
            : lower.endsWith('.png')
                ? 'image/png'
                : lower.endsWith('.webp')
                    ? 'image/webp'
                    : 'image/jpeg';
        final fileName = f.name.trim().isNotEmpty
            ? f.name.trim()
            : 'gallery_${DateTime.now().millisecondsSinceEpoch}.jpg';
        added.add(
          CapturedPhoto(
            bytes: bytes,
            fileName: fileName,
            mimeType: mimeType,
          ),
        );
      }
      if (!mounted) return;
      setState(() => _photos.addAll(added));
    } catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = e.toString());
    }
  }

  void _removePhoto(int index) {
    if (_submitting || index < 0 || index >= _photos.length) return;
    HapticFeedback.selectionClick();
    setState(() {
      final removed = _photos.removeAt(index);
      _uploadedPhotoKeys.remove(removed);
    });
  }

  Future<void> _submit() async {
    if (_submitting || !_hasLeaveCheckout) return;
    final text = _controller.text.trim();
    if (text.isEmpty) return;

    HapticFeedback.mediumImpact();
    setState(() {
      _submitting = true;
      _errorMessage = null;
      _successMessage = null;
    });

    try {
      final uploadedKeys = <String>[];
      for (var i = 0; i < _photos.length; i++) {
        final photo = _photos[i];
        final cached = _uploadedPhotoKeys[photo];
        final key =
            cached ??
            await AttendanceService.uploadAttendancePhoto(
              photo,
              'office-report-${DateTime.now().microsecondsSinceEpoch}-$i',
              technicianReport: true,
            );
        _uploadedPhotoKeys[photo] = key;
        uploadedKeys.add(key);
      }

      final created = await OfficeReportService.submitOfficeReport(
        workDescription: text,
        photoKeys: uploadedKeys,
      );
      if (!mounted) return;
      _controller.clear();
      setState(() {
        _photos.clear();
        _uploadedPhotoKeys.clear();
        _todaySubmitted = created;
        _uncertainPending = false;
        _reports = [
          created,
          ..._reports.where((r) => r.id != created.id || r.id.isEmpty),
        ];
        _successMessage = AppStrings.t(
          'Office daily report submitted.',
          'ส่งรายงานประจำวัน (ออฟฟิศ) เรียบร้อยแล้ว',
          'Laporan harian pejabat berjaya dihantar.',
        );
      });
    } on OfficeReportException catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = _friendlyError(e));
    } on OfficeReportSubmissionPendingException catch (_) {
      if (!mounted) return;
      setState(() {
        _uncertainPending = true;
        _errorMessage = AppStrings.t(
          'Connection lost while sending. Your draft is saved—please check status before retrying.',
          'การเชื่อมต่อขาดหายระหว่างส่ง ระบบบันทึกข้อความร่างไว้แล้ว กรุณากดตรวจสถานะก่อนส่งซ้ำ',
          'Sambungan terputus semasa menghantar. Draf anda disimpan—sila semak status sebelum mencuba lagi.',
        );
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = e.toString());
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!OfficeReportScreen.isEnabled) {
      return Scaffold(
        backgroundColor: AppColors.primary,
        appBar: AppBar(
          title: Text(
            AppStrings.t(
              'Office Daily Report',
              'รายงานประจำวัน (ออฟฟิศ)',
              'Laporan Harian Pejabat',
            ),
          ),
        ),
        body: SafeArea(
          child: Align(
            alignment: Alignment.topCenter,
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: appContentMaxWidth(context),
                ),
                child: AmbientPanel(
                  padding: const EdgeInsets.all(AppSpacing.xl),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 56,
                        height: 56,
                        decoration: BoxDecoration(
                          color: AppColors.secondary.withValues(alpha: 0.18),
                          shape: BoxShape.circle,
                          border: Border.all(color: AppColors.secondary),
                        ),
                        child: Icon(
                          Icons.schedule_rounded,
                          color: AppColors.secondary,
                          size: 28,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.secondary.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(AppRadius.pill),
                          border: Border.all(color: AppColors.secondary),
                        ),
                        child: Text(
                          AppStrings.t(
                            'COMING SOON',
                            'เร็วๆ นี้',
                            'AKAN DATANG',
                          ),
                          style: _readableTextStyle.copyWith(
                            color: Colors.white,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        AppStrings.t(
                          'Not available yet',
                          'ยังไม่เปิดใช้งานในขณะนี้',
                          'Belum tersedia lagi',
                        ),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        AppStrings.t(
                          'Office daily reports are coming soon once the backend service is ready.',
                          'ระบบรายงานประจำวันฝั่งออฟฟิศจะเปิดใช้งานเร็วๆ นี้เมื่อระบบหลังบ้านพร้อมแล้ว',
                          'Laporan harian pejabat akan dibuka tidak lama lagi selepas pelayan sedia.',
                        ),
                        textAlign: TextAlign.center,
                        style: _readableTextStyle.copyWith(
                          color: Colors.white70,
                          fontSize: 13.5,
                          height: 1.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }
    return ListenableBuilder(
      listenable: Listenable.merge([
        ThemeService.themeModeNotifier,
        LanguageService.languageNotifier,
      ]),
      builder: (context, _) {
        final todayStr = OfficeReportService.todayBangkokDate();
        final trimmedLen = _controller.text.trim().length;
        final canSubmit =
            _hasLeaveCheckout &&
            trimmedLen > 0 &&
            !_submitting &&
            _todaySubmitted == null;

        final topics = [
          (
            AppStrings.t('Daily Tasks', 'งานประจำวัน', 'Tugasan Harian'),
            Icons.check_circle_outline_rounded,
          ),
          (
            AppStrings.t('Meetings', 'ประชุม/ประสานงาน', 'Mesyuarat'),
            Icons.groups_outlined,
          ),
          (
            AppStrings.t('Documents', 'เอกสาร/ข้อมูล', 'Dokumen'),
            Icons.description_outlined,
          ),
          (
            AppStrings.t('Follow-ups', 'งานค้าง/ติดตามต่อ', 'Susulan'),
            Icons.flag_outlined,
          ),
        ];

        final statusIcon = _todaySubmitted != null
            ? Icons.check_circle_rounded
            : _hasLeaveCheckout
                ? Icons.circle
                : Icons.schedule_rounded;
        final statusText = _todaySubmitted != null
            ? AppStrings.t('Submitted', 'ส่งแล้ว', 'Dihantar')
            : _hasLeaveCheckout
                ? AppStrings.t('Ready', 'พร้อมส่ง', 'Sedia')
                : AppStrings.t('After Check-Out', 'รอออกงาน', 'Selepas Keluar');

        return Scaffold(
          backgroundColor: AppColors.primary,
          appBar: AppBar(
            backgroundColor: AppColors.primary,
            surfaceTintColor: Colors.transparent,
            elevation: 0,
            scrolledUnderElevation: 0,
            foregroundColor: AppColors.neutral,
            iconTheme: IconThemeData(color: AppColors.neutral),
            title: Text(
              AppStrings.t(
                'Office Report',
                'รายงานประจำวัน',
                'Laporan Pejabat',
              ),
            ),
            actions: [
              if (!_loading && _todaySubmitted == null && trimmedLen > 0)
                IconButton(
                  tooltip: AppStrings.t(
                    'Clear draft',
                    'ล้างข้อความ',
                    'Kosongkan',
                  ),
                  onPressed: _submitting ? null : _clearDraft,
                  icon: Icon(
                    Icons.delete_outline_rounded,
                    color: AppColors.textSecondary,
                  ),
                ),
              IconButton(
                tooltip: AppStrings.t('Refresh', 'รีเฟรช', 'Muat semula'),
                onPressed: _loading ? null : _loadInitial,
                icon: const Icon(Icons.refresh_rounded),
              ),
            ],
          ),
          bottomNavigationBar: (!_loading && _todaySubmitted == null)
              ? Container(
                  decoration: BoxDecoration(
                    color: AppColors.primary,
                    border: Border(
                      top: BorderSide(color: AppColors.cardBorder),
                    ),
                  ),
                  child: SafeArea(
                    top: false,
                    child: Center(
                      heightFactor: 1,
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: appContentMaxWidth(context),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(
                            AppSpacing.lg,
                            10,
                            AppSpacing.lg,
                            12,
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              ShaderMask(
                                shaderCallback: (rect) => const LinearGradient(
                                  begin: Alignment.centerLeft,
                                  end: Alignment.centerRight,
                                  colors: [
                                    Colors.white,
                                    Colors.white,
                                    Colors.transparent,
                                  ],
                                  stops: [0.0, 0.88, 1.0],
                                ).createShader(rect),
                                blendMode: BlendMode.dstIn,
                                child: SingleChildScrollView(
                                  scrollDirection: Axis.horizontal,
                                  child: Row(
                                  children: [
                                    Material(
                                      color: AppColors.surface,
                                      borderRadius: BorderRadius.circular(
                                        AppRadius.pill,
                                      ),
                                      child: WebPhotoPickerOverlay(
                                        enabled:
                                            !_submitting &&
                                            _photos.length < _maxPhotos,
                                        multiple: true,
                                        maxCount: _maxPhotos - _photos.length,
                                        onPhotosPicked: (picked) {
                                          if (!mounted) return;
                                          setState(() {
                                            _photos.addAll(
                                              picked.take(
                                                _maxPhotos - _photos.length,
                                              ),
                                            );
                                          });
                                        },
                                        child: InkWell(
                                          key: const Key(
                                            'office-report-add-photo',
                                          ),
                                          onTap: _submitting
                                              ? null
                                              : _showPhotoSourceSheet,
                                          borderRadius: BorderRadius.circular(
                                            AppRadius.pill,
                                          ),
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 12,
                                              vertical: 7,
                                            ),
                                            decoration: BoxDecoration(
                                              borderRadius: BorderRadius.circular(
                                                AppRadius.pill,
                                              ),
                                              border: Border.all(
                                                color: AppColors.cardBorder,
                                              ),
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Icon(
                                                  Icons.add_a_photo_outlined,
                                                  size: 16,
                                                  color: AppColors.secondary,
                                                ),
                                                const SizedBox(width: 5),
                                                Text(
                                                  '${_photos.length}/$_maxPhotos',
                                                  style: _readableTextStyle
                                                      .copyWith(
                                                        fontSize: 12,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                        color: AppColors.neutral,
                                                      ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    Container(
                                      width: 1,
                                      height: 18,
                                      margin: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                      ),
                                      color: AppColors.cardBorder,
                                    ),
                                    ...topics.map(
                                      (topic) => Padding(
                                        padding: const EdgeInsets.only(
                                          right: 8,
                                        ),
                                        child: Material(
                                          color: AppColors.surface,
                                          borderRadius: BorderRadius.circular(
                                            AppRadius.pill,
                                          ),
                                          child: InkWell(
                                            onTap: _submitting
                                                ? null
                                                : () => _insertTopic(topic.$1),
                                            borderRadius: BorderRadius.circular(
                                              AppRadius.pill,
                                            ),
                                            child: Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 11,
                                                    vertical: 7,
                                                  ),
                                              decoration: BoxDecoration(
                                                borderRadius:
                                                    BorderRadius.circular(
                                                      AppRadius.pill,
                                                    ),
                                                border: Border.all(
                                                  color: AppColors.cardBorder,
                                                ),
                                              ),
                                              child: Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Icon(
                                                    topic.$2,
                                                    size: 14,
                                                    color: AppColors.secondary,
                                                  ),
                                                  const SizedBox(width: 5),
                                                  Text(
                                                    '+ ${topic.$1}',
                                                    style: _readableTextStyle
                                                        .copyWith(
                                                          fontSize: 12.5,
                                                          fontWeight:
                                                              FontWeight.w600,
                                                          color:
                                                              AppColors.neutral,
                                                        ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 20),
                                  ],
                                ),
                              ),
                              ),
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  Text(
                                    AppStrings.t(
                                      '$trimmedLen characters',
                                      '$trimmedLen ตัวอักษร',
                                      '$trimmedLen aksara',
                                    ),
                                    style: _readableTextStyle.copyWith(
                                      fontSize: 11.5,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                  const Spacer(),
                                  Icon(
                                    Icons.cloud_done_outlined,
                                    size: 13.5,
                                    color: AppColors.textSecondary,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    AppStrings.t(
                                      'Auto-saved',
                                      'บันทึกร่างอัตโนมัติ',
                                      'Disimpan automatik',
                                    ),
                                    style: _readableTextStyle.copyWith(
                                      fontSize: 11.5,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              OutlinedButtonTheme(
                                data: OutlinedButtonThemeData(
                                  style: OutlinedButton.styleFrom(
                                    backgroundColor: canSubmit
                                        ? AppColors.neutral
                                        : AppColors.cardBorder.withValues(
                                            alpha: 0.45,
                                          ),
                                    foregroundColor: canSubmit
                                        ? AppColors.onNeutral
                                        : AppColors.textSecondary,
                                    disabledBackgroundColor: AppColors
                                        .cardBorder
                                        .withValues(alpha: 0.45),
                                    disabledForegroundColor:
                                        AppColors.textSecondary,
                                    side: canSubmit
                                        ? BorderSide.none
                                        : BorderSide(
                                            color: AppColors.cardBorder,
                                          ),
                                    minimumSize: const Size.fromHeight(48),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(
                                        AppRadius.pill,
                                      ),
                                    ),
                                  ),
                                ),
                                child: PrimaryActionButton(
                                  key: const Key('office-report-submit'),
                                  label: _submitting
                                      ? AppStrings.t(
                                          'Submitting...',
                                          'กำลังส่ง...',
                                          'Menghantar...',
                                        )
                                      : !_hasLeaveCheckout
                                          ? AppStrings.t(
                                              'Unlocks after Check-Out',
                                              'เปิดส่งหลังออกงาน',
                                              'Dibuka selepas Keluar',
                                            )
                                          : AppStrings.t(
                                              'Submit Office Report',
                                              'ส่งรายงานประจำวัน',
                                              'Hantar Laporan Pejabat',
                                            ),
                                  onPressed: canSubmit ? _submit : null,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                )
              : null,
          body: SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final sheetMinHeight =
                    (constraints.maxHeight - 170).clamp(360.0, 720.0);
                return Align(
                  alignment: Alignment.topCenter,
                  child: RefreshIndicator(
                color: AppColors.secondary,
                onRefresh: _loadInitial,
                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.lg,
                    AppSpacing.sm,
                    AppSpacing.lg,
                    AppSpacing.xl,
                  ),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: appContentMaxWidth(context),
                    ),
                    child: _loading
                        ? const Column(
                            children: [
                              ShimmerCardSkeleton(height: 84),
                              SizedBox(height: AppSpacing.md),
                              ShimmerCardSkeleton(height: 240),
                            ],
                          )
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              // Editorial date header directly on canvas
                              Row(
                                children: [
                                  Container(
                                    width: 7,
                                    height: 7,
                                    decoration: BoxDecoration(
                                      color: AppColors.secondary,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 7),
                                  Text(
                                    AppStrings.t(
                                      "TODAY'S NOTE",
                                      'บันทึกงานวันนี้',
                                      'NOTA HARI INI',
                                    ),
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: AppStrings.letterSpacing(
                                        1.0,
                                      ),
                                      color: AppColors.secondary,
                                    ),
                                  ),
                                  const Spacer(),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: (!_hasLeaveCheckout &&
                                              _todaySubmitted == null)
                                          ? AppColors.warningContainer
                                          : AppColors.secondary.withValues(
                                              alpha: 0.16,
                                            ),
                                      borderRadius: BorderRadius.circular(
                                        AppRadius.pill,
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          statusIcon,
                                          size: _hasLeaveCheckout &&
                                                  _todaySubmitted == null
                                              ? 8
                                              : 14,
                                          color: (!_hasLeaveCheckout &&
                                                  _todaySubmitted == null)
                                              ? AppColors.warning
                                              : AppColors.secondary,
                                        ),
                                        const SizedBox(width: 5),
                                        Text(
                                          statusText,
                                          style: _readableTextStyle.copyWith(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700,
                                            color: AppColors.neutral,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                AppStrings.formatIsoDate(todayStr),
                                style: TextStyle(
                                  fontSize: 30,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.neutral,
                                  height: 1.15,
                                ),
                              ),
                              if (_todaySubmitted == null &&
                                  !_hasLeaveCheckout) ...[
                                const SizedBox(height: 12),
                                Column(
                                  key: const Key(
                                    'office-report-countdown-banner',
                                  ),
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Padding(
                                          padding: const EdgeInsets.only(
                                            top: 2,
                                          ),
                                          child: Icon(
                                            Icons.schedule_rounded,
                                            size: 14,
                                            color: AppColors.textSecondary,
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        Expanded(
                                          child: Text(
                                            _checkoutCountdownMessage(),
                                            style: _readableTextStyle.copyWith(
                                              fontSize: 12.5,
                                              height: 1.4,
                                              color: AppColors.textSecondary,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 8),
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(999),
                                      child: LinearProgressIndicator(
                                        value: _workdayProgress(),
                                        minHeight: 3,
                                        backgroundColor: AppColors.cardBorder,
                                        valueColor:
                                            AlwaysStoppedAnimation<Color>(
                                              AppColors.secondary,
                                            ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                              const SizedBox(height: 16),
                              if (_successMessage != null) ...[
                                StatusBanner(
                                  variant: StatusVariant.success,
                                  message: _successMessage!,
                                ),
                                const SizedBox(height: AppSpacing.md),
                              ],
                              if (_errorMessage != null) ...[
                                StatusBanner(
                                  variant: StatusVariant.error,
                                  message: _errorMessage!,
                                ),
                                const SizedBox(height: AppSpacing.md),
                              ],
                              if (_uncertainPending) ...[
                                Container(
                                  padding: const EdgeInsets.all(AppSpacing.md),
                                  decoration: BoxDecoration(
                                    color: AppColors.warningContainer,
                                    borderRadius: BorderRadius.circular(
                                      AppRadius.input,
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      Text(
                                        AppStrings.t(
                                          'A previous submission could not be confirmed. Check server status before resending.',
                                          'ยังยืนยันการส่งรอบก่อนไม่ได้ กรุณาตรวจสอบสถานะก่อนส่งซ้ำเพื่อป้องกันรายงานซ้ำ',
                                          'Penghantaran sebelum ini belum disahkan. Semak status sebelum menghantar semula.',
                                        ),
                                        style: _readableTextStyle.copyWith(
                                          color: AppColors.neutral,
                                          fontSize: 13,
                                        ),
                                      ),
                                      const SizedBox(height: AppSpacing.sm),
                                      OutlinedButton.icon(
                                        onPressed: _checkingStatus
                                            ? null
                                            : _checkPendingStatus,
                                        icon: const Icon(Icons.sync_rounded),
                                        label: Text(
                                          _checkingStatus
                                              ? AppStrings.t(
                                                  'Checking...',
                                                  'กำลังตรวจสอบ...',
                                                  'Menyemak...',
                                                )
                                              : AppStrings.t(
                                                  'Check Server Status',
                                                  'ตรวจสอบสถานะการส่ง',
                                                  'Semak Status Pelayan',
                                                ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: AppSpacing.md),
                              ],
                              if (_todaySubmitted != null)
                                _SubmittedTodayCard(record: _todaySubmitted!)
                              else
                                Container(
                                  constraints: BoxConstraints(
                                    minHeight: sheetMinHeight,
                                  ),
                                  padding: const EdgeInsets.fromLTRB(
                                    18,
                                    16,
                                    18,
                                    18,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.surface,
                                    borderRadius: BorderRadius.circular(
                                      AppRadius.surface,
                                    ),
                                    border: Border.all(
                                      color: AppColors.cardBorder,
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withValues(
                                          alpha: 0.03,
                                        ),
                                        blurRadius: 12,
                                        offset: const Offset(0, 4),
                                      ),
                                    ],
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      TextField(
                                        key: const Key('office-report-input'),
                                        controller: _controller,
                                        minLines: 14,
                                        maxLines: null,
                                        keyboardType: TextInputType.multiline,
                                        onChanged: (val) {
                                          OfficeReportService.saveDraft(val);
                                          setState(() {});
                                        },
                                        style: _readableTextStyle.copyWith(
                                          fontSize: 16,
                                          height: 1.65,
                                          color: AppColors.neutral,
                                        ),
                                        decoration: InputDecoration(
                                          hintText: AppStrings.t(
                                            'Start writing your daily work log...',
                                            'เริ่มเขียนสรุปงานที่ทำในวันนี้...',
                                            'Mula menulis log kerja hari ini...',
                                          ),
                                          hintStyle: _readableTextStyle
                                              .copyWith(
                                                fontSize: 16,
                                                height: 1.65,
                                                color: AppColors.textSecondary
                                                    .withValues(alpha: 0.55),
                                              ),
                                          border: InputBorder.none,
                                          enabledBorder: InputBorder.none,
                                          focusedBorder: InputBorder.none,
                                          filled: false,
                                          contentPadding: EdgeInsets.zero,
                                        ),
                                      ),
                                      if (_photos.isNotEmpty) ...[
                                        const SizedBox(height: AppSpacing.md),
                                        SizedBox(
                                          height: 76,
                                          child: ListView.separated(
                                            scrollDirection: Axis.horizontal,
                                            itemCount: _photos.length,
                                            separatorBuilder: (_, _) =>
                                                const SizedBox(width: 10),
                                            itemBuilder: (_, i) => Stack(
                                              clipBehavior: Clip.none,
                                              children: [
                                                ClipRRect(
                                                  borderRadius:
                                                      BorderRadius.circular(12),
                                                  child: Image.memory(
                                                    _photos[i].bytes,
                                                    width: 74,
                                                    height: 74,
                                                    fit: BoxFit.cover,
                                                  ),
                                                ),
                                                if (!_submitting)
                                                  Positioned(
                                                    top: 4,
                                                    right: 4,
                                                    child: GestureDetector(
                                                      onTap: () =>
                                                          _removePhoto(i),
                                                      child: Container(
                                                        width: 22,
                                                        height: 22,
                                                        decoration: BoxDecoration(
                                                          color: Colors.black
                                                              .withValues(
                                                                alpha: 0.65,
                                                              ),
                                                          shape:
                                                              BoxShape.circle,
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
                                      ],
                                    ],
                                  ),
                                ),
                              if (_reports.isNotEmpty) ...[
                                const SizedBox(height: AppSpacing.xl),
                                Divider(height: 1, color: AppColors.cardBorder),
                                const SizedBox(height: AppSpacing.md),
                                Row(
                                  children: [
                                    Text(
                                      AppStrings.t(
                                        'RECENT LOGS',
                                        'บันทึกล่าสุด',
                                        'LOG TERKINI',
                                      ),
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: AppStrings.letterSpacing(
                                          0.9,
                                        ),
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      '${_reports.length}',
                                      style: _readableTextStyle.copyWith(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.secondary,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: AppSpacing.sm),
                                ..._reports.take(10).map(
                                      (r) => _ReportHistoryTile(record: r),
                                    ),
                              ],
                            ],
                          ),
                  ),
                ),
              ),
                );
              },
            ),
          ),
        );
      },
    );
  }
}

class _SubmittedTodayCard extends StatelessWidget {
  const _SubmittedTodayCard({required this.record});

  final OfficeReportRecord record;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.surface),
        border: Border.all(color: AppColors.secondary.withValues(alpha: 0.5)),
      ),
      child: IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            width: 3,
            decoration: BoxDecoration(
              color: AppColors.secondary,
              borderRadius: BorderRadius.circular(999),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.check_circle_rounded,
                      color: AppColors.secondary,
                      size: 18,
                    ),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        AppStrings.t(
                          "Today's report submitted",
                          'ส่งรายงานของวันนี้เรียบร้อยแล้ว',
                          'Laporan hari ini telah dihantar',
                        ),
                        style: _readableTextStyle.copyWith(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.neutral,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  record.workDescription,
                  style: _readableTextStyle.copyWith(
                    fontSize: 15.5,
                    height: 1.6,
                    color: AppColors.neutral,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
    );
  }
}

class _ReportHistoryTile extends StatelessWidget {
  const _ReportHistoryTile({required this.record});

  final OfficeReportRecord record;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    AppStrings.formatIsoDate(record.workDate),
                    style: _readableTextStyle.copyWith(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.neutral,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    record.isSubmitted
                        ? AppStrings.t('Submitted', 'ส่งแล้ว', 'Dihantar')
                        : record.status,
                    style: _readableTextStyle.copyWith(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.secondary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                record.workDescription,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: _readableTextStyle.copyWith(
                  fontSize: 14,
                  color: AppColors.textSecondary,
                  height: 1.5,
                ),
              ),
            ],
          ),
        ),
        Divider(height: 1, color: AppColors.cardBorder),
      ],
    );
  }
}
