import 'package:flutter/material.dart';

/// The liquid palette. Index in this list == colour id stored in tubes.
class LiquidPalette {
  static const List<Color> colors = [
    Color(0xFFF44336), // red
    Color(0xFF2979FF), // blue
    Color(0xFF2ECC71), // green
    Color(0xFFFFD600), // yellow
    Color(0xFF9C27B0), // purple
    Color(0xFFFF9100), // orange
    Color(0xFFFF5FA2), // pink
    Color(0xFF00E5FF), // cyan
    Color(0xFFAEEA00), // lime
    Color(0xFF8D6E63), // brown
  ];

  static const List<String> names = [
    'Red', 'Blue', 'Green', 'Yellow', 'Purple',
    'Orange', 'Pink', 'Cyan', 'Lime', 'Brown',
  ];

  static Color of(int id) => colors[id % colors.length];
}
