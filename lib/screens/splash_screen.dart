import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';
import '../services/app_update_service.dart';
import '../services/auth_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_logo.dart';
import '../widgets/app_update_dialog.dart';
import '../widgets/session_transition.dart';
import 'device_check_screen.dart';
import 'login_screen.dart';
import 'main_shell.dart';

enum _SplashPhase { checking, connectionUnavailable }

class SplashScreen extends StatefulWidget {
  const SplashScreen({
    super.key,
    this.minDisplayDuration = Duration.zero,
    this.autoRetryInterval,
  });

  /// Minimum time to showcase the animated brand intro before navigating away.
  /// Defaults to [Duration.zero] so unit/widget tests complete deterministically.
  final Duration minDisplayDuration;

  /// Optional override for automatic background retry interval when the server
  /// is temporarily unavailable. Defaults to 5s in production and disabled in
  /// widget tests unless explicitly set.
  final Duration? autoRetryInterval;

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  _SplashPhase _phase = _SplashPhase.checking;
  String? _errorMessage;
  String? _cachedName;
  DateTime? _lastCheckedAt;
  bool _restoring = false;
  Timer? _autoRetryTimer;
  bool _updateCheckedOnce = false;

  late final AnimationController _introController;
  late final AnimationController _ambientController;
  late final Animation<double> _logoScale;
  late final Animation<double> _logoOpacity;
  late final Animation<double> _textProgress;
  late final Animation<double> _barProgress;
  late final Animation<double> _statusOpacity;

  @override
  void initState() {
    super.initState();
    _introController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    );
    _ambientController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    );
    _logoScale = Tween<double>(begin: 0.68, end: 1.0).animate(
      CurvedAnimation(
        parent: _introController,
        curve: const Interval(0.0, 0.45, curve: Curves.easeOutBack),
      ),
    );
    _logoOpacity = CurvedAnimation(
      parent: _introController,
      curve: const Interval(0.0, 0.30, curve: Curves.easeOut),
    );
    _textProgress = CurvedAnimation(
      parent: _introController,
      curve: const Interval(0.24, 0.66, curve: Curves.easeOutCubic),
    );
    _barProgress = CurvedAnimation(
      parent: _introController,
      curve: const Interval(0.36, 0.74, curve: Curves.easeOutCubic),
    );
    _statusOpacity = CurvedAnimation(
      parent: _introController,
      curve: const Interval(0.50, 0.85, curve: Curves.easeOut),
    );

    if (widget.minDisplayDuration > Duration.zero) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _introController.forward();
        if (!MediaQuery.disableAnimationsOf(context)) {
          _ambientController.repeat();
        }
      });
    } else {
      _introController.value = 1.0;
    }

    WidgetsBinding.instance.addObserver(this);
    _loadCachedGreeting();
    _restore();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        _phase == _SplashPhase.connectionUnavailable &&
        !_restoring) {
      _restore(skipMinDelay: true, silent: true);
    }
  }

  void _startAutoRetryIfNeeded() {
    if (_autoRetryTimer != null) return;
    final isWidgetTest =
        WidgetsBinding.instance.runtimeType.toString().contains('Test');
    final interval = widget.autoRetryInterval ??
        (isWidgetTest ? null : const Duration(seconds: 5));
    if (interval == null) return;
    _autoRetryTimer = Timer.periodic(interval, (_) {
      if (mounted &&
          _phase == _SplashPhase.connectionUnavailable &&
          !_restoring) {
        _restore(skipMinDelay: true, silent: true);
      }
    });
  }

  void _stopAutoRetry() {
    _autoRetryTimer?.cancel();
    _autoRetryTimer = null;
  }

  Future<void> _loadCachedGreeting() async {
    try {
      final user = await AuthService.getSavedUser();
      final raw = AuthService.preferredDisplayName(user);
      if (raw.isEmpty || !mounted) return;
      final firstToken = raw.split(RegExp(r'\s+')).first.trim();
      if (firstToken.isNotEmpty) {
        setState(() => _cachedName = firstToken);
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _stopAutoRetry();
    WidgetsBinding.instance.removeObserver(this);
    _introController.dispose();
    _ambientController.dispose();
    super.dispose();
  }

  Future<void> _restore({bool skipMinDelay = false, bool silent = false}) async {
    if (_restoring) return;
    _restoring = true;

    final stopwatch = Stopwatch()..start();

    if (mounted && !silent) {
      setState(() {
        _phase = _SplashPhase.checking;
        _errorMessage = null;
      });
    }

    final result = await AuthService.checkSession();

    if (!mounted) {
      _restoring = false;
      return;
    }

    final reducedMotion = MediaQuery.disableAnimationsOf(context);
    if (!skipMinDelay &&
        !reducedMotion &&
        widget.minDisplayDuration > Duration.zero &&
        result.status != SessionRestorationStatus.connectionUnavailable) {
      final remaining =
          widget.minDisplayDuration.inMilliseconds -
          stopwatch.elapsedMilliseconds;
      if (remaining > 0) {
        await Future<void>.delayed(Duration(milliseconds: remaining));
      }
    }

    _restoring = false;
    if (!mounted) return;

    final useSmoothRoute =
        widget.minDisplayDuration > Duration.zero && !reducedMotion;

    switch (result.status) {
      case SessionRestorationStatus.authenticated:
        _stopAutoRetry();
        Navigator.of(context).pushReplacement(
          useSmoothRoute
              ? splashRevealTransition(context, const MainShell())
              : MaterialPageRoute(builder: (_) => const MainShell()),
        );
        break;
      case SessionRestorationStatus.unauthenticated:
        _stopAutoRetry();
        Navigator.of(context).pushReplacement(
          useSmoothRoute
              ? splashRevealTransition(context, const LoginScreen())
              : MaterialPageRoute(builder: (_) => const LoginScreen()),
        );
        break;
      case SessionRestorationStatus.connectionUnavailable:
        _ambientController.stop();
        setState(() {
          _phase = _SplashPhase.connectionUnavailable;
          _errorMessage = result.message;
          _lastCheckedAt = DateTime.now();
        });
        _startAutoRetryIfNeeded();
        if (!_updateCheckedOnce) {
          _updateCheckedOnce = true;
          _checkForAppUpdate();
        }
        break;
    }
  }

  Future<void> _checkForAppUpdate() async {
    final info = await AppUpdateService.checkForUpdate(force: true);
    if (!mounted || info == null) return;
    await AppUpdateDialog.show(context, info);
  }

  void _retry() {
    if (widget.minDisplayDuration > Duration.zero &&
        !MediaQuery.disableAnimationsOf(context)) {
      _ambientController.repeat();
    }
    _restore(skipMinDelay: true);
  }

  @override
  Widget build(BuildContext context) {
    final reducedMotion = MediaQuery.disableAnimationsOf(context);
    if (reducedMotion && _introController.value < 1.0) {
      _introController.value = 1.0;
    }

    final bgStart = AppColors.splashBackground;
    final bgEnd = Color.lerp(bgStart, AppColors.secondary, 0.16)!;

    final logoBadge = RepaintBoundary(
      child: Container(
        width: 124,
        height: 124,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Colors.white.withValues(alpha: 0.06),
          border: Border.all(
            color: AppColors.secondary.withValues(alpha: 0.38),
            width: 1.5,
          ),
          boxShadow: [
            BoxShadow(
              color: AppColors.secondary.withValues(alpha: 0.22),
              blurRadius: 20,
              spreadRadius: 1,
            ),
          ],
        ),
        alignment: Alignment.center,
        child: const AppLogo(size: 76),
      ),
    );

    final titleBlock = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text(
          'Cirrus EMS',
          style: TextStyle(
            fontSize: 30,
            fontWeight: FontWeight.w800,
            color: Colors.white,
            letterSpacing: 1.0,
          ),
        ),
        const SizedBox(height: 8),
        AnimatedBuilder(
          animation: _barProgress,
          builder: (_, _) => Container(
            width: 48 * _barProgress.value,
            height: 3,
            decoration: BoxDecoration(
              color: AppColors.secondary,
              borderRadius: BorderRadius.circular(AppRadius.pill),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Text(
          AppStrings.t(
            'Workforce Management',
            'ระบบลงเวลาและบริหารงานพนักงาน',
          ),
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w500,
            color: AppColors.onNeutralMuted,
            letterSpacing: AppStrings.isThai ? 0 : 0.6,
          ),
        ),
      ],
    );

    return Scaffold(
      backgroundColor: bgStart,
      body: Stack(
        children: [
          // Ambient Deep Navy + Turquoise radial aura backdrop
          Positioned.fill(
            child: RepaintBoundary(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: const Alignment(0.0, -0.18),
                    radius: 1.05,
                    colors: [bgEnd, bgStart, bgStart],
                    stops: const [0.0, 0.55, 1.0],
                  ),
                ),
              ),
            ),
          ),
          // Gentle marine ocean-wave horizon along the bottom edge
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: 88,
            child: RepaintBoundary(
              child: ExcludeSemantics(
                child: AnimatedBuilder(
                  animation: _ambientController,
                  builder: (_, _) => CustomPaint(
                    painter: _MarineWaveHorizonPainter(
                      progress: reducedMotion ? 0.25 : _ambientController.value,
                      accent: AppColors.secondary,
                    ),
                  ),
                ),
              ),
            ),
          ),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(AppSpacing.xl),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Logo + Marine Sonar Pulse + Orbital Gradient Ring (zero saveLayer)
                    if (_phase == _SplashPhase.connectionUnavailable)
                      ScaleTransition(
                        scale: _logoScale,
                        child: FadeTransition(
                          opacity: _logoOpacity,
                          child: SizedBox(
                            width: 88,
                            height: 88,
                            child: logoBadge,
                          ),
                        ),
                      )
                    else
                      RepaintBoundary(
                        child: SizedBox(
                          width: 210,
                          height: 210,
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              Positioned.fill(
                                child: AnimatedBuilder(
                                  animation: _ambientController,
                                  builder: (_, _) => CustomPaint(
                                    painter: _SonarOrbitalPainter(
                                      progress: _ambientController.value,
                                      accent: AppColors.secondary,
                                      showSweep: !reducedMotion,
                                    ),
                                  ),
                                ),
                              ),
                              ScaleTransition(
                                scale: _logoScale,
                                child: FadeTransition(
                                  opacity: _logoOpacity,
                                  child: logoBadge,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    SizedBox(
                      height: _phase == _SplashPhase.connectionUnavailable
                          ? AppSpacing.sm
                          : AppSpacing.lg,
                    ),
                    FadeTransition(
                      opacity: _textProgress,
                      child: SlideTransition(
                        position: Tween<Offset>(
                          begin: const Offset(0, 0.14),
                          end: Offset.zero,
                        ).animate(_textProgress),
                        child: titleBlock,
                      ),
                    ),
                    SizedBox(
                      height: _phase == _SplashPhase.connectionUnavailable
                          ? AppSpacing.md
                          : AppSpacing.hero,
                    ),
                    if (_phase == _SplashPhase.connectionUnavailable)
                      _connectionErrorContent()
                    else
                      FadeTransition(
                        opacity: _statusOpacity,
                        child: _checkingContent(),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _checkingContent() {
    final greeting = _cachedName != null
        ? AppStrings.t(
            'Welcome back, $_cachedName',
            'ยินดีต้อนรับกลับ, $_cachedName',
            'Selamat kembali, $_cachedName',
          )
        : AppStrings.t(
            'Connecting to Cirrus EMS…',
            'กำลังเชื่อมต่อ Cirrus EMS…',
            'Menyambung ke Cirrus EMS…',
          );
    return Container(
      key: const Key('splash-status-pill'),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(
          color: AppColors.secondary.withValues(alpha: 0.28),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _SplashWaveDots(
            animation: _ambientController,
            color: AppColors.secondary,
          ),
          const SizedBox(width: 10),
          Flexible(
            child: Text(
              greeting,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.onNeutralMuted,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _connectionErrorContent() {
    const amber = Color(0xFFF59E0B);
    final checkedTime = _lastCheckedAt == null
        ? null
        : '${_lastCheckedAt!.hour.toString().padLeft(2, '0')}:'
            '${_lastCheckedAt!.minute.toString().padLeft(2, '0')}:'
            '${_lastCheckedAt!.second.toString().padLeft(2, '0')}';

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 380),
      child: Container(
        key: const Key('splash-connection-error-card'),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: amber.withValues(alpha: 0.45),
            width: 1.2,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: amber.withValues(alpha: 0.16),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.cloud_off_rounded,
                    color: Color(0xFFFCD34D),
                    size: 20,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AppStrings.t(
                          'SERVER OFFLINE',
                          'เซิร์ฟเวอร์ไม่ตอบสนอง',
                          'PELAYAN LUAR TALIAN',
                        ),
                        style: const TextStyle(
                          color: Color(0xFFFDE68A),
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.7,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        AppStrings.t(
                          'Connection Problem',
                          'เชื่อมต่อเซิร์ฟเวอร์ไม่ได้',
                          'Masalah Sambungan',
                        ),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              _errorMessage ??
                  AppStrings.t(
                    'The EMS server is temporarily unavailable or under maintenance. Your session is safely preserved.',
                    'เซิร์ฟเวอร์ EMS อาจปิดปรับปรุงหรือขัดข้องชั่วคราว บัญชีของคุณยังปลอดภัยไม่ต้องล็อกอินใหม่',
                    'Pelayan EMS tidak tersedia atau sedang diselenggara. Sesi anda kekal selamat.',
                  ),
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.88),
                fontSize: 13,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 46,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.secondary,
                  foregroundColor: const Color(0xFF102D40),
                  disabledBackgroundColor:
                      AppColors.secondary.withValues(alpha: 0.5),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                  ),
                ),
                onPressed: _restoring ? null : _retry,
                icon: _restoring
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.2,
                          color: Color(0xFF102D40),
                        ),
                      )
                    : const Icon(Icons.refresh_rounded, size: 19),
                label: Text(
                  AppStrings.t('Retry', 'ลองอีกครั้ง', 'Cuba Lagi'),
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 40,
              child: OutlinedButton.icon(
                key: const Key('splash-diagnostics-button'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: BorderSide(color: Colors.white.withValues(alpha: 0.24)),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                  ),
                ),
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const DeviceCheckScreen(),
                    ),
                  );
                },
                icon: const Icon(Icons.health_and_safety_outlined, size: 17),
                label: Text(
                  AppStrings.t(
                    'Check Server & Network',
                    'ตรวจสอบสถานะเซิร์ฟเวอร์',
                    'Semak Pelayan & Rangkaian',
                  ),
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            _connectionHintRow(
              Icons.wifi_find_rounded,
              AppStrings.t(
                'Check Wi-Fi / mobile data or wait for server restart',
                'ตรวจสอบ Wi-Fi / เน็ตมือถือ หรือรอเซิร์ฟเวอร์รีสตาร์ทสักครู่',
                'Semak Wi-Fi / data atau tunggu pelayan dimulakan semula',
              ),
            ),
            if (checkedTime != null) ...[
              const SizedBox(height: 6),
              Text(
                AppStrings.t(
                  'Last checked: $checkedTime',
                  'ตรวจสอบล่าสุด: $checkedTime',
                  'Semakan terakhir: $checkedTime',
                ),
                style: TextStyle(
                  color: AppColors.onNeutralMuted,
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _connectionHintRow(IconData icon, String text) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 1.5),
          child: Icon(icon, size: 15, color: AppColors.secondary),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.78),
              fontSize: 12.2,
              height: 1.35,
            ),
          ),
        ),
      ],
    );
  }
}

class _SonarOrbitalPainter extends CustomPainter {
  const _SonarOrbitalPainter({
    required this.progress,
    required this.accent,
    required this.showSweep,
  });

  final double progress;
  final Color accent;
  final bool showSweep;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);

    // Subtle concentric instrument track + 12 nautical compass bearing ticks
    final trackPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..color = accent.withValues(alpha: 0.14);
    canvas.drawCircle(center, 68, trackPaint);
    canvas.drawCircle(center, 88, trackPaint..color = accent.withValues(alpha: 0.08));

    final tickPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 12; i++) {
      final isCardinal = i % 3 == 0;
      final angle = (i / 12) * math.pi * 2;
      final rIn = isCardinal ? 82.0 : 84.0;
      final rOut = isCardinal ? 91.0 : 90.0;
      tickPaint
        ..strokeWidth = isCardinal ? 1.8 : 1.1
        ..color = accent.withValues(alpha: isCardinal ? 0.34 : 0.16);
      canvas.drawLine(
        center + Offset(math.cos(angle) * rIn, math.sin(angle) * rIn),
        center + Offset(math.cos(angle) * rOut, math.sin(angle) * rOut),
        tickPaint,
      );
    }

    if (!showSweep) return;

    // Two staggered marine sonar pulse rings radiating outward
    for (final phaseShift in const [0.0, 0.5]) {
      final t = (progress + phaseShift) % 1.0;
      final radius = 62.0 + t * 40.0;
      final alpha = ((1.0 - t) * (1.0 - t) * 0.42).clamp(0.0, 1.0);
      final pulsePaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..color = accent.withValues(alpha: alpha);
      canvas.drawCircle(center, radius, pulsePaint);
    }

    // Rotating orbital gradient arc + translucent radar sweep wedge
    const orbitalRadius = 66.0;
    final rect = Rect.fromCircle(center: center, radius: orbitalRadius);
    final startAngle = progress * 2 * math.pi - math.pi / 2;
    final sweepAngle = math.pi * 0.65;

    final wedgeRect = Rect.fromCircle(center: center, radius: 84.0);
    final wedgePaint = Paint()
      ..style = PaintingStyle.fill
      ..shader = SweepGradient(
        startAngle: 0,
        endAngle: sweepAngle,
        colors: [
          accent.withValues(alpha: 0.0),
          accent.withValues(alpha: 0.16),
        ],
        transform: GradientRotation(startAngle),
      ).createShader(wedgeRect);
    canvas.drawArc(wedgeRect, startAngle, sweepAngle, true, wedgePaint);

    final arcPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round
      ..shader = SweepGradient(
        startAngle: 0,
        endAngle: sweepAngle,
        colors: [
          accent.withValues(alpha: 0.0),
          accent.withValues(alpha: 0.45),
          accent,
        ],
        stops: const [0.0, 0.55, 1.0],
        transform: GradientRotation(startAngle),
      ).createShader(rect);
    canvas.drawArc(rect, startAngle, sweepAngle, false, arcPaint);

    // Glowing head dot at the tip of the orbital arc
    final tipAngle = startAngle + sweepAngle;
    final tip = Offset(
      center.dx + orbitalRadius * math.cos(tipAngle),
      center.dy + orbitalRadius * math.sin(tipAngle),
    );
    canvas.drawCircle(
      tip,
      3.2,
      Paint()..color = accent.withValues(alpha: 0.95),
    );
  }

  @override
  bool shouldRepaint(covariant _SonarOrbitalPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.accent != accent ||
      oldDelegate.showSweep != showSweep;
}

class _SplashWaveDots extends StatelessWidget {
  const _SplashWaveDots({required this.animation, required this.color});

  final Animation<double> animation;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: animation,
      builder: (_, _) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(3, (i) {
            final phase = (animation.value * 2 * math.pi) - (i * 0.85);
            final wave = (math.sin(phase) + 1) / 2; // 0..1
            return Container(
              margin: EdgeInsets.only(right: i == 2 ? 0 : 4),
              width: 5.5,
              height: 5.5,
              transform: Matrix4.translationValues(0, -wave * 3.0, 0),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: color.withValues(alpha: 0.45 + wave * 0.55),
              ),
            );
          }),
        );
      },
    );
  }
}

class _MarineWaveHorizonPainter extends CustomPainter {
  const _MarineWaveHorizonPainter({
    required this.progress,
    required this.accent,
  });

  final double progress;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final phase = progress * 2 * math.pi;
    for (var layer = 0; layer < 2; layer++) {
      final baseY = size.height * (layer == 0 ? 0.52 : 0.68);
      final amp = layer == 0 ? 7.0 : 5.0;
      final freq = layer == 0 ? 1.8 : 2.5;
      final shift = layer == 0 ? phase : -phase + 1.1;
      final path = Path()..moveTo(0, size.height);
      const steps = 36;
      for (var i = 0; i <= steps; i++) {
        final t = i / steps;
        final x = t * size.width;
        final y = baseY + math.sin(t * math.pi * 2 * freq + shift) * amp;
        path.lineTo(x, y);
      }
      path
        ..lineTo(size.width, size.height)
        ..close();

      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.fill
          ..color = accent.withValues(alpha: layer == 0 ? 0.08 : 0.13),
      );
      final crest = Path();
      for (var i = 0; i <= steps; i++) {
        final t = i / steps;
        final x = t * size.width;
        final y = baseY + math.sin(t * math.pi * 2 * freq + shift) * amp;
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
          ..strokeWidth = 1.2
          ..color = accent.withValues(alpha: layer == 0 ? 0.22 : 0.30),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _MarineWaveHorizonPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.accent != accent;
}
