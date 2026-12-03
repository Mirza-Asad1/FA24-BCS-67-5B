import 'package:flutter/material.dart';
import '../core/app_theme.dart';

/// Static row of up to [total] stars (used in level select / achievements).
class StarRow extends StatelessWidget {
  const StarRow({super.key, required this.stars, this.size = 14, this.total = 3});
  final int stars;
  final double size;
  final int total;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(total, (i) {
        final on = i < stars;
        return Icon(
          on ? Icons.star_rounded : Icons.star_outline_rounded,
          size: size,
          color: on ? AppColors.gold : Colors.white38,
        );
      }),
    );
  }
}
