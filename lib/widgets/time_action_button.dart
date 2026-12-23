import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/app_strings.dart';
import '../services/app_preferences_service.dart';
import '../theme/app_theme.dart';

/// Floating circular hero attendance control with concentric halo ring,
/// subtle 60fps ripple pulse when open/interactive, layered depth,
/// native Material ink/keyboard activation, and a 21st.dev-inspired
/// Liquid Wave porthole loader while an action is running (zero spinning ring).
/// Eligibility belongs to AttendanceScreen and the backend, not this widget.
class TimeActionButton extends StatefulWidget {
  const TimeActionButton({
    super.key,
    required this.label,
    required this.icon,
    required this.onPressed,
    this.loading = false,
    this.enabled = true,
    this.completed = false,
    this.hint,
  });

  final String label;
  final IconData icon;
  final VoidCallback? onPressed;
  final bool loading;
  final bool enabled;
  final bool completed;
  final String? hint;

  @override
  State<TimeActionButton> createState() => _TimeActionButtonState();
}

class _TimeActionButtonState extends State<TimeActionButton>
    with TickerProviderStateMixin {
  late final AnimationController _pulseController;
  late final AnimationController _loadingController;
  late final Animation<double> _rippleScale;
  late final Animation<double> _rippleOpacity;
  late final Animation<double> _haloScale;
  bool _pressed = false;

  bool get _interactive =>
      widget.enabled && !widget.loading && widget.onPressed != null;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    );
    _loadingController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    );
    _rippleScale = Tween<double>(begin: 0.96, end: 1.15).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeOutCubic),
    );
    _rippleOpacity = Tween<double>(begin: 0.42, end: 0.0).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeOut),
    );
    _haloScale = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween<double>(
          begin: 1.0,
          end: 1.025,
        ).chain(CurveTween(curve: Curves.easeInOut)),
        weight: 50,
      ),
      TweenSequenceItem(
        tween: Tween<double>(
          begin: 1.025,
          end: 1.0,
        ).chain(CurveTween(curve: Curves.easeInOut)),
        weight: 50,
      ),
    ]).animate(_pulseController);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncAnimations();
  }

  @override
  void didUpdateWidget(covariant TimeActionButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_interactive && _pressed) {
      _pressed = false;
    }
    _syncAnimations();
  }

  void _syncAnimations() {
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final inWidgetTest =
        WidgetsBinding.instance.runtimeType.toString().contains('Test');
    final shouldPulse = _interactive && !reduceMotion && !inWidgetTest && !kIsWeb;
    if (shouldPulse) {
      if (!_pulseController.isAnimating) {
        _pulseController.repeat();
      }
    } else {
      if (_pulseController.isAnimating) {
        _pulseController.stop();
      }
      _pulseController.value = 0.0;
    }

    final shouldLoad = widget.loading && !reduceMotion && !inWidgetTest;
    if (shouldLoad) {
      if (!_loadingController.isAnimating) {
        _loadingController.repeat();
      }
    } else {
      if (_loadingController.isAnimating) {
        _loadingController.stop();
      }
      _loadingController.value = widget.loading ? 0.35 : 0.0;
    }
  }

  int _loadingStageStep() {
    final h = (widget.hint ?? '').toLowerCase();
    if (h.contains('upload') || h.contains('อัปโหลด') || h.contains('muat')) {
      return 2;
    }
    if (h.contains('gps') ||
        h.contains('submit') ||
        h.contains('check-in') ||
        h.contains('check-out') ||
        h.contains('starting') ||
        h.contains('break') ||
        h.contains('resum') ||
        h.contains('พิกัด') ||
        h.contains('บันทึก') ||
        h.contains('เริ่ม') ||
        h.contains('พัก') ||
        h.contains('กลับ')) {
      return 3;
    }
    return 1;
  }

  String _loadingHeadline() {
    final l = widget.label.toLowerCase();
    if (l.contains('check out') ||
        l.contains('ลงเวลาออก') ||
        l.contains('daftar keluar')) {
      return AppStrings.t(
        'Checking Out...',
        'กำลังเช็คเอาท์...',
        'Mendaftar Keluar...',
      );
    }
    if (l.contains('check in') ||
        l.contains('ลงเวลาเข้า') ||
        l.contains('daftar masuk')) {
      return AppStrings.t(
        'Checking In...',
        'กำลังเช็คอิน...',
        'Mendaftar Masuk...',
      );
    }
    if (l.contains('start') || l.contains('เริ่มงาน') || l.contains('mula')) {
      return AppStrings.t(
        'Starting Job...',
        'กำลังเริ่มงาน...',
        'Memulakan Kerja...',
      );
    }
    if (l.contains('end') ||
        l.contains('เลิกงาน') ||
        l.contains('จบงาน') ||
        l.contains('tamat')) {
      return AppStrings.t(
        'Ending Shift...',
        'กำลังจบงาน...',
        'Menamatkan Syif...',
      );
    }
    return AppStrings.t(
      'Processing...',
      'กำลังดำเนินการ...',
      'Memproses...',
    );
  }

  IconData _loadingStageIcon() {
    final h = (widget.hint ?? '').toLowerCase();
    if (h.contains('camera') || h.contains('กล้อง') || h.contains('kamera')) {
      return Icons.photo_camera_rounded;
    }
    if (h.contains('upload') || h.contains('อัปโหลด') || h.contains('muat')) {
      return Icons.cloud_upload_rounded;
    }
    if (h.contains('gps') || h.contains('พิกัด')) {
      return Icons.my_location_rounded;
    }
    if (h.contains('break') || h.contains('พัก') || h.contains('rehat')) {
      return Icons.coffee_rounded;
    }
    if (h.contains('resum') || h.contains('กลับ') || h.contains('sambung')) {
      return Icons.play_arrow_rounded;
    }
    return widget.icon;
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _loadingController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final interactive = _interactive;
    final isCompleted = widget.completed && !widget.loading;
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final screenSize = MediaQuery.sizeOf(context);
    final usableHeight =
        screenSize.height - MediaQuery.paddingOf(context).vertical;
    final isCompactHeight = usableHeight < 760;
    final diameter = isCompactHeight
        ? (screenSize.width * 0.42).clamp(150.0, 174.0)
        : (screenSize.width * 0.48).clamp(172.0, 202.0);
    final haloSize = diameter + (isCompactHeight ? 18 : 22);
    final loadingStep = _loadingStageStep();
    final targetFill = loadingStep == 1
        ? 0.38
        : loadingStep == 2
        ? 0.68
        : 0.90;
    final ink = widget.loading
        ? Colors.white
        : (isCompleted
              ? AppColors.neutral
              : (widget.enabled
                    ? AppColors.timeActionForeground
                    : AppColors.textSecondary));

    final activeEnd = Color.lerp(
      AppColors.secondary,
      AppColors.ambientGradientStart,
      0.24,
    )!;
    final navyEnd = Color.lerp(
      AppColors.ambientGradientStart,
      AppColors.secondary,
      0.16,
    )!;

    final buttonContent = Material(
      type: MaterialType.transparency,
      shape: const CircleBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        customBorder: const CircleBorder(),
        onHighlightChanged: interactive
            ? (down) {
                if (_pressed != down) {
                  setState(() => _pressed = down);
                }
              }
            : null,
        onTap: interactive
            ? () {
                if (AppPreferencesService.hapticsEnabled) {
                  HapticFeedback.mediumImpact();
                }
                widget.onPressed?.call();
              }
            : null,
        canRequestFocus: interactive,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: widget.loading ? 52 : 56,
              height: widget.loading ? 52 : 56,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: widget.loading
                    ? AppColors.ambientGradientStart.withValues(alpha: 0.58)
                    : (isCompleted
                          ? AppColors.ambientGradientStart
                          : (widget.enabled
                                ? AppColors.ambientGradientStart.withValues(
                                    alpha: 0.14,
                                  )
                                : AppColors.primary)),
                border: widget.loading
                    ? Border.all(
                        color: Colors.white.withValues(alpha: 0.32),
                        width: 1.2,
                      )
                    : null,
                boxShadow: isCompleted
                    ? [
                        BoxShadow(
                          color: AppColors.ambientGradientStart.withValues(
                            alpha: 0.20,
                          ),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ]
                    : null,
              ),
              alignment: Alignment.center,
              child: widget.loading
                  ? AnimatedSwitcher(
                      duration: reduceMotion
                          ? Duration.zero
                          : const Duration(milliseconds: 240),
                      transitionBuilder: (child, anim) => FadeTransition(
                        opacity: anim,
                        child: ScaleTransition(
                          scale: Tween<double>(
                            begin: 0.76,
                            end: 1.0,
                          ).animate(anim),
                          child: child,
                        ),
                      ),
                      child: Icon(
                        _loadingStageIcon(),
                        key: ValueKey(_loadingStageIcon()),
                        color: Colors.white,
                        size: 26,
                      ),
                    )
                  : Icon(
                      isCompleted ? Icons.check_rounded : widget.icon,
                      color: isCompleted ? AppColors.secondary : ink,
                      size: isCompleted ? 28 : 30,
                    ),
            ),
            SizedBox(height: widget.loading ? 8 : 10),
            if (widget.loading) ...[
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: AnimatedSwitcher(
                  duration: reduceMotion
                      ? Duration.zero
                      : const Duration(milliseconds: 200),
                  child: Text(
                    _loadingHeadline(),
                    key: ValueKey(_loadingHeadline()),
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 15.5,
                      height: 1.15,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.3,
                      color: Colors.white,
                      shadows: [
                        Shadow(
                          color: Color(0x66000000),
                          blurRadius: 6,
                          offset: Offset(0, 1),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var i = 1; i <= 3; i++)
                    AnimatedContainer(
                      duration: reduceMotion
                          ? Duration.zero
                          : const Duration(milliseconds: 220),
                      curve: Curves.easeOutCubic,
                      width: i == loadingStep
                          ? 20
                          : (i < loadingStep ? 10 : 8),
                      height: 4.5,
                      margin: EdgeInsets.only(right: i == 3 ? 0 : 4),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                        color: i == loadingStep
                            ? AppColors.secondary
                            : (i < loadingStep
                                  ? AppColors.secondary.withValues(alpha: 0.72)
                                  : Colors.white.withValues(alpha: 0.24)),
                      ),
                    ),
                ],
              ),
            ] else
              Text(
                widget.label.toUpperCase(),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 24,
                  height: 1.05,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.2,
                  color: ink,
                ),
              ),
          ],
        ),
      ),
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          label: [
            widget.label,
            if (widget.loading) 'Processing' else ?widget.hint,
          ].join(', '),
          button: true,
          enabled: interactive,
          onTap: interactive ? widget.onPressed : null,
          child: ExcludeSemantics(
            child: RepaintBoundary(
              child: SizedBox(
                width: haloSize + 24,
                height: haloSize + 24,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    if (interactive)
                      AnimatedBuilder(
                        animation: _pulseController,
                        builder: (context, _) {
                          return Transform.scale(
                            scale: _rippleScale.value,
                            child: Container(
                              width: haloSize,
                              height: haloSize,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: AppColors.secondary.withValues(
                                    alpha: _rippleOpacity.value,
                                  ),
                                  width: 2.2,
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    AnimatedBuilder(
                      animation: _haloScale,
                      builder: (context, child) {
                        return Transform.scale(
                          scale: interactive ? _haloScale.value : 1.0,
                          child: child,
                        );
                      },
                      child: Container(
                        width: haloSize,
                        height: haloSize,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: widget.loading
                              ? AppColors.secondary.withValues(alpha: 0.10)
                              : (isCompleted
                                    ? AppColors.secondary.withValues(alpha: 0.06)
                                    : (widget.enabled
                                          ? AppColors.secondary.withValues(
                                              alpha: 0.14,
                                            )
                                          : AppColors.neutral.withValues(
                                              alpha: 0.04,
                                            ))),
                          border: isCompleted
                              ? null
                              : Border.all(
                                  color: widget.loading
                                      ? AppColors.secondary.withValues(
                                          alpha: 0.40,
                                        )
                                      : (widget.enabled
                                            ? AppColors.secondary.withValues(
                                                alpha: 0.32,
                                              )
                                            : AppColors.cardBorder.withValues(
                                                alpha: 0.9,
                                              )),
                                  width: 1.2,
                                ),
                        ),
                      ),
                    ),
                    AnimatedScale(
                      scale: interactive && _pressed ? 0.965 : 1.0,
                      duration: const Duration(milliseconds: 90),
                      curve: Curves.easeOutCubic,
                      child: AnimatedContainer(
                        duration: reduceMotion
                            ? Duration.zero
                            : const Duration(milliseconds: 260),
                        curve: Curves.easeOutCubic,
                        width: diameter,
                        height: diameter,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: widget.loading
                              ? LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [
                                    AppColors.ambientGradientStart,
                                    navyEnd,
                                  ],
                                )
                              : (!isCompleted && widget.enabled
                                    ? LinearGradient(
                                        begin: Alignment.topLeft,
                                        end: Alignment.bottomRight,
                                        colors: [
                                          AppColors.secondary,
                                          activeEnd,
                                        ],
                                      )
                                    : null),
                          color: (widget.loading || (!isCompleted && widget.enabled))
                              ? null
                              : AppColors.surface,
                          border: Border.all(
                            color: widget.loading
                                ? AppColors.secondary.withValues(alpha: 0.25)
                                : (isCompleted
                                      ? AppColors.secondary.withValues(
                                          alpha: 0.55,
                                        )
                                      : (widget.enabled
                                            ? Colors.white.withValues(
                                                alpha: 0.36,
                                              )
                                            : AppColors.cardBorder)),
                            width: widget.enabled || widget.loading ? 2.0 : 1.5,
                          ),
                          boxShadow: widget.loading
                              ? [
                                  BoxShadow(
                                    color: AppColors.ambientGradientStart
                                        .withValues(alpha: 0.34),
                                    blurRadius: 24,
                                    offset: const Offset(0, 10),
                                  ),
                                  BoxShadow(
                                    color: AppColors.secondary.withValues(
                                      alpha: 0.28,
                                    ),
                                    blurRadius: 16,
                                    offset: const Offset(0, 4),
                                  ),
                                ]
                              : (!isCompleted && widget.enabled
                                    ? [
                                        BoxShadow(
                                          color: AppColors.secondary.withValues(
                                            alpha: 0.36,
                                          ),
                                          blurRadius: 24,
                                          offset: const Offset(0, 10),
                                        ),
                                        BoxShadow(
                                          color: AppColors.ambientGradientStart
                                              .withValues(alpha: 0.22),
                                          blurRadius: 14,
                                          offset: const Offset(0, 4),
                                        ),
                                      ]
                                    : [
                                        BoxShadow(
                                          color: AppColors.neutral.withValues(
                                            alpha: 0.08,
                                          ),
                                          blurRadius: 18,
                                          offset: const Offset(0, 8),
                                        ),
                                        BoxShadow(
                                          color: Colors.black.withValues(
                                            alpha: 0.03,
                                          ),
                                          blurRadius: 4,
                                          offset: const Offset(0, 2),
                                        ),
                                      ]),
                        ),
                        child: widget.loading
                            ? ClipOval(
                                child: Stack(
                                  fit: StackFit.expand,
                                  children: [
                                    TweenAnimationBuilder<double>(
                                      tween: Tween<double>(end: targetFill),
                                      duration: reduceMotion
                                          ? Duration.zero
                                          : const Duration(milliseconds: 650),
                                      curve: Curves.easeOutCubic,
                                      builder: (_, fill, _) => AnimatedBuilder(
                                        animation: _loadingController,
                                        builder: (_, _) => CustomPaint(
                                          painter: _BorderBeamProcessingPainter(
                                            progress: _loadingController.value,
                                            progressFraction: fill,
                                            beamColor: AppColors.secondary,
                                            deepNavy:
                                                AppColors.ambientGradientStart,
                                          ),
                                        ),
                                      ),
                                    ),
                                    buttonContent,
                                  ],
                                ),
                              )
                            : buttonContent,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        if (widget.hint != null && widget.hint!.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: ExcludeSemantics(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                  border: Border.all(
                    color: widget.loading
                        ? AppColors.secondary.withValues(alpha: 0.75)
                        : AppColors.cardBorder,
                    width: widget.loading ? 1.3 : 1.0,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (isCompleted) ...[
                      Container(
                        width: 6,
                        height: 6,
                        margin: const EdgeInsets.only(right: 7),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: AppColors.secondary,
                        ),
                      ),
                    ],
                    if (widget.loading) ...[
                      for (var i = 1; i <= 3; i++)
                        AnimatedContainer(
                          duration: reduceMotion
                              ? Duration.zero
                              : const Duration(milliseconds: 200),
                          width: i == loadingStep ? 14 : 6,
                          height: 6,
                          margin: EdgeInsets.only(right: i == 3 ? 7 : 3),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(AppRadius.pill),
                            color: i <= loadingStep
                                ? AppColors.secondary
                                : AppColors.cardBorder,
                          ),
                        ),
                    ],
                    Flexible(
                      child: AnimatedSwitcher(
                        duration: reduceMotion
                            ? Duration.zero
                            : const Duration(milliseconds: 240),
                        transitionBuilder: (child, anim) => FadeTransition(
                          opacity: anim,
                          child: SlideTransition(
                            position: Tween<Offset>(
                              begin: const Offset(0, 0.25),
                              end: Offset.zero,
                            ).animate(anim),
                            child: child,
                          ),
                        ),
                        child: Text(
                          widget.hint!,
                          key: ValueKey(widget.hint),
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: widget.loading || isCompleted
                                ? AppColors.neutral
                                : AppColors.textSecondary,
                            fontWeight: widget.loading || isCompleted
                                ? FontWeight.w700
                                : FontWeight.w600,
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
    );
  }
}

/// Ported from 21st.dev `Border Beam` (id: 34377 by appica-dev):
/// high-energy conic comet beam sweeping around the circular edge with a soft
/// radial sonar pulse, inner stepped progress arc, and luminous comet head.
class _BorderBeamProcessingPainter extends CustomPainter {
  const _BorderBeamProcessingPainter({
    required this.progress,
    required this.progressFraction,
    required this.beamColor,
    required this.deepNavy,
  });

  final double progress;
  final double progressFraction;
  final Color beamColor;
  final Color deepNavy;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.shortestSide / 2;

    // 1. Subtle radial contrast vignette so center copy stays razor-sharp
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..shader = RadialGradient(
          colors: [
            deepNavy.withValues(alpha: 0.15),
            deepNavy.withValues(alpha: 0.65),
          ],
        ).createShader(Offset.zero & size),
    );

    // 2. Expanding sonar pulse ring radiating from center badge
    final pulseRadius = radius * (0.28 + 0.66 * progress);
    final pulseAlpha = (1.0 - progress).clamp(0.0, 1.0) * 0.34;
    if (pulseAlpha > 0.01) {
      canvas.drawCircle(
        center,
        pulseRadius,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8
          ..color = beamColor.withValues(alpha: pulseAlpha),
      );
    }

    // 3. Inner progress track + stepped progress arc
    final trackRadius = radius - 10;
    final trackRect = Rect.fromCircle(center: center, radius: trackRadius);
    canvas.drawCircle(
      center,
      trackRadius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..color = Colors.white.withValues(alpha: 0.12),
    );
    final sweepProgress =
        (progressFraction.clamp(0.08, 0.96)) * math.pi * 2;
    canvas.drawArc(
      trackRect,
      -math.pi / 2,
      sweepProgress,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round
        ..color = beamColor.withValues(alpha: 0.65),
    );

    // 4. 21st.dev Border Beam primary conic comet + 180-deg echo comet
    final beamRadius = radius - 3.0;
    final beamRect = Rect.fromCircle(center: center, radius: beamRadius);
    final startAngle = progress * math.pi * 2 - math.pi / 2;

    void drawComet(double angle, {required double opacityScale}) {
      const tailSpan = math.pi * 0.52;
      final tailStart = angle - tailSpan;
      final gradient = SweepGradient(
        startAngle: 0.0,
        endAngle: tailSpan,
        transform: GradientRotation(tailStart),
        colors: [
          beamColor.withValues(alpha: 0.0),
          beamColor.withValues(alpha: 0.55 * opacityScale),
          Color.lerp(beamColor, Colors.white, 0.65)!.withValues(
            alpha: 0.95 * opacityScale,
          ),
        ],
        stops: const [0.0, 0.72, 1.0],
      );

      // Soft outer glow halo
      canvas.drawArc(
        beamRect,
        tailStart,
        tailSpan,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 7.5
          ..strokeCap = StrokeCap.round
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4.5)
          ..shader = gradient.createShader(beamRect),
      );

      // Crisp beam core
      canvas.drawArc(
        beamRect,
        tailStart,
        tailSpan,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.8
          ..strokeCap = StrokeCap.round
          ..shader = gradient.createShader(beamRect),
      );

      // Luminous comet head dot
      final headOffset = Offset(
        center.dx + math.cos(angle) * beamRadius,
        center.dy + math.sin(angle) * beamRadius,
      );
      canvas.drawCircle(
        headOffset,
        3.2,
        Paint()..color = Colors.white.withValues(alpha: 0.96 * opacityScale),
      );
    }

    drawComet(startAngle, opacityScale: 1.0);
    drawComet(startAngle + math.pi, opacityScale: 0.38);
  }

  @override
  bool shouldRepaint(covariant _BorderBeamProcessingPainter old) =>
      old.progress != progress ||
      old.progressFraction != progressFraction ||
      old.beamColor != beamColor ||
      old.deepNavy != deepNavy;
}
