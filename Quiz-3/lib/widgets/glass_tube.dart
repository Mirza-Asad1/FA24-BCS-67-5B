import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../logic/water_logic.dart';
import '../core/game_colors.dart';
import 'liquid_renderer.dart';

/// Geometry of the glass test tube (shared by the glass + liquid painters).
class TubeGeometry {
  static double thickness(double w) => w * 0.07;

  static Path glassPath(double w, double h) => Path()
    ..addRRect(RRect.fromLTRBAndCorners(
      0, 0, w, h,
      topLeft: Radius.circular(w * 0.10),
      topRight: Radius.circular(w * 0.10),
      bottomLeft: Radius.circular(w * 0.5),
      bottomRight: Radius.circular(w * 0.5),
    ));

  static Rect interior(double w, double h) {
    final t = thickness(w);
    return Rect.fromLTRB(t, h * 0.075, w - t, h - t);
  }

  static Path interiorPath(double w, double h) {
    final r = interior(w, h);
    return Path()
      ..addRRect(RRect.fromLTRBAndCorners(
        r.left, r.top, r.right, r.bottom,
        topLeft: Radius.circular(w * 0.06),
        topRight: Radius.circular(w * 0.06),
        bottomLeft: Radius.circular(r.width / 2),
        bottomRight: Radius.circular(r.width / 2),
      ));
  }
}

/// Paints a realistic transparent glass tube with liquid, reflections,
/// glow (selection / hint) and a golden cap once the tube is complete.
class TubePainter extends CustomPainter {
  TubePainter({
    required this.layers,
    required this.capacity,
    this.tilt = 0,
    this.glowColor,
    this.glow = 0,
    this.capT = 0,
    this.wave = 0,
    this.wavePhase = 0,
  });

  final List<LiquidLayerData> layers;
  final int capacity;
  final double tilt;
  final Color? glowColor;
  final double glow;
  final double capT;
  final double wave;
  final double wavePhase;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final glass = TubeGeometry.glassPath(w, h);
    final full = Rect.fromLTWH(0, 0, w, h);

    // Soft glow (selection / hint / completed).
    if (glow > 0 && glowColor != null) {
      canvas.drawPath(
        glass,
        Paint()
          ..color = glowColor!.withOpacity((0.75 * glow).clamp(0.0, 1.0).toDouble())
          ..style = PaintingStyle.stroke
          ..strokeWidth = 7
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
      );
    }
    if (capT > 0.05 && layers.isNotEmpty) {
      canvas.drawPath(
        glass,
        Paint()
          ..color = LiquidPalette.of(layers.first.colorId).withOpacity(0.35 * capT)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 8
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12),
      );
    }

    // Glass body tint.
    canvas.drawPath(
      glass,
      Paint()
        ..shader = LinearGradient(
          colors: [
            Colors.white.withOpacity(0.18),
            Colors.white.withOpacity(0.05),
            Colors.white.withOpacity(0.11),
          ],
        ).createShader(full),
    );

    // Liquid.
    LiquidRenderer.paint(
      canvas, size, layers, capacity,
      tilt: tilt, wave: wave, wavePhase: wavePhase,
    );

    // Glass front: outline.
    canvas.drawPath(
      glass,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..color = Colors.white.withOpacity(0.55),
    );
    canvas.drawPath(
      TubeGeometry.interiorPath(w, h),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = Colors.white.withOpacity(0.16),
    );

    // Left reflection.
    final hl = RRect.fromLTRBR(
        w * 0.17, h * 0.10, w * 0.27, h * 0.70, Radius.circular(w * 0.05));
    canvas.drawRRect(
      hl,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.white.withOpacity(0.60),
            Colors.white.withOpacity(0.06),
          ],
        ).createShader(hl.outerRect),
    );
    // Right glint.
    final hr = RRect.fromLTRBR(
        w * 0.79, h * 0.12, w * 0.84, h * 0.46, Radius.circular(w * 0.03));
    canvas.drawRRect(hr, Paint()..color = Colors.white.withOpacity(0.2));
    // Bottom glint.
    canvas.drawCircle(Offset(w * 0.30, h - w * 0.30), w * 0.05,
        Paint()..color = Colors.white.withOpacity(0.45));

    // Rim.
    final rim = RRect.fromLTRBR(
        -w * 0.07, -h * 0.012, w * 1.07, h * 0.036, Radius.circular(h * 0.02));
    canvas.drawRRect(rim, Paint()..color = Colors.white.withOpacity(0.2));
    canvas.drawRRect(
      rim,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = Colors.white.withOpacity(0.65),
    );

    // Golden cap for completed tubes.
    if (capT > 0.01) {
      final drop = (1 - capT) * h * 0.22;
      final cap = RRect.fromLTRBR(
        w * 0.10,
        -h * 0.075 - drop,
        w * 0.90,
        h * 0.012 - drop,
        Radius.circular(w * 0.16),
      );
      final op = capT.clamp(0.0, 1.0).toDouble();
      canvas.drawRRect(
        cap,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              const Color(0xFFFFE08A).withOpacity(op),
              const Color(0xFFE09A1A).withOpacity(op),
            ],
          ).createShader(cap.outerRect),
      );
      canvas.drawRRect(
        cap,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..color = Colors.white.withOpacity(0.7 * op),
      );
      // sparkle
      final c = Offset(w * 0.72, -h * 0.05 - drop);
      final sp = Paint()..color = Colors.white.withOpacity(0.9 * op);
      canvas.drawLine(c.translate(-4, 0), c.translate(4, 0), sp..strokeWidth = 1.4);
      canvas.drawLine(c.translate(0, -4), c.translate(0, 4), sp);
    }
  }

  @override
  bool shouldRepaint(covariant TubePainter o) {
    if (o.capacity != capacity ||
        o.tilt != tilt ||
        o.glowColor != glowColor ||
        o.glow != glow ||
        o.capT != capT ||
        o.wave != wave ||
        o.wavePhase != wavePhase ||
        o.layers.length != layers.length) {
      return true;
    }
    for (int i = 0; i < layers.length; i++) {
      if (layers[i].colorId != o.layers[i].colorId ||
          (layers[i].units - o.layers[i].units).abs() > 0.0005) {
        return true;
      }
    }
    return false;
  }
}

/// Convenience widget: one glass tube of a given size.
class TubeView extends StatelessWidget {
  const TubeView({
    super.key,
    required this.layers,
    required this.capacity,
    required this.width,
    required this.height,
    this.tilt = 0,
    this.glowColor,
    this.glow = 0,
    this.capT = 0,
    this.wave = 0,
    this.wavePhase = 0,
  });

  final List<LiquidLayerData> layers;
  final int capacity;
  final double width;
  final double height;
  final double tilt;
  final Color? glowColor;
  final double glow;
  final double capT;
  final double wave;
  final double wavePhase;

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: CustomPaint(
        size: Size(width, height),
        painter: TubePainter(
          layers: layers,
          capacity: capacity,
          tilt: tilt,
          glowColor: glowColor,
          glow: glow,
          capT: capT,
          wave: wave,
          wavePhase: wavePhase,
        ),
      ),
    );
  }
}

/// Small static tube used on the home screen and the tutorial.
class MiniTube extends StatelessWidget {
  const MiniTube({
    super.key,
    required this.colorIds,
    this.width = 34,
    this.capacity = 4,
    this.wave = 0,
    this.wavePhase = 0,
    this.glowColor,
    this.glow = 0,
  });

  final List<int> colorIds;
  final double width;
  final int capacity;
  final double wave;
  final double wavePhase;
  final Color? glowColor;
  final double glow;

  @override
  Widget build(BuildContext context) {
    final h = width * (0.7 * capacity + 0.35);
    return TubeView(
      layers: buildLayerData(colorIds),
      capacity: capacity,
      width: width,
      height: h,
      wave: wave,
      wavePhase: wavePhase,
      glowColor: glowColor,
      glow: glow,
    );
  }
}

double degToRad(double d) => d * math.pi / 180;
