import 'dart:ui';

import 'package:flutter/material.dart';

import '../theme/fixmate_theme.dart';
import '../theme/fixmate_tokens.dart';

/// Restrained watery-glass surface inspired by iOS 26.
///
/// Use selectively on floating navigation bars, filter chips, modal sheets,
/// top bars, and compact summary overlays — never behind dense tables or long
/// forms. Automatically falls back to a crisp high-contrast solid surface when
/// reduced motion or solid glass fallback is active.
class GlassSurface extends StatelessWidget {
  const GlassSurface({
    super.key,
    required this.child,
    this.borderRadius = const BorderRadius.all(
      Radius.circular(FixMateRadius.lg),
    ),
    this.padding = EdgeInsets.zero,
    this.dark = false,
    this.blurSigma,
    this.tintColor,
    this.borderColor,
    this.shadows = FixMateShadows.softCard,
    this.enableSpecularHighlight = true,
  });

  final Widget child;
  final BorderRadius borderRadius;
  final EdgeInsetsGeometry padding;
  final bool dark;
  final double? blurSigma;
  final Color? tintColor;
  final Color? borderColor;
  final List<BoxShadow>? shadows;
  final bool enableSpecularHighlight;

  @override
  Widget build(BuildContext context) {
    final glass = context.fmGlass;
    final disableBlur =
        glass.forceSolidFallback || MediaQuery.disableAnimationsOf(context);
    final effectiveSigma = disableBlur ? 0.0 : (blurSigma ?? glass.blurSigma);

    final baseTint = tintColor ?? FixMatePalette.surface;
    final tintOpacity = disableBlur
        ? 0.98
        : (dark ? glass.darkTintOpacity : glass.lightTintOpacity);
    final resolvedBorder =
        borderColor ?? Colors.white.withValues(alpha: glass.borderOpacity);

    final decoration = BoxDecoration(
      borderRadius: borderRadius,
      boxShadow: shadows,
    );

    final base = baseTint.withValues(alpha: tintOpacity);
    final innerContent = DecoratedBox(
      decoration: BoxDecoration(
        color: base,
        borderRadius: borderRadius,
        border: Border.all(color: resolvedBorder, width: 1.0),
        gradient: (enableSpecularHighlight && !disableBlur)
            ? LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color.alphaBlend(
                    Colors.white.withValues(alpha: glass.specularOpacity),
                    base,
                  ),
                  base,
                ],
              )
            : null,
      ),
      child: Padding(padding: padding, child: child),
    );

    return Container(
      decoration: decoration,
      child: ClipRRect(
        borderRadius: borderRadius,
        child: effectiveSigma > 0
            ? BackdropFilter(
                filter: ImageFilter.blur(
                  sigmaX: effectiveSigma,
                  sigmaY: effectiveSigma,
                ),
                child: innerContent,
              )
            : innerContent,
      ),
    );
  }
}

/// Interactive card wrapper around [GlassSurface] for floating summary panels,
/// filter strips, and translucent callouts.
class GlassCard extends StatelessWidget {
  const GlassCard({
    super.key,
    required this.child,
    this.padding = FixMateSpacing.cardPadding,
    this.borderRadius = const BorderRadius.all(
      Radius.circular(FixMateRadius.lg),
    ),
    this.dark = false,
    this.onTap,
    this.blurSigma,
    this.tintColor,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final BorderRadius borderRadius;
  final bool dark;
  final VoidCallback? onTap;
  final double? blurSigma;
  final Color? tintColor;

  @override
  Widget build(BuildContext context) {
    final surface = GlassSurface(
      borderRadius: borderRadius,
      padding: padding,
      dark: dark,
      blurSigma: blurSigma,
      tintColor: tintColor,
      child: child,
    );

    if (onTap == null) return surface;

    return Material(
      color: Colors.transparent,
      child: InkWell(onTap: onTap, borderRadius: borderRadius, child: surface),
    );
  }
}
