import 'package:flutter/material.dart';

import '../theme/fixmate_theme.dart';
import '../theme/fixmate_tokens.dart';

/// Glass card for forms, breakdowns, bookings and lists. It uses a light tint
/// without a live blur, because the background behind it is already smooth.
/// Pass [gradient] for a coloured card.
class FixMateCard extends StatelessWidget {
  const FixMateCard({
    super.key,
    required this.child,
    this.padding = FixMateSpacing.cardPadding,
    this.borderRadius = const BorderRadius.all(
      Radius.circular(FixMateRadius.lg),
    ),
    this.onTap,
    this.color,
    this.borderColor,
    this.gradient,
    this.shadows = FixMateShadows.softCard,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final BorderRadius borderRadius;
  final VoidCallback? onTap;
  final Color? color;
  final Color? borderColor;
  final Gradient? gradient;
  final List<BoxShadow> shadows;

  @override
  Widget build(BuildContext context) {
    final solid = context.fmGlass.forceSolidFallback;
    final radius = borderRadius;
    final glassFill =
        gradient ??
        (color == null && !solid
            ? LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Colors.white.withValues(alpha: 0.13),
                  Colors.white.withValues(alpha: 0.06),
                ],
              )
            : null);

    final container = Container(
      decoration: BoxDecoration(
        color: glassFill == null ? color ?? FixMatePalette.surface : null,
        gradient: glassFill,
        borderRadius: radius,
        border: Border.all(
          color: borderColor ?? Colors.white.withValues(alpha: 0.17),
          width: 1,
        ),
        // A shadow shows through a see-through card, so only solid ones get it.
        boxShadow: glassFill == null || gradient != null ? shadows : null,
      ),
      child: Material(
        color: Colors.transparent,
        child: onTap != null
            ? InkWell(
                onTap: onTap,
                borderRadius: radius,
                child: Padding(padding: padding, child: child),
              )
            : Padding(padding: padding, child: child),
      ),
    );

    return container;
  }
}

/// Green glass card for the most important item on a screen, such as earnings
/// or a price that needs an answer.
class FixMateHeroCard extends StatelessWidget {
  const FixMateHeroCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(FixMateSpacing.xl),
    this.borderRadius = const BorderRadius.all(
      Radius.circular(FixMateRadius.xl),
    ),
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final BorderRadius borderRadius;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final inner = Padding(padding: padding, child: child);

    return Container(
      decoration: BoxDecoration(
        gradient: FixMatePalette.heroGradient,
        borderRadius: borderRadius,
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.2),
          width: 1,
        ),
        boxShadow: FixMateShadows.elevated,
      ),
      child: ClipRRect(
        borderRadius: borderRadius,
        child: Material(
          color: Colors.transparent,
          child: onTap != null ? InkWell(onTap: onTap, child: inner) : inner,
        ),
      ),
    );
  }
}
