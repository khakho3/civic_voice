import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../core/theme/app_colors.dart';
import 'app_message.dart';

/// The selected state for every role's bottom bar, WhatsApp-style: a neutral
/// pill behind the selected tab's icon that grows out sideways from the
/// icon's centre when the tab becomes active, while the old tab's pill
/// shrinks back. The icon and label turn gold separately.
///
/// Matches web's bottom nav (same iconBadgeSurface colour, full radius and
/// 240 ms emphasized ease). Each role's screens are separate routes with
/// their own bar, so the grow is timed from one shared clock rather than
/// from each bar's own start: a bar built mid-switch (the new route's, or
/// the one [StillBottomNav] flies during the switch) picks up the grow at
/// the same point, and the switch reads as one bar that never moved. No
/// motion when the platform asks for reduced motion.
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

  /// The selected pill's size, the same as web's (48 + 8 by 32).
  static const double pillWidth = 56;
  static const double pillHeight = 32;

  // The bar's last switch, shared by every bar instance.
  static Object? _current;
  static Object? _previous;
  static Duration? _changedAt;

  /// For tests: forget the last switch.
  @visibleForTesting
  static void reset() {
    _current = null;
    _previous = null;
    _changedAt = null;
  }

  @override
  State<NavPillIcon> createState() => _NavPillIconState();
}

class _NavPillIconState extends State<NavPillIcon>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker((_) {
    if (!mounted) return;
    setState(() {});
    if (_progress() >= 1) _ticker.stop();
  });

  Duration get _now {
    final binding = SchedulerBinding.instance;
    return binding.hasScheduledFrame ||
            binding.schedulerPhase != SchedulerPhase.idle
        ? binding.currentFrameTimeStamp
        : binding.currentSystemFrameTimeStamp;
  }

  double _progress() {
    final at = NavPillIcon._changedAt;
    if (at == null) return 1;
    final elapsed = (_now - at).inMicroseconds;
    return (elapsed / NavPillIcon.duration.inMicroseconds).clamp(0.0, 1.0);
  }

  void _noteSelection() {
    if (!widget.selected || NavPillIcon._current == widget.id) return;
    final first = NavPillIcon._current == null;
    NavPillIcon._previous = NavPillIcon._current;
    NavPillIcon._current = widget.id;
    // The very first bar shows its pill already open.
    NavPillIcon._changedAt = first ? null : _now;
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _noteSelection();
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final t = reduce ? 1.0 : _progress();
    if (t < 1 && !_ticker.isActive) _ticker.start();
    final eased = Curves.easeInOutCubicEmphasized.transform(t);
    final double open;
    if (widget.selected) {
      open = NavPillIcon._current == widget.id ? eased : 1;
    } else {
      open = NavPillIcon._previous == widget.id ? 1 - eased : 0;
    }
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
                opacity: (open * 2).clamp(0.0, 1.0),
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
/// tab is its own route, and the shared tab transition fades and scales the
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
      curve: Curves.easeInOutCubicEmphasized,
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
