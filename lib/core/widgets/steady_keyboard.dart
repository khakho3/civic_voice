import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

/// Tells the pages about the keyboard twice, when it starts to open and when
/// it has gone, instead of on every step of its slide.
///
/// The system reports the keyboard's height on each frame while it moves. A
/// page that reads it from [MediaQuery] while building is rebuilt on every one
/// of those frames, list and all, and that is what made opening it feel slow.
/// The role shells keep their header and nav where they are and only reserve
/// space at the end of their scrolling content, so they need the height the
/// keyboard ends at and nothing in between.
///
/// Sits once above the [Navigator]. Something that has to travel with the
/// keyboard, like a sheet, uses [KeyboardPadding] instead.
class SteadyKeyboard extends StatefulWidget {
  const SteadyKeyboard({super.key, required this.child});

  final Widget child;

  /// How much of the bottom the open keyboard covers, or 0 while it is closed.
  static double insetOf(BuildContext context) =>
      _SteadyScope.maybeOf(context)?.keyboard ??
      MediaQuery.viewInsetsOf(context).bottom;

  static bool isOpen(BuildContext context) => insetOf(context) > 0;

  /// [MediaQuery.paddingOf], which also changes while the keyboard slides over
  /// the home indicator.
  static EdgeInsets paddingOf(BuildContext context) =>
      _SteadyScope.maybeOf(context)?.padding ?? MediaQuery.paddingOf(context);

  @override
  State<SteadyKeyboard> createState() => _SteadyKeyboardState();
}

class _SteadyKeyboardState extends State<SteadyKeyboard> {
  /// Frames without a change before the keyboard counts as having arrived.
  static const _stillFrames = 4;

  /// Where the keyboard ended last time, per orientation. Most keyboards open
  /// to the same height every time, so the second open rebuilds pages once.
  final _heights = <Orientation, double>{};
  double _live = 0, _shown = 0;
  int _still = 0;
  bool _watching = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final live = MediaQuery.viewInsetsOf(context).bottom;
    final size = MediaQuery.sizeOf(context);
    if (live == _live) return;
    _live = live;
    _still = 0;
    if (live == 0) {
      _shown = 0;
    } else {
      // Until it is known, reserve about as much as a keyboard takes: too much
      // space under a list is harmless, too little would hide its last rows.
      if (_shown == 0) {
        _shown =
            _heights[MediaQuery.orientationOf(context)] ?? size.height * 0.45;
      }
      _shown = math.max(_shown, live);
      _watch();
    }
  }

  void _watch() {
    if (_watching) return;
    _watching = true;
    SchedulerBinding.instance.scheduleFrameCallback((_) {
      _watching = false;
      if (!mounted || _live == 0) return;
      if (++_still < _stillFrames) return _watch();
      _heights[MediaQuery.orientationOf(context)] = _live;
      if (_shown != _live) setState(() => _shown = _live);
    });
  }

  @override
  Widget build(BuildContext context) {
    final padding = MediaQuery.paddingOf(context);
    final viewPadding = MediaQuery.viewPaddingOf(context);
    return _SteadyScope(
      keyboard: _shown,
      padding: _shown == 0
          ? padding
          : padding.copyWith(bottom: math.max(0, viewPadding.bottom - _shown)),
      child: widget.child,
    );
  }
}

class _SteadyScope extends InheritedWidget {
  const _SteadyScope({
    required this.keyboard,
    required this.padding,
    required super.child,
  });

  final double keyboard;
  final EdgeInsets padding;

  static _SteadyScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_SteadyScope>();

  @override
  bool updateShouldNotify(_SteadyScope oldWidget) =>
      keyboard != oldWidget.keyboard || padding != oldWidget.padding;
}

/// Lifts [child] with the keyboard as it moves. Only this widget is rebuilt on
/// the way, so what is inside is moved and not built again.
class KeyboardPadding extends StatelessWidget {
  const KeyboardPadding({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
    child: child,
  );
}

/// Inside a scroll view, keeps [child] at least [minHeight] tall less what the
/// keyboard and home indicator cover, and leaves that much free under it.
/// Like [KeyboardPadding], [child] itself is not rebuilt on the way.
class KeyboardFill extends StatelessWidget {
  const KeyboardFill({super.key, required this.minHeight, required this.child});

  final double minHeight;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final covered =
        MediaQuery.paddingOf(context).bottom +
        MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: covered),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minHeight: math.max(0, minHeight - covered),
        ),
        child: child,
      ),
    );
  }
}
