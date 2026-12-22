import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Keeps the app's content out of screenshots and the app switcher while
/// it is locked, as Franz asked (Dec 22): once unlocked, people can still
/// screenshot their reports. A few screens stay blocked even when unlocked
/// (Android only): code entry, password screens and Admin user details.
///
/// Android: the lock screen blocks screenshots (FLAG_SECURE) and, with
/// App Lock on, the Recents preview is blank. iOS can't block screenshots,
/// so with App Lock on the app switcher shows a plain CivicVoice cover.
///
/// Never throws: a missing platform side (widget tests, web, desktop)
/// just means nothing to hide.
class ScreenPrivacyService {
  ScreenPrivacyService._();

  static final ScreenPrivacyService instance = ScreenPrivacyService._();

  @visibleForTesting
  static const MethodChannel channel = MethodChannel(
    'civic_voice/screen_privacy',
  );

  /// App Lock on: blank the Recents preview / app switcher snapshot.
  Future<void> syncAppLock(bool enabled) => _call('setAppLockEnabled', enabled);

  bool _locked = false;
  int _secureHolds = 0;

  /// The lock screen is showing: block screenshots of it (Android).
  Future<void> setLocked(bool locked) {
    _locked = locked;
    return _sync();
  }

  /// A screen that stays private even when unlocked (code entry, password
  /// screens, Admin user details) is showing. Pair every hold with a
  /// release; see [SecureScreenMixin] and [SecureScreen].
  Future<void> holdSecure() {
    _secureHolds++;
    return _sync();
  }

  Future<void> releaseSecure() {
    if (_secureHolds > 0) _secureHolds--;
    return _sync();
  }

  @visibleForTesting
  bool get secure => _locked || _secureHolds > 0;

  @visibleForTesting
  void resetForTesting() {
    _locked = false;
    _secureHolds = 0;
  }

  Future<void> _sync() => _call('setSecure', secure);

  Future<void> _call(String method, bool value) async {
    if (kIsWeb) return;
    try {
      await channel.invokeMethod<void>(method, value);
    } catch (_) {
      // No platform side here; nothing to hide.
    }
  }
}

/// Blocks screenshots (Android) while this screen's State is alive.
mixin SecureScreenMixin<T extends StatefulWidget> on State<T> {
  @override
  void initState() {
    super.initState();
    ScreenPrivacyService.instance.holdSecure();
  }

  @override
  void dispose() {
    ScreenPrivacyService.instance.releaseSecure();
    super.dispose();
  }
}

/// [SecureScreenMixin] for a stateless screen: wrap its body.
class SecureScreen extends StatefulWidget {
  const SecureScreen({super.key, required this.child});

  final Widget child;

  @override
  State<SecureScreen> createState() => _SecureScreenState();
}

class _SecureScreenState extends State<SecureScreen> with SecureScreenMixin {
  @override
  Widget build(BuildContext context) => widget.child;
}
