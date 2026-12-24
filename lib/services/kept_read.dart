import 'package:flutter/foundation.dart';

/// The last answer a tab showed, for tabs that ask the server themselves
/// rather than read a shared directory. Opening the tab again shows it at once
/// while the tab checks for changes.
///
/// In memory only. `SessionDataService.clear` empties every one on sign-out
/// and account changes, and an answer that was on its way by then is dropped.
class KeptRead<T extends Object> {
  static int _session = 0;

  /// Forgets everything kept for the account that was signed in.
  static void forgetAll() => _session++;

  /// For a request that is about to go out; give it back to [keep].
  static int get ticket => _session;

  T? _value;
  int _keptIn = -1;

  T? get value => _keptIn == _session ? _value : null;

  void keep(T value, int ticket) {
    if (ticket != _session) return;
    _value = value;
    _keptIn = ticket;
  }

  @visibleForTesting
  void forget() => _keptIn = -1;
}
