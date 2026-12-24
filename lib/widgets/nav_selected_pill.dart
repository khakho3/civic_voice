import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/app_motion.dart';
import 'app_message.dart';

/// Web's `--ease-emphasized`, `cubic-bezier(0.2, 0, 0, 1)`: moves at once and
/// settles gently. Not Flutter's `easeInOutCubicEmphasized`, which waits and
/// then covers nearly half the distance in one 60 Hz frame.
const Curve navCurve = AppMotionCurve.tab;

/// The selected state for every role's bottom bar, WhatsApp-style: a neutral
/// pill behind the selected tab's icon that grows out sideways from the
/// icon's centre when the tab becomes active, while the old tab's pill
/// shrinks back. The icon and label turn gold separately.
///
/// Matches web's bottom nav: same iconBadgeSurface colour, full radius, a
/// 240 ms grow on [navCurve] and a 120 ms fade. Each role's screens are
/// separate routes with their own bar, so the grow runs on one shared clock
/// rather than from each bar's own start: a bar built mid-switch (the new
/// route's, or the one [StillBottomNav] flies during the switch) picks up the
/// grow at the same point, and the switch reads as one bar that never moved.
///
/// The clock counts frames shown, not wall time. Building the next screen can
/// hold a frame for longer than the whole grow, and a wall clock would then
/// draw the pill already open. So the grow starts on the first frame after
/// the switch, and one slow frame moves it on by [maxStep] at most. No motion
/// when the platform asks for reduced motion.
class NavPillIcon extends StatefulWidget {
  const NavPillIcon({
    super.key,
    required this.id,
    required this.selected,
    required this.child,
  });

  /// Which tab this is (its enum value or label); stable across routes.
  final Object id;
  final bool selected;
  final Widget child;

  static const duration = Duration(milliseconds: 240);
  static const fadeDuration = Duration(milliseconds: 120);

  /// The most one frame can move the grow on.
  static const maxStep = Duration(milliseconds: 32);

  /// The selected pill's size, the same as web's (48 + 8 by 32).
  static const double pillWidth = 56;
  static const double pillHeight = 32;

  // The bar's last switch, shared by every bar instance.
  static Object? _current;
  static Object? _previous;
  static Duration _elapsed = duration;
  static Duration? _lastFrame;

  /// For tests: forget the last switch.
  @visibleForTesting
  static void reset() {
    _current = null;
    _previous = null;
    _elapsed = duration;
    _lastFrame = null;
  }

  static void _select(Object id) {
    if (_current == id) return;
    _previous = _current;
    _current = id;
    // The very first bar shows its pill already open.
    _elapsed = _previous == null ? duration : Duration.zero;
    _lastFrame = null;
  }

  /// Moves the clock on to [frame]. Every bar on screen calls this with the
  /// same frame time, so only the first call in a frame counts.
  static void _advanceTo(Duration frame) {
    final last = _lastFrame;
    _lastFrame = frame;
    if (last == null || frame <= last) return;
    final step = frame - last;
    _elapsed += step < maxStep ? step : maxStep;
  }

  @override
  State<NavPillIcon> createState() => _NavPillIconState();
}

class _NavPillIconState extends State<NavPillIcon>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker((_) {
    NavPillIcon._advanceTo(SchedulerBinding.instance.currentFrameTimeStamp);
    setState(() {});
    if (NavPillIcon._elapsed >= NavPillIcon.duration) _ticker.stop();
  });

  static double _progress(Duration of) =>
      (NavPillIcon._elapsed.inMicroseconds / of.inMicroseconds).clamp(0.0, 1.0);

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // A page being left can build once more on its way out. Its bar must not
    // take the pill back: that showed for a frame as a pill on the wrong tab.
    final here = ModalRoute.isCurrentOf(context) ?? true;
    if (widget.selected && here) NavPillIcon._select(widget.id);
    final selected =
        widget.selected && (here || NavPillIcon._current == widget.id);
    final reduce = AppMotion.reduceMotion(context);
    if (reduce) NavPillIcon._elapsed = NavPillIcon.duration;
    final growing = NavPillIcon._elapsed < NavPillIcon.duration;
    if (growing && !_ticker.isActive) _ticker.start();
    final grow = growing
        ? navCurve.transform(_progress(NavPillIcon.duration))
        : 1.0;
    final fade = growing
        ? AppMotionCurve.standard.transform(_progress(NavPillIcon.fadeDuration))
        : 1.0;
    final leaving = !selected && NavPillIcon._previous == widget.id;
    final double open = selected ? grow : (leaving ? 1 - grow : 0);
    final double opacity = selected ? fade : (leaving ? 1 - fade : 0);
    final surface = AppSemanticColors.of(context).iconBadgeSurface;
    return Stack(
      alignment: Alignment.center,
      clipBehavior: Clip.none,
      children: [
        // Same pill as web's bottom nav: 56 x 32, centred on the icon.
        Positioned.fill(
          child: Center(
            child: OverflowBox(
              minWidth: NavPillIcon.pillWidth,
              maxWidth: NavPillIcon.pillWidth,
              minHeight: NavPillIcon.pillHeight,
              maxHeight: NavPillIcon.pillHeight,
              child: Opacity(
                opacity: opacity,
                child: Transform(
                  alignment: Alignment.center,
                  transform: Matrix4.diagonal3Values(0.3 + 0.7 * open, 1, 1),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: surface,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        widget.child,
      ],
    );
  }
}

/// Wraps a role's bottom bar so it stays still when switching tabs: every
/// tab is its own route, and the shared tab transition fades and nudges the
/// whole page in. The bar flies over that transition as a hero with the same
/// position and size, so it never fades or moves; only the pill changes.
class StillBottomNav extends StatelessWidget {
  const StillBottomNav({super.key, required this.child});

  static const heroTag = 'civic-voice-bottom-nav';

  final Widget child;

  @override
  Widget build(BuildContext context) =>
      // Outside the Hero, which swaps its child out while the nav flies.
      AppMessageClearance.bottomNav(
        child: Hero(
          tag: heroTag,
          transitionOnUserGestures: true,
          child: Material(type: MaterialType.transparency, child: child),
        ),
      );
}

/// The one selected state for the tablet sidebar: a neutral pill behind
/// the selected tab (its icon and label turn gold separately).
///
/// Matches web's nav indicator (FranzAfun/civic-voice-web#20): the same
/// iconBadgeSurface colour, full radius and 240 ms emphasized ease. Web slides
/// one pill between tabs; here each tab fades its own pill, which reads the
/// same at this size and needs no measuring. No motion when the platform asks
/// for reduced motion.
class NavSelectedPill extends StatelessWidget {
  const NavSelectedPill({
    super.key,
    required this.selected,
    required this.child,
  });

  final bool selected;
  final Widget child;

  static const duration = Duration(milliseconds: 240);

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return AnimatedContainer(
      duration: reduce ? Duration.zero : duration,
      curve: navCurve,
      decoration: BoxDecoration(
        color: selected
            ? AppSemanticColors.of(context).iconBadgeSurface
            : AppSemanticColors.of(
                context,
              ).iconBadgeSurface.withValues(alpha: 0),
        borderRadius: BorderRadius.circular(999),
      ),
      child: child,
    );
  }
}
