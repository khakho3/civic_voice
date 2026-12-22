import 'package:flutter/gestures.dart' show kMaxFlingVelocity;
import 'package:flutter/material.dart';

import 'app_motion.dart';

/// The one scroll behaviour for the whole app, set on [MaterialApp].
///
/// - iOS and macOS: momentum with the native bounce at the edges.
/// - Android and everything else: momentum that stops at the edge, with the
///   Material 3 stretch as the overscroll cue. Repeated flicks build up
///   speed, as in Chrome (see [FlywheelScrollPhysics]).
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
    return AppMotion.reduceMotion(context)
        ? const ClampingScrollPhysics()
        : const FlywheelScrollPhysics();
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

/// Android's own fling, plus the speed a list already had when it is flicked
/// again the same way.
///
/// [ClampingScrollPhysics] forgets that speed, so every flick starts from a
/// standstill and a long list moves in short hops. Chrome on Android adds the
/// two, which is how web scrolls. Pausing the finger, or flicking the other
/// way, still drops the old speed.
class FlywheelScrollPhysics extends ClampingScrollPhysics {
  const FlywheelScrollPhysics({super.parent});

  @override
  FlywheelScrollPhysics applyTo(ScrollPhysics? ancestor) =>
      FlywheelScrollPhysics(parent: buildParent(ancestor));

  @override
  double carriedMomentum(double existingVelocity) =>
      existingVelocity.clamp(-kMaxFlingVelocity, kMaxFlingVelocity);
}
