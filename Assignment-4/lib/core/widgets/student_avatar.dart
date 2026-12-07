import 'package:flutter/material.dart';

import '../../models/student.dart';

class StudentAvatar extends StatelessWidget {
  const StudentAvatar({
    required this.student,
    required this.radius,
    this.heroTag,
    super.key,
  });

  final Student student;
  final double radius;
  final Object? heroTag;

  @override
  Widget build(BuildContext context) {
    final colors = _avatarColors(student.name);
    final avatar = Container(
      width: radius * 2,
      height: radius * 2,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: colors,
        ),
      ),
      child: student.photoBytes == null
          ? Text(
              _initials(student.name),
              style: TextStyle(
                color: Colors.white,
                fontSize: radius * .62,
                fontWeight: FontWeight.w700,
              ),
            )
          : ClipOval(
              child: Image.memory(
                student.photoBytes!,
                width: radius * 2,
                height: radius * 2,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Text(
                  _initials(student.name),
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: radius * .62,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
    );
    if (heroTag == null) return avatar;
    return Hero(tag: heroTag!, child: avatar);
  }

  List<Color> _avatarColors(String name) {
    const palette = [
      [Color(0xFF4F46E5), Color(0xFF06B6D4)],
      [Color(0xFF7C3AED), Color(0xFFEC4899)],
      [Color(0xFF0F766E), Color(0xFF14B8A6)],
      [Color(0xFF2563EB), Color(0xFF60A5FA)],
      [Color(0xFFD97706), Color(0xFFF59E0B)],
    ];
    return palette[name.hashCode.abs() % palette.length];
  }

  String _initials(String name) {
    final parts =
        name.trim().split(RegExp(r'\s+')).where((part) => part.isNotEmpty);
    if (parts.isEmpty) return '?';
    return parts.take(2).map((part) => part[0].toUpperCase()).join();
  }
}
