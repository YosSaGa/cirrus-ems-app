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

  static const bool defaultEnabled = false;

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
  String? _errorMessage;
  String? _successMessage;
  List<OfficeReportRecord> _reports = const [];
  OfficeReportRecord? _todaySubmitted;

  @override
  void initState() {
    super.initState();
    if (OfficeReportScreen.isEnabled) {
      _loadInitial();
    } else {
      _loading = false;
    }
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

    setState(() {
      _reports = reports;
      _todaySubmitted = todayDone;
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
      if (remaining == 1) {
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
        added.add(
          CapturedPhoto(
            bytes: bytes,
            fileName: f.name,
            mimeType: 'image/jpeg',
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
    if (_submitting || !widget.hasLeaveCheckout) return;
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
            widget.hasLeaveCheckout &&
            trimmedLen > 0 &&
            !_submitting &&
            _todaySubmitted == null;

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
            actions: [
              IconButton(
                tooltip: AppStrings.t('Refresh', 'รีเฟรช', 'Muat semula'),
                onPressed: _loading ? null : _loadInitial,
                icon: const Icon(Icons.refresh_rounded),
              ),
            ],
          ),
          body: SafeArea(
            child: Align(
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
                              ShimmerCardSkeleton(height: 110),
                              SizedBox(height: AppSpacing.md),
                              ShimmerCardSkeleton(height: 240),
                            ],
                          )
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              AmbientPanel(
                                padding: const EdgeInsets.all(AppSpacing.lg),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Row(
                                      children: [
                                        Container(
                                          width: 44,
                                          height: 44,
                                          decoration: BoxDecoration(
                                            color: AppColors.secondary
                                                .withValues(alpha: 0.18),
                                            shape: BoxShape.circle,
                                            border: Border.all(
                                              color: AppColors.secondary
                                                  .withValues(alpha: 0.5),
                                            ),
                                          ),
                                          child: Icon(
                                            Icons.edit_note_rounded,
                                            color: AppColors.secondary,
                                            size: 24,
                                          ),
                                        ),
                                        const SizedBox(width: 14),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                AppStrings.t(
                                                  'OFFICE DAILY REPORT',
                                                  'สรุปงานประจำวัน (ออฟฟิศ)',
                                                  'LAPORAN HARIAN PEJABAT',
                                                ),
                                                style: TextStyle(
                                                  color: Colors.white70,
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w700,
                                                  letterSpacing:
                                                      AppStrings.letterSpacing(
                                                        0.8,
                                                      ),
                                                ),
                                              ),
                                              const SizedBox(height: 2),
                                              Text(
                                                AppStrings.formatIsoDate(
                                                  todayStr,
                                                ),
                                                style: const TextStyle(
                                                  color: Colors.white,
                                                  fontSize: 22,
                                                  fontWeight: FontWeight.w800,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 12,
                                            vertical: 6,
                                          ),
                                          decoration: BoxDecoration(
                                            color: AppColors.secondary
                                                .withValues(alpha: 0.2),
                                            borderRadius: BorderRadius.circular(
                                              AppRadius.pill,
                                            ),
                                            border: Border.all(
                                              color: AppColors.secondary,
                                            ),
                                          ),
                                          child: Text(
                                            _todaySubmitted != null
                                                ? AppStrings.t(
                                                    'Submitted',
                                                    'ส่งแล้ว',
                                                    'Dihantar',
                                                  )
                                                : widget.hasLeaveCheckout
                                                    ? AppStrings.t(
                                                        'Checked Out',
                                                        'ออกงานแล้ว',
                                                        'Sudah Keluar',
                                                      )
                                                    : AppStrings.t(
                                                        'After Check-Out',
                                                        'รอออกงาน',
                                                        'Selepas Keluar',
                                                      ),
                                            style: _readableTextStyle.copyWith(
                                              color: Colors.white,
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    if (_todaySubmitted == null &&
                                        !widget.hasLeaveCheckout) ...[
                                      const SizedBox(height: 14),
                                      Container(
                                        key: const Key(
                                          'office-report-countdown-banner',
                                        ),
                                        padding: const EdgeInsets.all(12),
                                        decoration: BoxDecoration(
                                          color: Colors.white.withValues(
                                            alpha: 0.08,
                                          ),
                                          borderRadius: BorderRadius.circular(
                                            AppRadius.input,
                                          ),
                                          border: Border.all(
                                            color: Colors.white.withValues(
                                              alpha: 0.14,
                                            ),
                                          ),
                                        ),
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.stretch,
                                          children: [
                                            Row(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Icon(
                                                  Icons.schedule_rounded,
                                                  color: AppColors.secondary,
                                                  size: 17,
                                                ),
                                                const SizedBox(width: 8),
                                                Expanded(
                                                  child: Text(
                                                    _checkoutCountdownMessage(),
                                                    style: _readableTextStyle
                                                        .copyWith(
                                                          color: Colors.white
                                                              .withValues(
                                                                alpha: 0.92,
                                                              ),
                                                          fontSize: 12.5,
                                                          height: 1.4,
                                                          fontWeight:
                                                              FontWeight.w500,
                                                        ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                            const SizedBox(height: 10),
                                            ClipRRect(
                                              borderRadius:
                                                  BorderRadius.circular(999),
                                              child: LinearProgressIndicator(
                                                value: _workdayProgress(),
                                                minHeight: 4,
                                                backgroundColor: Colors.white
                                                    .withValues(alpha: 0.14),
                                                valueColor:
                                                    AlwaysStoppedAnimation<
                                                      Color
                                                    >(AppColors.secondary),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              const SizedBox(height: AppSpacing.md),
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
                                    color: AppColors.surface,
                                    borderRadius:
                                        BorderRadius.circular(AppRadius.surface),
                                    border: Border.all(color: AppColors.warning),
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
                                        style: TextStyle(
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
                                _ComposerCard(
                                  controller: _controller,
                                  trimmedLen: trimmedLen,
                                  submitting: _submitting,
                                  hasLeaveCheckout: widget.hasLeaveCheckout,
                                  canSubmit: canSubmit,
                                  photos: _photos,
                                  maxPhotos: _maxPhotos,
                                  onAddPhoto: _showPhotoSourceSheet,
                                  onRemovePhoto: _removePhoto,
                                  onInsertTopic: _insertTopic,
                                  onClearDraft: _clearDraft,
                                  onChanged: (val) {
                                    OfficeReportService.saveDraft(val);
                                    setState(() {});
                                  },
                                  onSubmit: _submit,
                                ),
                              if (_reports.isNotEmpty) ...[
                                const SizedBox(height: AppSpacing.lg),
                                Row(
                                  children: [
                                    Text(
                                      AppStrings.t(
                                        'RECENT OFFICE REPORTS',
                                        'ประวัติรายงานล่าสุด',
                                        'LAPORAN PEJABAT TERKINI',
                                      ),
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing:
                                            AppStrings.letterSpacing(0.6),
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppColors.secondary
                                            .withValues(alpha: 0.14),
                                        borderRadius: BorderRadius.circular(
                                          AppRadius.pill,
                                        ),
                                      ),
                                      child: Text(
                                        '${_reports.length}',
                                        style: _readableTextStyle.copyWith(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.neutral,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: AppSpacing.sm),
                                ..._reports.take(10).map(
                                      (r) => Padding(
                                        padding: const EdgeInsets.only(
                                          bottom: AppSpacing.sm,
                                        ),
                                        child: _ReportHistoryTile(record: r),
                                      ),
                                    ),
                              ],
                            ],
                          ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _ComposerCard extends StatelessWidget {
  const _ComposerCard({
    required this.controller,
    required this.trimmedLen,
    required this.submitting,
    required this.hasLeaveCheckout,
    required this.canSubmit,
    required this.photos,
    required this.maxPhotos,
    required this.onAddPhoto,
    required this.onRemovePhoto,
    required this.onInsertTopic,
    required this.onClearDraft,
    required this.onChanged,
    required this.onSubmit,
  });

  final TextEditingController controller;
  final int trimmedLen;
  final bool submitting;
  final bool hasLeaveCheckout;
  final bool canSubmit;
  final List<CapturedPhoto> photos;
  final int maxPhotos;
  final VoidCallback onAddPhoto;
  final ValueChanged<int> onRemovePhoto;
  final ValueChanged<String> onInsertTopic;
  final VoidCallback onClearDraft;
  final ValueChanged<String> onChanged;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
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

    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.surface),
        border: Border.all(color: AppColors.cardBorder),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  AppStrings.t(
                    'Work Summary',
                    'สรุปงานที่ทำในวันนี้',
                    'Ringkasan Kerja Hari Ini',
                  ),
                  style: _readableTextStyle.copyWith(
                    fontSize: 16.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.neutral,
                  ),
                ),
              ),
              if (trimmedLen > 0) ...[
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.secondary.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                  ),
                  child: Text(
                    AppStrings.t('Draft saved', 'บันทึกร่างแล้ว', 'Draf disimpan'),
                    style: _readableTextStyle.copyWith(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: AppColors.neutral,
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                IconButton(
                  tooltip: AppStrings.t('Clear draft', 'ล้างข้อความ', 'Kosongkan'),
                  visualDensity: VisualDensity.compact,
                  onPressed: submitting ? null : onClearDraft,
                  icon: Icon(
                    Icons.delete_outline_rounded,
                    size: 19,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 4),
          Text(
            AppStrings.t(
              'Tap a quick tag or write what you completed today.',
              'แตะหัวข้อด้านล่างเพื่อแทรก หรือพิมพ์สรุปงานที่ทำวันนี้',
              'Ketik tag pantas atau tulis ringkasan kerja hari ini.',
            ),
            style: _readableTextStyle.copyWith(
              fontSize: 12.5,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: topics
                  .map(
                    (topic) => Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ActionChip(
                        avatar: Icon(
                          topic.$2,
                          size: 15,
                          color: AppColors.secondary,
                        ),
                        label: Text('+ ${topic.$1}'),
                        labelStyle: _readableTextStyle.copyWith(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.neutral,
                        ),
                        backgroundColor: AppColors.primary.withValues(alpha: 0.7),
                        side: BorderSide(color: AppColors.cardBorder),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(AppRadius.pill),
                        ),
                        onPressed:
                            submitting ? null : () => onInsertTopic(topic.$1),
                      ),
                    ),
                  )
                  .toList(growable: false),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          TextField(
            key: const Key('office-report-input'),
            controller: controller,
            minLines: 6,
            maxLines: 12,
            onChanged: onChanged,
            style: _readableTextStyle.copyWith(
              fontSize: 14.5,
              height: 1.5,
              color: AppColors.neutral,
            ),
            decoration: InputDecoration(
              hintText: AppStrings.t(
                'Describe tasks completed today...',
                'กรอกรายละเอียดงานที่ทำในวันนี้...',
                'Terangkan tugasan yang disiapkan hari ini...',
              ),
              hintStyle: _readableTextStyle.copyWith(
                fontSize: 14,
                color: AppColors.textSecondary.withValues(alpha: 0.8),
              ),
              filled: true,
              fillColor: AppColors.primary.withValues(alpha: 0.65),
              contentPadding: const EdgeInsets.all(14),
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
                borderSide: BorderSide(color: AppColors.secondary, width: 1.5),
              ),
            ),
          ),
          const SizedBox(height: 8),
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
                  'Auto-saved locally',
                  'บันทึกร่างอัตโนมัติ',
                  'Disimpan secara automatik',
                ),
                style: _readableTextStyle.copyWith(
                  fontSize: 11.5,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Text(
                AppStrings.t(
                  'Photos (optional)',
                  'รูปภาพประกอบ (ไม่บังคับ)',
                  'Foto (pilihan)',
                ),
                style: _readableTextStyle.copyWith(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppColors.neutral,
                ),
              ),
              const Spacer(),
              Text(
                '${photos.length}/$maxPhotos',
                style: _readableTextStyle.copyWith(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 76,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                ...List.generate(photos.length, (i) {
                  return Padding(
                    padding: const EdgeInsets.only(right: 10),
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(14),
                          child: Image.memory(
                            photos[i].bytes,
                            width: 72,
                            height: 72,
                            fit: BoxFit.cover,
                          ),
                        ),
                        if (!submitting)
                          Positioned(
                            top: 4,
                            right: 4,
                            child: GestureDetector(
                              onTap: () => onRemovePhoto(i),
                              child: Container(
                                width: 22,
                                height: 22,
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.65),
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
                  );
                }),
                if (photos.length < maxPhotos)
                  InkWell(
                    key: const Key('office-report-add-photo'),
                    onTap: submitting ? null : onAddPhoto,
                    borderRadius: BorderRadius.circular(14),
                    child: Container(
                      width: 72,
                      height: 72,
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.7),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppColors.cardBorder),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.add_a_photo_outlined,
                            size: 20,
                            color: AppColors.secondary,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            AppStrings.t('Add', 'เพิ่มรูป', 'Tambah'),
                            style: _readableTextStyle.copyWith(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: AppColors.neutral,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          PrimaryActionButton(
            key: const Key('office-report-submit'),
            label: submitting
                ? AppStrings.t('Submitting...', 'กำลังส่ง...', 'Menghantar...')
                : AppStrings.t(
                    'Submit Office Report',
                    'ส่งรายงานประจำวัน',
                    'Hantar Laporan Pejabat',
                  ),
            onPressed: canSubmit ? onSubmit : null,
          ),
          if (!hasLeaveCheckout) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              AppStrings.t(
                'Submit unlocks after Leave Check-Out (draft is saved automatically).',
                'ปุ่มส่งจะเปิดให้กดหลังสแกนออกงาน (ระบบบันทึกแบบร่างให้อัตโนมัติ)',
                'Hantar dibuka selepas Keluar (draf disimpan secara automatik).',
              ),
              textAlign: TextAlign.center,
              style: _readableTextStyle.copyWith(
                fontSize: 12,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ],
      ),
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
        border: Border.all(color: AppColors.secondary.withValues(alpha: 0.65)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: AppColors.secondary.withValues(alpha: 0.14),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.check_circle_rounded,
                  color: AppColors.secondary,
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  AppStrings.t(
                    "Today's report submitted",
                    'ส่งรายงานของวันนี้เรียบร้อยแล้ว',
                    'Laporan hari ini telah dihantar',
                  ),
                  style: _readableTextStyle.copyWith(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.neutral,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: AppColors.primary,
              borderRadius: BorderRadius.circular(AppRadius.input),
            ),
            child: Text(
              record.workDescription,
              style: _readableTextStyle.copyWith(
                fontSize: 14,
                height: 1.55,
                color: AppColors.neutral,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ReportHistoryTile extends StatelessWidget {
  const _ReportHistoryTile({required this.record});

  final OfficeReportRecord record;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.surface),
        border: Border.all(color: AppColors.cardBorder),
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
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.calendar_today_outlined,
                        size: 13.5,
                        color: AppColors.textSecondary,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        AppStrings.formatIsoDate(record.workDate),
                        style: _readableTextStyle.copyWith(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.neutral,
                        ),
                      ),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.secondary.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(AppRadius.pill),
                        ),
                        child: Text(
                          record.isSubmitted
                              ? AppStrings.t('Submitted', 'ส่งแล้ว', 'Dihantar')
                              : record.status,
                          style: _readableTextStyle.copyWith(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: AppColors.neutral,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    record.workDescription,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: _readableTextStyle.copyWith(
                      fontSize: 13.5,
                      color: AppColors.textSecondary,
                      height: 1.45,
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
