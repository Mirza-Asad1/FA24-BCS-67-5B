import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../core/game_colors.dart';
import '../logic/water_logic.dart';
import 'glass_tube.dart';

/// Renders the liquid layers inside a tube.
///
/// The surface always stays horizontal in world space: when the tube is
/// tilted the fill level is recomputed from the liquid volume, so liquid
/// never leaks outside the glass (everything is clipped to the interior).
class LiquidRenderer {
  static void paint(
    Canvas canvas,
    Size size,
    List<LiquidLayerData> layers,
    int capacity, {
    double tilt = 0,
    double wave = 0,
    double wavePhase = 0,
  }) {
    if (layers.isEmpty) return;
    final w = size.width;
    final h = size.height;
    final inter = TubeGeometry.interior(w, h);
    final cx = w / 2;
    final cy = h / 2;
    final c = math.cos(tilt);
    final s = math.sin(tilt);

    Offset rot(Offset p) => Offset(p.dx * c - p.dy * s, p.dx * s + p.dy * c);

    final corners = <Offset>[
      rot(Offset(inter.left - cx, inter.top - cy)),
      rot(Offset(inter.right - cx, inter.top - cy)),
      rot(Offset(inter.right - cx, inter.bottom - cy)),
      rot(Offset(inter.left - cx, inter.bottom - cy)),
    ];
    double minY = corners.first.dy, maxY = corners.first.dy;
    for (final p in corners) {
      minY = math.min(minY, p.dy);
      maxY = math.max(maxY, p.dy);
    }
    final area = inter.width * inter.height;

    double levelFor(double cumUnits) {
      final target = (cumUnits / capacity).clamp(0.0, 1.0).toDouble() * area;
      if (target <= 0) return maxY + 2;
      if (target >= area) return minY - 2;
      if (tilt.abs() < 1e-6) {
        return (inter.bottom - cy) - (target / inter.width);
      }
      double lo = minY, hi = maxY;
      for (int i = 0; i < 22; i++) {
        final mid = (lo + hi) / 2;
        if (_areaBelow(corners, mid) > target) {
          lo = mid;
        } else {
          hi = mid;
        }
      }
      return (lo + hi) / 2;
    }

    final bounds = Rect.fromLTWH(-4, -4, w + 8, h + 8);
    canvas.save();
    canvas.clipPath(TubeGeometry.interiorPath(w, h));
    canvas.saveLayer(bounds, Paint());

    // ---- world-aligned liquid layers ----
    canvas.save();
    canvas.translate(cx, cy);
    canvas.rotate(-tilt);
    final R = size.longestSide * 2.5;
    double cum = 0;
    double prevLevel = maxY + 4;
    for (int idx = 0; idx < layers.length; idx++) {
      final layer = layers[idx];
      cum += layer.units;
      final level = levelFor(cum);
      final isTop = idx == layers.length - 1;
      final path = Path()
        ..moveTo(-R, prevLevel)
        ..lineTo(-R, level);
      if (isTop && wave.abs() > 0.01) {
        final x0 = -w / 2 - 4;
        const steps = 16;
        final span = w + 8;
        path.lineTo(x0, level);
        for (int k = 0; k <= steps; k++) {
          final x = x0 + span * k / steps;
          final y = level + wave * math.sin((x / w) * 2 * math.pi * 1.3 + wavePhase);
          path.lineTo(x, y);
        }
      }
      path
        ..lineTo(R, level)
        ..lineTo(R, prevLevel)
        ..close();
      canvas.drawPath(path, Paint()..color = LiquidPalette.of(layer.colorId));

      // Soft surface highlight line.
      canvas.drawLine(
        Offset(-w / 2, level),
        Offset(w / 2, level),
        Paint()
          ..color = Colors.white.withOpacity(isTop ? 0.45 : 0.18)
          ..strokeWidth = isTop ? 2.0 : 1.2,
      );
      prevLevel = level;
    }
    canvas.restore();

    // ---- cylindrical shading (only where liquid exists) ----
    final shade = Paint()
      ..blendMode = BlendMode.srcATop
      ..shader = LinearGradient(
        colors: [
          Colors.black.withOpacity(0.32),
          Colors.black.withOpacity(0),
          Colors.white.withOpacity(0),
          Colors.white.withOpacity(0.24),
          Colors.white.withOpacity(0),
          Colors.black.withOpacity(0),
          Colors.black.withOpacity(0.26),
        ],
        stops: const [0, 0.24, 0.24, 0.36, 0.56, 0.56, 1],
      ).createShader(Rect.fromLTWH(0, 0, w, h));
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h), shade);

    canvas.restore(); // saveLayer
    canvas.restore(); // clip
  }

  /// Area of the convex polygon that lies below (y >= level).
  static double _areaBelow(List<Offset> poly, double level) {
    final out = <Offset>[];
    for (int i = 0; i < poly.length; i++) {
      final a = poly[i];
      final b = poly[(i + 1) % poly.length];
      final ain = a.dy >= level;
      final bin = b.dy >= level;
      if (ain) out.add(a);
      if (ain != bin) {
        final t = (level - a.dy) / (b.dy - a.dy);
        out.add(Offset(a.dx + (b.dx - a.dx) * t, level));
      }
    }
    if (out.length < 3) return 0;
    double sum = 0;
    for (int i = 0; i < out.length; i++) {
      final p = out[i];
      final q = out[(i + 1) % out.length];
      sum += p.dx * q.dy - q.dx * p.dy;
    }
    return sum.abs() / 2;
  }
}
