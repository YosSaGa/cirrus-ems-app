import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';
import '../services/app_update_service.dart';
import '../theme/app_theme.dart';

class AppUpdateDialog extends StatefulWidget {
  const AppUpdateDialog({super.key, required this.info});

  final AppUpdateInfo info;

  static bool _showing = false;

  static Future<void> show(BuildContext context, AppUpdateInfo info) async {
    if (_showing || !context.mounted) return;
    _showing = true;
    try {
      await showDialog<void>(
        context: context,
        barrierDismissible: !info.mandatory,
        builder: (_) => AppUpdateDialog(info: info),
      );
    } finally {
      _showing = false;
    }
  }

  @override
  State<AppUpdateDialog> createState() => _AppUpdateDialogState();
}

class _AppUpdateDialogState extends State<AppUpdateDialog>
    with WidgetsBindingObserver {
  bool _downloading = false;
  bool _waitingForPermission = false;
  String? _downloadedApkPath;
  double _progress = 0;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        _waitingForPermission &&
        !_downloading) {
      _resumeAfterPermission();
    }
  }

  Future<void> _resumeAfterPermission() async {
    final canInstall = await AppUpdateService.canInstallPackages();
    if (!mounted) return;
    if (canInstall) {
      setState(() {
        _waitingForPermission = false;
        _error = null;
      });
      await _startUpdate();
    } else {
      setState(() {
        _waitingForPermission = true;
        _error = AppStrings.t(
          'Permission is still disabled. Please allow installs from this source and return.',
          'ยังไม่ได้เปิดสิทธิ์ติดตั้ง กรุณากดอนุญาตจากแหล่งนี้แล้วย้อนกลับ',
          'Kebenaran masih dimatikan. Sila benarkan pemasangan dari sumber ini dan kembali.',
        );
      });
    }
  }

  Future<void> _startUpdate() async {
    if (_downloading) return;
    try {
      final canInstall = await AppUpdateService.canInstallPackages();
      if (!mounted) return;
      if (!canInstall) {
        setState(() {
          _waitingForPermission = true;
          _error = null;
        });
        await AppUpdateService.openInstallPermissionSettings();
        return;
      }

      if (_downloadedApkPath != null) {
        setState(() {
          _waitingForPermission = false;
          _error = null;
        });
        await AppUpdateService.installApk(_downloadedApkPath!);
        return;
      }

      setState(() {
        _downloading = true;
        _waitingForPermission = false;
        _progress = 0;
        _error = null;
      });
      final path = await AppUpdateService.downloadApk(
        widget.info,
        onProgress: (p) {
          if (mounted) setState(() => _progress = p);
        },
      );
      if (!mounted) return;
      setState(() {
        _downloadedApkPath = path;
        _downloading = false;
      });
      await AppUpdateService.installApk(path);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _downloading = false;
        _error = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final info = widget.info;
    final sizeMb = info.sizeBytes > 0
        ? '${(info.sizeBytes / (1024 * 1024)).toStringAsFixed(1)} MB'
        : '';

    return PopScope(
      canPop: !info.mandatory && !_downloading,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop && _downloadedApkPath == null) {
          AppUpdateService.dismissedVersionCode = widget.info.versionCode;
        }
      },
      child: AlertDialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.surface),
        ),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppColors.secondary.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                Icons.system_update_rounded,
                color: AppColors.neutral,
                size: 22,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                info.mandatory
                    ? AppStrings.t(
                        'Update Required',
                        'บังคับอัปเดตเวอร์ชันล่าสุด',
                        'Kemas Kini Diperlukan',
                      )
                    : AppStrings.t(
                        'Update Available',
                        'มีอัปเดตเวอร์ชันใหม่',
                        'Kemas Kini Tersedia',
                      ),
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: AppColors.neutral,
                ),
              ),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'v${info.version} (Build ${info.versionCode})'
                '${sizeMb.isNotEmpty ? ' · $sizeMb' : ''}',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textSecondary,
                ),
              ),
              if (info.mandatory) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.warningContainer,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: AppColors.warning.withValues(alpha: 0.45),
                    ),
                  ),
                  child: Text(
                    AppStrings.t(
                      'You must update to the latest version before continuing to use Cirrus EMS.',
                      'ต้องอัปเดตเป็นเวอร์ชันล่าสุดก่อนจึงจะสามารถใช้งานแอปต่อได้',
                      'Anda mesti mengemas kini ke versi terkini sebelum meneruskan penggunaan aplikasi.',
                    ),
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.onWarningContainer,
                      height: 1.38,
                    ),
                  ),
                ),
              ],
              if (info.releaseNotes.isNotEmpty) ...[
                const SizedBox(height: 12),
                ...info.releaseNotes.take(4).map(
                      (note) => Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Text(
                          '• $note',
                          style: TextStyle(
                            fontSize: 13,
                            color: AppColors.neutral,
                            height: 1.4,
                          ),
                        ),
                      ),
                    ),
              ],
              if (_waitingForPermission) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.secondary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: AppColors.secondary.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Text(
                    AppStrings.t(
                      'Please enable "Allow from this source" in Settings, then press Back. The update will continue automatically.',
                      'กรุณาเปิด "อนุญาตจากแหล่งนี้" ในหน้าตั้งค่า แล้วกดย้อนกลับ แอปจะดาวน์โหลดและติดตั้งให้อัตโนมัติ',
                      'Sila aktifkan "Benarkan daripada sumber ini" dalam Tetapan, kemudian tekan Kembali. Kemas kini akan diteruskan secara automatik.',
                    ),
                    style: TextStyle(
                      fontSize: 12.5,
                      color: AppColors.neutral,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
              if (_downloading) ...[
                const SizedBox(height: 14),
                LinearProgressIndicator(
                  value: _progress > 0 ? _progress : null,
                  color: AppColors.secondary,
                  backgroundColor: AppColors.cardBorder,
                ),
                const SizedBox(height: 6),
                Text(
                  AppStrings.t(
                    'Downloading... ${(_progress * 100).round()}%',
                    'กำลังดาวน์โหลด... ${(_progress * 100).round()}%',
                    'Memuat turun... ${(_progress * 100).round()}%',
                  ),
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
              if (_error != null) ...[
                const SizedBox(height: 10),
                Text(
                  _error!,
                  style: TextStyle(
                    fontSize: 12.5,
                    color: AppColors.error,
                  ),
                ),
              ],
            ],
          ),
        ),
        actions: [
          if (!info.mandatory && !_downloading)
            TextButton(
              onPressed: () {
                AppUpdateService.dismissedVersionCode = widget.info.versionCode;
                Navigator.of(context).pop();
              },
              child: Text(
                AppStrings.t('Later', 'ภายหลัง', 'Kemudian'),
                style: TextStyle(color: AppColors.textSecondary),
              ),
            ),
          FilledButton(
            onPressed: _downloading ? null : _startUpdate,
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.neutral,
              foregroundColor: AppColors.onNeutral,
            ),
            child: Text(
              _downloading
                  ? AppStrings.t('Downloading...', 'กำลังโหลด...', 'Memuat...')
                  : _waitingForPermission
                      ? AppStrings.t(
                          'Open Settings Again',
                          'เปิดหน้าตั้งค่าอีกครั้ง',
                          'Buka Tetapan Semula',
                        )
                      : _downloadedApkPath != null
                          ? AppStrings.t(
                              'Install Now',
                              'ติดตั้งเลย',
                              'Pasang Sekarang',
                            )
                          : AppStrings.t(
                              'Update Now',
                              'อัปเดตเลย',
                              'Kemas Kini',
                            ),
            ),
          ),
        ],
      ),
    );
  }
}
