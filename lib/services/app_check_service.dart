import 'dart:async';

import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:flutter/foundation.dart';

/// Firebase App Check: proves to the API that sign-up, password reset and
/// password sign-in come from the real CivicVoice app on a real device
/// (Play Integrity on Android, App Attest with a DeviceCheck fallback on
/// iPhone). This is the app's side of the bot check; the web uses
/// Cloudflare Turnstile for the same three requests.
///
/// Debug builds use the debug provider. Its token is printed in the device
/// log the first time it runs; add it under App Check > Manage debug tokens
/// in the Firebase console, or the API refuses those requests once it
/// enforces the check.
///
/// Turn it off for a build with `--dart-define=APP_CHECK=false`.
class AppCheckService {
  AppCheckService._();

  static const bool enabled = bool.fromEnvironment(
    'APP_CHECK',
    defaultValue: true,
  );
  static bool _active = false;

  static Future<void> activate() async {
    if (!enabled) return;
    try {
      await FirebaseAppCheck.instance.activate(
        providerAndroid: kDebugMode
            ? const AndroidDebugProvider()
            : const AndroidPlayIntegrityProvider(),
        providerApple: kDebugMode
            ? const AppleDebugProvider()
            : const AppleAppAttestWithDeviceCheckFallbackProvider(),
      );
      _active = true;
    } catch (_) {
      // Without App Check the app still works until the API enforces it.
    }
  }

  /// A fresh single-use token for one guarded request, or null when App
  /// Check isn't available. The API consumes it, so a captured token can't
  /// be replayed.
  static Future<String?> limitedUseToken() async {
    if (!_active) return null;
    try {
      return await FirebaseAppCheck.instance.getLimitedUseToken().timeout(
        const Duration(seconds: 10),
      );
    } catch (_) {
      return null;
    }
  }
}
