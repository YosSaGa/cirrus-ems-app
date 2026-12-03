import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'marine_motion_loaders.dart';
import 'bouncy_tap.dart';

// claude_prompt.txt (v98 Phase 1 blueprint, approved): the one true
// primary-action style in the app -- deep navy fill, white text, full pill
// shape, the single soft colored shadow reserved for this element alone. Used
// for every state where there is exactly one unmistakable next action: Sign In
// (Login) and Check In / Retry (Attendance) -- never for corrective/
// secondary actions like Discard or "Try again", which use
// PrimaryActionButton's outlined secondary style instead. Turquoise stays an
// accent, not a button fill.
class PrimaryCtaButton extends StatelessWidget {
  const PrimaryCtaButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.loading = false,
    this.loadingLabel,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool loading;
  final String? loadingLabel;

  @override
  Widget build(BuildContext context) {
    final effectiveOnPressed = loading ? null : onPressed;

    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final Widget child;
    if (loading) {
      final loader = MarineWaveBarsLoader(
        key: const ValueKey('cta-loading'),
        color: AppColors.onNeutral,
        height: 18,
      );
      child = loadingLabel != null
          ? Row(
              key: ValueKey('cta-loading-$loadingLabel'),
              mainAxisSize: MainAxisSize.min,
              children: [
                loader,
                const SizedBox(width: 10),
                Text(loadingLabel!),
              ],
            )
          : loader;
    } else {
      child = Text(label, key: ValueKey('cta-label-$label'));
    }

    return BouncyTap(
      enabled: effectiveOnPressed != null,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadius.input),
          boxShadow: effectiveOnPressed == null ? null : appCtaShadow,
        ),
        child: FilledButton(
          onPressed: effectiveOnPressed,
          child: AnimatedSwitcher(
            duration: reduceMotion
                ? Duration.zero
                : const Duration(milliseconds: 180),
            child: child,
          ),
        ),
      ),
    );
  }
}
