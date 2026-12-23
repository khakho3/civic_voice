import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';

/// A number that changes on its own: what to listen to, and how to read it.
class LiveCount {
  const LiveCount(this.changes, this.read);

  final Listenable changes;
  final int Function() read;
}

/// The red number used on wide screens for unread notifications and open
/// alerts (Figma 4:136 and 15:24). Phones keep the plain dot.
class CountBadge extends StatelessWidget {
  const CountBadge({super.key, required this.count});

  final int count;

  /// [child] with the number on its top right corner, or alone at zero.
  static Widget on({required int count, required Widget child}) => count <= 0
      ? child
      : Stack(
          clipBehavior: Clip.none,
          children: [
            child,
            Positioned(
              top: -AppSpacing.sm,
              left: AppSpacing.md - AppSpacing.xs,
              child: CountBadge(count: count),
            ),
          ],
        );

  @override
  Widget build(BuildContext context) {
    final semantic = AppSemanticColors.of(context);
    return Container(
      constraints: const BoxConstraints(minWidth: 20, minHeight: 18),
      padding: const EdgeInsets.symmetric(horizontal: 5),
      decoration: ShapeDecoration(
        color: semantic.error,
        shape: const StadiumBorder(),
      ),
      child: Center(
        widthFactor: 1,
        heightFactor: 1,
        child: Text(
          count > 99 ? '99+' : '$count',
          textScaler: TextScaler.noScaling,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
            color: semantic.onError,
            fontWeight: AppFontWeight.bold,
            letterSpacing: 0,
            height: 1.2,
          ),
        ),
      ),
    );
  }
}
