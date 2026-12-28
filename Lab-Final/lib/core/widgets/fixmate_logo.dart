import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/fixmate_theme.dart';
import '../theme/fixmate_tokens.dart';

/// Custom-painted FixMate brand emblem matching the approved house + golden
/// wrench/spark silhouette in the reference mockup.
class FixMateLogoMark extends StatelessWidget {
  const FixMateLogoMark({
    super.key,
    this.size = 44,
    this.darkBackground = false,
  });

  final double size;
  final bool darkBackground;

  @override
  Widget build(BuildContext context) {
    final roofColor = darkBackground
        ? FixMatePalette.accent
        : FixMatePalette.primary;
    final houseFill = Colors.white.withValues(alpha: 0.12);
    final wrenchColor = darkBackground
        ? Colors.white
        : FixMatePalette.secondary;

    return Semantics(
      label: 'FixMate logo',
      image: true,
      child: SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _FixMateEmblemPainter(
            roofColor: roofColor,
            houseFill: houseFill,
            wrenchColor: wrenchColor,
          ),
        ),
      ),
    );
  }
}

class _FixMateEmblemPainter extends CustomPainter {
  _FixMateEmblemPainter({
    required this.roofColor,
    required this.houseFill,
    required this.wrenchColor,
  });

  final Color roofColor;
  final Color houseFill;
  final Color wrenchColor;

  /// Same shapes and coordinates (512 grid) as the launcher icon.
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 440, size.height / 440);
    canvas.translate(-36, -30);

    final body = Path()
      ..moveTo(256, 140)
      ..lineTo(392, 258)
      ..lineTo(392, 376)
      ..quadraticBezierTo(392, 410, 358, 410)
      ..lineTo(154, 410)
      ..quadraticBezierTo(120, 410, 120, 376)
      ..lineTo(120, 258)
      ..close();
    canvas.drawPath(body, Paint()..color = houseFill);

    canvas.drawPath(
      Path()
        ..moveTo(84, 262)
        ..lineTo(256, 112)
        ..lineTo(428, 262),
      Paint()
        ..color = roofColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 46
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );

    canvas.translate(256, 306);
    canvas.rotate(42 * math.pi / 180);
    canvas.scale(0.8);
    canvas.translate(0, -14);
    final solid = [
      Path()
        ..addOval(Rect.fromCircle(center: const Offset(0, -66), radius: 54)),
      Path()..addRect(const Rect.fromLTWH(-21, -50, 42, 150)),
      Path()
        ..addOval(Rect.fromCircle(center: const Offset(0, 100), radius: 33)),
    ].reduce((a, b) => Path.combine(PathOperation.union, a, b));
    final gaps = Path()
      ..addRRect(
        RRect.fromRectAndCorners(
          const Rect.fromLTRB(-20, -140, 20, -62),
          bottomLeft: const Radius.circular(14),
          bottomRight: const Radius.circular(14),
        ),
      )
      ..addOval(Rect.fromCircle(center: const Offset(0, 100), radius: 13));
    canvas.drawPath(
      Path.combine(PathOperation.difference, solid, gaps),
      Paint()..color = wrenchColor,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _FixMateEmblemPainter oldDelegate) {
    return roofColor != oldDelegate.roofColor ||
        houseFill != oldDelegate.houseFill ||
        wrenchColor != oldDelegate.wrenchColor;
  }
}

/// Full FixMate brand lockup: emblem + wordmark + optional tagline.
class FixMateBrandLockup extends StatelessWidget {
  const FixMateBrandLockup({
    super.key,
    this.logoSize = 40,
    this.darkBackground = false,
    this.tagline,
    this.compact = false,
  });

  final double logoSize;
  final bool darkBackground;
  final String? tagline;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final textColor = darkBackground
        ? Colors.white
        : context.fmColors.secondary;
    final subColor = darkBackground
        ? Colors.white.withValues(alpha: 0.78)
        : context.fmColors.textMuted;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        FixMateLogoMark(size: logoSize, darkBackground: darkBackground),
        const SizedBox(width: FixMateSpacing.sm),
        Flexible(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              RichText(
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                text: TextSpan(
                  style: context.textTheme.headlineSmall?.copyWith(
                    fontSize: compact ? 18 : 22,
                    fontWeight: FontWeight.w600,
                    letterSpacing: -0.5,
                    color: textColor,
                  ),
                  children: [
                    const TextSpan(text: 'Fix'),
                    TextSpan(
                      text: 'Mate',
                      style: TextStyle(
                        color: darkBackground
                            ? FixMatePalette.accent
                            : context.fmColors.primary,
                      ),
                    ),
                  ],
                ),
              ),
              if (tagline != null) ...[
                const SizedBox(height: 1),
                Text(
                  tagline!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.textTheme.labelSmall?.copyWith(
                    color: subColor,
                    fontWeight: FontWeight.w500,
                    letterSpacing: 0.15,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
