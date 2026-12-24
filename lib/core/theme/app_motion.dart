/// Civic Glass Design System — Motion Tokens.
///
/// The Design System Requirements mandate "Reduced Motion" accessibility
/// support (§19.19 Assistive Technologies) but do not yet publish explicit
/// millisecond values — CL-001 lists "Motion Guidelines" under Accessibility
/// Recipes as pending formal definition. Civic Glass is explicitly benchmarked
/// against Material Design (§19.1), so the durations and curves below follow
/// the standard Material 3 motion scale until an approved CL supersedes them.
///
/// Always animate with [AppMotion] tokens — never a raw `Duration` literal —
/// and prefer [AppMotion.duration] over a bare token so reduced-motion users
/// are respected automatically.
library;

import 'package:flutter/material.dart';

import 'flow_transitions.dart';

export 'flow_transitions.dart'
    show FlowPageTransitionsBuilder, FlowTransition, FlowTransitions;

/// Standard animation durations, aligned to the Material 3 motion scale.
abstract final class AppMotionDuration {
  const AppMotionDuration._();

  /// 80ms — a control shrinking under the finger (Figma "Button press
  /// state — spec": press on pointer-down).
  static const Duration pressIn = Duration(milliseconds: 80);

  /// 150ms — a pressed control returning to rest on release.
  static const Duration pressOut = Duration(milliseconds: 150);

  /// 100ms — micro-interactions (ripple, icon toggle).
  static const Duration fast = Duration(milliseconds: 100);

  /// 200ms — default control state changes (button press, chip select).
  static const Duration standard = Duration(milliseconds: 200);

  /// 300ms — small surface transitions (card expand, snackbar in/out).
  static const Duration moderate = Duration(milliseconds: 300);

  /// 400ms — large surface transitions (dialogs, bottom sheets).
  static const Duration emphasized = Duration(milliseconds: 400);

  /// 500ms — full-screen transitions (page routes).
  static const Duration pageTransition = Duration(milliseconds: 500);
}

/// Standard easing curves, aligned to the Material 3 motion scale.
abstract final class AppMotionCurve {
  const AppMotionCurve._();

  static const Curve standard = Curves.easeInOut;
  static const Curve decelerate = Curves.easeOut;
  static const Curve accelerate = Curves.easeIn;
  static const Curve emphasized = Curves.easeInOutCubicEmphasized;

  /// Web's `--ease-emphasized`: moves at once and settles gently. A tab's page
  /// and its pill share it.
  static const Curve tab = Cubic(0.2, 0, 0, 1);
}

/// Motion helpers that honor the platform's "reduce motion" accessibility
/// setting, satisfying the Design System's Reduced Motion requirement
/// (§19.19) at the token level rather than leaving it to each screen.
abstract final class AppMotion {
  const AppMotion._();

  /// Returns [Duration.zero] when the platform requests reduced motion,
  /// otherwise returns [base]. Use for any non-essential animation.
  static Duration duration(BuildContext context, Duration base) {
    return reduceMotion(context) ? Duration.zero : base;
  }

  /// Dialog motion for `showDialog(animationStyle: ...)`. The framework's
  /// dialog route fades for 150ms even when reduced motion is on, so every
  /// dialog passes this: a 200ms fade in, 100ms out (as sheets), and none
  /// under reduced motion.
  static AnimationStyle dialogAnimation(BuildContext context) => AnimationStyle(
    duration: duration(context, AppMotionDuration.standard),
    reverseDuration: duration(context, AppMotionDuration.fast),
  );

  /// Whether the platform asks for reduced motion. Nonessential movement
  /// (entrances, shakes, looping indicators) must stop or hold a static
  /// frame when this is true.
  static bool reduceMotion(BuildContext context) =>
      MediaQuery.maybeDisableAnimationsOf(context) ?? false;

  /// The one route-transition builder every platform target uses, wired
  /// into both [AppLightTheme] and [AppDarkTheme]. It picks the transition by
  /// flow (see [FlowPageTransitionsBuilder]): steps slide, finished tasks
  /// grow in, sign-in and the lock screen crossfade, and drilling into a
  /// detail keeps Fade-Forwards (iOS keeps its native slide and swipe-back).
  static const PageTransitionsTheme pageTransitionsTheme = PageTransitionsTheme(
    builders: {
      TargetPlatform.android: FlowPageTransitionsBuilder(),
      TargetPlatform.iOS: FlowPageTransitionsBuilder(),
      TargetPlatform.macOS: FlowPageTransitionsBuilder(),
      TargetPlatform.windows: FlowPageTransitionsBuilder(),
      TargetPlatform.linux: FlowPageTransitionsBuilder(),
      TargetPlatform.fuchsia: FlowPageTransitionsBuilder(),
    },
  );
}
