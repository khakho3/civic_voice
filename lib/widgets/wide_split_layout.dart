import 'package:flutter/material.dart';

import '../core/theme/app_spacing.dart';

/// Puts a record and the controls that act on it side by side once there is
/// room, and stacks them otherwise.
///
/// Admin Report Routing and Alert Review use it so the admin can read the
/// report or alert while choosing what to do with it. Matches web, where the
/// same screens split 3:2 from 1024px. Below [breakpoint] (measured on the
/// space this widget gets, not the screen) everything stacks in order:
/// [primary], then [secondary], then [primaryAfter], which keeps the phone
/// order (for example alert, follow-up editor, then history). When wide,
/// [primaryAfter] joins [primary] in the left column. [spacing] separates
/// those groups.
class WideSplitLayout extends StatelessWidget {
  const WideSplitLayout({
    super.key,
    required this.primary,
    required this.secondary,
    this.primaryAfter = const [],
    this.spacing = 0,
    this.breakpoint = 880,
    this.gap = AppSpacing.xl,
    this.even = false,
  });

  final List<Widget> primary;
  final List<Widget> secondary;
  final List<Widget> primaryAfter;
  final double spacing;
  final double breakpoint;
  final double gap;

  /// Splits 1:1 instead of 3:2, for a narrower pane beside a list.
  final bool even;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      if (constraints.maxWidth < breakpoint) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ...primary,
            if (spacing > 0) SizedBox(height: spacing),
            ...secondary,
            if (primaryAfter.isNotEmpty) ...[
              if (spacing > 0) SizedBox(height: spacing),
              ...primaryAfter,
            ],
          ],
        );
      }
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: even ? 1 : 3,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ...primary,
                if (primaryAfter.isNotEmpty) ...[
                  if (spacing > 0) SizedBox(height: spacing),
                  ...primaryAfter,
                ],
              ],
            ),
          ),
          SizedBox(width: gap),
          Expanded(
            flex: even ? 1 : 2,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: secondary,
            ),
          ),
        ],
      );
    },
  );
}
