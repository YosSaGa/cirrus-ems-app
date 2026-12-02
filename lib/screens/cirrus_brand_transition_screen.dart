import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../widgets/session_transition.dart';
import 'main_shell.dart';

/// Post-login Cirrus Group brand transition displaying the 6-tile `cirrus`
/// wordmark and `G R O U P` subtitle before revealing [MainShell].
class CirrusBrandTransitionScreen extends StatefulWidget {
  const CirrusBrandTransitionScreen({
    super.key,
    this.duration = const Duration(milliseconds: 2100),
    this.destinationBuilder,
  });

  final Duration duration;
  final WidgetBuilder? destinationBuilder;

  @override
  State<CirrusBrandTransitionScreen> createState() =>
      _CirrusBrandTransitionScreenState();
}

class _CirrusBrandTransitionScreenState
    extends State<CirrusBrandTransitionScreen>
    with SingleTickerProviderStateMixin {
  static const _letters = ['c', 'i', 'r', 'r', 'u', 's'];
  static const _groupLetters = ['G', 'R', 'O', 'U', 'P'];

  late final AnimationController _controller;
  bool _started = false;
  bool _navigated = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: widget.duration,
    )..addStatusListener((status) {
        if (status == AnimationStatus.completed) {
          _goNext();
        }
      });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;

    if (MediaQuery.disableAnimationsOf(context)) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _goNext());
    } else {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _goNext() {
    if (_navigated || !mounted) return;
    _navigated = true;
    final destination =
        widget.destinationBuilder?.call(context) ?? const MainShell();
    Navigator.of(context)
        .pushReplacement(brandCircleRevealTransition(context, destination));
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? AppColors.primary : Colors.white;
    final groupColor = AppColors.neutral;

    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: bgColor,
        body: SafeArea(
          child: Center(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final availableWidth =
                    (constraints.maxWidth - 48).clamp(220.0, 420.0);
                final tileGap = (availableWidth * 0.018).clamp(4.0, 7.0);
                final tileWidth =
                    ((availableWidth - tileGap * 5) / 6).clamp(32.0, 56.0);
                final tileHeight = tileWidth * 1.24;
                final rowWidth = tileWidth * 6 + tileGap * 5;
                final groupGapTop = (tileHeight * 0.20).clamp(8.0, 14.0);
                final groupFontSize = (tileWidth * 0.28).clamp(11.0, 15.0);

                return MediaQuery.withNoTextScaling(
                  child: AnimatedBuilder(
                    animation: _controller,
                    builder: (context, _) {
                      final t = _controller.value;

                      // Phase 3 (0.88 - 1.00): gentle exit lift after clean hold
                      // while keeping logo softly visible for circular iris.
                      final exitRaw = ((t - 0.88) / 0.12).clamp(0.0, 1.0);
                      final exitProgress = Curves.easeInCubic.transform(exitRaw);
                      final exitOpacity =
                          (1.0 - 0.85 * exitProgress).clamp(0.15, 1.0);
                      final exitScale = 1.0 + 0.04 * exitProgress;

                      // Phase 2 (0.44 - 0.72): GROUP reveal & spacing settle.
                      final groupRaw = ((t - 0.44) / 0.28).clamp(0.0, 1.0);
                      final groupProgress =
                          Curves.easeOutCubic.transform(groupRaw);
                      final groupSpacing = tileWidth *
                          (0.62 - (0.62 - 0.44) * groupProgress);

                      // Phase 2b (0.52 - 0.80): diagonal sheen glide across tiles.
                      final sheenRaw = ((t - 0.52) / 0.28).clamp(0.0, 1.0);
                      final sheenActive = sheenRaw > 0.0 && sheenRaw < 1.0;

                      return Opacity(
                        opacity: exitOpacity,
                        child: Transform.scale(
                          scale: exitScale,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              SizedBox(
                                width: rowWidth,
                                height: tileHeight,
                                child: Stack(
                                  clipBehavior: Clip.none,
                                  children: [
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        for (var i = 0;
                                            i < _letters.length;
                                            i++) ...[
                                          if (i > 0) SizedBox(width: tileGap),
                                          _CirrusTile(
                                            letter: _letters[i],
                                            index: i,
                                            progress: t,
                                            width: tileWidth,
                                            height: tileHeight,
                                          ),
                                        ],
                                      ],
                                    ),
                                    if (sheenActive)
                                      Positioned.fill(
                                        child: IgnorePointer(
                                          child: ClipRect(
                                            child: FractionalTranslation(
                                              translation: Offset(
                                                -1.2 + 2.4 * sheenRaw,
                                                0,
                                              ),
                                              child: Container(
                                                width: rowWidth * 0.45,
                                                decoration: BoxDecoration(
                                                  gradient: LinearGradient(
                                                    begin: Alignment.topLeft,
                                                    end: Alignment.bottomRight,
                                                    colors: [
                                                      Colors.white
                                                          .withValues(alpha: 0),
                                                      Colors.white.withValues(
                                                        alpha: 0.28,
                                                      ),
                                                      Colors.white
                                                          .withValues(alpha: 0),
                                                    ],
                                                    stops: const [
                                                      0.0,
                                                      0.5,
                                                      1.0,
                                                    ],
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              SizedBox(height: groupGapTop),
                              Opacity(
                                opacity: groupProgress,
                                child: Transform.translate(
                                  offset: Offset(0, 10.0 * (1.0 - groupProgress)),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      for (var i = 0;
                                          i < _groupLetters.length;
                                          i++) ...[
                                        if (i > 0) SizedBox(width: groupSpacing),
                                        Text(
                                          _groupLetters[i],
                                          style: TextStyle(
                                            color: groupColor,
                                            fontSize: groupFontSize,
                                            fontWeight: FontWeight.w500,
                                            height: 1.0,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _CirrusTile extends StatelessWidget {
  const _CirrusTile({
    required this.letter,
    required this.index,
    required this.progress,
    required this.width,
    required this.height,
  });

  final String letter;
  final int index;
  final double progress;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    final start = index * 0.068;
    final raw = ((progress - start) / 0.26).clamp(0.0, 1.0);
    final flip = Curves.easeOutCubic.transform(raw);
    final lift = Curves.easeOutBack.transform(raw);
    final scale = 0.80 + 0.20 * lift;

    final transform = Matrix4.identity()
      ..setEntry(3, 2, 0.002)
      ..translateByDouble(0.0, 22.0 * (1.0 - lift), 0.0, 1.0)
      ..rotateX(-0.55 * (1.0 - flip))
      ..scaleByDouble(scale, scale, 1.0, 1.0);

    return Opacity(
      opacity: flip,
      child: Transform(
        alignment: Alignment.center,
        transform: transform,
        child: Container(
          width: width,
          height: height,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(3),
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Color(0xFF4CB0C5),
                Color(0xFF3F9EB3),
              ],
            ),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF3F9EB3).withValues(alpha: 0.22),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          alignment: Alignment.center,
          child: Text(
            letter,
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w700,
              fontSize: width * 0.72,
              height: 1.0,
            ),
          ),
        ),
      ),
    );
  }
}
