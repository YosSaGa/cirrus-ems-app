import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';

import '../l10n/app_strings.dart';
import '../models/captured_photo.dart';
import '../theme/app_theme.dart';
import '../widgets/primary_action_button.dart';
import '../widgets/primary_cta_button.dart';
import '../widgets/status_banner.dart';
import '../widgets/web_photo_picker_overlay.dart';

Uint8List _flipFrontSelfieHorizontal(Uint8List bytes) {
  final decoded = img.decodeImage(bytes);
  if (decoded == null) return bytes;
  final oriented = img.bakeOrientation(decoded);
  final flipped = img.flipHorizontal(oriented);
  return Uint8List.fromList(img.encodeJpg(flipped, quality: 88));
}

/// Self-contained camera capture screen. Returns one photo via Navigator.pop.
enum _Phase {
  initializing,
  permissionDenied,
  unavailable,
  ready,
  capturing,
  preview,
  failure,
}

class AttendanceCameraScreen extends StatefulWidget {
  const AttendanceCameraScreen({
    super.key,
    this.initialLensDirection = CameraLensDirection.front,
    this.allowGallery = false,
    this.titleLabel,
  });

  final CameraLensDirection initialLensDirection;
  final bool allowGallery;
  final String? titleLabel;

  @override
  State<AttendanceCameraScreen> createState() => _AttendanceCameraScreenState();
}

class _AttendanceCameraScreenState extends State<AttendanceCameraScreen>
    with WidgetsBindingObserver {
  _Phase _phase = _Phase.initializing;
  String? _errorMessage;

  CameraController? _controller;
  CapturedPhoto? _preview;

  List<CameraDescription> _cameras = const [];
  int _selectedCameraIndex = 0;

  bool get _hasMultipleCameras => _cameras.length > 1;

  /// Guards against concurrent camera-switch operations.
  bool _switchingCamera = false;

  /// Guards against concurrent camera initialization (e.g. `resumed` firing
  /// while the first `initialize()` is still running after permission grant).
  bool _openingController = false;

  /// Prevents overlapping camera initialization requests.
  int _cameraRequestId = 0;

  /// Tracks whether the app is currently active.
  bool _appIsResumed = true;

  /// Serializes camera disposal operations.
  Future<void> _cameraDisposal = Future<void>.value();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initializeCamera();
  }

  /// Releases camera on background, re-opens the same camera on resume.
  /// Intentionally ignores [AppLifecycleState.inactive] because Android's
  /// runtime camera permission dialog fires `inactive` while initializing.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      _appIsResumed = false;

      // Invalidate any camera initialization currently in progress.
      _cameraRequestId++;

      _disposeController();

      if (mounted && (_phase == _Phase.ready || _phase == _Phase.capturing)) {
        setState(() {
          _phase = _Phase.initializing;
        });
      }

      return;
    }

    if (state == AppLifecycleState.resumed) {
      _appIsResumed = true;

      if (_cameras.isNotEmpty &&
          _controller == null &&
          !_openingController &&
          (_phase == _Phase.ready ||
              _phase == _Phase.initializing ||
              _phase == _Phase.failure ||
              _phase == _Phase.permissionDenied)) {
        _openController(_selectedCameraIndex);
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);

    _appIsResumed = false;
    _cameraRequestId++;

    _disposeController();

    super.dispose();
  }

  Future<void> _disposeController() {
    final controller = _controller;
    _controller = null;

    if (controller == null) {
      return _cameraDisposal;
    }

    _cameraDisposal = _cameraDisposal.then((_) async {
      try {
        await controller.dispose();
      } catch (_) {
        // Continue lifecycle cleanup even if disposal fails.
      }
    });

    return _cameraDisposal;
  }

  Future<void> _initializeCamera() async {
    setState(() {
      _phase = _Phase.initializing;
      _errorMessage = null;
    });

    List<CameraDescription> cameras;
    try {
      cameras = await availableCameras();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _phase = _Phase.unavailable;
        _errorMessage = 'Could not detect any camera on this device.';
      });
      return;
    }

    if (cameras.isEmpty) {
      if (!mounted) return;
      setState(() {
        _phase = _Phase.unavailable;
        _errorMessage = 'No camera is available on this device.';
      });
      return;
    }

    _cameras = cameras;

    var initialIndex = _findPreferredCameraIndex(widget.initialLensDirection);
    if (initialIndex == -1) initialIndex = 0;

    _selectedCameraIndex = initialIndex;
    await _openController(initialIndex);
  }

  int _findPreferredCameraIndex(CameraLensDirection direction) {
    final matching = <int>[];
    for (var i = 0; i < _cameras.length; i++) {
      if (_cameras[i].lensDirection == direction) {
        matching.add(i);
      }
    }
    if (matching.isEmpty) return -1;
    if (direction == CameraLensDirection.back && matching.length > 1) {
      for (final i in matching) {
        final name = _cameras[i].name.toLowerCase();
        final isSecondaryLens =
            name.contains('ultra') ||
            name.contains('telephoto') ||
            name.contains('macro');
        if (name.contains('back camera') && !isSecondaryLens) {
          return i;
        }
      }
      for (final i in matching) {
        final name = _cameras[i].name.toLowerCase();
        if (!name.contains('ultra') &&
            !name.contains('telephoto') &&
            !name.contains('macro')) {
          return i;
        }
      }
    }
    return matching.first;
  }

  Future<void> _openController(int index) async {
    if (!_appIsResumed || !mounted || _openingController) return;
    if (index < 0 || index >= _cameras.length) return;

    _openingController = true;
    final requestId = ++_cameraRequestId;

    try {
      // Wait until previous camera sessions have been released.
      if (_controller != null) {
        await _disposeController();
      }
      await _cameraDisposal;

      if (!mounted || !_appIsResumed || requestId != _cameraRequestId) {
        return;
      }

      final controller = CameraController(
        _cameras[index],
        ResolutionPreset.medium,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.jpeg,
      );

      try {
        await controller.initialize();
      } catch (e) {
        await controller.dispose();

        if (!mounted || !_appIsResumed || requestId != _cameraRequestId) {
          return;
        }

        final code = e is CameraException ? e.code : null;

        final isPermissionIssue =
            code == 'CameraAccessDenied' ||
            code == 'CameraAccessDeniedWithoutPrompt' ||
            code == 'CameraAccessRestricted' ||
            code == 'cameraPermission';

        setState(() {
          _phase = isPermissionIssue ? _Phase.permissionDenied : _Phase.failure;

          _errorMessage = isPermissionIssue
              ? 'Camera access was denied. Please allow camera access and '
                    'try again.'
              : 'The camera could not be started '
                    '(${e is CameraException ? e.description ?? e.code : e}).';
        });

        return;
      }

      // Discard an initialization that became outdated.
      if (!mounted || !_appIsResumed || requestId != _cameraRequestId) {
        await controller.dispose();
        return;
      }

      setState(() {
        _controller = controller;
        _selectedCameraIndex = index;
        _phase = _Phase.ready;
        _errorMessage = null;
      });
    } finally {
      _openingController = false;
    }
  }

  Future<void> _switchCamera() async {
    if (_switchingCamera || !_hasMultipleCameras || _phase != _Phase.ready) {
      return;
    }

    _switchingCamera = true;
    setState(() => _phase = _Phase.initializing);

    final currentDirection = _cameras[_selectedCameraIndex].lensDirection;
    final targetDirection = currentDirection == CameraLensDirection.front
        ? CameraLensDirection.back
        : CameraLensDirection.front;
    var nextIndex = _findPreferredCameraIndex(targetDirection);
    if (nextIndex == -1 || nextIndex == _selectedCameraIndex) {
      nextIndex = (_selectedCameraIndex + 1) % _cameras.length;
    }

    await _disposeController();
    await _cameraDisposal;
    if (kIsWeb) {
      // Allow iOS Safari WebKit time to release the previous MediaStreamTrack.
      await Future<void>.delayed(const Duration(milliseconds: 220));
    }

    try {
      await _openController(nextIndex);
    } finally {
      _switchingCamera = false;
    }
  }

  Future<void> _capture() async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    if (_phase != _Phase.ready) return;

    setState(() => _phase = _Phase.capturing);

    try {
      final isFrontCamera =
          controller.description.lensDirection == CameraLensDirection.front;
      final file = await controller.takePicture();
      var bytes = await file.readAsBytes();
      var mimeType = file.mimeType ?? 'image/jpeg';
      var extension = mimeType == 'image/png' ? 'png' : 'jpg';

      if (isFrontCamera) {
        bytes = await compute(_flipFrontSelfieHorizontal, bytes);
        mimeType = 'image/jpeg';
        extension = 'jpg';
      }

      if (!mounted) return;
      setState(() {
        _preview = CapturedPhoto(
          bytes: bytes,
          fileName:
              'attendance_${DateTime.now().millisecondsSinceEpoch}.$extension',
          mimeType: mimeType,
        );
        _phase = _Phase.preview;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _phase = _Phase.failure;
        _errorMessage = 'Could not capture the photo. Please try again.';
      });
    }
  }

  void _retake() {
    setState(() {
      _preview = null;
      _phase = _Phase.ready;
    });
  }

  void _confirm() {
    final preview = _preview;
    if (preview == null) return;
    Navigator.of(context).pop(preview);
  }

  void _cancel() {
    Navigator.of(context).pop(null);
  }

  Future<void> _pickFromGallery() async {
    if (_phase != _Phase.ready) return;
    try {
      final picker = ImagePicker();
      final file = kIsWeb
          ? await picker.pickImage(source: ImageSource.gallery)
          : await picker.pickImage(
              source: ImageSource.gallery,
              imageQuality: 85,
              maxWidth: 1600,
            );
      if (file == null || !mounted) return;
      final bytes = await file.readAsBytes();
      if (bytes.isEmpty || !mounted) return;
      final rawMime = file.mimeType?.trim().toLowerCase() ?? '';
      final lower = file.name.toLowerCase();
      final mimeType = rawMime.startsWith('image/')
          ? rawMime
          : lower.endsWith('.png')
              ? 'image/png'
              : lower.endsWith('.webp')
                  ? 'image/webp'
                  : 'image/jpeg';
      final fileName = file.name.trim().isNotEmpty
          ? file.name.trim()
          : 'gallery_${DateTime.now().millisecondsSinceEpoch}.jpg';
      Navigator.of(context).pop(
        CapturedPhoto(
          bytes: bytes,
          fileName: fileName,
          mimeType: mimeType,
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppStrings.t(
              'Unable to load photo from device.',
              'ไม่สามารถเลือกรูปจากในเครื่องได้',
              'Tidak dapat memuatkan foto dari peranti.',
            ),
          ),
        ),
      );
    }
  }

  Widget _buildShutterRow() {
    final ready = _phase == _Phase.ready;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        SizedBox(
          width: 56,
          height: 56,
          child: widget.allowGallery
              ? WebPhotoPickerOverlay(
                  enabled: ready,
                  multiple: false,
                  maxCount: 1,
                  onPhotosPicked: (picked) {
                    if (!mounted || picked.isEmpty) return;
                    Navigator.of(context).pop(picked.first);
                  },
                  child: _GalleryShortcutButton(
                    onPressed: ready ? _pickFromGallery : null,
                  ),
                )
              : null,
        ),
        const SizedBox(width: 28),
        _ShutterButton(
          busy: _phase == _Phase.capturing,
          onPressed: ready
              ? () {
                  HapticFeedback.mediumImpact();
                  _capture();
                }
              : null,
        ),
        const SizedBox(width: 28),
        const SizedBox(width: 56, height: 56),
      ],
    );
  }

  static const Color _cameraBg = Color(0xFF0A141E);

  Widget _buildTopBar(bool isPreview) {
    return Row(
      children: [
        _CloseButton(onPressed: _cancel),
        Expanded(
          child: Center(
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 6,
              ),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(AppRadius.pill),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.14),
                ),
              ),
              child: Text(
                isPreview
                    ? (widget.titleLabel != null &&
                              widget.titleLabel!.trim().isNotEmpty
                          ? '${widget.titleLabel!.trim()} · ${AppStrings.t('Review', 'ตรวจรูป', 'Semak')}'
                          : AppStrings.t(
                              'Review Photo',
                              'ตรวจสอบรูปภาพ',
                              'Semak Foto',
                            ))
                    : (widget.titleLabel != null &&
                              widget.titleLabel!.trim().isNotEmpty
                          ? widget.titleLabel!.trim()
                          : AppStrings.t(
                              'Attendance Photo',
                              'ถ่ายรูปยืนยันตัวตน',
                              'Foto Kehadiran',
                            )),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.3,
                ),
              ),
            ),
          ),
        ),
        if (!isPreview && _hasMultipleCameras && _phase == _Phase.ready)
          _SwitchCameraButton(
            busy: _switchingCamera,
            onPressed: _switchCamera,
          )
        else
          const SizedBox(width: 48),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final isPreview = _phase == _Phase.preview;
    final useWebColumnLayout =
        kIsWeb && (_phase == _Phase.ready || _phase == _Phase.capturing);
    return Scaffold(
      backgroundColor: _cameraBg,
      body: SafeArea(
        child: useWebColumnLayout
            ? Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.md,
                      AppSpacing.sm,
                      AppSpacing.md,
                      AppSpacing.sm,
                    ),
                    child: _buildTopBar(false),
                  ),
                  Expanded(
                    child: _buildWebCameraPreview(),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 14, 24, 24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          AppStrings.t(
                            'Position your face clearly in frame',
                            'จัดใบหน้าให้อยู่ในกรอบชัดเจนก่อนถ่าย',
                            'Pastikan wajah jelas dalam bingkai',
                          ),
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.85),
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 16),
                        _buildShutterRow(),
                      ],
                    ),
                  ),
                ],
              )
            : Stack(
                children: [
                  Positioned.fill(child: _buildPhaseBody(context)),
                  Positioned(
                    top: AppSpacing.sm,
                    left: AppSpacing.md,
                    right: AppSpacing.md,
                    child: _buildTopBar(isPreview),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _buildWebCameraPreview() {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) {
      return _CenteredMessage(
        child: CircularProgressIndicator(color: AppColors.secondary),
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Center(
        child: ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: CameraPreview(controller),
        ),
      ),
    );
  }

  Widget _buildPhaseBody(BuildContext context) {
    switch (_phase) {
      case _Phase.initializing:
        return _CenteredMessage(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircularProgressIndicator(color: AppColors.secondary),
              SizedBox(height: AppSpacing.lg),
              Text(
                'Preparing camera...',
                style: TextStyle(color: Colors.white, fontSize: 15),
              ),
            ],
          ),
        );

      case _Phase.permissionDenied:
        return _CenteredMessage(
          child: _MessagePanel(
            title: 'Camera Permission Needed',
            message:
                _errorMessage ??
                'Camera access was denied. Please allow camera access in '
                    'your device settings and try again.',
            primaryLabel: 'Try Again',
            onPrimary: _initializeCamera,
            secondaryLabel: 'Cancel',
            onSecondary: _cancel,
          ),
        );

      case _Phase.unavailable:
        return _CenteredMessage(
          child: _MessagePanel(
            title: 'Camera Unavailable',
            message:
                _errorMessage ?? 'No usable camera was found on this device.',
            primaryLabel: 'Cancel',
            onPrimary: _cancel,
          ),
        );

      case _Phase.failure:
        return _CenteredMessage(
          child: _MessagePanel(
            title: 'Capture Failed',
            message: _errorMessage ?? 'Something went wrong with the camera.',
            primaryLabel: 'Try Again',
            onPrimary: _initializeCamera,
            secondaryLabel: 'Cancel',
            onSecondary: _cancel,
          ),
        );

      case _Phase.ready:
      case _Phase.capturing:
        final controller = _controller;
        if (controller == null || !controller.value.isInitialized) {
          return _CenteredMessage(
            child: CircularProgressIndicator(color: AppColors.secondary),
          );
        }
        return Stack(
          fit: StackFit.expand,
          children: [
            Center(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(24),
                child: CameraPreview(controller),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Container(
                padding: const EdgeInsets.fromLTRB(24, 36, 24, 28),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.transparent,
                      _cameraBg.withValues(alpha: 0.88),
                    ],
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      AppStrings.t(
                        'Position your face clearly in frame',
                        'จัดใบหน้าให้อยู่ในกรอบชัดเจนก่อนถ่าย',
                        'Pastikan wajah jelas dalam bingkai',
                      ),
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.85),
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 18),
                    _buildShutterRow(),
                  ],
                ),
              ),
            ),
          ],
        );

      case _Phase.preview:
        final preview = _preview;
        if (preview == null) {
          return _CenteredMessage(
            child: CircularProgressIndicator(color: AppColors.secondary),
          );
        }
        return Column(
          children: [
            const SizedBox(height: 60),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(24),
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.black,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.14),
                      ),
                    ),
                    child: Image.memory(
                      preview.bytes,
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
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
              child: Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 52,
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          backgroundColor: Colors.white.withValues(alpha: 0.10),
                          foregroundColor: Colors.white,
                          side: BorderSide(
                            color: Colors.white.withValues(alpha: 0.42),
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(AppRadius.pill),
                          ),
                        ),
                        onPressed: () {
                          HapticFeedback.selectionClick();
                          _retake();
                        },
                        icon: const Icon(Icons.refresh_rounded, size: 19),
                        label: Text(
                          AppStrings.t('Retake', 'ถ่ายใหม่', 'Ambil Semula'),
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: SizedBox(
                      height: 52,
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.secondary,
                          foregroundColor: _cameraBg,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(AppRadius.pill),
                          ),
                        ),
                        onPressed: () {
                          HapticFeedback.mediumImpact();
                          _confirm();
                        },
                        icon: const Icon(Icons.check_rounded, size: 20),
                        label: Text(
                          AppStrings.t('Use Photo', 'ใช้รูปนี้', 'Guna Foto'),
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
    }
  }
}

class _CenteredMessage extends StatelessWidget {
  const _CenteredMessage({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: child,
      ),
    );
  }
}

class _MessagePanel extends StatelessWidget {
  const _MessagePanel({
    required this.title,
    required this.message,
    required this.primaryLabel,
    required this.onPrimary,
    this.secondaryLabel,
    this.onSecondary,
  });

  final String title;
  final String message;
  final String primaryLabel;
  final VoidCallback onPrimary;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        StatusBanner(
          variant: StatusVariant.error,
          title: title,
          message: message,
        ),
        const SizedBox(height: AppSpacing.lg),
        PrimaryCtaButton(label: primaryLabel, onPressed: onPrimary),
        if (secondaryLabel != null) ...[
          const SizedBox(height: AppSpacing.md),
          PrimaryActionButton(label: secondaryLabel!, onPressed: onSecondary),
        ],
      ],
    );
  }
}

class _SwitchCameraButton extends StatelessWidget {
  const _SwitchCameraButton({required this.busy, required this.onPressed});

  final bool busy;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.black.withValues(alpha: 0.35),
      shape: const CircleBorder(),
      child: IconButton(
        icon: busy
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2.2,
                  color: Colors.white,
                ),
              )
            : const Icon(Icons.cameraswitch_outlined, color: Colors.white),
        tooltip: 'Switch camera',
        onPressed: busy ? null : onPressed,
      ),
    );
  }
}

class _GalleryShortcutButton extends StatelessWidget {
  const _GalleryShortcutButton({required this.onPressed});

  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.black.withValues(alpha: 0.42),
      shape: CircleBorder(
        side: BorderSide(color: Colors.white.withValues(alpha: 0.22)),
      ),
      child: IconButton(
        key: const Key('camera-gallery-shortcut-button'),
        icon: const Icon(
          Icons.photo_library_outlined,
          color: Colors.white,
          size: 24,
        ),
        tooltip: AppStrings.t(
          'From Device',
          'เลือกจากเครื่อง',
          'Dari Peranti',
        ),
        onPressed: onPressed,
      ),
    );
  }
}

class _CloseButton extends StatelessWidget {
  const _CloseButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.black.withValues(alpha: 0.35),
      shape: const CircleBorder(),
      child: IconButton(
        icon: const Icon(Icons.close, color: Colors.white),
        tooltip: 'Cancel',
        onPressed: onPressed,
      ),
    );
  }
}

class _ShutterButton extends StatelessWidget {
  const _ShutterButton({required this.busy, required this.onPressed});

  final bool busy;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Capture photo',
      button: true,
      enabled: onPressed != null,
      child: GestureDetector(
        onTap: onPressed,
        child: Container(
          width: 76,
          height: 76,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.white,
            border: Border.all(color: AppColors.secondary, width: 4),
          ),
          child: Center(
            child: busy
                ? SizedBox(
                    width: 28,
                    height: 28,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.6,
                      color: AppThemePalette.defaultPalette.neutral,
                    ),
                  )
                : null,
          ),
        ),
      ),
    );
  }
}
