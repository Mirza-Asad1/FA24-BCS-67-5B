import 'dart:math' as math;
import 'package:flutter/material.dart';

class _Piece {
  final double ox, oy, vx, vy, spin, size;
  final Color color;
  final bool circle;
  const _Piece(this.ox, this.oy, this.vx, this.vy, this.spin, this.size,
      this.color, this.circle);
}

/// Two confetti cannons firing from the bottom corners.
class ConfettiLayer extends StatefulWidget {
  const ConfettiLayer({super.key});

  @override
  State<ConfettiLayer> createState() => _ConfettiLayerState();
}

class _ConfettiLayerState extends State<ConfettiLayer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 4200),
  )..forward();

  static const _colors = [
    Color(0xFFFF5FA2), Color(0xFFFFD600), Color(0xFF2EE6A6),
    Color(0xFF4DA3FF), Color(0xFFFF9100), Color(0xFFB66CFF), Colors.white,
  ];

  late final List<_Piece> _pieces = () {
    final r = math.Random(9);
    return List.generate(110, (i) {
      final left = i.isEven;
      final angle = (left ? -62 : -118) + (r.nextDouble() - 0.5) * 44;
      final speed = 520 + r.nextDouble() * 620;
      final a = angle * math.pi / 180;
      return _Piece(
        left ? 0.04 : 0.96,
        0.98,
        math.cos(a) * speed,
        math.sin(a) * speed,
        (r.nextDouble() - 0.5) * 14,
        5 + r.nextDouble() * 6,
        _colors[r.nextInt(_colors.length)],
        r.nextBool(),
      );
    });
  }();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _c,
        builder: (_, __) => CustomPaint(
          size: Size.infinite,
          painter: _ConfettiPainter(_pieces, _c.value),
        ),
      ),
    );
  }
}

class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter(this.pieces, this.t);
  final List<_Piece> pieces;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final sec = t * 4.2;
    const g = 900.0;
    for (final p in pieces) {
      final x = p.ox * size.width + p.vx * sec * 0.9;
      final y = p.oy * size.height + p.vy * sec + 0.5 * g * sec * sec;
      if (y > size.height + 30) continue;
      final fade = (1 - ((t - 0.75) / 0.25)).clamp(0.0, 1.0).toDouble();
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(p.spin * sec);
      final paint = Paint()..color = p.color.withOpacity(fade);
      if (p.circle) {
        canvas.drawCircle(Offset.zero, p.size * 0.5, paint);
      } else {
        canvas.scale(1, math.cos(sec * 6 + p.spin).abs().clamp(0.25, 1.0).toDouble());
        canvas.drawRect(
          Rect.fromCenter(center: Offset.zero, width: p.size * 1.6, height: p.size),
          paint,
        );
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _ConfettiPainter o) => o.t != t;
}
