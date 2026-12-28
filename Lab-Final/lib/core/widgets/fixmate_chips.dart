import 'package:flutter/material.dart';

import '../theme/fixmate_theme.dart';
import '../theme/fixmate_tokens.dart';

/// Filter chip with subtle scale/opacity feedback for discovery screens.
class FixMateFilterChip extends StatelessWidget {
  const FixMateFilterChip({
    super.key,
    required this.label,
    required this.onTap,
    this.selected = false,
    this.icon,
    this.showDropdownChevron = false,
  });

  final String label;
  final VoidCallback onTap;
  final bool selected;
  final IconData? icon;
  final bool showDropdownChevron;

  @override
  Widget build(BuildContext context) {
    final colors = context.fmColors;
    final duration = FixMateMotion.resolve(
      context,
      FixMateMotion.fast,
      forceReduced: context.fmGlass.reducedMotion,
    );

    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: AnimatedScale(
        scale: selected ? 1.02 : 1.0,
        duration: duration,
        curve: FixMateMotion.standardCurve,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: FixMateRadius.pillAll,
            child: AnimatedContainer(
              duration: duration,
              curve: FixMateMotion.standardCurve,
              constraints: const BoxConstraints(minHeight: 42),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: selected
                    ? colors.primary
                    : Colors.white.withValues(alpha: 0.10),
                borderRadius: FixMateRadius.pillAll,
                border: Border.all(
                  color: selected
                      ? colors.primary
                      : Colors.white.withValues(alpha: 0.2),
                  width: 1.0,
                ),
                boxShadow: selected ? FixMateShadows.primaryButton : null,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icon != null) ...[
                    Icon(
                      icon,
                      size: 16,
                      color: selected
                          ? FixMatePalette.onPrimary
                          : colors.primary,
                    ),
                    const SizedBox(width: 6),
                  ],
                  Text(
                    label,
                    style: context.textTheme.labelMedium?.copyWith(
                      color: selected
                          ? FixMatePalette.onPrimary
                          : colors.textPrimary,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                    ),
                  ),
                  if (showDropdownChevron) ...[
                    const SizedBox(width: 4),
                    Icon(
                      Icons.keyboard_arrow_down_rounded,
                      size: 17,
                      color: selected
                          ? FixMatePalette.onPrimary
                          : colors.textMuted,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
