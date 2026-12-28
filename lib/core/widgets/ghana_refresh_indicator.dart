import 'dart:async';
import 'dart:math' as math;

import 'package:custom_refresh_indicator/custom_refresh_indicator.dart';
import 'package:flutter/material.dart';

import '../../services/app_haptics.dart';
import '../../widgets/service_problem_view.dart';
import '../theme/app_theme.dart';

/// A custom pull-to-refresh indicator that uses the Ghana Black Star during the
/// drag phase, and a sweeping Ghana flag linear progress bar during the load phase.
///
/// The gesture follows Snapchat's pull-to-refresh as its reference:
///
/// * The star and its Ghana-gold disc track the finger frame for frame,
///   through a rubber-band resistance ([GhanaPullPhysics.pullForFinger]), in
///   both directions, also past the threshold. Pulling back up shrinks the
///   reveal continuously instead of snapping it away, and the list itself
///   stays put until the pull is fully given back.
/// * Letting go below the threshold settles the panel softly. It can be
///   caught again on the way, from the height it has reached, and nothing
///   keeps a new pull waiting after a cancel or a finished refresh.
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

class _GhanaRefreshIndicatorState extends State<GhanaRefreshIndicator>
    with SingleTickerProviderStateMixin {
  static const double _indicatorHeight = GhanaRefreshIndicator.indicatorHeight;

  final IndicatorController _controller = IndicatorController();
  final _indicator = GlobalKey<CustomRefreshIndicatorState>();
  RefreshMessage? _message;

  /// The pull still showing after a release that didn't refresh, as the
  /// controller counts it (1 is the threshold). The package is told to cancel
  /// at once, so that it takes the next pull straight away, and the panel
  /// settles here instead.
  late final AnimationController _rest = AnimationController(
    vsync: this,
    upperBound: 1.5,
  );

  final _gate = GhanaPullGate();

  /// Whether the last scroll notification came from a finger.
  bool _fingerDown = false;

  /// A finger gave its whole pull back and is still down, so pulling down
  /// again in the same hold opens the panel again. The package starts a pull
  /// only at the beginning of a drag, so [_onScroll] tells it of a new one.
  bool _pullsAgain = false;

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
          rest: _rest,
          stopsAtTop: () => _pullsAgain || _gate.folded > 0,
          parent: inheritedPhysics,
        ),
      );
    }
  }

  void _onStateChanged(IndicatorStateChange change) {
    switch (change.newState) {
      // Far enough: letting go now refreshes. Not for a refresh started by a
      // button, which was felt already.
      case IndicatorState.armed:
        if (_fingerDown) AppHaptics.activate();
      // Caught on the way back: the panel holds where it is.
      case IndicatorState.dragging:
        _pullsAgain = false;
        _rest.stop();
      case IndicatorState.canceling:
        _pullsAgain = _fingerDown;
        final from = math.max(_controller.value.clamp(0.0, 1.5), _rest.value);
        _rest.value = from;
        if (AppMotion.reduceMotion(context)) {
          _rest.value = 0;
        } else {
          unawaited(
            _rest.animateTo(
              0,
              duration: Duration(milliseconds: 260 + (160 * from).round()),
              curve: Curves.easeOutCubic,
            ),
          );
        }
      case IndicatorState.settling || IndicatorState.loading:
        _rest.value = 0;
      case _:
        break;
    }
  }

  /// Runs before the package sees the notification.
  bool _onScroll(BuildContext context, ScrollNotification notification) {
    if (notification.depth != 0) return false;
    _fingerDown = switch (notification) {
      ScrollStartNotification(:final dragDetails) => dragDetails != null,
      ScrollUpdateNotification(:final dragDetails) => dragDetails != null,
      OverscrollNotification(:final dragDetails) => dragDetails != null,
      ScrollEndNotification() => false,
      _ => _fingerDown,
    };
    if (!_fingerDown) _pullsAgain = false;
    // A search that is nearly open again only holds the pull up for as long as
    // it takes to open.
    if (notification is ScrollStartNotification &&
        _fingerDown &&
        _gate.folded > 0 &&
        _gate.folded < 0.5) {
      _pullsAgain = true;
    }
    if (_pullsAgain &&
        _gate.folded == 0 &&
        _controller.isIdle &&
        notification is OverscrollNotification &&
        notification.overscroll < 0) {
      ScrollStartNotification(
        metrics: notification.metrics,
        context: notification.context,
        dragDetails: DragStartDetails(),
      ).dispatch(context);
    }
    return false;
  }

  /// A folded search opens before a pull can start.
  bool _handles(ScrollNotification notification) =>
      CustomRefreshIndicator.defaultScrollNotificationPredicate(notification) &&
      (notification is! ScrollStartNotification || _gate.folded == 0);

  /// Never throws: the package would pass a failure on as an unhandled
  /// error. A failed refresh is told in the message bar instead, once here
  /// for every screen, unless the screen says it itself.
  Future<void> _refresh() async {
    _closeMessage();
    final message = await refreshOrSay(
      context,
      widget.onRefresh,
      retry: _refreshAgain,
    );
    _message = message;
    if (!mounted) _closeMessage();
  }

  void _refreshAgain() {
    // Its button took the bar away already.
    _message = null;
    final indicator = _indicator.currentState;
    if (!mounted || indicator == null || !_controller.state.isIdle) return;
    unawaited(
      indicator.refresh(
        draggingDuration: AppMotion.duration(
          context,
          AppMotionDuration.standard,
        ),
      ),
    );
  }

  /// The message is about this page only, so it goes when the page does.
  void _closeMessage() {
    _message?.close();
    _message = null;
  }

  @override
  void dispose() {
    if (_message != null) scheduleMicrotask(_closeMessage);
    _controller.dispose();
    _rest.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = AppMotion.reduceMotion(context);
    final topOffset = widget.topOffset;

    return CustomRefreshIndicator(
      key: _indicator,
      controller: _controller,
      onRefresh: _refresh,
      offsetToArmed: _indicatorHeight,
      onStateChanged: _onStateChanged,
      notificationPredicate: _handles,
      // Cancelling and finishing take no time here: the package ignores a new
      // pull until both are over. [_PullStage] and [_rest] animate them
      // instead. No "complete" pause either: its timer would outlive a screen
      // that swaps the list for an error state.
      durations: RefreshIndicatorDurations(
        cancelDuration: Duration.zero,
        settleDuration: reduceMotion
            ? Duration.zero
            : const Duration(milliseconds: 200),
        finalizeDuration: Duration.zero,
      ),
      builder:
          (BuildContext context, Widget child, IndicatorController controller) {
            return _PullStage(
              controller: controller,
              rest: _rest,
              topOffset: topOffset,
              reduceMotion: reduceMotion,
              child: _GhanaRefreshScope(
                controller: controller,
                gate: _gate,
                child: child,
              ),
            );
          },
      child: Builder(
        builder: (context) => NotificationListener<ScrollNotification>(
          onNotification: (notification) => _onScroll(context, notification),
          child: ScrollConfiguration(behavior: _behavior, child: widget.child),
        ),
      ),
    );
  }
}

/// How a search header above the list holds pull to refresh back: scrolling up
/// at the top opens the search first, and only a pull with the search fully
/// open refreshes.
class GhanaPullGate {
  /// How far the header is folded: 0 is fully open, 1 is the compact rail.
  double folded = 0;

  /// The gate of the pull to refresh around [context], if there is one.
  static GhanaPullGate? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_GhanaRefreshScope>()?.gate;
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
/// * A pull that catches the panel while it settles starts from the height it
///   had reached ([rest]).
/// * While [stopsAtTop], the list never passes its top, bounce or not: the rest
///   of the move is reported as overscroll, which opens a folded search or
///   starts the pull again in the same hold.
class GhanaPullPhysics extends ScrollPhysics {
  const GhanaPullPhysics({
    required this.controller,
    required this.offsetToArmed,
    this.rest,
    this.stopsAtTop,
    super.parent,
  });

  final IndicatorController controller;
  final double offsetToArmed;

  /// The pull still showing after a cancel, in thresholds.
  final AnimationController? rest;

  /// Whether a move past the top is for something other than the list.
  final bool Function()? stopsAtTop;

  /// The largest pull the rubber band approaches. 1.5× the threshold matches
  /// the package's own value cap, so the indicator value stays proportional
  /// to the pull over its whole range.
  double get maxPull => offsetToArmed * 1.5;

  @override
  GhanaPullPhysics applyTo(ScrollPhysics? ancestor) => GhanaPullPhysics(
    controller: controller,
    offsetToArmed: offsetToArmed,
    rest: rest,
    stopsAtTop: stopsAtTop,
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
    // What the list has been told so far, and what is on screen. They differ
    // only on the first move of a pull that caught the panel settling.
    final told = _pull;
    final pull = math.max(told, (rest?.value ?? 0) * offsetToArmed);
    if (offset != 0 && (rest?.value ?? 0) > 0) rest!.value = 0;
    if (offset > 0) {
      final finger = fingerForPull(pull, maxPull) + offset;
      return pullForFinger(finger, maxPull) - told;
    }
    if (offset < 0 && pull > 0) {
      final finger = fingerForPull(pull, maxPull) + offset;
      // Past the starting point: give back all of the pull and let the rest
      // of the move scroll the list 1:1, as it would have without a pull.
      if (finger <= 0) return finger - told;
      return pullForFinger(finger, maxPull) - told;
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
    final top = position.minScrollExtent;
    if (position.axis == Axis.vertical &&
        value < top &&
        value < position.pixels &&
        (stopsAtTop?.call() ?? false)) {
      return value - math.min(position.pixels, top);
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

/// Lays out one pull, Snapchat-style.
///
/// While the finger pulls, a dark panel opens between the top bar and the
/// content, with the green star turning in it. On release the star keeps
/// spinning and, once the refresh starts, the content eases back up to the
/// top bar over [_returnDuration], closing the panel over the star. As it
/// returns, the flag bar grows in, pinned under the top bar (it never moves
/// with the content), and runs until the refresh is done, then shrinks away.
class _PullStage extends StatefulWidget {
  const _PullStage({
    required this.controller,
    required this.rest,
    required this.topOffset,
    required this.reduceMotion,
    required this.child,
  });

  final IndicatorController controller;
  final Animation<double> rest;
  final double topOffset;
  final bool reduceMotion;
  final Widget child;

  @override
  State<_PullStage> createState() => _PullStageState();
}

class _PullStageState extends State<_PullStage> with TickerProviderStateMixin {
  static const _returnDuration = Duration(milliseconds: 350);
  static const _leaveDuration = Duration(milliseconds: 250);
  static const double _height = GhanaRefreshIndicator.indicatorHeight;

  late final AnimationController _back = AnimationController(
    vsync: this,
    duration: widget.reduceMotion ? Duration.zero : _returnDuration,
  );

  /// The flag bar shrinking away once a refresh is done.
  late final AnimationController _leave = AnimationController(
    vsync: this,
    duration: widget.reduceMotion ? Duration.zero : _leaveDuration,
  );
  bool _loading = false;

  bool get _running {
    final c = widget.controller;
    return c.isLoading || c.isComplete || c.isFinalizing;
  }

  @override
  void didUpdateWidget(_PullStage old) {
    super.didUpdateWidget(old);
    _back.duration = widget.reduceMotion ? Duration.zero : _returnDuration;
    _leave.duration = widget.reduceMotion ? Duration.zero : _leaveDuration;
    final running = _running;
    if (running && !_loading) {
      _leave.value = 0;
      _back.forward(from: 0);
    } else if (!running && _loading) {
      _back.value = 0;
      _leave.reverse(from: 1);
    }
    _loading = running;
  }

  @override
  void dispose() {
    _back.dispose();
    _leave.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final released = c.isSettling || _running;
    return AnimatedBuilder(
      animation: Listenable.merge([_back, _leave, widget.rest]),
      child: widget.child,
      builder: (context, content) {
        final back = _running
            ? Curves.easeOutCubic.transform(_back.value)
            : 0.0;
        // Past the threshold the panel keeps stretching with the finger, so
        // that it never stands still under one that is moving.
        final pull = math.max(c.value, widget.rest.value);
        final open = _running ? 1.0 - back : pull.clamp(0.0, 1.5);
        final height = _height * open;
        // The bar grows in as the content returns, then shrinks away once
        // the refresh is done.
        final bar = _running ? back : _leave.value;
        return Stack(
          children: [
            if (height > 0.5)
              Positioned(
                key: const ValueKey('ghana-refresh-panel'),
                top: widget.topOffset,
                left: 0,
                right: 0,
                height: height,
                child: _PullPanel(
                  progress: math.min(open, 1.0),
                  rawValue: pull,
                  armed: c.isArmed || released,
                  spinning: released,
                  reduceMotion: widget.reduceMotion,
                ),
              ),
            Transform.translate(
              key: const ValueKey('ghana-refresh-content'),
              offset: Offset(0, height),
              child: content,
            ),
            if (_running || _leave.value > 0)
              Positioned(
                top: widget.topOffset,
                left: 0,
                right: 0,
                // Grows in and out by height, never by opacity: a half
                // transparent bar over a light page turns pastel and looks
                // foggy, while over a dark page it only looks dim.
                child: ClipRect(
                  key: const ValueKey('ghana-refresh-bar'),
                  child: Align(
                    alignment: Alignment.topCenter,
                    heightFactor: bar,
                    child: const _GhanaLinearProgress(),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// The dark panel the pull reveals above the content, with the flag's Black
/// Star in green turning in it.
///
/// Dark in both themes, like Snapchat's solid pull panel. The star grows in
/// with the pull and turns with the finger; once armed it settles at full
/// size, and while the refresh runs it keeps turning on its own. The flag bar is not part of the panel: it
/// sits pinned under the top bar (see [_PullStage]).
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

class _GhanaRefreshScope extends InheritedWidget {
  const _GhanaRefreshScope({
    required this.controller,
    required this.gate,
    required super.child,
  });

  final IndicatorController controller;
  final GhanaPullGate gate;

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

/// The flag's red, gold and green marching across a thin bar pinned under
/// the top bar while a refresh runs.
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
