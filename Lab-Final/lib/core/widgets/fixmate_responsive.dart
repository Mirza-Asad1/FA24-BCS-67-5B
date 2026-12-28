import 'package:flutter/material.dart';

import '../theme/fixmate_tokens.dart';

/// Constrains mobile and tablet content so cards remain balanced on wider
/// screens while filling compact phone viewports naturally.
class FixMateResponsiveContainer extends StatelessWidget {
  const FixMateResponsiveContainer({
    super.key,
    required this.child,
    this.maxWidth = FixMateBreakpoints.maxMobileContentWidth,
    this.padding = EdgeInsets.zero,
  });

  final Widget child;
  final double maxWidth;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

extension FixMateBreakpointsX on BuildContext {
  bool get isCompactWidth =>
      MediaQuery.sizeOf(this).width < FixMateBreakpoints.compact;

  bool get isTabletWidth {
    final w = MediaQuery.sizeOf(this).width;
    return w >= FixMateBreakpoints.compact && w < FixMateBreakpoints.expanded;
  }

  bool get isDesktopWidth =>
      MediaQuery.sizeOf(this).width >= FixMateBreakpoints.expanded;
}
