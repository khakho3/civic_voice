import 'package:flutter/foundation.dart';

/// Whether the last session check at startup reached CivicVoice.
///
/// Launch never waits on the network for longer than a short budget: a
/// signed-in person opens on their saved session while the check carries
/// on in the background. When that check can't reach the server (no
/// network, a slow network or the API down), [unreachable] turns true so
/// the app can say it's showing saved data and offer a retry.
class StartupConnection {
  StartupConnection._();

  static final StartupConnection instance = StartupConnection._();

  /// True after a startup session check failed to reach the server, until a
  /// later check succeeds or the session ends.
  final ValueNotifier<bool> unreachable = ValueNotifier<bool>(false);

  /// True while a retry started from the banner is running.
  final ValueNotifier<bool> retrying = ValueNotifier<bool>(false);

  /// Runs the session check again. Set by the app; a refresh that got through
  /// calls it, so the "Can't reach CivicVoice" banner doesn't stay up.
  VoidCallback? onReachable;

  void markReached() => unreachable.value = false;

  void markUnreachable() => unreachable.value = true;

  @visibleForTesting
  void reset() {
    unreachable.value = false;
    retrying.value = false;
  }
}
