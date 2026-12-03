import 'package:flutter/material.dart';

class AppColors {
  static const Color bgTop = Color(0xFF12062B);
  static const Color bgMid = Color(0xFF2D0F63);
  static const Color bgBottom = Color(0xFF4C1D95);
  static const Color gold = Color(0xFFFFC857);
  static const Color mint = Color(0xFF2EE6A6);
  static const Color pink = Color(0xFFFF5FA2);
  static const Color sky = Color(0xFF4DA3FF);
  static const Color card = Color(0x33FFFFFF);

  static const LinearGradient background = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [bgTop, bgMid, bgBottom],
  );

  static const List<Color> playGradient = [Color(0xFF2EE6A6), Color(0xFF12B886)];
  static const List<Color> orangeGradient = [Color(0xFFFFA63D), Color(0xFFFF4D6D)];
  static const List<Color> purpleGradient = [Color(0xFF8E5CFF), Color(0xFF5B2EE0)];
  static const List<Color> blueGradient = [Color(0xFF4DA3FF), Color(0xFF2E5BFF)];
  static const List<Color> pinkGradient = [Color(0xFFFF7EB6), Color(0xFFE0359B)];
  static const List<Color> redGradient = [Color(0xFFFF6B6B), Color(0xFFD62C4A)];
  static const List<Color> greyGradient = [Color(0xFF6B6485), Color(0xFF4A4463)];
}

class AppTheme {
  static ThemeData get theme => ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF7C3AED),
          brightness: Brightness.dark,
        ),
        scaffoldBackgroundColor: AppColors.bgTop,
        splashFactory: NoSplash.splashFactory,
        textTheme: const TextTheme(
          bodyMedium: TextStyle(color: Colors.white),
        ),
      );
}
