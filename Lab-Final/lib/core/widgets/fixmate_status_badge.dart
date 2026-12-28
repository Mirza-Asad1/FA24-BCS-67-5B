import 'package:flutter/material.dart';

import '../theme/fixmate_theme.dart';
import '../theme/fixmate_tokens.dart';

enum FixMateBadgeTone { neutral, emerald, gold, info, warning, error }

/// Truthful semantic badge used for booking lifecycle states, contact
/// verification, portfolio attribution, payment statuses, and account states.
class FixMateStatusBadge extends StatelessWidget {
  const FixMateStatusBadge({
    super.key,
    required this.label,
    required this.tone,
    this.icon,
    this.showDot = false,
    this.compact = false,
  });

  final String label;
  final FixMateBadgeTone tone;
  final IconData? icon;
  final bool showDot;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final colors = context.fmColors;
    final (bg, fg, border) = switch (tone) {
      FixMateBadgeTone.neutral => (
        colors.surfaceSubtle,
        colors.textSecondary,
        colors.border,
      ),
      FixMateBadgeTone.emerald => (
        colors.successSoft,
        colors.success,
        colors.success.withValues(alpha: 0.25),
      ),
      FixMateBadgeTone.gold => (
        colors.accentSoft,
        colors.accentDark,
        colors.accent.withValues(alpha: 0.35),
      ),
      FixMateBadgeTone.info => (
        colors.infoSoft,
        colors.info,
        colors.info.withValues(alpha: 0.25),
      ),
      FixMateBadgeTone.warning => (
        colors.warningSoft,
        colors.warning,
        colors.warning.withValues(alpha: 0.3),
      ),
      FixMateBadgeTone.error => (
        colors.errorSoft,
        colors.error,
        colors.error.withValues(alpha: 0.28),
      ),
    };

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 8 : 10,
        vertical: compact ? 4 : 5,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: FixMateRadius.pillAll,
        border: Border.all(color: border, width: 0.8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showDot) ...[
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(color: fg, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
          ] else if (icon != null) ...[
            Icon(icon, size: compact ? 12 : 13.5, color: fg),
            const SizedBox(width: 5),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.textTheme.labelSmall?.copyWith(
                color: fg,
                fontSize: compact ? 10.5 : 11.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.05,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
