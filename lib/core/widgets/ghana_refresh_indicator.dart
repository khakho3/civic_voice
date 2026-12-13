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
          : const RefreshIndicatorDurations(),
      builder: (BuildContext context, Widget child, IndicatorController controller) {
        // Star owns every state before a refresh is actually running (drag,
        // released-but-not-armed retract, armed, settle-into-armed); bar owns
        // everything from the moment loading actually starts through its
        // post-load hold and retract. Together they cover every non-idle
        // IndicatorState with no state left uncovered by either — that gap
        // (a blank frame between the two) was the bug being fixed here.
        final showStar =
            controller.isDragging ||
            controller.isCanceling ||
            controller.isArmed ||
            controller.isSettling;
        final showBar =
            controller.isLoading ||
            controller.isComplete ||
            controller.isFinalizing;

        // controller.value runs 0..1.5 (IndicatorController.maxValue), not
        // 0..1 — the extra range is overscroll past "armed". Clamping keeps
        // layout extent (box height, content push-down) from overshooting
        // indicatorHeight during an aggressive pull.
        final pullFraction = controller.value.clamp(0.0, 1.0);

        return Stack(
          children: [
            // Phase A: The Mascot (Black Star) that pulls down.
            if (showStar)
              Positioned(
                top: topOffset,
                left: 0,
                right: 0,
                height: _indicatorHeight * pullFraction,
                child: Center(
                  child: OverflowBox(
                    minWidth: 0,
                    minHeight: 0,
                    maxWidth: _PullStar.extent,
                    maxHeight: _PullStar.extent,
                    child: _PullStar(
                      progress: pullFraction,
                      rawValue: controller.value,
                      armed: controller.isArmed || controller.isSettling,
                      reduceMotion: reduceMotion,
                    ),
                  ),
                ),
              ),

            // Phase B: The main content — pushed down with the pull while
            // dragging/settling, then eased back up to 0 exactly once when
            // loading starts, so it hugs the top divider while the bar runs.
            _RefreshContent(
              // Preserve the snap animation when the star/bar siblings change.
              key: const ValueKey('ghana-refresh-content'),
              controller: controller,
              indicatorHeight: _indicatorHeight,
              showBar: showBar,
              reduceMotion: reduceMotion,
              child: _GhanaRefreshScope(controller: controller, child: child),
            ),

            // Phase C: The linear progress indicator — shown through loading,
            // its post-load hold, and its retract, matching showBar above.
            if (showBar)
              Positioned(
                top: topOffset,
                left: 0,
                right: 0,
                child: const _GhanaLinearProgress(),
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

/// The Black Star on a Ghana-gold disc that grows with the pull.
///
/// Below the threshold the disc is a faint gold wash; once armed it turns
/// solid gold with a black star, the flag's own center. The armed change is
/// an implicit tween, so disarming mid-change reverses from wherever it is.
class _PullStar extends StatelessWidget {
  const _PullStar({
    required this.progress,
    required this.rawValue,
    required this.armed,
    required this.reduceMotion,
  });

  static const double extent = 44;
  static const double _starSize = 26;

  final double progress;
  final double rawValue;
  final bool armed;
  final bool reduceMotion;

  @override
  Widget build(BuildContext context) {
    // Plain black reads as a void on a dark background — Ghana Gold keeps
    // the star clearly a star before the disc fills in dark mode. Once the
    // disc is solid gold, black is the flag's star in both themes.
    final restingStar = Theme.of(context).brightness == Brightness.dark
        ? AppColors.ghanaGold
        : Colors.black;
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(end: armed ? 1.0 : 0.0),
      duration: reduceMotion
          ? Duration.zero
          : AppMotionDuration.fast + const Duration(milliseconds: 40),
      curve: AppMotionCurve.decelerate,
      builder: (context, armedT, _) {
        final disc = Color.lerp(
          AppColors.ghanaGold.withValues(alpha: 0.28 * progress),
          AppColors.ghanaGold,
          armedT,
        )!;
        final star = Color.lerp(restingStar, Colors.black, armedT)!;
        return Transform.scale(
          scale: progress,
          child: SizedBox.square(
            dimension: extent,
            child: DecoratedBox(
              decoration: BoxDecoration(color: disc, shape: BoxShape.circle),
              child: Center(
                child: Transform.rotate(
                  // Raw (unclamped) value on purpose: overpulling past
                  // armed keeps turning it as tactile feedback. Decorative,
                  // so reduced motion holds it upright.
                  angle: reduceMotion ? 0 : rawValue * 2 * math.pi,
                  // A hand-drawn 5-pointed star, not Icons.star — the
                  // Material glyph is rounded/generic and doesn't read as the
                  // flag's Black Star specifically.
                  child: SizedBox.square(
                    dimension: _starSize,
                    child: CustomPaint(painter: _StarPainter(color: star)),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Positions [child] under the pull indicator.
///
/// During drag/cancel/armed/settling it tracks `controller.value` directly,
/// frame-for-frame (the pull itself is already rubber-banded by
/// [GhanaPullPhysics]) — no animation of its own, since the package already
/// drives that value with a real, eased [AnimationController] during
/// settling/canceling/finalizing, and 1:1 with the finger during a raw drag.
/// Re-animating an already-animating value on top (the previous
/// `TweenAnimationBuilder` with a `end` that changed every frame) was what
/// made the content visibly lag behind the finger throughout the whole drag.
///
/// The one moment that genuinely needs an animation this widget owns itself
/// is the instant loading starts: `controller.value` stays pinned at its
/// armed rest value for the entire loading/complete/finalizing stretch, but
/// content should snap up to 0 right when the bar takes over. That's a real
/// one-shot transition, triggered exactly once on the `showBar` flip.
class _RefreshContent extends StatefulWidget {
  const _RefreshContent({
    super.key,
    required this.controller,
    required this.indicatorHeight,
    required this.showBar,
    required this.reduceMotion,
    required this.child,
  });

  final IndicatorController controller;
  final double indicatorHeight;
  final bool showBar;
  final bool reduceMotion;
  final Widget child;

  @override
  State<_RefreshContent> createState() => _RefreshContentState();
}

class _RefreshContentState extends State<_RefreshContent>
    with SingleTickerProviderStateMixin {
  static const _snapDuration = Duration(milliseconds: 250);

  late final AnimationController _snap = AnimationController(
    vsync: this,
    duration: widget.reduceMotion ? Duration.zero : _snapDuration,
  );

  @override
  void didUpdateWidget(covariant _RefreshContent oldWidget) {
    super.didUpdateWidget(oldWidget);
    _snap.duration = widget.reduceMotion ? Duration.zero : _snapDuration;
    if (widget.showBar && !oldWidget.showBar) {
      _snap.forward(from: 0.0);
    } else if (!widget.showBar && oldWidget.showBar) {
      _snap.value = 0.0;
    }
  }

  @override
  void dispose() {
    _snap.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pullFraction = widget.controller.value.clamp(0.0, 1.0);
    return AnimatedBuilder(
      animation: _snap,
      builder: (context, child) {
        final settled = widget.showBar
            ? Curves.easeOut.transform(_snap.value)
            : 0.0;
        final offset = widget.indicatorHeight * pullFraction * (1.0 - settled);
        return Transform.translate(offset: Offset(0.0, offset), child: child);
      },
      child: widget.child,
    );
  }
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

class _GhanaLinearProgress extends StatefulWidget {
  const _GhanaLinearProgress();

  @override
  State<_GhanaLinearProgress> createState() => _GhanaLinearProgressState();
}

class _GhanaLinearProgressState extends State<_GhanaLinearProgress>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 1),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (AppMotion.reduceMotion(context)) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  // Hard-edged blocks, not a 5-stop blended gradient — smoothly blending
  // red into gold into green produced a lot of muddy in-between color that
  // read as a generic rainbow smear rather than the flag's three distinct
  // bands. Duplicating each color at both ends of its third of the tile
  // gives a sharp cut instead of a blend at 1/3 and 2/3; TileMode.repeated
  // then marches that same three-block tile across continuously.
  static const _colors = [
    AppColors.ghanaRed,
    AppColors.ghanaRed,
    AppColors.ghanaGold,
    AppColors.ghanaGold,
    AppColors.ghanaGreen,
    AppColors.ghanaGreen,
  ];
  static const _stops = [0.0, 1 / 3, 1 / 3, 2 / 3, 2 / 3, 1.0];

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return ClipRect(
          child: Container(
            height: 4,
            width: double.infinity,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment(-2.0 + (_controller.value * 2), 0.0),
                end: Alignment(-1.0 + (_controller.value * 2), 0.0),
                colors: _colors,
                stops: _stops,
                tileMode: TileMode.repeated,
              ),
            ),
          ),
        );
      },
    );
  }
}

/// A plain 5-pointed star (tip up), filled solid — CustomPainter instead
/// of an image asset, so this costs nothing in app size and scales/rotates
/// cleanly at any size instead of shipping a raster. Black in light mode
/// (the flag's actual Black Star); Ghana Gold in dark mode, where black
/// would all but vanish against the background.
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
