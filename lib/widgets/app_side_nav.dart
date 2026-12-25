import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'app_bottom_nav.dart';
import 'app_logo.dart';

/// Desktop navigation: the same four destinations as [AppBottomNav], shown as
/// a compact rail on medium desktops (900..1159px) and a full labeled sidebar
/// on wide desktop screens (>= 1160px).
class AppSideNav extends StatelessWidget {
  const AppSideNav({
    super.key,
    required this.currentIndex,
    required this.onTap,
    this.includeTechnician = false,
    this.showAttendanceBadge = false,
    this.showTechnicianBadge = false,
    this.technicianWorking = false,
  });

  final int currentIndex;
  final ValueChanged<int> onTap;
  final bool includeTechnician;
  final bool showAttendanceBadge;
  final bool showTechnicianBadge;
  final bool technicianWorking;

  @override
  Widget build(BuildContext context) {
    final destinations = appNavDestinationsForRole(
      isTechnician: includeTechnician,
    );
    final expanded = AppBreakpoints.isWideDesktop(context);
    return Container(
      width: expanded ? 236 : 96,
      decoration: BoxDecoration(
        color: AppColors.sideNavBackground,
        border: Border(
          right: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
        ),
      ),
      padding: EdgeInsets.symmetric(
        horizontal: expanded ? AppSpacing.md : AppSpacing.sm,
        vertical: AppSpacing.lg,
      ),
      child: Column(
        crossAxisAlignment:
            expanded ? CrossAxisAlignment.stretch : CrossAxisAlignment.center,
        children: [
          if (expanded) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.xs,
                0,
                AppSpacing.xs,
                AppSpacing.lg,
              ),
              child: Row(
                children: [
                  const AppLogo(size: 38),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text(
                          'CIRRUS EMS',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.6,
                            height: 1.05,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'WORKFORCE',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: AppColors.onNeutralMuted,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 1.1,
                            height: 1.1,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Divider(
              height: 1,
              thickness: 1,
              color: Colors.white.withValues(alpha: 0.10),
            ),
            const SizedBox(height: AppSpacing.lg),
          ] else
            const Padding(
              padding: EdgeInsets.only(bottom: AppSpacing.xl),
              child: AppLogo(size: 40),
            ),
          for (var index = 0; index < destinations.length; index++)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.xs + 2),
              child: _SideNavItem(
                icon: destinations[index].icon,
                label: destinations[index].label,
                active: index == currentIndex,
                expanded: expanded,
                highlightWorking:
                    includeTechnician && technicianWorking && index == 1,
                showBadge:
                    (showAttendanceBadge && index == 0) ||
                    (includeTechnician && showTechnicianBadge && index == 1),
                badgeKey: Key(
                  index == 0
                      ? 'side-nav-attendance-due-dot'
                      : 'side-nav-technician-due-dot',
                ),
                onTap: () => onTap(index),
              ),
            ),
        ],
      ),
    );
  }
}

class _SideNavItem extends StatelessWidget {
  const _SideNavItem({
    required this.icon,
    required this.label,
    required this.active,
    required this.expanded,
    required this.onTap,
    this.showBadge = false,
    this.badgeKey,
    this.highlightWorking = false,
  });

  final IconData icon;
  final String label;
  final bool active;
  final bool expanded;
  final VoidCallback onTap;
  final bool showBadge;
  final Key? badgeKey;
  final bool highlightWorking;

  Widget _iconWithBadge(double size, Color color) {
    final base = Icon(icon, size: size, color: color);
    if (!showBadge) return base;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        base,
        Positioned(
          top: -2,
          right: -3,
          child: Container(
            key: badgeKey,
            width: 9,
            height: 9,
            decoration: BoxDecoration(
              color: AppColors.error,
              shape: BoxShape.circle,
              border: Border.all(
                color: active ? AppColors.secondary : AppColors.sideNavBackground,
                width: 1.4,
              ),
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final foreground = highlightWorking
        ? (active ? Colors.white : const Color(0xFF10B981))
        : (active ? AppColors.timeActionForeground : AppColors.onNeutralMuted);
    return Semantics(
      selected: active,
      button: true,
      child: Material(
        color: highlightWorking && active
            ? AppBottomNav.activeJobColor
            : (active ? AppColors.secondary : Colors.transparent),
        borderRadius: BorderRadius.circular(AppRadius.input),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          hoverColor: Colors.white.withValues(alpha: 0.08),
          splashColor: Colors.white.withValues(alpha: 0.10),
          highlightColor: Colors.white.withValues(alpha: 0.04),
          child: expanded
              ? Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  child: Row(
                    children: [
                      _iconWithBadge(20, foreground),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14,
                            height: 1.2,
                            fontWeight:
                                active ? FontWeight.w700 : FontWeight.w600,
                            color: foreground,
                          ),
                        ),
                      ),
                    ],
                  ),
                )
              : Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: AppSpacing.md,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _iconWithBadge(22, foreground),
                      const SizedBox(height: AppSpacing.xs),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          label,
                          maxLines: 1,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 11,
                            height: 1.2,
                            fontWeight:
                                active ? FontWeight.w700 : FontWeight.w500,
                            color: foreground,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
        ),
      ),
    );
  }
}
