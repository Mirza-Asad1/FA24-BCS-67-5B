import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../core/game_colors.dart';

/// Snapshot of the pouring (source) tube at one instant.
class PourFrame {
  final Offset center; // centre of the source tube (stage coordinates)
  final double angle; // signed rotation in radians (clockwise positive)
  final double poured; // liquid units that have left the source so far
  final double stream; // 0..1 strength of the liquid stream
  final Offset lip; // where the liquid leaves the source tube
  final double scale;
  const PourFrame({
    required this.center,
    required this.angle,
    required this.poured,
    required this.stream,
    required this.lip,
    required this.scale,
  });
}

/// Describes one pour and computes every animation frame:
/// lift -> move over destination -> tilt -> stream & transfer -> return.
class PourAnimation {
  PourAnimation({
    required this.from,
    required this.to,
    required this.fromRect,
    required this.toRect,
    required this.count,
    required this.colorId,
    required this.lift,
    required this.stageWidth,
  }) {
    final dCx = toRect.center.dx;
    final h = fromRect.height;
    int pref = dCx >= fromRect.center.dx ? 1 : -1;
    if (pref == 1 && dCx - h * 0.55 < 0) pref = -1;
    if (pref == -1 && dCx + h * 0.55 > stageWidth) pref = 1;
    side = pref;
    lipTarget = Offset(
      dCx - side * toRect.width * 0.16,
      toRect.top - h * 0.10,
    );
  }

  final int from;
  final int to;
  final Rect fromRect;
  final Rect toRect;
  final int count;
  final int colorId;
  final double lift;
  final double stageWidth;
  late final int side;
  late final Offset lipTarget;

  static const double _a = 0.26; // end of approach
  static const double _b = 0.78; // end of pouring
  static final double _theta0 = 62 * math.pi / 180;
  static final double _theta1 = 96 * math.pi / 180;

  Color get color => LiquidPalette.of(colorId);

  static Duration durationFor(int count) =>
      Duration(milliseconds: 950 + 280 * count);

  Offset _lipLocal(double signedAngle) {
    final w = fromRect.width;
    final h = fromRect.height;
    final x = side * w / 2;
    const y = 0.0;
    final top = -h / 2;
    final c = math.cos(signedAngle);
    final s = math.sin(signedAngle);
    return Offset(x * c - top * s, x * s + top * c + y);
  }

  PourFrame frameAt(double t) {
    final restC = fromRect.center;
    final startC = restC.translate(0, -lift);
    double e;
    double theta;
    double p = 0;
    if (t < _a) {
      e = Curves.easeInOutCubic.transform(t / _a);
      theta = _theta0 * e;
    } else if (t < _b) {
      e = 1;
      p = Curves.easeInOut.transform((t - _a) / (_b - _a));
      theta = _theta0 + (_theta1 - _theta0) * p;
    } else {
      e = 1 - Curves.easeInOutCubic.transform((t - _b) / (1 - _b));
      p = 1;
      theta = _theta1 * e;
    }
    final signed = side * theta;
    final pourC = lipTarget - _lipLocal(signed);
    final base = t < _b ? startC : restC;
    final center = Offset.lerp(base, pourC, e)!;
    final lip = center + _lipLocal(signed);

    double stream = 0;
    if (t >= _a && t <= _b) {
      stream = (math.min(p, 1 - p) * 12).clamp(0.0, 1.0).toDouble();
    }
    return PourFrame(
      center: center,
      angle: signed,
      poured: count * p,
      stream: stream,
      lip: lip,
      scale: 1 + 0.05 * (1 - e),
    );
  }
}

/// Draws the falling liquid stream, ripples, splashes and bubbles.
class PourStreamPainter extends CustomPainter {
  PourStreamPainter({
    required this.frame,
    required this.color,
    required this.targetY,
    required this.destRect,
    required this.time,
  });

  final PourFrame frame;
  final Color color;
  final double targetY;
  final Rect destRect;
  final double time; // 0..1 across the whole animation

  @override
  void paint(Canvas canvas, Size size) {
    final s = frame.stream;
    if (s <= 0.02) return;
    final lip = frame.lip;
    final width = destRect.width * 0.17 * s;
    final endY = math.max(targetY, lip.dy + 10);
    final len = endY - lip.dy;

    // Stream body with a slight wobble.
    final wob = math.sin(time * 60) * width * 0.06;
    final rect = RRect.fromLTRBR(
      lip.dx - width / 2 + wob, lip.dy,
      lip.dx + width / 2 + wob, endY,
      Radius.circular(width / 2),
    );
    canvas.drawRRect(
      rect,
      Paint()
        ..shader = LinearGradient(colors: [
          color.withOpacity(0.92),
          Color.lerp(color, Colors.white, 0.35)!.withOpacity(0.95),
          color.withOpacity(0.92),
        ]).createShader(rect.outerRect),
    );
    // Shine in the middle.
    canvas.drawRect(
      Rect.fromLTRB(lip.dx - width * 0.12 + wob, lip.dy,
          lip.dx + width * 0.12 + wob, endY),
      Paint()..color = Colors.white.withOpacity(0.35 * s),
    );
    // Flowing droplets inside the stream.
    final drop = Paint()..color = Colors.white.withOpacity(0.55 * s);
    for (int i = 0; i < 4; i++) {
      final f = ((time * 6 + i / 4) % 1);
      canvas.drawCircle(
        Offset(lip.dx + wob, lip.dy + f * len),
        width * 0.14,
        drop,
      );
    }

    // Ripple + splash at the surface.
    final ripple = (time * 8) % 1;
    final rp = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..color = Colors.white.withOpacity(0.5 * (1 - ripple) * s);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(lip.dx, endY),
        width: width * (1.6 + 2.6 * ripple),
        height: width * (0.5 + 0.8 * ripple),
      ),
      rp,
    );
    final splash = Paint()..color = color.withOpacity(0.85 * s);
    for (int i = 0; i < 5; i++) {
      final f = ((time * 7 + i * 0.21) % 1);
      final dir = (i.isEven ? 1 : -1) * (0.6 + 0.15 * i);
      canvas.drawCircle(
        Offset(lip.dx + dir * f * width * 1.6, endY - math.sin(f * math.pi) * width * 1.5),
        math.max(1.2, width * 0.11 * (1 - f)),
        splash,
      );
    }

    // Bubbles rising in the destination liquid.
    final inner = destRect.deflate(destRect.width * 0.12);
    final fillH = (inner.bottom - endY).clamp(0.0, inner.height).toDouble();
    if (fillH > 6) {
      final bp = Paint()..color = Colors.white.withOpacity(0.55 * s);
      for (int i = 0; i < 6; i++) {
        final f = ((time * 4 + i * 0.17) % 1);
        final x = destRect.center.dx +
            math.sin(time * 20 + i * 2.1) * destRect.width * 0.22;
        final y = inner.bottom - f * fillH;
        canvas.drawCircle(Offset(x, y), 1.2 + (i % 3) * 0.9, bp);
      }
    }
  }

  @override
  bool shouldRepaint(covariant PourStreamPainter o) => true;
}
