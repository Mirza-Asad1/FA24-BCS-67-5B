import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../core/app_theme.dart';

/// Dark-purple gradient with softly rising glass bubbles and glow blobs.
class AnimatedBackground extends StatefulWidget {
  const AnimatedBackground({super.key, required this.child});
  final Widget child;

  @override
  State<AnimatedBackground> createState() => _AnimatedBackgroundState();
}

class _AnimatedBackgroundState extends State<AnimatedBackground>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 40),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        Positioned.fill(
          child: RepaintBoundary(
            child: DecoratedBox(
              decoration: const BoxDecoration(gradient: AppColors.background),
              child: AnimatedBuilder(
                animation: _c,
                builder: (_, __) => CustomPaint(
                  painter: _BubblesPainter(_c.value),
                  size: Size.infinite,
                ),
              ),
            ),
          ),
        ),
        widget.child,
      ],
    );
  }
}

class _Bubble {
  final double x, speed, phase, radius, sway;
  const _Bubble(this.x, this.speed, this.phase, this.radius, this.sway);
}

final List<_Bubble> _bubbles = () {
  final r = math.Random(42);
  return List.generate(
    22,
    (_) => _Bubble(
      r.nextDouble(),
      (1 + r.nextInt(3)).toDouble(),
      r.nextDouble(),
      4 + r.nextDouble() * 16,
      0.01 + r.nextDouble() * 0.03,
    ),
  );
}();

class _BubblesPainter extends CustomPainter {
  _BubblesPainter(this.t);
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    // Glow blobs.
    final g1 = Paint()
      ..shader = RadialGradient(
        colors: [const Color(0x55FF5FA2), const Color(0x00FF5FA2)],
      ).createShader(Rect.fromCircle(
        center: Offset(size.width * (0.2 + 0.05 * math.sin(t * 2 * math.pi)), size.height * 0.18),
        radius: size.width * 0.7,
      ));
    canvas.drawRect(Offset.zero & size, g1);
    final g2 = Paint()
      ..shader = RadialGradient(
        colors: [const Color(0x554DA3FF), const Color(0x004DA3FF)],
      ).createShader(Rect.fromCircle(
        center: Offset(size.width * (0.85 - 0.05 * math.sin(t * 2 * math.pi)), size.height * 0.85),
        radius: size.width * 0.8,
      ));
    canvas.drawRect(Offset.zero & size, g2);

    for (final b in _bubbles) {
      final p = (t * b.speed + b.phase) % 1.0;
      final y = size.height * (1.1 - p * 1.25);
      final x = size.width * b.x + math.sin((t * b.speed + b.phase) * 2 * math.pi * 2) * size.width * b.sway;
      final fade = math.sin(p * math.pi).clamp(0.0, 1.0).toDouble();
      canvas.drawCircle(
        Offset(x, y),
        b.radius,
        Paint()..color = Colors.white.withOpacity(0.05 * fade),
      );
      canvas.drawCircle(
        Offset(x, y),
        b.radius,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = Colors.white.withOpacity(0.16 * fade),
      );
      canvas.drawCircle(
        Offset(x - b.radius * 0.3, y - b.radius * 0.3),
        b.radius * 0.18,
        Paint()..color = Colors.white.withOpacity(0.3 * fade),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _BubblesPainter o) => o.t != t;
}
