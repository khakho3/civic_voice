import 'package:flutter/material.dart';

import '../theme/app_breakpoints.dart';
import '../theme/app_motion.dart';

/// Every role's bottom bar, left to right. A tab switch reads its direction
/// from here.
const _tabRows = [
  [
    '/citizen/dashboard',
    '/citizen/reports',
    '/citizen/create-report',
    '/citizen/alerts',
    '/citizen/profile',
  ],
  [
    '/municipal/dashboard',
    '/municipal/inbox',
    '/municipal/active-reports',
    '/municipal/resolved-reports',
  ],
  [
    '/ministry/dashboard',
    '/ministry/analytics',
    '/ministry/municipal-performance',
    '/ministry/reports',
  ],
  [
    '/maintenance/dashboard',
    '/maintenance/assigned-tasks',
    '/maintenance/team',
    '/maintenance/profile',
  ],
  [
    '/admin/dashboard',
    '/admin/user-management',
    '/admin/system-activity',
    '/admin/maintenance-teams',
    '/admin/system-settings',
  ],
];

/// 1 when the tab [to] sits to the right of [from], -1 to its left, and 0 when
/// they aren't two tabs of one bar.
@visibleForTesting
int tabDirection(String? from, String? to) {
  for (final row in _tabRows) {
    final start = row.indexOf(from ?? ''), end = row.indexOf(to ?? '');
    if (start >= 0 && end >= 0) return (end - start).sign;
  }
  return 0;
}

/// How far a page moves as it arrives, the same as on web.
const double tabNudge = 14;

/// The shared transition for bottom-nav tab switches: the page fades in with a
/// small nudge from the side of the tab that was tapped, while the bar and its
/// pill stay still (see `StillBottomNav`). Going back plays it in reverse.
/// Matches the phone web app's tab switch.
///
/// Deliberately distinct from [AppMotion.pageTransitionsTheme], which stays
/// for drilling into a page and coming back. Beside the sidebar, which is
/// part of the page, and under reduced motion there is the fade alone.
Route<T> tabRoute<T>(
  BuildContext context,
  WidgetBuilder builder, {
  String? routeName,
}) {
  final reduced = AppMotion.reduceMotion(context);
  final duration = reduced
      ? AppMotionDuration.fast
      : AppMotionDuration.standard;
  // `settingsOf`, not `of`: that would rebuild the page being left as it stops
  // being the current one, and its bar would take the pill back.
  final from = ModalRoute.settingsOf(context)?.name;
  final nudge = reduced || context.isTabletLayout
      ? 0.0
      : tabNudge * tabDirection(from, routeName);
  return PageRouteBuilder<T>(
    settings: RouteSettings(name: routeName),
    transitionDuration: duration,
    reverseTransitionDuration: duration,
    pageBuilder: (context, animation, secondaryAnimation) => builder(context),
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      final arrive = CurvedAnimation(
        parent: animation,
        curve: AppMotionCurve.tab,
        reverseCurve: AppMotionCurve.tab.flipped,
      );
      return FadeTransition(
        opacity: arrive,
        // The nudge uncovers a sliver at the edge. Without this the page
        // being left would show there.
        child: ColoredBox(
          color: Theme.of(context).scaffoldBackgroundColor,
          child: AnimatedBuilder(
            animation: arrive,
            builder: (context, child) => Transform.translate(
              offset: Offset(nudge * (1 - arrive.value), 0),
              child: child,
            ),
            child: child,
          ),
        ),
      );
    },
  );
}
