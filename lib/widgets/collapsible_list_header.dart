import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../core/theme/app_theme.dart';
import '../core/widgets/ghana_refresh_indicator.dart';

/// Wraps a fixed header (search field, filter chips) above a scrollable
/// list. The header hides as soon as the user scrolls down past a small
/// threshold (just enough to ignore incidental jitter) and reappears just
/// as promptly the moment they reverse direction — no waiting for the
/// gesture to end, no 50%-of-header snap decision. It's always fully shown
/// once the list is back at the very top.
///
/// Global (`lib/widgets/`) rather than module-scoped: any screen with fixed
/// chrome eating vertical space above a scrollable list should reuse this
/// rather than reimplementing it per module. Only search fields/filter
/// chips/dropdowns belong in [header] — stat or metric cards are content,
/// not transient chrome, so they belong in the scrollable [child] itself
/// (as its first item), not wrapped in here.
///
/// **Collapsed-rail mode (F03).** Pass [collapsedHeader] — typically a
/// compact [SearchTriggerField] first, then the sticky text-only filter
/// chips — and the behavior changes to the accepted search contract: the
/// full [header] shows only at the true top of the list; scrolling down
/// swaps in the compact rail, which stays put; ordinary upward scrolling
/// does not re-expand it, so the header never flickers open and shut while
/// reading. Search from the rail opens the focused mode explicitly.
/// Without [collapsedHeader] the original reveal-on-reverse behavior is
/// kept, so existing screens are unchanged until they adopt the rail. There
/// the header stays when hiding it would leave a cut-off list unable to
/// scroll.
class CollapsibleListHeader extends StatefulWidget {
  const CollapsibleListHeader({
    super.key,
    required this.header,
    required this.child,
    this.collapsedHeader,
  });

  final Widget header;
  final Widget child;

  /// The compact sticky rail shown once the list scrolls away from the top.
  final Widget? collapsedHeader;

  @override
  State<CollapsibleListHeader> createState() => _CollapsibleListHeaderState();
}

class _CollapsibleListHeaderState extends State<CollapsibleListHeader>
    with TickerProviderStateMixin {
  // A small threshold before a scroll reversal counts as a deliberate
  // direction change in either direction — big enough to ignore incidental
  // jitter (a settle bounce, a one-off correction as the viewport resizes),
  // small enough that both hiding and revealing still feel close to
  // instant compared to waiting for the whole gesture to end.
  static const double _directionThreshold = 24;

  bool _hidden = false;
  double _openFraction = 1;
  double _accumulated = 0;
  AnimationController? _animController;
  late final AnimationController _railOverlay;
  late final CurvedAnimation _railOverlayCurve;

  @override
  void initState() {
    super.initState();
    // Even ordinary headers dispose these fields. Create their ticker while
    // the context is active rather than lazily on the first dispose read.
    _railOverlay = AnimationController(vsync: this);
    _railOverlayCurve = CurvedAnimation(
      parent: _railOverlay,
      curve: AppMotionCurve.decelerate,
    );
    _railOverlay.addListener(_onRailProgress);
    // Runs after the final value's listeners, so the last frame of an
    // anchored ease is still corrected.
    _railOverlay.addStatusListener((status) {
      if (!_railOverlay.isAnimating) _anchorDuringSnap = false;
    });
  }

  bool _railWasAtRest = true;
  bool _railWasCollapsed = false;
  bool _anchorDuringSnap = false;

  /// Pull to refresh waits until the search is fully open.
  GhanaPullGate? _pullGate;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final gate = GhanaPullGate.maybeOf(context);
    if (gate == _pullGate) return;
    _pullGate?.folded = 0;
    _pullGate = gate?..folded = _railOverlay.value;
  }

  void _onRailProgress() {
    if (_anchorDuringSnap) _correctNextLayout = true;
    final value = _railOverlay.value;
    _pullGate?.folded = value;
    final atRest = value == 0 || value == 1;
    final collapsed = value >= 0.5;
    if (atRest != _railWasAtRest || collapsed != _railWasCollapsed) {
      _railWasAtRest = atRest;
      _railWasCollapsed = collapsed;
      if (mounted) setState(() {});
    }
  }

  @override
  void dispose() {
    _pullGate?.folded = 0;
    _animController?.dispose();
    _railOverlayCurve.dispose();
    _railOverlay.dispose();
    super.dispose();
  }

  void _animateTo(double target) {
    final controller = AnimationController(
      vsync: this,
      duration: AppMotion.duration(context, AppMotionDuration.fast),
    );
    final animation = CurvedAnimation(
      parent: controller,
      curve: AppMotionCurve.decelerate,
    );
    final tween = Tween<double>(begin: _openFraction, end: target);
    controller.addListener(() {
      setState(() => _openFraction = tween.evaluate(animation));
    });
    _animController?.dispose();
    _animController = controller;
    controller.forward();
  }

  void _setHidden(bool hidden) {
    if (hidden == _hidden) return;
    _hidden = hidden;
    _animateTo(hidden ? 0.0 : 1.0);
  }

  /// Whether hiding the header leaves the list usable. Hiding it gives the
  /// list that much more height. If that would take away all there is to
  /// scroll, the list jumps back to the top, the header returns and the end of
  /// the list can never be read. A list with nothing to scroll has nothing cut
  /// off, so it may hide as before.
  bool _canHide(ScrollMetrics metrics) {
    final range = metrics.maxScrollExtent - metrics.minScrollExtent;
    return range <= 0 || range - _expandedHeight * _openFraction > _topBand;
  }

  static const double _topBand = 4;

  /// Shared by both the ordinary scroll path and the overscroll path
  /// below — same accumulate-then-threshold rule either way.
  void _applyDelta(double delta, ScrollMetrics metrics) {
    // A direction reversal starts the accumulator fresh rather than
    // needing to "cancel out" whatever ran up before it. Both directions
    // share the same threshold — an asymmetric "reveal instantly, zero
    // threshold" rule sounds appealing but fires on a single stray
    // corrective sample as readily as on a genuine reversal; this still
    // reacts within a couple dozen pixels either way, nowhere near the
    // old "wait for the whole gesture to end" behavior.
    if ((delta < 0) != (_accumulated < 0)) _accumulated = 0;
    _accumulated += delta;

    if (_accumulated < -_directionThreshold) {
      _setHidden(false);
    } else if (_accumulated > _directionThreshold && _canHide(metrics)) {
      _setHidden(true);
    }
  }

  // Collapsed-rail mode (Telegram style). [_railOverlay] holds the
  // progress from the full header (0) to the compact rail (1). A drag moves
  // it by the same pixels the finger moves, so the header's bottom edge and
  // the list travel together; it only snaps to the nearer end once the
  // scroll settles, and any new drag stops that snap where it is.
  final _expandedKey = GlobalKey();
  final _railChildKey = GlobalKey();
  double _expandedHeight = 0;
  double _railHeight = 0;
  double? _railListTop;
  bool _correctNextLayout = false;
  ScrollNotification? _lastRailScroll;

  /// The last move scrolled up at the top, which opens the search. It then
  /// opens all the way, however little of it the finger or fling showed.
  bool _opening = false;

  bool get _railCollapsed => _railOverlay.value >= 0.5;

  // The list's top edge travels the full header height: once folded, the
  // list runs behind the frosted rail.
  double get _travel => _expandedHeight.clamp(1.0, 10000.0);

  /// Height a short list gives up at the bottom when folded, so that what it
  /// can scroll is enough for the whole fold.
  double _shortBy = 0;

  /// Whether the list scrolls far enough to fold: past the part of the header
  /// that goes away, as on the web. The rail itself stays on screen.
  bool _canFold(ScrollMetrics metrics) {
    final value = _railOverlay.value;
    if (value == 0) {
      _shortBy = (_travel - metrics.maxScrollExtent).clamp(0.0, _railHeight);
    }
    // What it could scroll before the fold began.
    final range = metrics.maxScrollExtent + (_travel - _shortBy) * value;
    return range > 0 && range >= _travel - _railHeight;
  }

  void _revealRailAtTop() {
    final notification = _lastRailScroll;
    final context = notification?.context;
    if (_railOverlay.value == 0 ||
        notification == null ||
        context == null ||
        !context.mounted) {
      return;
    }
    final position = Scrollable.maybeOf(context)?.position;
    if (position != null && position.pixels <= 4) _snapRail(0);
  }

  /// Finishes a half fold once the scroll has settled. The list is at rest by
  /// then and travels with the fold, so this eases in as well as out: starting
  /// at full speed made the content jump after it had stopped.
  void _snapRail(double target) {
    // A scroll can end while the list is being laid out, when neither the fold
    // nor this widget may change.
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      SchedulerBinding.instance.addPostFrameCallback((_) {
        final value = _railOverlay.value;
        if (mounted && value > 0 && value < 1) _snapRail(target);
      });
      return;
    }
    final duration = AppMotion.duration(context, AppMotionDuration.moderate);
    if (duration == Duration.zero) {
      _railOverlay.value = target;
    } else {
      _railOverlay.animateTo(
        target,
        duration:
            duration * (_railOverlay.value - target).abs().clamp(0.6, 1.0),
        curve: AppMotionCurve.standard,
      );
    }
    setState(() {});
  }

  void _easeOpen() {
    final easing = _railOverlay.isAnimating && _opening;
    _opening = true;
    if (!easing) _snapRail(0);
  }

  void _moveRail(double pixels) {
    final next = (_railOverlay.value + pixels / _travel).clamp(0.0, 1.0);
    if (next == _railOverlay.value) return;
    _railOverlay.stop();
    _correctNextLayout = true;
    _railOverlay.value = next;
  }

  void _correctRailOrigin(double top) {
    final previousTop = _railListTop;
    _railListTop = top;
    final correct = _correctNextLayout;
    _correctNextLayout = false;
    final scrollContext = _lastRailScroll?.context;
    if (!correct ||
        previousTop == null ||
        scrollContext == null ||
        !scrollContext.mounted) {
      return;
    }
    final position = Scrollable.maybeOf(scrollContext)?.position;
    if (position != null &&
        position.hasContentDimensions &&
        !position.outOfRange) {
      var target = (position.pixels + top - previousTop).clamp(
        position.minScrollExtent,
        position.maxScrollExtent,
      );
      // A rounding error is not a scroll: pull to refresh starts only from
      // exactly the top.
      if (target - position.minScrollExtent < 0.01) {
        target = position.minScrollExtent;
      }
      // Layout correction preserves the held drag and fling activity, so
      // the header absorbs the finger's travel instead of the list.
      position.correctBy(target - position.pixels);
    }
  }

  /// Collapsed-rail mode: the header folds into the rail with the finger
  /// while scrolling down, unfolds only at the true top (scrolling or
  /// pulling up there), and ignores upward scrolling in between.
  bool _onRailScroll(ScrollNotification notification) {
    if (notification.depth != 0 || notification.metrics.axis != Axis.vertical) {
      return false;
    }
    _lastRailScroll = notification;
    final metrics = notification.metrics;
    final atTop = metrics.pixels <= metrics.minScrollExtent + 0.5;
    if (notification is ScrollStartNotification) {
      if (notification.dragDetails != null) _railOverlay.stop();
    } else if (notification is ScrollUpdateNotification) {
      var delta = notification.scrollDelta ?? 0;
      // An iOS bounce on its way back is not a scroll the other way.
      if (delta > 0) {
        final past = metrics.pixels - metrics.minScrollExtent;
        delta = delta.clamp(0.0, past < 0 ? 0.0 : past);
      } else if (delta < 0) {
        final left = metrics.pixels - metrics.maxScrollExtent;
        delta = delta.clamp(left > 0 ? 0.0 : left, 0.0);
      }
      final position = Scrollable.maybeOf(notification.context!)?.position;
      // A programmatic jump (no drag, no fling) eases the fold instead of
      // cutting it, keeping the content where the jump put it.
      final jumped =
          notification.dragDetails == null &&
          position != null &&
          !position.isScrollingNotifier.value;
      if (delta > 0) {
        _opening = false;
        // Lists too short to fold keep the full search.
        if (_railOverlay.value < 1 && _canFold(metrics)) {
          if (jumped) {
            _anchorDuringSnap = true;
            _snapRail(1);
          } else {
            _moveRail(delta);
          }
        }
      } else if (delta < 0 && atTop && _railOverlay.value > 0) {
        // The list itself took this move. A jump or a fling that ends here
        // eases the header open; under a finger, what is left of the move is
        // reported as overscroll below and unfolds it 1:1. Where nothing
        // stops the list at its top, only the part past it does.
        if (notification.dragDetails == null) {
          _easeOpen();
        } else {
          _opening = true;
          final past = metrics.pixels - metrics.minScrollExtent;
          if (past < 0) _moveRail(past > delta ? past : delta);
        }
      }
    } else if (notification is OverscrollNotification &&
        notification.overscroll < 0 &&
        atTop &&
        _railOverlay.value > 0) {
      if (notification.dragDetails == null) {
        _easeOpen();
        return false;
      }
      _opening = true;
      _railOverlay.stop();
      _railOverlay.value =
          (_railOverlay.value + notification.overscroll / _travel).clamp(
            0.0,
            1.0,
          );
      setState(() {});
    } else if (notification is ScrollEndNotification) {
      final value = _railOverlay.value;
      if (value > 0 && _opening) {
        _easeOpen();
      } else if (value > 0 && value < 1) {
        _snapRail(value >= 0.5 ? 1 : 0);
      }
    }
    return false;
  }

  bool _onScrollNotification(ScrollNotification notification) {
    if (widget.collapsedHeader != null) return _onRailScroll(notification);
    // Ignore anything that isn't the primary vertical list — a nested
    // horizontal scrollable (a filter-chip row inside [header]) bubbles
    // its own notifications up through this same listener otherwise.
    if (notification.metrics.axis != Axis.vertical) return false;

    if (notification is ScrollUpdateNotification) {
      final delta = notification.scrollDelta;
      if (delta == null || delta == 0) return false;

      if (notification.metrics.pixels <= _topBand) {
        _accumulated = 0;
        _setHidden(false);
        return false;
      }

      // Resizing the Expanded list's viewport as our own hide/reveal
      // transition plays can shrink the list's own maxScrollExtent enough
      // that Flutter's scroll machinery forces `pixels` back toward its
      // new valid range — arriving as an ordinary ScrollUpdateNotification
      // with no `dragDetails` (nothing actually touched the screen to
      // cause it). Only distrust that specific case — a `dragDetails`-null
      // update while our own transition is animating — so a genuine
      // fling's momentum (which also reports `dragDetails: null` on every
      // update) is still trusted once our own animation has settled.
      final isRealDrag = notification.dragDetails != null;
      final animatingOwnTransition = _animController?.isAnimating ?? false;
      if (!isRealDrag && animatingOwnTransition) return false;

      // Let go past the end, where hiding the header or an iOS bounce can
      // leave the list, it glides back by itself. That isn't the person
      // scrolling up: showing the header then would cut off the end again.
      if (!isRealDrag &&
          delta < 0 &&
          notification.metrics.pixels >=
              notification.metrics.maxScrollExtent - 1) {
        _accumulated = 0;
        return false;
      }

      _applyDelta(delta, notification.metrics);
      return false;
    }

    // Once collapsing the header frees enough room that the rest of the
    // content fits entirely, maxScrollExtent can hit 0 — every further
    // drag then reports as overscroll instead of an ordinary scroll
    // update, since there's no scroll range left to move `pixels`
    // through. Without this, a short list's header would be stranded
    // hidden with no gesture able to bring it back.
    if (notification is OverscrollNotification &&
        notification.dragDetails != null) {
      _applyDelta(notification.overscroll, notification.metrics);
      return false;
    }

    return false;
  }

  BuildContext? _listContext;
  Drag? _headerDrag;

  bool _onListMetrics(ScrollMetricsNotification notification) {
    if (notification.depth == 0 && notification.metrics.axis == Axis.vertical) {
      _listContext = notification.context;
    }
    return false;
  }

  void _startHeaderDrag(DragStartDetails details) {
    final list = _listContext;
    if (list == null || !list.mounted) return;
    _headerDrag = Scrollable.maybeOf(
      list,
    )?.position.drag(details, () => _headerDrag = null);
  }

  /// A drag that starts on the search or the chips moves the list under them,
  /// as one that starts on the list does.
  Widget _draggable(Widget header) => GestureDetector(
    behavior: HitTestBehavior.translucent,
    excludeFromSemantics: true,
    supportedDevices: ScrollConfiguration.of(context).dragDevices,
    onVerticalDragStart: _startHeaderDrag,
    onVerticalDragUpdate: (details) => _headerDrag?.update(details),
    onVerticalDragEnd: (details) => _headerDrag?.end(details),
    onVerticalDragCancel: () => _headerDrag?.cancel(),
    child: header,
  );

  @override
  Widget build(BuildContext context) =>
      NotificationListener<ScrollMetricsNotification>(
        onNotification: _onListMetrics,
        child: _content(context),
      );

  Widget _content(BuildContext context) {
    final rail = widget.collapsedHeader;
    if (rail != null) {
      final collapsed = _railCollapsed;
      final atRest = _railOverlay.value == 0 || _railOverlay.value == 1;
      Widget layer(
        Widget child, {
        required bool active,
        required Key key,
        required ValueChanged<double> onHeight,
      }) {
        final measured = _MeasureHeight(onHeight: onHeight, child: child);
        if (active) return KeyedSubtree(key: key, child: measured);
        // At rest the hidden layer stays laid out (so its height is known
        // before the next fold) but is offstage: not painted, hit, focused
        // or found. It only joins the screen while the fold is in motion.
        return Offstage(
          offstage: atRest,
          child: IgnorePointer(
            child: ExcludeFocus(child: ExcludeSemantics(child: measured)),
          ),
        );
      }

      return Listener(
        onPointerSignal: (event) {
          if (event is PointerScrollEvent && event.scrollDelta.dy < 0) {
            _revealRailAtTop();
          }
        },
        child: Focus(
          onKeyEvent: (_, event) {
            if (event is KeyDownEvent &&
                (event.logicalKey == LogicalKeyboardKey.arrowUp ||
                    event.logicalKey == LogicalKeyboardKey.pageUp ||
                    event.logicalKey == LogicalKeyboardKey.home)) {
              _revealRailAtTop();
            }
            return KeyEventResult.ignored;
          },
          child: NotificationListener<ScrollNotification>(
            onNotification: _onScrollNotification,
            child: ClipRect(
              child: CustomMultiChildLayout(
                delegate: _SearchRailLayout(
                  _railOverlay,
                  _correctRailOrigin,
                  () => (_expandedHeight, _railHeight, _shortBy),
                ),
                children: [
                  LayoutId(id: _RailSlot.list, child: widget.child),
                  LayoutId(
                    id: _RailSlot.fog,
                    child: IgnorePointer(
                      child: FadeTransition(
                        opacity: _railOverlayCurve,
                        child: const _SearchRailFog(),
                      ),
                    ),
                  ),
                  LayoutId(
                    id: _RailSlot.frame,
                    child: IgnorePointer(
                      child: SizedBox.expand(
                        key: ValueKey('collapsible_header'),
                      ),
                    ),
                  ),
                  LayoutId(
                    id: _RailSlot.expanded,
                    child: FadeTransition(
                      opacity: ReverseAnimation(_railOverlay),
                      child: layer(
                        KeyedSubtree(
                          key: _expandedKey,
                          child: _draggable(widget.header),
                        ),
                        active: !collapsed,
                        key: const ValueKey('expanded_header'),
                        onHeight: (h) => _expandedHeight = h,
                      ),
                    ),
                  ),
                  LayoutId(
                    id: _RailSlot.rail,
                    child: FadeTransition(
                      opacity: _railOverlay,
                      child: layer(
                        KeyedSubtree(
                          key: _railChildKey,
                          child: _draggable(rail),
                        ),
                        active: collapsed,
                        key: const ValueKey('collapsed_rail'),
                        onHeight: (h) => _railHeight = h,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }
    return NotificationListener<ScrollNotification>(
      onNotification: _onScrollNotification,
      child: Column(
        children: [
          ClipRect(
            key: const ValueKey('collapsible_header'),
            child: Align(
              alignment: Alignment.bottomCenter,
              heightFactor: _openFraction,
              child: _MeasureHeight(
                onHeight: (h) => _expandedHeight = h,
                child: _draggable(widget.header),
              ),
            ),
          ),
          Expanded(child: widget.child),
        ],
      ),
    );
  }
}

// Paint the list first, then the frost and controls. A translucent Column
// sibling cannot blur a list that is laid out entirely below it.
enum _RailSlot { list, fog, frame, expanded, rail }

class _SearchRailLayout extends MultiChildLayoutDelegate {
  _SearchRailLayout(this.progress, this.correctOrigin, this.heights)
    : super(relayout: progress);
  final Animation<double> progress;
  final ValueChanged<double> correctOrigin;
  final (double, double, double) Function() heights;

  @override
  void performLayout(Size size) {
    final width = BoxConstraints.tightFor(width: size.width);
    layoutChild(_RailSlot.expanded, width);
    layoutChild(_RailSlot.rail, width);
    final (expanded, rail, shortBy) = heights();
    final t = progress.value;
    // The list's top follows the finger the whole header height, ending
    // behind the frosted rail; the visible chrome eases to the rail height.
    final top = expanded * (1 - t);
    final chrome = expanded + (rail - expanded) * t;
    correctOrigin(top);
    layoutChild(
      _RailSlot.list,
      BoxConstraints.tight(Size(size.width, size.height - top - shortBy * t)),
    );
    positionChild(_RailSlot.list, Offset(0, top));
    layoutChild(
      _RailSlot.fog,
      BoxConstraints.tight(Size(size.width, chrome + 32)),
    );
    positionChild(_RailSlot.fog, Offset.zero);
    layoutChild(
      _RailSlot.frame,
      BoxConstraints.tight(Size(size.width, chrome)),
    );
    positionChild(_RailSlot.frame, Offset.zero);
    // Both layers keep their bottom on the moving edge: the full header
    // slides up under the top of the screen as the rail fades in.
    positionChild(_RailSlot.expanded, Offset(0, top - expanded));
    positionChild(_RailSlot.rail, Offset(0, chrome - rail));
  }

  @override
  bool shouldRelayout(_SearchRailLayout oldDelegate) => true;
}

class _SearchRailFog extends StatelessWidget {
  const _SearchRailFog();
  @override
  Widget build(BuildContext context) => ClipRect(
    child: BackdropFilter(
      filter: ImageFilter.blur(
        sigmaX: AppGlassBlur.medium,
        sigmaY: AppGlassBlur.medium,
      ),
      child: CustomPaint(painter: _FogMaskPainter()),
    ),
  );
}

class _FogMaskPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    // Mask inside the backdrop layer. An enclosing ShaderMask introduces a
    // separate offscreen surface, so the filter cannot sample the list below.
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..blendMode = BlendMode.dstIn
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Colors.white, Colors.white, Colors.transparent],
          stops: [0, 0.55, 1],
        ).createShader(Offset.zero & size),
    );
  }

  @override
  bool shouldRepaint(_FogMaskPainter oldDelegate) => false;
}

/// Reports its child's laid-out height, even while an [Offstage] ancestor
/// hides it, so the fold distance is known before the hidden layer shows.
class _MeasureHeight extends SingleChildRenderObjectWidget {
  const _MeasureHeight({required this.onHeight, super.child});
  final ValueChanged<double> onHeight;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderMeasureHeight(onHeight);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderMeasureHeight renderObject,
  ) => renderObject.onHeight = onHeight;
}

class _RenderMeasureHeight extends RenderProxyBox {
  _RenderMeasureHeight(this.onHeight);
  ValueChanged<double> onHeight;

  @override
  void performLayout() {
    super.performLayout();
    onHeight(size.height);
  }
}
