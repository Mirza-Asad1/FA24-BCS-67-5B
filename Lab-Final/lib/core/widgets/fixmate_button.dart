import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/fixmate_theme.dart';
import '../theme/fixmate_tokens.dart';

enum FixMateButtonVariant {
  primary,
  secondary,
  accent,
  whatsapp,
  destructive,
  ghost,
}

enum FixMateButtonSize { sm, md, lg }

/// Reusable action button enforcing adequate touch targets (>= 48dp on md/lg),
/// clear loading/disabled states, and subtle reduced-motion-safe feedback.
class FixMateButton extends StatelessWidget {
  const FixMateButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.variant = FixMateButtonVariant.primary,
    this.size = FixMateButtonSize.md,
    this.icon,
    this.trailingIcon,
    this.isLoading = false,
    this.expanded = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final FixMateButtonVariant variant;
  final FixMateButtonSize size;
  final IconData? icon;
  final IconData? trailingIcon;
  final bool isLoading;
  final bool expanded;

  @override
  Widget build(BuildContext context) {
    final colors = context.fmColors;
    final enabled = onPressed != null && !isLoading;

    final minHeight = switch (size) {
      FixMateButtonSize.sm => 40.0,
      FixMateButtonSize.md => 48.0,
      FixMateButtonSize.lg => 56.0,
    };

    final horizontalPad = switch (size) {
      FixMateButtonSize.sm => 14.0,
      FixMateButtonSize.md => 20.0,
      FixMateButtonSize.lg => 24.0,
    };

    final (bg, fg, borderSide, shadows) = switch (variant) {
      FixMateButtonVariant.primary => (
        enabled ? colors.primary : colors.primary.withValues(alpha: 0.42),
        FixMatePalette.onPrimary,
        BorderSide.none,
        enabled ? FixMateShadows.primaryButton : const <BoxShadow>[],
      ),
      FixMateButtonVariant.secondary => (
        Colors.white.withValues(alpha: 0.12),
        enabled ? colors.textPrimary : colors.textMuted,
        BorderSide(color: Colors.white.withValues(alpha: 0.22)),
        const <BoxShadow>[],
      ),
      FixMateButtonVariant.accent => (
        enabled ? colors.accent : colors.accent.withValues(alpha: 0.45),
        colors.secondaryDeep,
        BorderSide.none,
        const <BoxShadow>[],
      ),
      FixMateButtonVariant.whatsapp => (
        enabled ? colors.whatsapp : colors.whatsapp.withValues(alpha: 0.45),
        Colors.white,
        BorderSide.none,
        const <BoxShadow>[],
      ),
      FixMateButtonVariant.destructive => (
        enabled ? colors.error : colors.error.withValues(alpha: 0.42),
        FixMatePalette.onPrimary,
        BorderSide.none,
        const <BoxShadow>[],
      ),
      FixMateButtonVariant.ghost => (
        Colors.transparent,
        enabled ? colors.primary : colors.textMuted,
        BorderSide.none,
        const <BoxShadow>[],
      ),
    };

    if (size == FixMateButtonSize.lg &&
        expanded &&
        (variant == FixMateButtonVariant.primary ||
            variant == FixMateButtonVariant.accent)) {
      return _ActionPill(
        label: label,
        icon: icon ?? Icons.arrow_forward_rounded,
        onPressed: enabled ? onPressed : null,
        isLoading: isLoading,
      );
    }

    final content = Row(
      mainAxisSize: expanded ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (isLoading) ...[
          SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(
              strokeWidth: 2.2,
              valueColor: AlwaysStoppedAnimation<Color>(fg),
            ),
          ),
          const SizedBox(width: FixMateSpacing.sm),
        ] else if (icon != null) ...[
          Icon(icon, size: size == FixMateButtonSize.sm ? 16 : 19, color: fg),
          const SizedBox(width: FixMateSpacing.sm),
        ],
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.textTheme.labelLarge?.copyWith(
              color: fg,
              fontSize: size == FixMateButtonSize.sm ? 13 : 14.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        if (!isLoading && trailingIcon != null) ...[
          const SizedBox(width: FixMateSpacing.sm),
          Icon(
            trailingIcon,
            size: size == FixMateButtonSize.sm ? 16 : 19,
            color: fg,
          ),
        ],
      ],
    );

    final button = Container(
      decoration: BoxDecoration(
        color: bg,
        borderRadius: FixMateRadius.pillAll,
        border: borderSide == BorderSide.none
            ? null
            : Border.fromBorderSide(borderSide),
        boxShadow: shadows,
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: enabled ? onPressed : null,
          borderRadius: FixMateRadius.pillAll,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: minHeight,
              minWidth: expanded ? double.infinity : 0,
            ),
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: horizontalPad,
                vertical: size == FixMateButtonSize.sm ? 8 : 12,
              ),
              child: content,
            ),
          ),
        ),
      ),
    );

    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      child: button,
    );
  }
}

/// Wide glass pill whose amber circle must be slid to the right end. A tap only
/// shows the way, so a main action cannot start by accident. Screen readers
/// and keyboards, which cannot slide, still press it normally.
class _ActionPill extends StatefulWidget {
  const _ActionPill({
    required this.label,
    required this.icon,
    required this.onPressed,
    required this.isLoading,
  });

  final String label;
  final IconData icon;
  final VoidCallback? onPressed;
  final bool isLoading;

  @override
  State<_ActionPill> createState() => _ActionPillState();
}

class _ActionPillState extends State<_ActionPill>
    with SingleTickerProviderStateMixin {
  static const _knob = 50.0;
  static const _padding = 5.0;

  /// How far the circle must travel, as a share of the whole way.
  static const _threshold = 0.8;

  /// 0 is the left end, 1 the right end.
  late final AnimationController _position;

  @override
  void initState() {
    super.initState();
    _position = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 260),
    );
  }

  @override
  void dispose() {
    _position.dispose();
    super.dispose();
  }

  void _back() => _position.animateTo(0, curve: Curves.easeOutCubic);

  void _released() {
    final reached = _position.value >= _threshold;
    _back();
    if (!reached) return;
    HapticFeedback.mediumImpact();
    widget.onPressed?.call();
  }

  Future<void> _showTheWay() async {
    await _position.animateTo(0.18, curve: Curves.easeOut);
    if (mounted) _back();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.fmColors;
    final enabled = widget.onPressed != null;
    final solid = context.fmGlass.forceSolidFallback;

    final knob = Container(
      width: _knob,
      height: _knob,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: enabled || widget.isLoading
            ? colors.primary
            : colors.surfaceSubtle,
        boxShadow: enabled ? FixMateShadows.primaryButton : null,
      ),
      child: widget.isLoading
          ? const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2.4,
                color: FixMatePalette.onPrimary,
              ),
            )
          : Icon(
              widget.icon,
              size: 22,
              color: enabled ? FixMatePalette.onPrimary : colors.textMuted,
            ),
    );

    final label = Row(
      children: [
        const SizedBox(width: _knob),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                widget.label,
                maxLines: 1,
                style: context.textTheme.labelLarge?.copyWith(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w600,
                  color: enabled || widget.isLoading
                      ? colors.textPrimary
                      : colors.textMuted,
                ),
              ),
            ),
          ),
        ),
        SizedBox(
          width: 42,
          child: Icon(
            Icons.keyboard_double_arrow_right_rounded,
            size: 20,
            color: colors.textMuted,
          ),
        ),
      ],
    );

    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.label,
      onTap: widget.onPressed,
      excludeSemantics: true,
      child: FocusableActionDetector(
        enabled: enabled,
        mouseCursor: enabled ? SystemMouseCursors.grab : MouseCursor.defer,
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) => widget.onPressed?.call(),
          ),
        },
        child: LayoutBuilder(
          builder: (context, box) {
            final travel = box.maxWidth - _knob - 2 * _padding - 2;
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: enabled ? _showTheWay : null,
              onHorizontalDragUpdate: enabled
                  ? (d) => _position.value += d.delta.dx / travel
                  : null,
              onHorizontalDragEnd: enabled ? (_) => _released() : null,
              onHorizontalDragCancel: enabled ? _back : null,
              child: Container(
                height: _knob + 2 * _padding + 2,
                padding: const EdgeInsets.all(_padding),
                decoration: BoxDecoration(
                  color: solid
                      ? colors.surfaceSubtle
                      : Colors.white.withValues(alpha: enabled ? 0.16 : 0.08),
                  borderRadius: FixMateRadius.pillAll,
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.24),
                  ),
                ),
                child: AnimatedBuilder(
                  animation: _position,
                  builder: (context, _) => Stack(
                    alignment: Alignment.centerLeft,
                    children: [
                      Opacity(
                        opacity: (1 - _position.value * 1.4).clamp(0.0, 1.0),
                        child: label,
                      ),
                      Transform.translate(
                        offset: Offset(_position.value * travel, 0),
                        child: knob,
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
