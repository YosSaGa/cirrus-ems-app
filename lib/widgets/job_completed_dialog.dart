import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/app_strings.dart';
import '../services/app_preferences_service.dart';
import '../theme/app_theme.dart';

/// Celebratory dialog shown when a technician submits a mandatory work report.
///
/// Adapts between `completed` ("Job Completed!"), `in_progress`
/// ("Shift Report Saved!") and revision resubmission ("Report sent!").
///
/// Motion choreography (1.8 s, single controller, no loops):
/// 1. Soft glow blooms and a progress ring sweeps around the badge.
/// 2. The badge pops in with an elastic overshoot.
/// 3. The checkmark draws itself stroke-by-stroke; a light haptic tick lands
///    the moment the stroke finishes.
/// 4. Two staggered shockwave rings and a physics confetti burst (drag,
///    gravity, 3D flutter) — or twinkling sparkles for an in-progress shift.
/// 5. Title, message and button rise in with a short stagger.
///
/// Reduced motion jumps straight to the final, fully drawn state.
class JobCompletedDialog extends StatefulWidget {
  const JobCompletedDialog({
    super.key,
    required this.jobCode,
    this.isCompleted = true,
    this.isRevision = false,
  });

  final String jobCode;
  final bool isCompleted;
  final bool isRevision;

  @override
  State<JobCompletedDialog> createState() => _JobCompletedDialogState();
}

class _JobCompletedDialogState extends State<JobCompletedDialog>
    with SingleTickerProviderStateMixin {
  static const _duration = Duration(milliseconds: 1800);

  /// Point (0–1) where the checkmark finishes drawing and the burst begins.
  static const double _burstAt = 0.40;

  late final AnimationController _controller;
  late final Animation<double> _glow;
  late final Animation<double> _ringSweep;
  late final Animation<double> _badgeScale;
  late final Animation<double> _checkDraw;
  late final Animation<double> _wave1;
  late final Animation<double> _wave2;
  late final List<_Particle> _particles;
  bool _started = false;
  bool _tickFired = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: _duration)
      ..addListener(_onTick);

    Animation<double> curved(double begin, double end, Curve curve) =>
        CurvedAnimation(
          parent: _controller,
          curve: Interval(begin, end, curve: curve),
        );

    _glow = curved(0.0, 0.45, Curves.easeOutCubic);
    _ringSweep = curved(0.02, 0.34, Curves.easeInOutCubic);
    _badgeScale = Tween<double>(
      begin: 0.35,
      end: 1.0,
    ).animate(curved(0.06, 0.46, Curves.elasticOut));
    _checkDraw = curved(0.20, _burstAt, Curves.easeOutCubic);
    _wave1 = curved(_burstAt, 0.80, Curves.easeOutCubic);
    _wave2 = curved(_burstAt + 0.08, 0.92, Curves.easeOutCubic);

    final rng = math.Random(42);
    _particles = List<_Particle>.generate(44, (i) {
      // Fan mostly upward so pieces arc up, hang, then fall past the badge.
      final angle = -math.pi / 2 + (rng.nextDouble() * 2 - 1) * math.pi * 0.82;
      return _Particle(
        angle: angle,
        speed: 230 + rng.nextDouble() * 190,
        spin: (rng.nextDouble() * 2 - 1) * 9,
        flutter: 6 + rng.nextDouble() * 8,
        phase: rng.nextDouble() * math.pi * 2,
        size: 3.2 + rng.nextDouble() * 3.4,
        shape: i % 5 == 0
            ? _ParticleShape.diamond
            : (i % 3 == 0 ? _ParticleShape.circle : _ParticleShape.rect),
        colorIndex: i,
        delay: rng.nextDouble() * 0.06,
      );
    });
  }

  void _onTick() {
    if (!_tickFired && _controller.value >= _burstAt) {
      _tickFired = true;
      if (AppPreferencesService.hapticsEnabled) {
        HapticFeedback.lightImpact();
      }
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (reduceMotion) {
      _tickFired = true;
      _controller.value = 1.0;
    } else {
      if (AppPreferencesService.hapticsEnabled) {
        HapticFeedback.mediumImpact();
      }
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller
      ..removeListener(_onTick)
      ..dispose();
    super.dispose();
  }

  /// Fade + rise for the text/button stagger.
  Widget _rise(double begin, double end, Widget child) {
    final anim = CurvedAnimation(
      parent: _controller,
      curve: Interval(begin, end, curve: Curves.easeOutCubic),
    );
    return AnimatedBuilder(
      animation: anim,
      child: child,
      builder: (_, c) => Opacity(
        opacity: anim.value,
        child: Transform.translate(
          offset: Offset(0, (1 - anim.value) * 14),
          child: c,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final completed = widget.isCompleted || widget.isRevision;
    final accent = completed ? AppColors.success : AppColors.secondary;
    final accentDeep = Color.lerp(accent, Colors.black, 0.18)!;
    final glyphColor = completed ? Colors.white : const Color(0xFF0B2233);
    final confettiColors = <Color>[
      AppColors.secondary, // marine teal
      AppColors.success, // emerald
      const Color(0xFFF5B73B), // marine brass
      const Color(0xFF7CE8DD), // seafoam
      AppColors.neutral, // deep navy
    ];

    return AlertDialog(
      key: Key(
        widget.isRevision ? 'revision-submitted-dialog' : 'job-completed-dialog',
      ),
      backgroundColor: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.surface),
      ),
      contentPadding: const EdgeInsets.fromLTRB(24, 18, 24, 16),
      actionsPadding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          RepaintBoundary(
            child: SizedBox(
              height: 150,
              width: 248,
              child: AnimatedBuilder(
                animation: _controller,
                builder: (context, _) {
                  final burst = ((_controller.value - _burstAt) /
                          (1 - _burstAt))
                      .clamp(0.0, 1.0);
                  return Stack(
                    alignment: Alignment.center,
                    clipBehavior: Clip.none,
                    children: [
                      // Soft bloom behind everything.
                      Opacity(
                        opacity: (0.55 * _glow.value) *
                            (1 - 0.45 * burst),
                        child: Transform.scale(
                          scale: 0.6 + 0.6 * _glow.value,
                          child: Container(
                            width: 150,
                            height: 150,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: RadialGradient(
                                colors: [
                                  accent.withValues(alpha: 0.38),
                                  accent.withValues(alpha: 0.0),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      // Yacht bow-wake wave arcs sweeping outward beneath the badge.
                      Positioned.fill(
                        child: CustomPaint(
                          painter: _MarineWakePainter(
                            progress: (burst / 0.65).clamp(0.0, 1.0),
                            color: accent,
                          ),
                        ),
                      ),
                      // Confetti / sparkles.
                      Positioned.fill(
                        child: CustomPaint(
                          painter: completed
                              ? _ConfettiPainter(
                                  progress: burst,
                                  particles: _particles,
                                  colors: confettiColors,
                                )
                              : _SparklePainter(
                                  progress: burst,
                                  colors: confettiColors,
                                ),
                        ),
                      ),
                      // Shockwave rings.
                      _Shockwave(progress: _wave1.value, color: accent, width: 3),
                      _Shockwave(
                        progress: _wave2.value,
                        color: accent,
                        width: 1.6,
                        maxScale: 2.2,
                      ),
                      // Progress ring sweep around the badge.
                      CustomPaint(
                        size: const Size(96, 96),
                        painter: _RingSweepPainter(
                          progress: _ringSweep.value,
                          color: accent,
                          track: accent.withValues(alpha: 0.14),
                        ),
                      ),
                      // Badge + glyph.
                      Transform.scale(
                        scale: _badgeScale.value,
                        child: Container(
                          width: 70,
                          height: 70,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [accent, accentDeep],
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: accent.withValues(alpha: 0.42),
                                blurRadius: 18,
                                offset: const Offset(0, 6),
                              ),
                            ],
                          ),
                          child: completed
                              ? CustomPaint(
                                  painter: _CheckPainter(
                                    progress: _checkDraw.value,
                                    color: glyphColor,
                                  ),
                                )
                              : Opacity(
                                  opacity: _checkDraw.value,
                                  child: Transform.rotate(
                                    angle: (1 - _checkDraw.value) * -0.5,
                                    child: Transform.scale(
                                      scale: 0.6 + 0.4 * _checkDraw.value,
                                      child: Icon(
                                        Icons.assignment_turned_in_rounded,
                                        color: glyphColor,
                                        size: 34,
                                      ),
                                    ),
                                  ),
                                ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
          const SizedBox(height: 6),
          _rise(
            0.36,
            0.66,
            Text(
              widget.isRevision
                  ? AppStrings.t(
                      'Report sent!',
                      'ส่งรายงานที่แก้ไขแล้ว',
                      'Laporan dihantar!',
                    )
                  : completed
                  ? AppStrings.t(
                      'Job Completed!',
                      'จบงานเรียบร้อย',
                      'Tahniah! Kerja Selesai',
                    )
                  : AppStrings.t(
                      'Shift Report Saved!',
                      'บันทึกรายงานประจำรอบแล้ว!',
                      'Laporan Syif Disimpan!',
                    ),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 21,
                fontWeight: FontWeight.w800,
                color: AppColors.neutral,
              ),
            ),
          ),
          const SizedBox(height: 8),
          _rise(
            0.44,
            0.74,
            Text(
              widget.isRevision
                  ? AppStrings.t(
                      'Your updated report has been sent for review.',
                      'ส่งรายงานกลับไปให้ผู้ตรวจแล้ว',
                      'Laporan anda telah dihantar untuk semakan.',
                    )
                  : completed
                  ? AppStrings.t(
                      '${widget.jobCode} is completed and your work report has been submitted. Great work!',
                      'งาน ${widget.jobCode} เสร็จแล้ว และส่งรายงานเรียบร้อย',
                      '${widget.jobCode} telah selesai dan laporan kerja dihantar. Syabas!',
                    )
                  : AppStrings.t(
                      'Great work today on ${widget.jobCode}! This job stays In Progress and is ready for your next shift.',
                      'ส่งรายงาน ${widget.jobCode} แล้ว งานยังอยู่ระหว่างดำเนินการ',
                      'Kerja hebat hari ini untuk ${widget.jobCode}! Kerja ini kekal Sedang Berjalan untuk syif seterusnya.',
                    ),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13.5,
                height: 1.45,
                color: AppColors.textSecondary,
              ),
            ),
          ),
        ],
      ),
      actions: [
        _rise(
          0.52,
          0.84,
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              key: const Key('job-completed-ok-button'),
              onPressed: () => Navigator.of(context).pop(),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.neutral,
                foregroundColor: AppColors.onNeutral,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
              ),
              child: Text(
                widget.isRevision
                    ? AppStrings.t('Done', 'เรียบร้อย', 'Selesai')
                    : completed
                    ? AppStrings.t('Great!', 'ตกลง', 'Bagus!')
                    : AppStrings.t('Got It', 'รับทราบ', 'Faham'),
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _Shockwave extends StatelessWidget {
  const _Shockwave({
    required this.progress,
    required this.color,
    required this.width,
    this.maxScale = 1.9,
  });

  final double progress;
  final Color color;
  final double width;
  final double maxScale;

  @override
  Widget build(BuildContext context) {
    if (progress <= 0 || progress >= 1) return const SizedBox.shrink();
    return Opacity(
      opacity: (1 - progress) * 0.6,
      child: Transform.scale(
        scale: 1 + (maxScale - 1) * progress,
        child: Container(
          width: 72,
          height: 72,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: color, width: width),
          ),
        ),
      ),
    );
  }
}

class _RingSweepPainter extends CustomPainter {
  const _RingSweepPainter({
    required this.progress,
    required this.color,
    required this.track,
  });

  final double progress;
  final Color color;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final inset = rect.deflate(3);
    canvas.drawArc(
      inset,
      0,
      math.pi * 2,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = track,
    );
    if (progress <= 0) return;
    final sweep = math.pi * 2 * progress;
    canvas.drawArc(
      inset,
      -math.pi / 2,
      sweep,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round
        ..shader = SweepGradient(
          endAngle: sweep.clamp(0.001, math.pi * 2),
          colors: [color.withValues(alpha: 0.25 + 0.75 * progress), color],
          stops: const [0.0, 1.0],
          transform: const GradientRotation(-math.pi / 2),
        ).createShader(inset),
    );
    // 12 nautical compass bearing ticks outside the gauge ring
    final tickPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    final outerR = inset.width / 2 + 4.5;
    for (var i = 0; i < 12; i++) {
      final isCardinal = i % 3 == 0;
      final a = (i / 12) * math.pi * 2;
      final len = isCardinal ? 5.5 : 3.5;
      tickPaint
        ..strokeWidth = isCardinal ? 1.8 : 1.1
        ..color = color.withValues(
          alpha: (isCardinal ? 0.35 : 0.18) * (0.35 + 0.65 * progress),
        );
      canvas.drawLine(
        inset.center + Offset(math.cos(a) * outerR, math.sin(a) * outerR),
        inset.center +
            Offset(math.cos(a) * (outerR + len), math.sin(a) * (outerR + len)),
        tickPaint,
      );
    }

    // Bright leading head while sweeping.
    if (progress < 1) {
      final r = inset.width / 2;
      final a = -math.pi / 2 + sweep;
      final head = inset.center + Offset(math.cos(a) * r, math.sin(a) * r);
      canvas.drawCircle(head, 3.4, Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(covariant _RingSweepPainter old) =>
      old.progress != progress || old.color != color;
}

class _CheckPainter extends CustomPainter {
  const _CheckPainter({required this.progress, required this.color});

  final double progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0) return;
    final w = size.width;
    final h = size.height;
    final path = Path()
      ..moveTo(w * 0.29, h * 0.52)
      ..lineTo(w * 0.44, h * 0.66)
      ..lineTo(w * 0.72, h * 0.37);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5.2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = color;
    final metrics = path.computeMetrics().toList();
    final total = metrics.fold<double>(0, (s, m) => s + m.length);
    var remaining = total * progress;
    for (final m in metrics) {
      if (remaining <= 0) break;
      final len = math.min(remaining, m.length);
      canvas.drawPath(m.extractPath(0, len), paint);
      remaining -= len;
    }
  }

  @override
  bool shouldRepaint(covariant _CheckPainter old) =>
      old.progress != progress || old.color != color;
}

enum _ParticleShape { rect, circle, diamond }

class _Particle {
  const _Particle({
    required this.angle,
    required this.speed,
    required this.spin,
    required this.flutter,
    required this.phase,
    required this.size,
    required this.shape,
    required this.colorIndex,
    required this.delay,
  });

  final double angle;
  final double speed;
  final double spin;
  final double flutter;
  final double phase;
  final double size;
  final _ParticleShape shape;
  final int colorIndex;
  final double delay;
}

/// Confetti with exponential air drag, gravity and a cosine "flip" on the
/// x-axis to fake 3D tumbling paper.
class _ConfettiPainter extends CustomPainter {
  const _ConfettiPainter({
    required this.progress,
    required this.particles,
    required this.colors,
  });

  final double progress;
  final List<_Particle> particles;
  final List<Color> colors;

  static const double _flightSeconds = 1.08;
  static const double _drag = 2.6;
  static const double _gravity = 340;

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0 || progress >= 1) return;
    final center = Offset(size.width / 2, size.height / 2);
    final paint = Paint()..style = PaintingStyle.fill;

    for (final p in particles) {
      final local = ((progress - p.delay) / (1 - p.delay)).clamp(0.0, 1.0);
      if (local <= 0) continue;
      final t = local * _flightSeconds;
      final travel = p.speed * (1 - math.exp(-_drag * t)) / _drag;
      final dx = math.cos(p.angle) * travel;
      final dy = math.sin(p.angle) * travel + 0.5 * _gravity * t * t;
      final fade = local < 0.7 ? 1.0 : (1 - (local - 0.7) / 0.3);
      if (fade <= 0) continue;

      paint.color = colors[p.colorIndex % colors.length].withValues(
        alpha: 0.95 * fade,
      );
      canvas.save();
      canvas.translate(center.dx + dx, center.dy + dy);
      canvas.rotate(p.phase + p.spin * t);
      final flip = math.cos(p.phase + p.flutter * t);
      switch (p.shape) {
        case _ParticleShape.circle:
          canvas.drawCircle(Offset.zero, p.size * 0.5, paint);
        case _ParticleShape.rect:
          canvas.scale(flip, 1);
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromCenter(
                center: Offset.zero,
                width: p.size * 1.7,
                height: p.size,
              ),
              const Radius.circular(1.2),
            ),
            paint,
          );
        case _ParticleShape.diamond:
          canvas.scale(flip, 1);
          final d = p.size * 1.15;
          final path = Path()
            ..moveTo(0, -d)
            ..lineTo(d * 0.72, 0)
            ..lineTo(0, d)
            ..lineTo(-d * 0.72, 0)
            ..close();
          canvas.drawPath(path, paint);
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _ConfettiPainter old) =>
      old.progress != progress;
}

/// Symmetrical curved yacht bow-wake arcs sweeping outward beneath the badge.
class _MarineWakePainter extends CustomPainter {
  const _MarineWakePainter({required this.progress, required this.color});

  final double progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0 || progress >= 1) return;
    final ease = Curves.easeOutCubic.transform(progress);
    final wakeFade = progress < 0.4 ? 1.0 : (1.0 - (progress - 0.4) / 0.6);
    if (wakeFade <= 0) return;

    final cx = size.width / 2;
    final cy = size.height / 2 + 12;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 2.2
      ..color = color.withValues(alpha: 0.45 * wakeFade);

    for (final side in const [-1.0, 1.0]) {
      final spread = 24.0 + ease * 58.0;
      final path = Path()
        ..moveTo(cx + side * (16.0 + ease * 18.0), cy + 10.0)
        ..quadraticBezierTo(
          cx + side * (spread * 0.72),
          cy + 2.0 - ease * 10.0,
          cx + side * spread,
          cy - 12.0 - ease * 14.0,
        );
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _MarineWakePainter old) =>
      old.progress != progress || old.color != color;
}

/// Gentle twinkling four-point stars for an in-progress shift report.
class _SparklePainter extends CustomPainter {
  const _SparklePainter({required this.progress, required this.colors});

  final double progress;
  final List<Color> colors;

  static const int _count = 16;

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0 || progress >= 1) return;
    final center = Offset(size.width / 2, size.height / 2);
    final paint = Paint()..style = PaintingStyle.fill;

    for (var i = 0; i < _count; i++) {
      final start = (i % 6) * 0.08;
      final local = ((progress - start) / 0.55).clamp(0.0, 1.0);
      if (local <= 0 || local >= 1) continue;
      final angle = (i / _count) * math.pi * 2 + (i.isEven ? 0.2 : -0.15);
      final radius = 52.0 + (i % 3) * 18 + 14 * Curves.easeOut.transform(local);
      final drift = -10 * local;
      final pos = center +
          Offset(math.cos(angle) * radius, math.sin(angle) * radius * 0.62 + drift);
      final twinkle = math.sin(math.pi * local);
      final s = (i.isEven ? 6.5 : 4.5) * twinkle;
      paint.color = colors[i % 3].withValues(alpha: 0.9 * twinkle);

      final star = Path()
        ..moveTo(pos.dx, pos.dy - s)
        ..quadraticBezierTo(pos.dx, pos.dy, pos.dx + s, pos.dy)
        ..quadraticBezierTo(pos.dx, pos.dy, pos.dx, pos.dy + s)
        ..quadraticBezierTo(pos.dx, pos.dy, pos.dx - s, pos.dy)
        ..quadraticBezierTo(pos.dx, pos.dy, pos.dx, pos.dy - s)
        ..close();
      canvas.drawPath(star, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _SparklePainter old) =>
      old.progress != progress;
}
