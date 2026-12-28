import 'package:flutter/material.dart';

import '../theme/fixmate_theme.dart';
import '../theme/fixmate_tokens.dart';
import 'glass_surface.dart';

/// Translucent watery-glass modal bottom sheet container with drag handle and
/// keyboard-safe insets.
class GlassBottomSheet extends StatelessWidget {
  const GlassBottomSheet({
    super.key,
    required this.child,
    this.title,
    this.subtitle,
    this.trailing,
  });

  final Widget child;
  final String? title;
  final String? subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final colors = context.fmColors;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: GlassSurface(
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(FixMateRadius.xxl),
        ),
        blurSigma: 26,
        tintColor: FixMatePalette.surface,
        shadows: FixMateShadows.elevated,
        child: SafeArea(
          top: false,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * 0.88,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(height: FixMateSpacing.sm),
                Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: colors.borderStrong,
                    borderRadius: FixMateRadius.pillAll,
                  ),
                ),
                if (title != null || trailing != null) ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      FixMateSpacing.xl,
                      FixMateSpacing.lg,
                      FixMateSpacing.md,
                      FixMateSpacing.sm,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (title != null)
                                Text(
                                  title!,
                                  style: context.textTheme.titleLarge,
                                ),
                              if (subtitle != null) ...[
                                const SizedBox(height: 2),
                                Text(
                                  subtitle!,
                                  style: context.textTheme.bodySmall,
                                ),
                              ],
                            ],
                          ),
                        ),
                        ?trailing,
                      ],
                    ),
                  ),
                  Divider(color: colors.border.withValues(alpha: 0.7)),
                ],
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(FixMateSpacing.xl),
                    child: child,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Presents a FixMate glass bottom sheet with consistent barrier scrim and
/// smooth interruptible motion.
Future<T?> showFixMateGlassSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  String? title,
  String? subtitle,
  Widget? trailing,
  bool isScrollControlled = true,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: isScrollControlled,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.55),
    builder: (ctx) => GlassBottomSheet(
      title: title,
      subtitle: subtitle,
      trailing: trailing,
      child: builder(ctx),
    ),
  );
}
