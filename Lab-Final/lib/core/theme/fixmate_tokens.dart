import 'package:flutter/material.dart';

/// FixMate visual design tokens: dark green glass, approved by the owner on
/// 2026-12-26 (replaces the light Design Lock palette). `primary` is the amber
/// action colour, so text on top of it must use [onPrimary]. `secondary` is the
/// colour of strong headings.
abstract final class FixMatePalette {
  // Core locked palette tokens
  static const Color primary = Color(0xFFF4C45C);
  static const Color secondary = Color(0xFFFFFFFF);
  static const Color accent = Color(0xFFF4C45C);
  static const Color background = Color(0xFF131B19);
  static const Color surface = Color(0xFF223029);
  static const Color textPrimary = Color(0xFFFFFFFF);
  static const Color textMuted = Color(0xFFA9B5B0);
  static const Color error = Color(0xFFFF9384);

  /// Text and icons on amber or other light action colours.
  static const Color onPrimary = Color(0xFF1B1608);

  // Tonal companions
  static const Color primaryLight = Color(0xFFFFD983);
  static const Color primarySoft = Color(0xFF453E26);
  static const Color secondaryDeep = Color(0xFF1B1608);
  static const Color secondarySoft = Color(0xFF2E3C37);
  static const Color accentSoft = Color(0xFF453A20);
  static const Color accentDark = Color(0xFFFFD98A);
  static const Color surfaceSubtle = Color(0xFF2E3B37);
  static const Color border = Color(0xFF4A5854);
  static const Color borderStrong = Color(0xFF73827D);
  static const Color textSecondary = Color(0xFFD0D8D5);

  // Semantic status tokens
  static const Color success = Color(0xFF9BEBC0);
  static const Color successSoft = Color(0xFF164A34);
  static const Color warning = Color(0xFFFFCB95);
  static const Color warningSoft = Color(0xFF513521);
  static const Color info = Color(0xFFB4D8F8);
  static const Color infoSoft = Color(0xFF1E405E);
  static const Color errorSoft = Color(0xFF552A22);
  static const Color whatsapp = Color(0xFF1F9D55);

  /// Avatar fallback, so white initials stay readable.
  static const Color avatarStart = Color(0xFF3B7D62);
  static const Color avatarEnd = Color(0xFF1C4A3A);

  // Soft glows painted behind the glass
  static const Color glowGreen = Color(0xF2236844);
  static const Color glowBlue = Color(0xD918487A);
  static const Color glowIndigo = Color(0xCC42387A);
  static const Color glowOlive = Color(0xB362632E);

  // Hero / dark gradients
  static const LinearGradient heroGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color(0xFF276A49),
      Color(0xFF225244),
      Color(0xFF1C3F39),
    ],
  );

  /// Blue to indigo tint for the AI Smart Service Finder.
  static const LinearGradient aiGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF214F7D), Color(0xFF3D3A78)],
  );

  /// Warm olive tint for a job that is in progress.
  static const LinearGradient activeJobGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF515632), Color(0xFF3B4830)],
  );
}

abstract final class FixMateSpacing {
  static const double xxs = 2;
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
  static const double xxl = 24;
  static const double xxxl = 32;
  static const double section = 40;

  static const EdgeInsets screenPadding = EdgeInsets.symmetric(horizontal: lg);
  static const EdgeInsets cardPadding = EdgeInsets.all(lg);
  static const EdgeInsets cardPaddingCompact = EdgeInsets.all(md);
}

abstract final class FixMateRadius {
  static const double xs = 8;
  static const double sm = 14;
  static const double md = 18;
  static const double lg = 26;
  static const double xl = 30;
  static const double xxl = 34;
  static const double pill = 999;

  static BorderRadius get smAll => BorderRadius.circular(sm);
  static BorderRadius get mdAll => BorderRadius.circular(md);
  static BorderRadius get lgAll => BorderRadius.circular(lg);
  static BorderRadius get xlAll => BorderRadius.circular(xl);
  static BorderRadius get pillAll => BorderRadius.circular(pill);
}

abstract final class FixMateShadows {
  static const List<BoxShadow> softCard = [
    BoxShadow(
      color: Color(0x33000000),
      blurRadius: 24,
      offset: Offset(0, 10),
    ),
  ];

  static const List<BoxShadow> elevated = [
    BoxShadow(
      color: Color(0x47000000),
      blurRadius: 34,
      offset: Offset(0, 14),
    ),
  ];

  static const List<BoxShadow> floatingNav = [
    BoxShadow(
      color: Color(0x73000000),
      blurRadius: 36,
      offset: Offset(0, 14),
    ),
  ];

  static const List<BoxShadow> primaryButton = [
    BoxShadow(
      color: Color(0x38F4C45C),
      blurRadius: 14,
      offset: Offset(0, 6),
    ),
  ];
}

abstract final class FixMateMotion {
  static const Duration fast = Duration(milliseconds: 140);
  static const Duration normal = Duration(milliseconds: 220);
  static const Duration medium = Duration(milliseconds: 300);
  static const Duration sheet = Duration(milliseconds: 280);

  static const Curve standardCurve = Curves.easeOutCubic;
  static const Curve emphasisCurve = Curves.easeInOutCubic;

  /// Returns zero duration when the platform or user prefers reduced motion.
  static Duration resolve(
    BuildContext context,
    Duration desired, {
    bool forceReduced = false,
  }) {
    if (forceReduced || MediaQuery.disableAnimationsOf(context)) {
      return Duration.zero;
    }
    return desired;
  }
}

abstract final class FixMateBreakpoints {
  static const double compact = 600;
  static const double medium = 900;
  static const double expanded = 1200;
  static const double maxMobileContentWidth = 540;
  static const double maxTabletContentWidth = 960;
  static const double maxAdminContentWidth = 1440;
}
