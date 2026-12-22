import 'package:flutter/material.dart';

import 'app_motion.dart';

/// The one scroll behaviour for the whole app, set on [MaterialApp].
///
/// - iOS and macOS: momentum with the native bounce at the edges.
/// - Android and everything else: momentum that stops at the edge, with the
///   Material 3 stretch as the overscroll cue.
/// - Reduce motion: no bounce and no stretch; lists still glide and stop at
///   the edge (momentum is direct feedback to the finger, not decoration).
class AppScrollBehavior extends MaterialScrollBehavior {
  const AppScrollBehavior();

  static bool _bounces(TargetPlatform platform) =>
      platform == TargetPlatform.iOS || platform == TargetPlatform.macOS;

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) {
    if (!AppMotion.reduceMotion(context) && _bounces(getPlatform(context))) {
      return const BouncingScrollPhysics(
        decelerationRate: ScrollDecelerationRate.normal,
      );
    }
    return const ClampingScrollPhysics();
  }

  @override
  Widget buildOverscrollIndicator(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) {
    if (AppMotion.reduceMotion(context) || _bounces(getPlatform(context))) {
      return child;
    }
    return StretchingOverscrollIndicator(
      axisDirection: details.direction,
      clipBehavior: details.decorationClipBehavior ?? Clip.hardEdge,
      child: child,
    );
  }
}
