import 'package:flutter/material.dart';

import '../theme/fixmate_theme.dart';
import '../theme/fixmate_tokens.dart';
import 'glass_surface.dart';

@immutable
class GlassNavItem {
  const GlassNavItem({
    required this.label,
    required this.icon,
    required this.activeIcon,
    this.badgeCount = 0,
  });

  final String label;
  final IconData icon;
  final IconData activeIcon;
  final int badgeCount;
}

/// Floating glass navigation with round buttons. Labels are not drawn, so each
/// button carries its name as a tooltip and for screen readers.
class GlassNavigationBar extends StatelessWidget {
  const GlassNavigationBar({
    super.key,
    required this.items,
    required this.currentIndex,
    required this.onTap,
    this.margin = const EdgeInsets.fromLTRB(16, 0, 16, 12),
  }) : assert(items.length >= 2 && items.length <= 5);

  /// Customer navigation. [aiFinderIndex] opens a screen instead of a tab.
  static const List<GlassNavItem> customerItems = [
    GlassNavItem(
      label: 'Home',
      icon: Icons.home_outlined,
      activeIcon: Icons.home_rounded,
    ),
    GlassNavItem(
      label: 'Bookings',
      icon: Icons.calendar_today_outlined,
      activeIcon: Icons.calendar_today_rounded,
    ),
    GlassNavItem(
      label: 'AI Finder',
      icon: Icons.auto_awesome_outlined,
      activeIcon: Icons.auto_awesome_rounded,
    ),
    GlassNavItem(
      label: 'Favorites',
      icon: Icons.favorite_border_rounded,
      activeIcon: Icons.favorite_rounded,
    ),
    GlassNavItem(
      label: 'Profile',
      icon: Icons.person_outline_rounded,
      activeIcon: Icons.person_rounded,
    ),
  ];

  static const int aiFinderIndex = 2;

  /// Standard Provider bottom navigation items (PDF §3.2).
  static List<GlassNavItem> providerItems({int pendingRequests = 0}) => [
    const GlassNavItem(
      label: 'Home',
      icon: Icons.home_outlined,
      activeIcon: Icons.home_rounded,
    ),
    GlassNavItem(
      label: 'Requests',
      icon: Icons.inbox_outlined,
      activeIcon: Icons.inbox_rounded,
      badgeCount: pendingRequests,
    ),
    const GlassNavItem(
      label: 'Bookings',
      icon: Icons.event_note_outlined,
      activeIcon: Icons.event_note_rounded,
    ),
    const GlassNavItem(
      label: 'Earnings',
      icon: Icons.account_balance_wallet_outlined,
      activeIcon: Icons.account_balance_wallet_rounded,
    ),
    const GlassNavItem(
      label: 'More',
      icon: Icons.grid_view_outlined,
      activeIcon: Icons.grid_view_rounded,
    ),
  ];

  final List<GlassNavItem> items;
  final int currentIndex;
  final ValueChanged<int> onTap;
  final EdgeInsetsGeometry margin;

  @override
  Widget build(BuildContext context) {
    final colors = context.fmColors;
    final glass = context.fmGlass;
    final duration = FixMateMotion.resolve(
      context,
      FixMateMotion.normal,
      forceReduced: glass.reducedMotion,
    );

    return SafeArea(
      top: false,
      child: Padding(
        padding: margin,
        child: Center(
          heightFactor: 1,
          child: GlassSurface(
            borderRadius: FixMateRadius.pillAll,
            tintColor: const Color(0xFF2C3C37),
            blurSigma: 24,
            shadows: FixMateShadows.floatingNav,
            padding: const EdgeInsets.all(6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 6,
              children: List.generate(items.length, (index) {
                final item = items[index];
                final selected = index == currentIndex;
                return Semantics(
                  button: true,
                  selected: selected,
                  label: item.badgeCount > 0
                      ? '${item.label}, ${item.badgeCount} pending'
                      : item.label,
                  excludeSemantics: true,
                  onTap: () => onTap(index),
                  child: Tooltip(
                    message: item.label,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        AnimatedContainer(
                          duration: duration,
                          curve: FixMateMotion.standardCurve,
                          width: 54,
                          height: 54,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: selected
                                ? colors.primary
                                : Colors.white.withValues(alpha: 0.09),
                            border: Border.all(
                              color: selected
                                  ? colors.primary
                                  : Colors.white.withValues(alpha: 0.15),
                            ),
                          ),
                          child: Material(
                            color: Colors.transparent,
                            child: InkWell(
                              onTap: () => onTap(index),
                              customBorder: const CircleBorder(),
                              child: Icon(
                                selected ? item.activeIcon : item.icon,
                                size: 23,
                                color: selected
                                    ? FixMatePalette.onPrimary
                                    : colors.textPrimary,
                              ),
                            ),
                          ),
                        ),
                        if (item.badgeCount > 0)
                          Positioned(
                            right: 0,
                            top: 0,
                            child: IgnorePointer(
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 5.5,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: colors.error,
                                  borderRadius: FixMateRadius.pillAll,
                                ),
                                child: Text(
                                  item.badgeCount > 99
                                      ? '99+'
                                      : '${item.badgeCount}',
                                  style: const TextStyle(
                                    color: FixMatePalette.onPrimary,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    height: 1.0,
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                );
              }),
            ),
          ),
        ),
      ),
    );
  }
}

/// Fades the content out behind the floating navigation, so text does not
/// show through between the buttons.
class BottomFade extends StatelessWidget {
  const BottomFade({super.key, this.height = 118});

  final double height;

  @override
  Widget build(BuildContext context) {
    const base = Color(0xFF14211D);
    return IgnorePointer(
      child: Container(
        height: height + MediaQuery.paddingOf(context).bottom,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.bottomCenter,
            end: Alignment.topCenter,
            colors: [
              base,
              base.withValues(alpha: 0.82),
              base.withValues(alpha: 0),
            ],
            stops: const [0.34, 0.66, 1],
          ),
        ),
      ),
    );
  }
}
