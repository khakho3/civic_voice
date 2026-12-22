import 'package:civic_voice/services/biometric_auth_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:local_auth_android/local_auth_android.dart';
import 'package:local_auth_darwin/local_auth_darwin.dart';

void main() {
  test('Android prompt: short title, no subtitle, Cancel', () {
    final android = BiometricAuthService.authMessages
        .whereType<AndroidAuthMessages>()
        .single;
    expect(android.signInTitle, 'Unlock CivicVoice');
    expect(android.signInHint, '');
    expect(android.cancelButton, 'Cancel');
  });

  test('iOS prompt: Cancel and no Enter Password button', () {
    final ios = BiometricAuthService.authMessages
        .whereType<IOSAuthMessages>()
        .single;
    expect(ios.cancelButton, 'Cancel');
    expect(ios.localizedFallbackTitle, '');
  });

  test('reason is one short line per platform', () {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    expect(BiometricAuthService.localizedReason, "Confirm it's you");
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    expect(BiometricAuthService.localizedReason, 'Unlock CivicVoice');
    debugDefaultTargetPlatformOverride = null;
  });
}
