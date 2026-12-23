import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Brand emblem rendered as a seamless circular medallion so it sits cleanly
/// inside the Splash sonar rings and on Login/Exit without square corners.
class AppLogo extends StatelessWidget {
  const AppLogo({super.key, this.size = 88});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: AppColors.secondary.withValues(alpha: 0.45),
          width: 1.2,
        ),
      ),
      child: ClipOval(
        child: Image.asset(
          'lib/assets/cirrus_app_logo.png',
          width: size,
          height: size,
          fit: BoxFit.cover,
        ),
      ),
    );
  }
}
