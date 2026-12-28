import 'package:flutter/material.dart';

import '../theme/fixmate_theme.dart';
import '../theme/fixmate_tokens.dart';
import 'fixmate_button.dart';
import 'fixmate_card.dart';

class FixMateEmptyState extends StatelessWidget {
  const FixMateEmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final colors = context.fmColors;

    return FixMateCard(
      padding: const EdgeInsets.symmetric(
        horizontal: FixMateSpacing.xxl,
        vertical: FixMateSpacing.xxxl,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(
              color: colors.primarySoft,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 28, color: colors.primary),
          ),
          const SizedBox(height: FixMateSpacing.lg),
          Text(
            title,
            textAlign: TextAlign.center,
            style: context.textTheme.titleMedium,
          ),
          const SizedBox(height: FixMateSpacing.xs + 2),
          Text(
            message,
            textAlign: TextAlign.center,
            style: context.textTheme.bodySmall?.copyWith(height: 1.5),
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: FixMateSpacing.lg),
            FixMateButton(
              label: actionLabel!,
              onPressed: onAction,
              size: FixMateButtonSize.sm,
            ),
          ],
        ],
      ),
    );
  }
}

class FixMateErrorState extends StatelessWidget {
  const FixMateErrorState({
    super.key,
    required this.title,
    required this.message,
    this.onRetry,
    this.retryLabel = 'Try Again',
  });

  final String title;
  final String message;
  final VoidCallback? onRetry;
  final String retryLabel;

  @override
  Widget build(BuildContext context) {
    final colors = context.fmColors;

    return FixMateCard(
      borderColor: colors.error.withValues(alpha: 0.35),
      color: colors.errorSoft.withValues(alpha: 0.6),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.error_outline_rounded, size: 34, color: colors.error),
          const SizedBox(height: FixMateSpacing.sm),
          Text(
            title,
            textAlign: TextAlign.center,
            style: context.textTheme.titleMedium?.copyWith(color: colors.error),
          ),
          const SizedBox(height: FixMateSpacing.xs),
          Text(
            message,
            textAlign: TextAlign.center,
            style: context.textTheme.bodySmall,
          ),
          if (onRetry != null) ...[
            const SizedBox(height: FixMateSpacing.md),
            FixMateButton(
              label: retryLabel,
              onPressed: onRetry,
              variant: FixMateButtonVariant.secondary,
              size: FixMateButtonSize.sm,
              icon: Icons.refresh_rounded,
            ),
          ],
        ],
      ),
    );
  }
}

class FixMatePermissionState extends StatelessWidget {
  const FixMatePermissionState({
    super.key,
    required this.icon,
    required this.title,
    required this.reason,
    required this.primaryActionLabel,
    required this.onPrimaryAction,
    this.fallbackActionLabel,
    this.onFallbackAction,
  });

  final IconData icon;
  final String title;
  final String reason;
  final String primaryActionLabel;
  final VoidCallback onPrimaryAction;
  final String? fallbackActionLabel;
  final VoidCallback? onFallbackAction;

  @override
  Widget build(BuildContext context) {
    final colors = context.fmColors;

    return FixMateCard(
      borderColor: colors.accent.withValues(alpha: 0.45),
      color: colors.accentSoft.withValues(alpha: 0.45),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: colors.accentSoft,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 26, color: colors.accentDark),
          ),
          const SizedBox(height: FixMateSpacing.md),
          Text(
            title,
            style: context.textTheme.titleMedium,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: FixMateSpacing.xs),
          Text(
            reason,
            style: context.textTheme.bodySmall?.copyWith(height: 1.48),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: FixMateSpacing.lg),
          Wrap(
            spacing: FixMateSpacing.sm,
            runSpacing: FixMateSpacing.sm,
            alignment: WrapAlignment.center,
            children: [
              FixMateButton(
                label: primaryActionLabel,
                onPressed: onPrimaryAction,
                size: FixMateButtonSize.sm,
              ),
              if (fallbackActionLabel != null && onFallbackAction != null)
                FixMateButton(
                  label: fallbackActionLabel!,
                  onPressed: onFallbackAction,
                  variant: FixMateButtonVariant.secondary,
                  size: FixMateButtonSize.sm,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Subtle pulse skeleton placeholder honoring reduced motion.
class FixMateSkeletonBox extends StatefulWidget {
  const FixMateSkeletonBox({
    super.key,
    required this.height,
    this.width = double.infinity,
    this.borderRadius = const BorderRadius.all(
      Radius.circular(FixMateRadius.sm),
    ),
  });

  final double height;
  final double width;
  final BorderRadius borderRadius;

  @override
  State<FixMateSkeletonBox> createState() => _FixMateSkeletonBoxState();
}

class _FixMateSkeletonBoxState extends State<FixMateSkeletonBox>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final disable =
        context.fmGlass.reducedMotion ||
        MediaQuery.disableAnimationsOf(context);
    if (disable) {
      _controller.stop();
      _controller.value = 0.5;
    } else if (!_controller.isAnimating) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final base = context.fmColors.surfaceSubtle;
    final highlight = context.fmColors.border;

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        return Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            borderRadius: widget.borderRadius,
            color: Color.lerp(base, highlight, _controller.value),
          ),
        );
      },
    );
  }
}

/// Clear non-alarmist notice banner used for urgent non-emergency disclaimer,
/// provider-submitted portfolio labels, unconfigured gateway notices, and
/// isolated demo-data markers.
enum FixMateBannerTone { info, warning, emerald, error }

class FixMateDisclaimerBanner extends StatelessWidget {
  const FixMateDisclaimerBanner({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.tone = FixMateBannerTone.warning,
  });

  final IconData icon;
  final String title;
  final String message;
  final FixMateBannerTone tone;

  @override
  Widget build(BuildContext context) {
    final colors = context.fmColors;
    final (bg, fg, border) = switch (tone) {
      FixMateBannerTone.info => (
        colors.infoSoft,
        colors.info,
        colors.info.withValues(alpha: 0.25),
      ),
      FixMateBannerTone.warning => (
        colors.warningSoft,
        colors.warning,
        colors.warning.withValues(alpha: 0.3),
      ),
      FixMateBannerTone.emerald => (
        colors.primarySoft,
        colors.primary,
        colors.primary.withValues(alpha: 0.25),
      ),
      FixMateBannerTone.error => (
        colors.errorSoft,
        colors.error,
        colors.error.withValues(alpha: 0.3),
      ),
    };

    return Container(
      padding: const EdgeInsets.all(FixMateSpacing.md),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: FixMateRadius.mdAll,
        border: Border.all(color: border, width: 0.9),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: fg),
          const SizedBox(width: FixMateSpacing.sm + 2),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: context.textTheme.labelMedium?.copyWith(
                    color: fg,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  message,
                  style: context.textTheme.bodySmall?.copyWith(
                    color: colors.textPrimary.withValues(alpha: 0.86),
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
