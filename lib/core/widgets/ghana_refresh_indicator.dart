import 'dart:math' as math;

import 'package:custom_refresh_indicator/custom_refresh_indicator.dart';
import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// A custom pull-to-refresh indicator that uses the Ghana Black Star during the
/// drag phase, and a sweeping Ghana flag linear progress bar during the load phase.
///
/// The gesture follows Snapchat's pull-to-refresh as its reference:
///
/// * The star and its Ghana-gold disc track the finger frame for frame,
///   through a rubber-band resistance ([GhanaPullPhysics.pullForFinger]), in
///   both directions. Pulling back up shrinks the reveal continuously instead
///   of snapping it away, and the list itself stays put until the pull is
///   fully given back.
/// * Releasing while armed (the disc turns solid gold, completing the flag's
///   star-on-gold center) starts exactly one refresh. Slowly returning below
///   the threshold before release disarms it, and that release cancels
///   without calling [onRefresh].
/// * Reduced motion keeps the finger-tracked reveal (it is the gesture's only
///   feedback) but drops the decorative spin and every settle/cancel/
///   finalize animation.
class GhanaRefreshIndicator extends StatefulWidget {
  final Widget child;
  final Future<void> Function() onRefresh;

  /// How far down the screen's own fixed header/chrome already reserves —
  /// every module scaffold paints its header as a separate, later Stack
  /// child *on top of* the body (so it can float above scrolling content),
  /// which means anything positioned from this widget's own `top: 0` paints
  /// underneath that header, not above it. Pass the same top inset the
  /// screen already uses for its list's own content padding (e.g.
  /// `AdminScaffold.contentPadding(context).top`) so the star/bar appear in
  /// the gap that opens up below the header as the user pulls, instead of
  /// hidden behind it. Defaults to 0 for a screen with no fixed header
  /// above its scrollable content.
  final double topOffset;

  const GhanaRefreshIndicator({
    super.key,
    required this.child,
    required this.onRefresh,
    this.topOffset = 0.0,
  });

  /// Pull distance, in logical pixels, at which a release refreshes.
  static const double indicatorHeight = 80.0;

  @override
  State<GhanaRefreshIndicator> createState() => _GhanaRefreshIndicatorState();
}

class _GhanaRefreshIndicatorState extends State<GhanaRefreshIndicator> {
  static const double _indicatorHeight = GhanaRefreshIndicator.indicatorHeight;

  final IndicatorController _controller = IndicatorController();

  ScrollBehavior? _inheritedBehavior;
  Type? _inheritedPhysicsType;
  late ScrollBehavior _behavior;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final inherited = ScrollConfiguration.of(context);
    final inheritedPhysics = inherited.getScrollPhysics(context);
    // Rebuild the wrapped behavior only when what it wraps changes. A new
    // physics instance per build would make every Scrollable below rebuild
    // its ScrollPosition, which drops an in-flight drag.
    if (!identical(inherited, _inheritedBehavior) ||
        inheritedPhysics.runtimeType != _inheritedPhysicsType) {
      _inheritedBehavior = inherited;
      _inheritedPhysicsType = inheritedPhysics.runtimeType;
      _behavior = inherited.copyWith(
        physics: GhanaPullPhysics(
          controller: _controller,
          offsetToArmed: _indicatorHeight,
          parent: inheritedPhysics,
        ),
      );
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = AppMotion.reduceMotion(context);
    final topOffset = widget.topOffset;

    return CustomRefreshIndicator(
      controller: _controller,
      // The package awaits this outside a try/catch of its own (only a
      // `finally` retracts the indicator regardless of outcome) — a
      // network failure inside a caller's refresh() would otherwise
      // surface as an unhandled async exception. Every caller wants the
      // same thing here (a failed pull-to-refresh should just quietly not
      // update the list, never crash or log a red error), so it's handled
      // once here instead of at every wiring site.
      onRefresh: () async {
        try {
          await widget.onRefresh();
        } catch (_) {}
      },
      offsetToArmed: _indicatorHeight,
      durations: reduceMotion
          ? const RefreshIndicatorDurations(
              cancelDuration: Duration.zero,
              settleDuration: Duration.zero,
              finalizeDuration: Duration.zero,
            )
          // Soft, Snapchat-style: a slower settle into the open panel, then
          // an eased slide back once the refresh is done. No "complete"
          // pause: its timer would outlive a screen that swaps the list for
          // an error state.
          : const RefreshIndicatorDurations(
              cancelDuration: Duration(milliseconds: 350),
              settleDuration: Duration(milliseconds: 250),
              finalizeDuration: Duration(milliseconds: 450),
            ),
      builder:
          (BuildContext context, Widget child, IndicatorController controller) {
            // One dark panel for the whole gesture, Snapchat-style: it opens
            // from the top as far as the finger pulls, stays open while the
            // refresh runs, and slides back up once it's done. The content sits
            // under it the whole time, so nothing snaps.
            final value = controller.value.clamp(0.0, 1.0);
            // The package eases nothing on the way back (a linear 1 -> 0), so
            // the slide home is eased here: quick at first, gentle at the end.
            final open = controller.isFinalizing && !reduceMotion
                ? 1 - Curves.easeOutCubic.transform(1 - value)
                : value;
            final height = _indicatorHeight * open;
            // Spinning starts the moment the finger lets go (settling), so
            // the star keeps turning the same way instead of winding back
            // as the panel settles to its resting height.
            final spinning =
                controller.isSettling ||
                controller.isLoading ||
                controller.isComplete ||
                controller.isFinalizing;
            return Stack(
              children: [
                if (!controller.isIdle)
                  Positioned(
                    top: topOffset,
                    left: 0,
                    right: 0,
                    height: height,
                    child: _PullPanel(
                      progress: open,
                      rawValue: controller.value,
                      armed:
                          controller.isArmed ||
                          controller.isSettling ||
                          spinning,
                      spinning: spinning,
                      reduceMotion: reduceMotion,
                    ),
                  ),
                Transform.translate(
                  key: const ValueKey('ghana-refresh-content'),
                  offset: Offset(0, height),
                  child: _GhanaRefreshScope(
                    controller: controller,
                    child: child,
                  ),
                ),
              ],
            );
          },
      child: ScrollConfiguration(behavior: _behavior, child: widget.child),
    );
  }
}

/// Scroll physics that hand a top-edge pull to [GhanaRefreshIndicator].
///
/// Active only on a vertical scrollable while the indicator is tracking a
/// drag (`dragging` or `armed`); everything else, including flings that hit
/// the top and every horizontal list, goes to [parent] untouched, so native
/// momentum and the platform's edge behavior are preserved.
///
/// While active:
/// * Pulling down past the top keeps the list at its top and reports the
///   whole move as overscroll, so the indicator alone moves the content.
///   (On iOS the list no longer bounces *and* translates at once.)
/// * Finger travel maps to pull distance through a rubber band that starts
///   1:1 and approaches [maxPull], the same curve in both directions, so
///   returning the finger to where it started returns the pull to zero.
/// * Moving back up first gives back the pull; only the remainder scrolls
///   the list. On Clamping physics this replaces the old behavior where any
///   reversal scrolled the list and snapped the indicator away.
/// * A release with pull showing never starts a fling, so the indicator's
///   state at the moment of release alone decides refresh or cancel.
class GhanaPullPhysics extends ScrollPhysics {
  const GhanaPullPhysics({
    required this.controller,
    required this.offsetToArmed,
    super.parent,
  });

  final IndicatorController controller;
  final double offsetToArmed;

  /// The largest pull the rubber band approaches. 1.5× the threshold matches
  /// the package's own value cap, so the indicator value stays proportional
  /// to the pull over its whole range.
  double get maxPull => offsetToArmed * 1.5;

  @override
  GhanaPullPhysics applyTo(ScrollPhysics? ancestor) => GhanaPullPhysics(
    controller: controller,
    offsetToArmed: offsetToArmed,
    parent: buildParent(ancestor),
  );

  /// Pull distance for a given finger travel past the top edge.
  static double pullForFinger(double finger, double maxPull) {
    if (finger <= 0) return 0;
    return maxPull * (1 - math.exp(-finger / maxPull));
  }

  /// Finger travel that produces [pull]; the inverse of [pullForFinger].
  static double fingerForPull(double pull, double maxPull) {
    if (pull <= 0) return 0;
    final fraction = math.min(pull / maxPull, 0.999);
    return -maxPull * math.log(1 - fraction);
  }

  bool _tracking(ScrollMetrics position) =>
      position.axis == Axis.vertical &&
      (controller.isDragging || controller.isArmed);

  double get _pull => math.max(0.0, controller.value) * offsetToArmed;

  @override
  double applyPhysicsToUserOffset(ScrollMetrics position, double offset) {
    if (!_tracking(position) || position.pixels > position.minScrollExtent) {
      return super.applyPhysicsToUserOffset(position, offset);
    }
    final pull = _pull;
    if (offset > 0) {
      final finger = fingerForPull(pull, maxPull) + offset;
      return pullForFinger(finger, maxPull) - pull;
    }
    if (offset < 0 && pull > 0) {
      final finger = fingerForPull(pull, maxPull) + offset;
      // Past the starting point: give back all of the pull and let the rest
      // of the move scroll the list 1:1, as it would have without a pull.
      if (finger <= 0) return finger - pull;
      return pullForFinger(finger, maxPull) - pull;
    }
    return super.applyPhysicsToUserOffset(position, offset);
  }

  @override
  double applyBoundaryConditions(ScrollMetrics position, double value) {
    if (_tracking(position)) {
      final min = position.minScrollExtent;
      if (value < position.pixels && position.pixels <= min) {
        // Pulling past the top: hold the list, report the move as overscroll.
        return value - position.pixels;
      }
      final pull = _pull;
      if (value > position.pixels && position.pixels <= min && pull > 0) {
        // Moving back up with a pull showing: give back the pull first.
        return math.min(value - position.pixels, pull);
      }
    }
    return super.applyBoundaryConditions(position, value);
  }

  @override
  Simulation? createBallisticSimulation(
    ScrollMetrics position,
    double velocity,
  ) {
    if (_tracking(position) &&
        _pull > 0 &&
        position.pixels <= position.minScrollExtent) {
      return null;
    }
    return super.createBallisticSimulation(position, velocity);
  }
}

/// The dark panel the pull reveals above the content, with the flag's Black
/// Star in green turning in it.
///
/// Dark in both themes, like Snapchat's solid pull panel. The star grows in
/// with the pull and turns with the finger; once armed it settles at full
/// size, and while the refresh runs it keeps turning on its own. A thin
/// red-gold-green stripe fades in along the panel's bottom edge once the
/// pull is let go.
class _PullPanel extends StatelessWidget {
  const _PullPanel({
    required this.progress,
    required this.rawValue,
    required this.armed,
    required this.spinning,
    required this.reduceMotion,
  });

  /// Near-black, the same in light and dark.
  static const Color panelColor = Color(0xFF121212);

  /// The star's green: the flag's green lifted so it reads on the dark
  /// panel (the flag's own 0xFF006B3F is too dark there).
  static const Color starGreen = Color(0xFF22A45D);
  static const double starSize = 30;
  static const double _stripe = 3;

  final double progress;
  final double rawValue;
  final bool armed;
  final bool spinning;
  final bool reduceMotion;

  @override
  Widget build(BuildContext context) {
    return ClipRect(
      child: ColoredBox(
        color: panelColor,
        child: Stack(
          children: [
            Center(
              child: OverflowBox(
                maxWidth: starSize,
                maxHeight: starSize,
                child: TweenAnimationBuilder<double>(
                  tween: Tween<double>(end: armed ? 1.0 : 0.0),
                  duration: reduceMotion
                      ? Duration.zero
                      : const Duration(milliseconds: 200),
                  curve: Curves.easeOutBack,
                  builder: (context, armedT, star) => Transform.scale(
                    scale: (0.4 + 0.6 * progress) * (1 + 0.08 * armedT),
                    child: Opacity(
                      opacity: (0.35 + 0.65 * progress).clamp(0.0, 1.0),
                      child: star,
                    ),
                  ),
                  child: _SpinningStar(
                    dragAngle: reduceMotion ? 0 : rawValue * 2 * math.pi,
                    spinning: spinning && !reduceMotion,
                  ),
                ),
              ),
            ),
            // The flag stripe is the after effect: hidden while the finger
            // pulls, it fades in once the pull is let go and stays through
            // the refresh and the slide back.
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: _stripe,
              child: AnimatedOpacity(
                key: const ValueKey('ghana-refresh-stripe'),
                opacity: spinning ? 1 : 0,
                duration: reduceMotion
                    ? Duration.zero
                    : const Duration(milliseconds: 200),
                curve: Curves.easeOut,
                child: const _FlagStripe(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The star turns with the finger while pulling, then keeps turning on its
/// own, from where the finger left it, while the refresh runs.
class _SpinningStar extends StatefulWidget {
  const _SpinningStar({required this.dragAngle, required this.spinning});

  final double dragAngle;
  final bool spinning;

  @override
  State<_SpinningStar> createState() => _SpinningStarState();
}

class _SpinningStarState extends State<_SpinningStar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _spin = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );
  double _base = 0;

  @override
  void initState() {
    super.initState();
    if (widget.spinning) _spin.repeat();
  }

  @override
  void didUpdateWidget(_SpinningStar old) {
    super.didUpdateWidget(old);
    if (widget.spinning && !old.spinning) {
      _base = old.dragAngle;
      _spin.repeat();
    } else if (!widget.spinning && old.spinning) {
      _spin.stop();
    }
  }

  @override
  void dispose() {
    _spin.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _spin,
    builder: (context, star) => Transform.rotate(
      angle: widget.spinning
          ? _base + _spin.value * 2 * math.pi
          : widget.dragAngle,
      child: star,
    ),
    child: const SizedBox.square(
      dimension: _PullPanel.starSize,
      child: CustomPaint(painter: _StarPainter(color: _PullPanel.starGreen)),
    ),
  );
}

/// The flag's three bands, still: the panel's bottom edge while pulling.
class _FlagStripe extends StatelessWidget {
  const _FlagStripe();

  @override
  Widget build(BuildContext context) => const Row(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Expanded(child: ColoredBox(color: AppColors.ghanaRed)),
      Expanded(child: ColoredBox(color: AppColors.ghanaGold)),
      Expanded(child: ColoredBox(color: AppColors.ghanaGreen)),
    ],
  );
}

class _GhanaRefreshScope extends InheritedWidget {
  const _GhanaRefreshScope({required this.controller, required super.child});

  final IndicatorController controller;

  @override
  bool updateShouldNotify(_GhanaRefreshScope oldWidget) =>
      controller != oldWidget.controller;
}

/// Plain page-loading text, with no central star or animated decoration.
/// The Ghana star and flag belong only to top [GhanaRefreshIndicator] feedback.
/// While a pull is active, its top indicator replaces this page message.
class GhanaLoadingIndicator extends StatelessWidget {
  const GhanaLoadingIndicator({super.key, this.label = 'Loading'});
  final String label;
  @override
  Widget build(BuildContext context) {
    final controller = context
        .dependOnInheritedWidgetOfExactType<_GhanaRefreshScope>()
        ?.controller;
    final status = Center(
      child: Semantics(
        liveRegion: true,
        label: label,
        child: ExcludeSemantics(
          child: SizedBox(
            width: 240,
            child: Text(label, textAlign: TextAlign.center),
          ),
        ),
      ),
    );
    if (controller == null) return status;
    return AnimatedBuilder(
      animation: controller,
      child: status,
      builder: (context, child) =>
          controller.isIdle ? child! : const SizedBox.shrink(),
    );
  }
}

/// A plain 5-pointed star (tip up), filled solid: the flag's Black Star,
/// drawn rather than shipped as an image.
class _StarPainter extends CustomPainter {
  const _StarPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final outerRadius = size.shortestSide / 2;
    // ~0.4x outer is a bold, simple point — closer to how a small national
    // Black Star mark actually reads at 36px than a slender golden-ratio
    // star (~0.38x) that thins out to nearly invisible tips at this size.
    final innerRadius = outerRadius * 0.4;
    const points = 5;
    const angleStep = math.pi / points;
    final path = Path();
    for (var i = 0; i < points * 2; i++) {
      final radius = i.isEven ? outerRadius : innerRadius;
      final angle = -math.pi / 2 + i * angleStep;
      final point = Offset(
        center.dx + radius * math.cos(angle),
        center.dy + radius * math.sin(angle),
      );
      if (i == 0) {
        path.moveTo(point.dx, point.dy);
      } else {
        path.lineTo(point.dx, point.dy);
      }
    }
    path.close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _StarPainter oldDelegate) =>
      color != oldDelegate.color;
}
