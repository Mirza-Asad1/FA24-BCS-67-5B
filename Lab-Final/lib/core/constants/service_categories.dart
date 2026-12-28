import 'package:flutter/material.dart';

/// Initial FixMate launch categories are strictly limited to these four
/// per the Implementation Brief (§1) and Design Lock PDF (§5).
enum ServiceCategoryId {
  electrician,
  plumber,
  acTechnician,
  carpenter,
}

@immutable
class ServiceCategorySpec {
  const ServiceCategorySpec({
    required this.id,
    required this.label,
    required this.shortDescription,
    required this.icon,
    required this.accentBg,
    required this.iconColor,
  });

  final ServiceCategoryId id;
  final String label;
  final String shortDescription;
  final IconData icon;
  final Color accentBg;
  final Color iconColor;
}

abstract final class FixMateCategories {
  static const List<ServiceCategorySpec> initialFour = [
    ServiceCategorySpec(
      id: ServiceCategoryId.electrician,
      label: 'Electrician',
      shortDescription: 'Wiring, breakers, fixtures & fault diagnosis',
      icon: Icons.bolt_rounded,
      accentBg: Color(0x33F4C45C),
      iconColor: Color(0xFFFFDF9C),
    ),
    ServiceCategorySpec(
      id: ServiceCategoryId.plumber,
      label: 'Plumber',
      shortDescription: 'Leaks, pipes, taps, geysers & drains',
      icon: Icons.plumbing_rounded,
      accentBg: Color(0x3355B8C4),
      iconColor: Color(0xFFB0EBF1),
    ),
    ServiceCategorySpec(
      id: ServiceCategoryId.acTechnician,
      label: 'AC Technician',
      shortDescription: 'Cooling service, gas refill, installation & repair',
      icon: Icons.ac_unit_rounded,
      accentBg: Color(0x4D5C9BE0),
      iconColor: Color(0xFFC6E0FF),
    ),
    ServiceCategorySpec(
      id: ServiceCategoryId.carpenter,
      label: 'Carpenter',
      shortDescription: 'Doors, locks, hinges, cabinets & wood repair',
      icon: Icons.handyman_rounded,
      accentBg: Color(0x4DC9704E),
      iconColor: Color(0xFFFFCDB8),
    ),
  ];

  static ServiceCategorySpec byId(ServiceCategoryId id) {
    return initialFour.firstWhere((c) => c.id == id);
  }
}
