import 'package:flutter/material.dart';

import '../theme/fixmate_theme.dart';
import '../theme/fixmate_tokens.dart';
import 'ambient_backdrop.dart';

/// Top bar tailored to the FixMate visual system with the ambient
/// background and circular action icons (e.g. Notifications bell with dot).
class FixMateAppBar extends StatelessWidget implements PreferredSizeWidget {
  const FixMateAppBar({
    super.key,
    required this.title,
    this.subtitle,
    this.leading,
    this.actions,
    this.glass = false,
    this.centerTitle = false,
  });

  final Widget title;
  final Widget? subtitle;
  final Widget? leading;
  final List<Widget>? actions;
  final bool glass;
  final bool centerTitle;

  @override
  Size get preferredSize => const Size.fromHeight(64);

  @override
  Widget build(BuildContext context) {
    final row = SafeArea(
      bottom: false,
      child: SizedBox(
        height: 64,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: FixMateSpacing.sm),
          child: Row(
            children: [
              if (leading != null)
                leading!
              else if (Navigator.of(context).canPop())
                FixMateCircleIconButton(
                  icon: Icons.arrow_back_ios_new_rounded,
                  tooltip: 'Back',
                  onPressed: () => Navigator.of(context).maybePop(),
                )
              else
                const SizedBox(width: FixMateSpacing.sm),
              const SizedBox(width: FixMateSpacing.xs),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: centerTitle
                      ? CrossAxisAlignment.center
                      : CrossAxisAlignment.start,
                  children: [
                    DefaultTextStyle.merge(
                      style: context.textTheme.titleLarge!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      child: title,
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 1),
                      DefaultTextStyle.merge(
                        style: context.textTheme.bodySmall!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        child: subtitle!,
                      ),
                    ],
                  ],
                ),
              ),
              ...?actions,
              const SizedBox(width: FixMateSpacing.xs),
            ],
          ),
        ),
      ),
    );

    if (!glass) return row;

    // Same background as the body below, so the bar has no visible edge.
    return Stack(
      children: [
        const Positioned.fill(child: FixMateBackdropPaint()),
        row,
      ],
    );
  }
}

/// Circular elevated icon button (44–48dp target) used for notifications,
/// favorites, back arrow, and share actions.
class FixMateCircleIconButton extends StatelessWidget {
  const FixMateCircleIconButton({
    super.key,
    required this.icon,
    required this.onPressed,
    required this.tooltip,
    this.badgeCount = 0,
    this.iconColor,
    this.backgroundColor,
    this.size = 44,
  });

  final IconData icon;
  final VoidCallback? onPressed;
  final String tooltip;
  final int badgeCount;
  final Color? iconColor;
  final Color? backgroundColor;
  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = context.fmColors;

    return Semantics(
      button: true,
      label: badgeCount > 0 ? '$tooltip ($badgeCount unread)' : tooltip,
      child: Tooltip(
        message: tooltip,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                color: backgroundColor ?? Colors.white.withValues(alpha: 0.12),
                shape: BoxShape.circle,
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.22),
                  width: 1,
                ),
              ),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: onPressed,
                  customBorder: const CircleBorder(),
                  child: Icon(
                    icon,
                    size: 20,
                    color: iconColor ?? colors.textPrimary,
                  ),
                ),
              ),
            ),
            if (badgeCount > 0)
              Positioned(
                right: 0,
                top: 0,
                child: Container(
                  width: 17,
                  height: 17,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: colors.error,
                    shape: BoxShape.circle,
                    border: Border.all(color: colors.background, width: 1.5),
                  ),
                  child: Text(
                    badgeCount > 9 ? '9+' : '$badgeCount',
                    style: const TextStyle(
                      color: FixMatePalette.onPrimary,
                      fontSize: 9,
                      fontWeight: FontWeight.w700,
                      height: 1,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
