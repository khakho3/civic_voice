import 'dart:async';

import 'package:flutter/widgets.dart';

import 'live_updates.dart';
import 'screen_hold.dart';

/// One thing on screen, or kept for the next screen, that is read again when
/// something it is about changes.
class LiveRead {
  LiveRead({
    required this.topics,
    required this.read,
    this.concerns,
    this.busy,
    ScreenHold? hold,
  }) : _hold = hold ?? ScreenHold.instance;

  /// The words GET /api/live uses. Any of them will do.
  final Set<String> topics;

  /// Looks closer at a change to one of [topics], such as which report it is.
  final bool Function(Map<String, Object?> changes)? concerns;

  /// A quiet read: what is on screen stays until the answer is in.
  final Future<void> Function() read;

  /// True while a normal read of the same thing is running. Its answer may be
  /// from before the change, so this one waits for it rather than being lost.
  final bool Function()? busy;
  final ScreenHold _hold;
  bool _running = false, _again = false, _ended = false;

  void hear(LiveChanges changes) {
    if (_ended) return;
    if (changes != null &&
        (!topics.any(changes.containsKey) ||
            concerns?.call(changes) == false)) {
      return;
    }
    if (_running) {
      _again = true;
    } else {
      unawaited(_run());
    }
  }

  void end() => _ended = true;

  Future<void> _run() async {
    _running = true;
    do {
      _again = false;
      await _hold.still();
      for (var i = 0; !_ended && i < 60 && (busy?.call() ?? false); i++) {
        await Future<void>.delayed(ScreenHold.look);
      }
      if (_ended) break;
      try {
        await ScreenHold.readLive(read);
      } on ScreenBusy {
        _again = true;
      } catch (_) {
        // What is on screen stays. The next change, page or pull reads again.
      }
    } while (_again && !_ended);
    _running = false;
  }
}

/// Reads this screen's own record again when it changed somewhere else.
mixin LiveScreen<T extends StatefulWidget> on State<T> {
  LiveRead get liveRead;

  late final LiveRead _live = liveRead;
  late final VoidCallback _unsubscribe;

  @override
  void initState() {
    super.initState();
    _unsubscribe = LiveUpdates.instance.subscribe(_live.hear);
  }

  @override
  void dispose() {
    _unsubscribe();
    _live.end();
    super.dispose();
  }
}
