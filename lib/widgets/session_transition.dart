import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// A brief reveal after an explicit sign-in or sign-out.
Route<void> sessionTransition(BuildContext context, Widget destination) {
  final duration = MediaQuery.disableAnimationsOf(context)
      ? Duration.zero
      : const Duration(milliseconds: 260);

  return PageRouteBuilder<void>(
    transitionDuration: duration,
    pageBuilder: (_, _, _) => destination,
    transitionsBuilder: (_, animation, _, child) {
      if (duration == Duration.zero) return child;

      final opacity = animation.drive(
        Tween(
          begin: 0.0,
          end: 1.0,
        ).chain(CurveTween(curve: Curves.easeOutCubic)),
      );
      // Keep the previous account screen covered as the new page fades in.
      return ColoredBox(
        color: AppColors.primary,
        child: FadeTransition(opacity: opacity, child: SlideTransition(
          position: Tween<Offset>(begin: const Offset(0, 0.02), end: Offset.zero).animate(opacity),
          child: child,
        )),
      );
    },
  );
}

/// Seamless GPU-composited fade + gentle rise from the dark Splash screen
/// into the destination screen (zero fractional-scale re-rasterization jank).
Route<void> splashRevealTransition(BuildContext context, Widget destination) {
  final duration = MediaQuery.disableAnimationsOf(context)
      ? Duration.zero
      : const Duration(milliseconds: 340);

  return PageRouteBuilder<void>(
    transitionDuration: duration,
    reverseTransitionDuration: Duration.zero,
    pageBuilder: (_, _, _) => RepaintBoundary(child: destination),
    transitionsBuilder: (_, animation, _, child) {
      if (duration == Duration.zero) return child;

      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutQuart,
      );
      final slide = Tween<Offset>(
        begin: const Offset(0, 0.025),
        end: Offset.zero,
      ).animate(curved);

      return FadeTransition(
        opacity: curved,
        child: SlideTransition(position: slide, child: child),
      );
    },
  );
}

/// 21st.dev Shader Reveal Transition (Circle, id: 24215)-inspired radial iris
/// reveal from the brand transition screen into [MainShell].
Route<void> brandCircleRevealTransition(
  BuildContext context,
  Widget destination,
) {
  final duration = MediaQuery.disableAnimationsOf(context)
      ? Duration.zero
      : const Duration(milliseconds: 620);

  return PageRouteBuilder<void>(
    transitionDuration: duration,
    reverseTransitionDuration: Duration.zero,
    opaque: false,
    pageBuilder: (_, _, _) => RepaintBoundary(child: destination),
    transitionsBuilder: (_, animation, _, child) {
      if (duration == Duration.zero) return child;

      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeInOutCubic,
      );
      final fadeIn = CurvedAnimation(
        parent: animation,
        curve: const Interval(0.0, 0.55, curve: Curves.easeOut),
      );
      final scale = Tween<double>(begin: 0.975, end: 1.0).animate(
        CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
        ),
      );

      return AnimatedBuilder(
        animation: curved,
        builder: (context, innerChild) {
          return ClipPath(
            clipper: _CircleRevealClipper(curved.value),
            child: innerChild,
          );
        },
        child: FadeTransition(
          opacity: fadeIn,
          child: ScaleTransition(scale: scale, child: child),
        ),
      );
    },
  );
}

class _CircleRevealClipper extends CustomClipper<Path> {
  const _CircleRevealClipper(this.progress);

  final double progress;

  @override
  Path getClip(Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final maxRadius =
        math.sqrt(center.dx * center.dx + center.dy * center.dy) * 1.04;
    return Path()
      ..addOval(
        Rect.fromCircle(center: center, radius: maxRadius * progress),
      );
  }

  @override
  bool shouldReclip(_CircleRevealClipper oldClipper) =>
      oldClipper.progress != progress;
}
