import 'package:flutter/material.dart';

import '../theme/fixmate_tokens.dart';

/// Dark green background with soft blue, indigo and olive glows, which gives
/// the glass cards their colour.
///
/// The glows are placed for the whole screen. Under an app bar the painting is
/// shifted up by the bar's height, so the bar and the body join without a seam.
class FixMateAmbientBackdrop extends StatelessWidget {
  const FixMateAmbientBackdrop({super.key, this.child});

  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final scaffold = Scaffold.maybeOf(context);
    final top = scaffold != null && scaffold.hasAppBar
        ? scaffold.appBarMaxHeight ?? 0.0
        : 0.0;
    return Stack(
      children: [
        Positioned.fill(child: FixMateBackdropPaint(offsetTop: top)),
        ?child,
      ],
    );
  }
}

/// Paints the part of the screen background that starts [offsetTop] pixels
/// from the top of the screen.
class FixMateBackdropPaint extends StatelessWidget {
  const FixMateBackdropPaint({super.key, this.offsetTop = 0});

  final double offsetTop;

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: CustomPaint(
        painter: _BackdropPainter(MediaQuery.sizeOf(context), offsetTop),
        child: const SizedBox.expand(),
      ),
    );
  }
}

class _BackdropPainter extends CustomPainter {
  const _BackdropPainter(this.screen, this.offsetTop);

  final Size screen;
  final double offsetTop;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = FixMatePalette.background,
    );
    // Keeps the glows phone-sized on tablets and wide windows.
    final unit = screen.shortestSide.clamp(320.0, 620.0);

    void glow(double x, double y, double radius, Color color) {
      final center = Offset(screen.width * x, screen.height * y - offsetTop);
      final rect = Rect.fromCircle(center: center, radius: unit * radius);
      canvas.drawRect(
        rect,
        Paint()
          ..shader = RadialGradient(colors: [color, color.withValues(alpha: 0)])
              .createShader(rect),
      );
    }

    glow(0.02, 0.38, 0.62, FixMatePalette.glowBlue);
    glow(0.95, 0.66, 0.76, FixMatePalette.glowOlive);
    glow(0.95, 0.02, 0.84, FixMatePalette.glowIndigo);
    glow(0.05, 0.98, 1.05, FixMatePalette.glowGreen);
  }

  @override
  bool shouldRepaint(_BackdropPainter old) =>
      old.screen != screen || old.offsetTop != offsetTop;
}
