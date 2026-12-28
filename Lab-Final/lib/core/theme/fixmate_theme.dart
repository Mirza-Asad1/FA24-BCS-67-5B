import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'fixmate_tokens.dart';

@immutable
class FixMateColors extends ThemeExtension<FixMateColors> {
  const FixMateColors({
    required this.primary,
    required this.primaryLight,
    required this.primarySoft,
    required this.secondary,
    required this.secondaryDeep,
    required this.secondarySoft,
    required this.accent,
    required this.accentSoft,
    required this.accentDark,
    required this.background,
    required this.surface,
    required this.surfaceSubtle,
    required this.border,
    required this.borderStrong,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.success,
    required this.successSoft,
    required this.warning,
    required this.warningSoft,
    required this.info,
    required this.infoSoft,
    required this.error,
    required this.errorSoft,
    required this.whatsapp,
  });

  static const FixMateColors standard = FixMateColors(
    primary: FixMatePalette.primary,
    primaryLight: FixMatePalette.primaryLight,
    primarySoft: FixMatePalette.primarySoft,
    secondary: FixMatePalette.secondary,
    secondaryDeep: FixMatePalette.secondaryDeep,
    secondarySoft: FixMatePalette.secondarySoft,
    accent: FixMatePalette.accent,
    accentSoft: FixMatePalette.accentSoft,
    accentDark: FixMatePalette.accentDark,
    background: FixMatePalette.background,
    surface: FixMatePalette.surface,
    surfaceSubtle: FixMatePalette.surfaceSubtle,
    border: FixMatePalette.border,
    borderStrong: FixMatePalette.borderStrong,
    textPrimary: FixMatePalette.textPrimary,
    textSecondary: FixMatePalette.textSecondary,
    textMuted: FixMatePalette.textMuted,
    success: FixMatePalette.success,
    successSoft: FixMatePalette.successSoft,
    warning: FixMatePalette.warning,
    warningSoft: FixMatePalette.warningSoft,
    info: FixMatePalette.info,
    infoSoft: FixMatePalette.infoSoft,
    error: FixMatePalette.error,
    errorSoft: FixMatePalette.errorSoft,
    whatsapp: FixMatePalette.whatsapp,
  );

  final Color primary;
  final Color primaryLight;
  final Color primarySoft;
  final Color secondary;
  final Color secondaryDeep;
  final Color secondarySoft;
  final Color accent;
  final Color accentSoft;
  final Color accentDark;
  final Color background;
  final Color surface;
  final Color surfaceSubtle;
  final Color border;
  final Color borderStrong;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color success;
  final Color successSoft;
  final Color warning;
  final Color warningSoft;
  final Color info;
  final Color infoSoft;
  final Color error;
  final Color errorSoft;
  final Color whatsapp;

  @override
  FixMateColors copyWith({
    Color? primary,
    Color? primaryLight,
    Color? primarySoft,
    Color? secondary,
    Color? secondaryDeep,
    Color? secondarySoft,
    Color? accent,
    Color? accentSoft,
    Color? accentDark,
    Color? background,
    Color? surface,
    Color? surfaceSubtle,
    Color? border,
    Color? borderStrong,
    Color? textPrimary,
    Color? textSecondary,
    Color? textMuted,
    Color? success,
    Color? successSoft,
    Color? warning,
    Color? warningSoft,
    Color? info,
    Color? infoSoft,
    Color? error,
    Color? errorSoft,
    Color? whatsapp,
  }) {
    return FixMateColors(
      primary: primary ?? this.primary,
      primaryLight: primaryLight ?? this.primaryLight,
      primarySoft: primarySoft ?? this.primarySoft,
      secondary: secondary ?? this.secondary,
      secondaryDeep: secondaryDeep ?? this.secondaryDeep,
      secondarySoft: secondarySoft ?? this.secondarySoft,
      accent: accent ?? this.accent,
      accentSoft: accentSoft ?? this.accentSoft,
      accentDark: accentDark ?? this.accentDark,
      background: background ?? this.background,
      surface: surface ?? this.surface,
      surfaceSubtle: surfaceSubtle ?? this.surfaceSubtle,
      border: border ?? this.border,
      borderStrong: borderStrong ?? this.borderStrong,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textMuted: textMuted ?? this.textMuted,
      success: success ?? this.success,
      successSoft: successSoft ?? this.successSoft,
      warning: warning ?? this.warning,
      warningSoft: warningSoft ?? this.warningSoft,
      info: info ?? this.info,
      infoSoft: infoSoft ?? this.infoSoft,
      error: error ?? this.error,
      errorSoft: errorSoft ?? this.errorSoft,
      whatsapp: whatsapp ?? this.whatsapp,
    );
  }

  @override
  FixMateColors lerp(covariant FixMateColors? other, double t) {
    if (other == null) return this;
    return FixMateColors(
      primary: Color.lerp(primary, other.primary, t)!,
      primaryLight: Color.lerp(primaryLight, other.primaryLight, t)!,
      primarySoft: Color.lerp(primarySoft, other.primarySoft, t)!,
      secondary: Color.lerp(secondary, other.secondary, t)!,
      secondaryDeep: Color.lerp(secondaryDeep, other.secondaryDeep, t)!,
      secondarySoft: Color.lerp(secondarySoft, other.secondarySoft, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      accentSoft: Color.lerp(accentSoft, other.accentSoft, t)!,
      accentDark: Color.lerp(accentDark, other.accentDark, t)!,
      background: Color.lerp(background, other.background, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceSubtle: Color.lerp(surfaceSubtle, other.surfaceSubtle, t)!,
      border: Color.lerp(border, other.border, t)!,
      borderStrong: Color.lerp(borderStrong, other.borderStrong, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      textMuted: Color.lerp(textMuted, other.textMuted, t)!,
      success: Color.lerp(success, other.success, t)!,
      successSoft: Color.lerp(successSoft, other.successSoft, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      warningSoft: Color.lerp(warningSoft, other.warningSoft, t)!,
      info: Color.lerp(info, other.info, t)!,
      infoSoft: Color.lerp(infoSoft, other.infoSoft, t)!,
      error: Color.lerp(error, other.error, t)!,
      errorSoft: Color.lerp(errorSoft, other.errorSoft, t)!,
      whatsapp: Color.lerp(whatsapp, other.whatsapp, t)!,
    );
  }
}

/// Controls the restrained watery-glass aesthetic inspired by iOS 26.
/// Provides a clean solid/high-contrast fallback for low-power devices and
/// accessibility / reduced-motion modes.
@immutable
class FixMateGlassTokens extends ThemeExtension<FixMateGlassTokens> {
  const FixMateGlassTokens({
    required this.blurSigma,
    required this.lightTintOpacity,
    required this.darkTintOpacity,
    required this.borderOpacity,
    required this.specularOpacity,
    required this.forceSolidFallback,
    required this.reducedMotion,
  });

  static const FixMateGlassTokens standard = FixMateGlassTokens(
    blurSigma: 18,
    lightTintOpacity: 0.62,
    darkTintOpacity: 0.62,
    borderOpacity: 0.18,
    specularOpacity: 0.14,
    forceSolidFallback: false,
    reducedMotion: false,
  );

  static const FixMateGlassTokens accessibleFallback = FixMateGlassTokens(
    blurSigma: 0,
    lightTintOpacity: 0.98,
    darkTintOpacity: 0.98,
    borderOpacity: 0.40,
    specularOpacity: 0.0,
    forceSolidFallback: true,
    reducedMotion: true,
  );

  final double blurSigma;
  final double lightTintOpacity;
  final double darkTintOpacity;
  final double borderOpacity;
  final double specularOpacity;
  final bool forceSolidFallback;
  final bool reducedMotion;

  @override
  FixMateGlassTokens copyWith({
    double? blurSigma,
    double? lightTintOpacity,
    double? darkTintOpacity,
    double? borderOpacity,
    double? specularOpacity,
    bool? forceSolidFallback,
    bool? reducedMotion,
  }) {
    return FixMateGlassTokens(
      blurSigma: blurSigma ?? this.blurSigma,
      lightTintOpacity: lightTintOpacity ?? this.lightTintOpacity,
      darkTintOpacity: darkTintOpacity ?? this.darkTintOpacity,
      borderOpacity: borderOpacity ?? this.borderOpacity,
      specularOpacity: specularOpacity ?? this.specularOpacity,
      forceSolidFallback: forceSolidFallback ?? this.forceSolidFallback,
      reducedMotion: reducedMotion ?? this.reducedMotion,
    );
  }

  @override
  FixMateGlassTokens lerp(covariant FixMateGlassTokens? other, double t) {
    if (other == null) return this;
    return FixMateGlassTokens(
      blurSigma: lerpDouble(blurSigma, other.blurSigma, t)!,
      lightTintOpacity: lerpDouble(lightTintOpacity, other.lightTintOpacity, t)!,
      darkTintOpacity: lerpDouble(darkTintOpacity, other.darkTintOpacity, t)!,
      borderOpacity: lerpDouble(borderOpacity, other.borderOpacity, t)!,
      specularOpacity: lerpDouble(specularOpacity, other.specularOpacity, t)!,
      forceSolidFallback: t < 0.5 ? forceSolidFallback : other.forceSolidFallback,
      reducedMotion: t < 0.5 ? reducedMotion : other.reducedMotion,
    );
  }
}

abstract final class FixMateTheme {
  static ThemeData dark({
    bool useSolidGlassFallback = false,
    bool reducedMotion = false,
    bool useGoogleFonts = true,
  }) {
    const colors = FixMateColors.standard;
    final glass = (useSolidGlassFallback || reducedMotion)
        ? FixMateGlassTokens.accessibleFallback.copyWith(
            forceSolidFallback: useSolidGlassFallback,
            reducedMotion: reducedMotion,
          )
        : FixMateGlassTokens.standard;

    final baseText = _buildTextTheme(useGoogleFonts: useGoogleFonts);

    final colorScheme = const ColorScheme.dark(
      primary: FixMatePalette.primary,
      onPrimary: FixMatePalette.onPrimary,
      primaryContainer: FixMatePalette.primarySoft,
      onPrimaryContainer: FixMatePalette.textPrimary,
      secondary: FixMatePalette.secondary,
      onSecondary: FixMatePalette.onPrimary,
      secondaryContainer: FixMatePalette.accentSoft,
      onSecondaryContainer: FixMatePalette.textPrimary,
      tertiary: FixMatePalette.accent,
      onTertiary: FixMatePalette.secondaryDeep,
      surface: FixMatePalette.surface,
      onSurface: FixMatePalette.textPrimary,
      onSurfaceVariant: FixMatePalette.textSecondary,
      error: FixMatePalette.error,
      onError: FixMatePalette.onPrimary,
      outline: FixMatePalette.border,
      outlineVariant: FixMatePalette.surfaceSubtle,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: colors.background,
      textTheme: baseText,
      extensions: [colors, glass],
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        foregroundColor: colors.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: baseText.titleLarge?.copyWith(
          color: colors.textPrimary,
          fontWeight: FontWeight.w700,
        ),
      ),
      cardTheme: CardThemeData(
        color: colors.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: FixMateRadius.lgAll,
          side: BorderSide(color: colors.border.withValues(alpha: 0.7)),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: colors.border,
        thickness: 1,
        space: 1,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white.withValues(alpha: 0.08),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: FixMateSpacing.lg,
          vertical: 14,
        ),
        hintStyle: baseText.bodyMedium?.copyWith(color: colors.textMuted),
        labelStyle: baseText.bodyMedium?.copyWith(color: colors.textSecondary),
        border: OutlineInputBorder(
          borderRadius: FixMateRadius.mdAll,
          borderSide: BorderSide(color: colors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: FixMateRadius.mdAll,
          borderSide: BorderSide(color: colors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: FixMateRadius.mdAll,
          borderSide: BorderSide(color: colors.primary, width: 1.6),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: FixMateRadius.mdAll,
          borderSide: BorderSide(color: colors.error, width: 1.2),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: FixMateRadius.mdAll,
          borderSide: BorderSide(color: colors.error, width: 1.6),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: colors.surfaceSubtle,
        contentTextStyle: baseText.bodyMedium?.copyWith(color: Colors.white),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: FixMateRadius.mdAll),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: colors.surface,
        shape: RoundedRectangleBorder(borderRadius: FixMateRadius.xlAll),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return colors.primary;
          return Colors.transparent;
        }),
        checkColor: const WidgetStatePropertyAll(FixMatePalette.onPrimary),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return Colors.white;
          return colors.textMuted;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return const Color(0xFF2F9C68);
          }
          return colors.surfaceSubtle;
        }),
      ),
    );
  }

  static TextTheme _buildTextTheme({required bool useGoogleFonts}) {
    const raw = TextTheme(
      displaySmall: TextStyle(
        fontSize: 34,
        height: 1.15,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.6,
        color: FixMatePalette.textPrimary,
      ),
      headlineMedium: TextStyle(
        fontSize: 27,
        height: 1.2,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.4,
        color: FixMatePalette.textPrimary,
      ),
      headlineSmall: TextStyle(
        fontSize: 21,
        height: 1.26,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.25,
        color: FixMatePalette.textPrimary,
      ),
      titleLarge: TextStyle(
        fontSize: 18,
        height: 1.3,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.15,
        color: FixMatePalette.textPrimary,
      ),
      titleMedium: TextStyle(
        fontSize: 15,
        height: 1.35,
        fontWeight: FontWeight.w600,
        color: FixMatePalette.textPrimary,
      ),
      titleSmall: TextStyle(
        fontSize: 13.5,
        height: 1.35,
        fontWeight: FontWeight.w600,
        color: FixMatePalette.textPrimary,
      ),
      bodyLarge: TextStyle(
        fontSize: 15,
        height: 1.48,
        fontWeight: FontWeight.w400,
        color: FixMatePalette.textPrimary,
      ),
      bodyMedium: TextStyle(
        fontSize: 13.5,
        height: 1.45,
        fontWeight: FontWeight.w400,
        color: FixMatePalette.textPrimary,
      ),
      bodySmall: TextStyle(
        fontSize: 12,
        height: 1.4,
        fontWeight: FontWeight.w400,
        color: FixMatePalette.textSecondary,
      ),
      labelLarge: TextStyle(
        fontSize: 14,
        height: 1.2,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.1,
        color: FixMatePalette.textPrimary,
      ),
      labelMedium: TextStyle(
        fontSize: 12,
        height: 1.2,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.1,
        color: FixMatePalette.textSecondary,
      ),
      labelSmall: TextStyle(
        fontSize: 10.5,
        height: 1.2,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.2,
        color: FixMatePalette.textMuted,
      ),
    );

    if (!useGoogleFonts) return raw;
    // Loads a real font file for each weight, not a thickened regular one.
    TextStyle font(TextStyle? style) =>
        GoogleFonts.plusJakartaSans(textStyle: style);
    return TextTheme(
      displaySmall: font(raw.displaySmall),
      headlineMedium: font(raw.headlineMedium),
      headlineSmall: font(raw.headlineSmall),
      titleLarge: font(raw.titleLarge),
      titleMedium: font(raw.titleMedium),
      titleSmall: font(raw.titleSmall),
      bodyLarge: font(raw.bodyLarge),
      bodyMedium: font(raw.bodyMedium),
      bodySmall: font(raw.bodySmall),
      labelLarge: font(raw.labelLarge),
      labelMedium: font(raw.labelMedium),
      labelSmall: font(raw.labelSmall),
    );
  }
}

extension FixMateThemeX on BuildContext {
  FixMateColors get fmColors =>
      Theme.of(this).extension<FixMateColors>() ?? FixMateColors.standard;

  FixMateGlassTokens get fmGlass =>
      Theme.of(this).extension<FixMateGlassTokens>() ??
      FixMateGlassTokens.standard;

  TextTheme get textTheme => Theme.of(this).textTheme;
}
