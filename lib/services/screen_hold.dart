import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// The screen came into use while a live change was being read. The read is
/// done again once it is still.
class ScreenBusy implements Exception {
  const ScreenBusy();
}

/// A change that arrives by itself must not move the page under a finger, act
/// behind a dialog or take away what someone is typing. It waits for a quiet
/// moment.
///
/// The web follows the same rules.
class ScreenHold {
  ScreenHold({DateTime Function()? now}) : _now = now ?? DateTime.now;

  static final ScreenHold instance = ScreenHold();

  static const calm = Duration(milliseconds: 600);
  static const typing = Duration(milliseconds: 1500);
  static const look = Duration(milliseconds: 300);

  final DateTime Function() _now;
  final _fingers = <int>{};
  final _holds = <bool Function()>{};
  int _writes = 0;
  DateTime _calmAt = DateTime(0);
  bool _watching = false;
  Object? _typedIn;
  TextEditingValue? _typed;

  /// Tells which page or dialog is on top. Belongs to the app's navigator.
  late final NavigatorObserver observer = _TopRoute(this);
  Route<dynamic>? _top;

  void _busyFor(Duration time) {
    final until = _now().add(time);
    if (until.isAfter(_calmAt)) _calmAt = until;
  }

  /// Starts following fingers, wherever they land.
  void watch() {
    if (_watching) return;
    _watching = true;
    GestureBinding.instance.pointerRouter.addGlobalRoute(_pointer);
  }

  void _pointer(PointerEvent event) {
    if (event is PointerDownEvent) {
      _fingers.add(event.pointer);
    } else if (event is PointerUpEvent || event is PointerCancelEvent) {
      _fingers.remove(event.pointer);
      _busyFor(calm);
    } else if (event is PointerScrollEvent) {
      _busyFor(calm);
    }
  }

  /// A list is still moving after the finger left it.
  bool scrolled(ScrollNotification _) {
    _busyFor(calm);
    return false;
  }

  /// Keeps live changes away while [busy] says so, for a form with something
  /// typed or chosen in it. The returned function ends it.
  VoidCallback holdWhile(bool Function() busy) {
    _holds.add(busy);
    return () => _holds.remove(busy);
  }

  /// Keeps live changes away until [save] is done. Its change may be
  /// announced before its own answer is back.
  Future<T> during<T>(Future<T> Function() save) async {
    _writes++;
    try {
      return await save();
    } finally {
      _writes--;
    }
  }

  void _lookAtTyping() {
    final field = FocusManager.instance.primaryFocus?.context
        ?.findAncestorStateOfType<EditableTextState>();
    if (field == null) {
      _typedIn = _typed = null;
      return;
    }
    final value = field.textEditingValue;
    if (!identical(field, _typedIn) || value.text != _typed?.text) {
      _busyFor(typing);
    }
    _typedIn = field;
    _typed = value;
  }

  bool get isStill {
    _lookAtTyping();
    return _fingers.isEmpty &&
        _writes == 0 &&
        !_now().isBefore(_calmAt) &&
        _top is! PopupRoute &&
        !_holds.any((busy) => busy());
  }

  /// Waits for a quiet moment, or until [atMost] has passed.
  Future<void> still({Duration? atMost}) async {
    final end = atMost == null ? null : _now().add(atMost);
    while (!isStill && (end == null || _now().isBefore(end))) {
      await Future<void>.delayed(look);
    }
  }

  static const _key = #civicVoiceLiveRead;

  /// Runs [read], a normal quiet refresh, for a change that arrived by
  /// itself: see [duringLiveRead].
  static Future<void> readLive(Future<void> Function() read) =>
      runZoned(read, zoneValues: {_key: true});

  /// Wraps the request of every read. For one made by [readLive], the answer
  /// is only given back at a quiet moment, and what is being looked at stays
  /// where it is on the screen.
  Future<T> duringLiveRead<T>(Future<T> Function() request) async {
    if (Zone.current[_key] != true) return request();
    final answer = await request();
    if (!isStill) throw const ScreenBusy();
    final place = _Place.of(_top);
    if (place != null) {
      // After whoever asked has shown the answer, before the next frame.
      Timer.run(place.keep);
    }
    return answer;
  }

  @visibleForTesting
  void reset() {
    if (_watching) {
      GestureBinding.instance.pointerRouter.removeGlobalRoute(_pointer);
    }
    _watching = false;
    _fingers.clear();
    _holds.clear();
    _writes = 0;
    _calmAt = DateTime(0);
    _typedIn = _typed = null;
    _top = null;
  }
}

class _TopRoute extends NavigatorObserver {
  _TopRoute(this._hold);
  final ScreenHold _hold;

  @override
  void didChangeTop(Route<dynamic> topRoute, Route<dynamic>? previousTopRoute) {
    _hold._top = topRoute;
  }
}

/// The row being read in a scrolled list. When rows come or go above it, the
/// list scrolls by as much, so the row doesn't move. Rows need a key.
class _Place {
  _Place(this._scroll, this._row, this._top);

  final ScrollableState _scroll;
  final Key _row;
  final double _top;

  static _Place? of(Route<dynamic>? route) {
    final page = route is ModalRoute ? route.subtreeContext : null;
    if (page == null || !page.mounted) return null;
    ScrollableState? scroll;
    void find(Element element) {
      if (scroll != null) return;
      if (element is StatefulElement && element.state is ScrollableState) {
        final state = element.state as ScrollableState;
        if (axisDirectionToAxis(state.axisDirection) == Axis.vertical &&
            state.position.hasPixels &&
            state.position.pixels > state.position.minScrollExtent) {
          scroll = state;
          return;
        }
      }
      element.debugVisitOnstageChildren(find);
    }

    page.visitChildElements(find);
    final found = scroll;
    if (found == null) return null;
    final box = found.context.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return null;
    final line = box.localToGlobal(Offset.zero).dy + box.size.height * .4;
    // The smallest thing with a key of its own that crosses the line people
    // read at, else the first one below it.
    final rows = <Key, ({double top, double height, int seen})>{};
    _rows(found, (key, top, height) {
      rows[key] = (top: top, height: height, seen: (rows[key]?.seen ?? 0) + 1);
    });
    MapEntry<Key, ({double top, double height, int seen})>? best;
    double rank(({double top, double height, int seen}) row) =>
        row.top > line ? box.size.height + row.top - line : row.height;
    for (final row in rows.entries) {
      if (row.value.seen > 1 ||
          row.value.top + row.value.height <= line ||
          row.value.height >= box.size.height) {
        continue;
      }
      if (best == null || rank(row.value) < rank(best.value)) best = row;
    }
    return best == null ? null : _Place(found, best.key, best.value.top);
  }

  static void _rows(
    ScrollableState scroll,
    void Function(Key key, double top, double height) row,
  ) {
    void visit(Element element) {
      final key = element.widget.key;
      if (key is ValueKey<String>) {
        final box = element.findRenderObject();
        if (box is RenderBox && box.attached && box.hasSize) {
          row(key, box.localToGlobal(Offset.zero).dy, box.size.height);
        }
      }
      element.visitChildren(visit);
    }

    (scroll.context as Element).visitChildren(visit);
  }

  void keep() {
    final binding = WidgetsBinding.instance;
    if (!_scroll.mounted ||
        binding.schedulerPhase != SchedulerPhase.idle ||
        binding.rootElement == null) {
      return;
    }
    // Lay the new rows out now, so that the first frame anyone sees already
    // has the row in its place.
    binding.buildOwner!.buildScope(binding.rootElement!);
    binding.rootPipelineOwner.flushLayout();
    if (!_scroll.mounted) return;
    double? now;
    _rows(_scroll, (key, top, _) {
      if (key == _row) now ??= top;
    });
    final moved = now == null ? 0.0 : now! - _top;
    final position = _scroll.position;
    if (moved.abs() < 1 || !position.hasContentDimensions) return;
    position.jumpTo(
      (position.pixels + moved).clamp(
        position.minScrollExtent,
        position.maxScrollExtent,
      ),
    );
  }
}
