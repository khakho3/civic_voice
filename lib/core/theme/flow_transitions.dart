import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'app_motion.dart';

/// How a screen arrives, by the kind of flow it belongs to (Dec 22, BACKLOG
/// "Flutter transitions per flow"). Picked from the route's name, so every
/// `MaterialPageRoute` and named route gets it with no per-screen code:
///
/// - **step**: the next step of a task (report form, photos, review, sign-up,
///   password, assign, verify, update progress, create user/team). Slides in
///   a short way from the side with a fade, like turning a page.
/// - **success**: a finished task (report submitted, task completed). Fades
///   in and grows slightly, a small moment of arrival.
/// - **calm**: the lock screen, welcome and sign-in. A plain crossfade.
/// - everything else (opening a report, a user, notifications): the drill-in
///   default. iOS keeps its native slide with swipe-back; Android and the
///   rest keep Fade-Forwards.
///
/// Reduced motion is honored by the framework (it skips route animations).
enum FlowTransition { step, success, calm, drillIn }

abstract final class FlowTransitions {
  const FlowTransitions._();

  static const Set<String> stepRoutes = {
    '/citizen/create-report',
    '/citizen/location-picker',
    '/citizen/photo-upload',
    '/citizen/review-report',
    '/registration',
    '/forgot-password',
    '/force-password-reset',
    '/change-password',
    '/municipal/assign-team',
    '/municipal/verification',
    '/maintenance/update-progress',
    '/admin/create-user',
    '/admin/maintenance-team-form',
  };

  static const Set<String> successRoutes = {
    '/citizen/report-submitted',
    '/maintenance/task-completed',
  };

  static const Set<String> calmRoutes = {
    '/biometric-lock',
    '/welcome',
    '/login',
  };

  static FlowTransition of(String? name) {
    if (name == null) return FlowTransition.drillIn;
    // Some routes carry their target in the query (?task=, ?report=).
    final path = Uri.tryParse(name)?.path ?? name;
    if (stepRoutes.contains(path)) return FlowTransition.step;
    if (successRoutes.contains(path)) return FlowTransition.success;
    if (calmRoutes.contains(path)) return FlowTransition.calm;
    return FlowTransition.drillIn;
  }
}

/// The one [PageTransitionsBuilder] the theme uses on every platform.
class FlowPageTransitionsBuilder extends PageTransitionsBuilder {
  const FlowPageTransitionsBuilder();

  static const _fadeForwards = FadeForwardsPageTransitionsBuilder();
  static const _cupertino = CupertinoPageTransitionsBuilder();

  @override
  Duration get transitionDuration => const Duration(milliseconds: 450);

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    // From #51: no slide or scale on any flow under reduced motion.
    if (AppMotion.reduceMotion(context)) {
      return FadeTransition(opacity: animation, child: child);
    }
    switch (FlowTransitions.of(route.settings.name)) {
      case FlowTransition.step:
        return _StepTransition(
          animation: animation,
          secondaryAnimation: secondaryAnimation,
          child: child,
        );
      case FlowTransition.success:
        return FadeTransition(
          opacity: CurvedAnimation(
            parent: animation,
            curve: AppMotionCurve.decelerate,
          ),
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.92, end: 1).animate(
              CurvedAnimation(
                parent: animation,
                curve: AppMotionCurve.emphasized,
              ),
            ),
            child: child,
          ),
        );
      case FlowTransition.calm:
        return FadeTransition(
          opacity: CurvedAnimation(parent: animation, curve: Curves.easeOut),
          child: child,
        );
      case FlowTransition.drillIn:
        final platform = Theme.of(context).platform;
        final builder =
            platform == TargetPlatform.iOS || platform == TargetPlatform.macOS
            ? _cupertino
            : _fadeForwards;
        return builder.buildTransitions(
          route,
          context,
          animation,
          secondaryAnimation,
          child,
        );
    }
  }
}

/// Shared-axis style step: the new step comes in from the trailing side a
/// short distance with a fade; the step it covers drifts the other way.
class _StepTransition extends StatelessWidget {
  const _StepTransition({
    required this.animation,
    required this.secondaryAnimation,
    required this.child,
  });

  final Animation<double> animation, secondaryAnimation;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final sign = rtl ? -1.0 : 1.0;
    final incoming = CurvedAnimation(
      parent: animation,
      curve: AppMotionCurve.emphasized,
      reverseCurve: AppMotionCurve.emphasized.flipped,
    );
    final outgoing = CurvedAnimation(
      parent: secondaryAnimation,
      curve: AppMotionCurve.emphasized,
    );
    return SlideTransition(
      position: Tween<Offset>(
        begin: Offset(0.12 * sign, 0),
        end: Offset.zero,
      ).animate(incoming),
      child: FadeTransition(
        opacity: CurvedAnimation(
          parent: animation,
          curve: const Interval(0, 0.6, curve: Curves.easeOut),
        ),
        child: SlideTransition(
          position: Tween<Offset>(
            begin: Offset.zero,
            end: Offset(-0.06 * sign, 0),
          ).animate(outgoing),
          child: child,
        ),
      ),
    );
  }
}
