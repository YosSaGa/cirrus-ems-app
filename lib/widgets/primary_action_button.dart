import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'marine_motion_loaders.dart';
import 'bouncy_tap.dart';

// claude_prompt.txt (v98 Phase 2, Stage 2 "Shared Widgets" -- restructuring
// primary_action_button.dart): now exclusively the SECONDARY/corrective
// action style -- outlined pill, neutral border/text, 48px tall (per the
// approved v98 Phase 1 blueprint §E) -- used for Discard and every "Try
// again" affordance. The one true primary action (Sign In / Check In /
// Retry) now uses the new `PrimaryCtaButton` instead; this widget's old
// `tonal` flag is removed since every remaining caller wants the same
// secondary treatment -- keeping an unused parameter around would be
// exactly the kind of no-benefit abstraction this round's instructions
// warn against.
class PrimaryActionButton extends StatelessWidget {
  const PrimaryActionButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.loading = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final child = loading
        ? MarineWaveBarsLoader(color: AppColors.neutral, height: 16)
        : Text(label);

    return BouncyTap(
      enabled: !loading && onPressed != null,
      child: OutlinedButton(
        onPressed: loading ? null : onPressed,
        child: child,
      ),
    );
  }
}
