import 'dart:math' as math;
import 'package:flutter/material.dart';

/// Responsive tube layout: balanced rows, spacing and sizes for any screen.
class StageLayout {
  StageLayout({
    required this.tubeW,
    required this.tubeH,
    required this.rects,
    required this.lift,
  });

  final double tubeW;
  final double tubeH;
  final List<Rect> rects;
  final double lift;

  static double heightFactor(int capacity) => 0.7 * capacity + 0.35;

  static StageLayout compute(Size avail, int n, int capacity) {
    final rows = n <= 6 ? 1 : (n <= 12 ? 2 : 3);
    final perRow = (n / rows).ceil();
    const hPad = 14.0;
    const gapRatio = 0.55;

    double w = (avail.width - hPad * 2) / (perRow + (perRow - 1) * gapRatio);
    w = math.min(w, 62.0);
    final hf = heightFactor(capacity);
    double h = w * hf;

    // Room above the first row for the lifted / tilted pouring tube.
    double topPadFor(double ww, double hh) =>
        math.max(hh * 0.26, hh * 0.10 + ww * 1.2);
    double need(double ww, double hh) =>
        topPadFor(ww, hh) + rows * hh + (rows - 1) * hh * 0.24 + hh * 0.08;

    final needed = need(w, h);
    if (needed > avail.height) {
      final k = avail.height / needed;
      w *= k;
      h *= k;
    }

    final gap = w * gapRatio;
    final rowGap = h * 0.24;
    final topPad = topPadFor(w, h);
    final blockH = rows * h + (rows - 1) * rowGap;
    final extra = math.max(0.0, avail.height - need(w, h));
    double y = topPad + extra * 0.5;

    final rects = <Rect>[];
    int placed = 0;
    for (int r = 0; r < rows; r++) {
      final count = math.min(perRow, n - placed);
      final rowW = count * w + (count - 1) * gap;
      double x = (avail.width - rowW) / 2;
      for (int i = 0; i < count; i++) {
        rects.add(Rect.fromLTWH(x, y, w, h));
        x += w + gap;
      }
      placed += count;
      y += h + rowGap;
    }
    assert(blockH >= 0);
    return StageLayout(tubeW: w, tubeH: h, rects: rects, lift: h * 0.2);
  }
}
