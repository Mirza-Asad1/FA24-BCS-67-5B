import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

@immutable
class AccessibilityVisualPrefs {
  const AccessibilityVisualPrefs({
    this.reducedMotion = false,
    this.solidGlassFallback = false,
  });

  final bool reducedMotion;
  final bool solidGlassFallback;

  AccessibilityVisualPrefs copyWith({
    bool? reducedMotion,
    bool? solidGlassFallback,
  }) {
    return AccessibilityVisualPrefs(
      reducedMotion: reducedMotion ?? this.reducedMotion,
      solidGlassFallback: solidGlassFallback ?? this.solidGlassFallback,
    );
  }
}

class AccessibilityVisualPrefsNotifier
    extends Notifier<AccessibilityVisualPrefs> {
  @override
  AccessibilityVisualPrefs build() => const AccessibilityVisualPrefs();

  void setReducedMotion(bool value) {
    state = state.copyWith(reducedMotion: value);
  }

  void setSolidGlassFallback(bool value) {
    state = state.copyWith(solidGlassFallback: value);
  }

  void toggleGlassPerformanceMode() {
    final next = !state.solidGlassFallback;
    state = state.copyWith(solidGlassFallback: next, reducedMotion: next);
  }
}

final accessibilityVisualPrefsProvider = NotifierProvider<
    AccessibilityVisualPrefsNotifier, AccessibilityVisualPrefs>(
  AccessibilityVisualPrefsNotifier.new,
);
