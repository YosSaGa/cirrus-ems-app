import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Ensures user-triggered refresh animations display smoothly for at least
/// [minDuration] on real devices while staying instant in widget tests and
/// when Reduce Motion is enabled.
Future<T> runWithMinRefreshDuration<T>(
  BuildContext context,
  Future<T> Function() action, {
  Duration minDuration = const Duration(milliseconds: 550),
}) async {
  final inWidgetTest =
      WidgetsBinding.instance.runtimeType.toString().contains('Test');
  final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
  if (inWidgetTest || reduceMotion) {
    return action();
  }
  final sw = Stopwatch()..start();
  final result = await action();
  final remaining = minDuration.inMilliseconds - sw.elapsedMilliseconds;
  if (remaining > 0) {
    await Future<void>.delayed(Duration(milliseconds: remaining));
  }
  return result;
}

/// Vertical undulating wave bars loader inspired by 21st.dev `Wave` (id 18235)
/// and `Signal Bars Loader` (id 24461). Replaces generic button spinners.
class MarineWaveBarsLoader extends StatefulWidget {
  const MarineWaveBarsLoader({
    super.key,
    this.color,
    this.height = 18,
    this.barCount = 5,
    this.barWidth = 3,
    this.gap = 3,
  });

  final Color? color;
  final double height;
  final int barCount;
  final double barWidth;
  final double gap;

  @override
  State<MarineWaveBarsLoader> createState() => _MarineWaveBarsLoaderState();
}

class _MarineWaveBarsLoaderState extends State<MarineWaveBarsLoader>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final inWidgetTest =
        WidgetsBinding.instance.runtimeType.toString().contains('Test');
    if (!reduceMotion && !inWidgetTest) {
      if (!_controller.isAnimating) {
        _controller.repeat();
      }
    } else {
      _controller.stop();
      _controller.value = 0.25;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final barColor = widget.color ?? AppColors.secondary;
    final totalWidth =
        widget.barCount * widget.barWidth + (widget.barCount - 1) * widget.gap;

    return RepaintBoundary(
      child: SizedBox(
        width: totalWidth,
        height: widget.height,
        child: CustomPaint(
          painter: _WaveBarsPainter(_controller, barColor, widget.barCount, widget.barWidth, widget.gap),
        ),
      ),
    );
  }
}

class _WaveBarsPainter extends CustomPainter {
  _WaveBarsPainter(this.phase, this.color, this.count, this.width, this.gap) : super(repaint: phase);

  final Animation<double> phase;
  final Color color;
  final int count;
  final double width;
  final double gap;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint();
    for (var i = 0; i < count; i++) {
      final wave = (1 + math.sin(phase.value * math.pi * 2 - i * 0.72)) / 2;
      final height = size.height * (0.36 + 0.64 * wave);
      final rect = Rect.fromLTWH(i * (width + gap), (size.height - height) / 2, width, height);
      paint.color = color.withValues(alpha: 0.55 + 0.45 * wave);
      canvas.drawRRect(RRect.fromRectAndRadius(rect, Radius.circular(width / 2)), paint);
    }
  }

  @override
  bool shouldRepaint(_WaveBarsPainter old) =>
      old.phase != phase || old.color != color || old.count != count || old.width != width || old.gap != gap;
}

/// Circular Deep Navy marine porthole loader inspired by 21st.dev
/// `Liquid Wave Spinner` (id 27518), with dual counter-flowing ocean waves,
/// rising micro-bubbles, and smooth fill progression.
class MarinePortholeLoader extends StatefulWidget {
  const MarinePortholeLoader({
    super.key,
    this.size = 72,
    this.progress = 0.55,
    this.icon,
  });

  final double size;
  final double progress;
  final IconData? icon;

  @override
  State<MarinePortholeLoader> createState() => _MarinePortholeLoaderState();
}

class _MarinePortholeLoaderState extends State<MarinePortholeLoader>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final inWidgetTest =
        WidgetsBinding.instance.runtimeType.toString().contains('Test');
    if (!reduceMotion && !inWidgetTest) {
      if (!_controller.isAnimating) {
        _controller.repeat();
      }
    } else {
      _controller.stop();
      _controller.value = 0.35;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final targetFill = widget.progress.clamp(0.18, 0.95);
    return RepaintBoundary(
      child: Container(
        width: widget.size,
        height: widget.size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: AppColors.ambientGradientStart,
          border: Border.all(
            color: AppColors.secondary.withValues(alpha: 0.65),
            width: 2.0,
          ),
          boxShadow: [
            BoxShadow(
              color: AppColors.secondary.withValues(alpha: 0.22),
              blurRadius: 14,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: ClipOval(
          child: Stack(
            fit: StackFit.expand,
            children: [
              TweenAnimationBuilder<double>(
                tween: Tween<double>(end: targetFill),
                duration: reduceMotion
                    ? Duration.zero
                    : const Duration(milliseconds: 450),
                curve: Curves.easeOutCubic,
                builder: (_, fill, _) => CustomPaint(
                  painter: _PortholeWavePainter(
                    phase: _controller,
                    fillFraction: fill,
                    waveColor: AppColors.secondary,
                    deepNavy: AppColors.ambientGradientStart,
                  ),
                ),
              ),
              if (widget.icon != null)
                Center(
                  child: Icon(
                    widget.icon,
                    size: widget.size * 0.38,
                    color: Colors.white,
                    shadows: const [
                      Shadow(
                        color: Color(0x66000000),
                        blurRadius: 6,
                        offset: Offset(0, 1),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PortholeWavePainter extends CustomPainter {
  const _PortholeWavePainter({
    required this.phase,
    required this.fillFraction,
    required this.waveColor,
    required this.deepNavy,
  }) : super(repaint: phase);

  final Animation<double> phase;
  final double fillFraction;
  final Color waveColor;
  final Color deepNavy;

  Path _buildWave(Size size, double baseY, double phase, double amp) {
    final path = Path()..moveTo(0, size.height);
    const steps = 24;
    for (var i = 0; i <= steps; i++) {
      final t = i / steps;
      final x = t * size.width;
      final y = baseY + math.sin(t * math.pi * 2.1 + phase) * amp;
      path.lineTo(x, y);
    }
    path
      ..lineTo(size.width, size.height)
      ..close();
    return path;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final progress = phase.value;
    final baseY = size.height * (1.0 - fillFraction);
    final phaseFwd = progress * math.pi * 2;
    final phaseBack = -progress * math.pi * 2;

    canvas.drawPath(
      _buildWave(size, baseY - 3, phaseFwd, 4.5),
      Paint()
        ..style = PaintingStyle.fill
        ..color = waveColor.withValues(alpha: 0.38),
    );

    final frontWave = _buildWave(size, baseY, phaseBack, 4.0);
    canvas.drawPath(
      frontWave,
      Paint()
        ..style = PaintingStyle.fill
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            waveColor.withValues(alpha: 0.90),
            Color.lerp(waveColor, deepNavy, 0.35)!,
          ],
        ).createShader(Offset.zero & size),
    );

    final crest = Path();
    const steps = 24;
    for (var i = 0; i <= steps; i++) {
      final t = i / steps;
      final x = t * size.width;
      final y = baseY + math.sin(t * math.pi * 2.1 + phaseBack) * 4.0;
      if (i == 0) {
        crest.moveTo(x, y);
      } else {
        crest.lineTo(x, y);
      }
    }
    canvas.drawPath(
      crest,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1
        ..color = Colors.white.withValues(alpha: 0.36),
    );

    canvas.save();
    canvas.clipPath(frontWave);
    final bubblePaint = Paint()..style = PaintingStyle.fill;
    for (var i = 0; i < 4; i++) {
      final localT = (progress + i * 0.25) % 1.0;
      final bx = size.width * (0.22 + (i * 0.18));
      final by = size.height - localT * (size.height - baseY + 6);
      bubblePaint.color = Colors.white.withValues(
        alpha: (1.0 - localT) * 0.35,
      );
      canvas.drawCircle(Offset(bx, by), 1.6 + (i % 2) * 0.6, bubblePaint);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _PortholeWavePainter old) =>
      old.phase != phase ||
      old.fillFraction != fillFraction ||
      old.waveColor != waveColor ||
      old.deepNavy != deepNavy;
}
