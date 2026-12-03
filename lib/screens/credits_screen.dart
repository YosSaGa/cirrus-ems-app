import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/app_strings.dart';
import '../widgets/app_logo.dart';

/// A small tribute to the people behind Cirrus EMS.
class CreditsScreen extends StatefulWidget {
  const CreditsScreen({super.key});

  @override
  State<CreditsScreen> createState() => _CreditsScreenState();
}

class _CreditsScreenState extends State<CreditsScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _entrance;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _entrance = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1900),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (MediaQuery.disableAnimationsOf(context)) {
      _entrance.value = 1;
    } else {
      _entrance.forward();
    }
  }

  @override
  void dispose() {
    _entrance.dispose();
    super.dispose();
  }

  Widget _reveal(double start, Widget child) {
    final progress = CurvedAnimation(
      parent: _entrance,
      curve: Interval(start, 1, curve: Curves.easeOutCubic),
    );
    return FadeTransition(
      opacity: progress,
      child: ScaleTransition(
        scale: Tween(begin: 0.96, end: 1.0).animate(progress),
        alignment: Alignment.centerLeft,
        child: SlideTransition(
          position: Tween(begin: const Offset(0, 0.12), end: Offset.zero)
              .animate(progress),
          child: child,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const mint = Color(0xFF61F0DB);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
      backgroundColor: const Color(0xFF071B2B),
      body: Stack(
        children: [
          Positioned.fill(
            child: ExcludeSemantics(
              child: RepaintBoundary(
                child: CustomPaint(painter: _CreditsBackdrop(_entrance)),
              ),
            ),
          ),
          SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 620),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(24, 8, 24, 36),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      IconButton(
                        tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                        onPressed: () => Navigator.of(context).pop(),
                        style: IconButton.styleFrom(
                          backgroundColor: Colors.white.withValues(alpha: 0.08),
                          foregroundColor: Colors.white,
                        ),
                        icon: const Icon(Icons.arrow_back_rounded),
                      ),
                      const SizedBox(height: 42),
                      _reveal(
                        0,
                        Row(
                          children: [
                            const AppLogo(size: 48),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Text(
                                'CIRRUS EMS',
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.75),
                                  fontSize: 11,
                                  letterSpacing: 2.4,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 34),
                      _reveal(
                        0.1,
                        Text(
                          AppStrings.t('The people\nbehind the app.', 'คนเบื้องหลัง\nแอปนี้', 'Di sebalik\naplikasi ini.'),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 36,
                            height: 1.18,
                            letterSpacing: -1.2,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      _reveal(
                        0.2,
                        Container(
                          width: 60,
                          height: 3,
                          decoration: BoxDecoration(
                            color: mint,
                            borderRadius: BorderRadius.circular(8),
                            boxShadow: [
                              BoxShadow(
                                color: mint.withValues(alpha: 0.45),
                                blurRadius: 14,
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 42),
                      _reveal(
                        0.25,
                        _CreditCard(
                          role: AppStrings.t('PROJECT LEAD', 'หัวหน้าโปรเจกต์', 'KETUA PROJEK'),
                          firstName: 'Jirawat',
                          lastName: 'Janjobtam',
                          icon: Icons.explore_outlined,
                          accent: mint,
                        ),
                      ),
                      const SizedBox(height: 14),
                      _reveal(
                        0.4,
                        _CreditCard(
                          role: AppStrings.t('DEVELOPER', 'ผู้พัฒนา', 'PEMBANGUN'),
                          firstName: 'Yossakron',
                          lastName: 'Janduang',
                          icon: Icons.code_rounded,
                          accent: const Color(0xFF90C8FF),
                        ),
                      ),
                      const SizedBox(height: 38),
                      _reveal(
                        0.55,
                        Text(
                          'CIRRUS GROUP  /  EMS',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.48),
                            fontSize: 10,
                            letterSpacing: 2,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      ),
    );
  }
}

class _CreditCard extends StatelessWidget {
  const _CreditCard({
    required this.role,
    required this.firstName,
    required this.lastName,
    required this.icon,
    required this.accent,
  });

  final String role;
  final String firstName;
  final String lastName;
  final IconData icon;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            accent.withValues(alpha: 0.14),
            const Color(0xFF102D40).withValues(alpha: 0.82),
          ],
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: accent.withValues(alpha: 0.32)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: accent, size: 20),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  role,
                  style: TextStyle(
                    color: accent,
                    fontSize: 11,
                    letterSpacing: 1.3,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 23),
          Text(
            '$firstName\n$lastName',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 27,
              height: 1.22,
              letterSpacing: -0.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _CreditsBackdrop extends CustomPainter {
  _CreditsBackdrop(this.entrance) : super(repaint: entrance);

  final Animation<double> entrance;

  @override
  void paint(Canvas canvas, Size size) {
    final bounds = Offset.zero & size;
    canvas.drawRect(
      bounds,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF071B2B), Color(0xFF10384A), Color(0xFF071A29)],
        ).createShader(bounds),
    );
    final center = Offset(size.width * 0.9, size.height * 0.13);
    final rings = Paint()
      ..color = const Color(0xFF69DFCF).withValues(alpha: 0.12)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (var i = 0; i < 4; i++) {
      canvas.drawCircle(center, size.width * (0.32 + i * 0.13), rings);
    }
    final sweep = Curves.easeOutCubic.transform(entrance.value);
    final arcBounds = Rect.fromCircle(center: center, radius: size.width * 0.45);
    final arc = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..shader = SweepGradient(
        startAngle: -math.pi / 2,
        endAngle: math.pi * 1.5,
        colors: [
          Colors.transparent,
          const Color(0xFF61F0DB).withValues(alpha: 0.8),
          Colors.transparent,
        ],
      ).createShader(arcBounds);
    canvas.drawArc(arcBounds, -math.pi / 2, math.pi * 2 * sweep, false, arc);
    final glowBounds = Rect.fromCircle(center: center, radius: size.width * 0.65);
    canvas.drawCircle(
      center,
      size.width * 0.65,
      Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFF29C9B3).withValues(alpha: 0.18),
            Colors.transparent,
          ],
        ).createShader(glowBounds),
    );
    final line = Paint()
      ..color = const Color(0xFF90F4E3).withValues(alpha: 0.1)
      ..strokeWidth = 1;
    for (var i = 0; i < 18; i++) {
      final angle = i * math.pi / 9;
      final outer = Offset(math.cos(angle), math.sin(angle));
      canvas.drawLine(center + outer * size.width * 0.34, center + outer * size.width * 0.36, line);
    }
  }

  @override
  bool shouldRepaint(covariant _CreditsBackdrop oldDelegate) =>
      oldDelegate.entrance != entrance;
}
