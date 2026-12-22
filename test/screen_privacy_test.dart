import 'package:civic_voice/features/authentication/screens/bio_lock_screen.dart';
import 'package:civic_voice/services/app_cache_service.dart';
import 'package:civic_voice/services/biometric_auth_service.dart';
import 'package:civic_voice/services/screen_privacy_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final calls = <MethodCall>[];

  setUp(() {
    calls.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(ScreenPrivacyService.channel, (call) async {
          calls.add(call);
          return null;
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(ScreenPrivacyService.channel, null);
  });

  test(
    'App Lock setting is sent to the phone at start and on change',
    () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'biometric_lock_enabled_v1': true,
      });
      await AppCacheService.instance.initialize();
      await AppCacheService.instance.setBiometricLockEnabled(false);
      expect(calls.map((c) => '${c.method}:${c.arguments}'), <String>[
        'setAppLockEnabled:true',
        'setAppLockEnabled:false',
      ]);
    },
  );

  testWidgets('screenshots are blocked only while the lock screen shows', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'biometric_lock_enabled_v1': true,
    });
    await tester.runAsync(() => AppCacheService.instance.initialize());
    calls.clear();

    await tester.pumpWidget(
      MaterialApp(
        home: BioLockScreen(
          onAuthenticated: () {},
          onLogOut: () {},
          checkAvailability: () async => BiometricAvailability.noHardware,
        ),
      ),
    );
    await tester.pump();
    expect(calls.map((c) => '${c.method}:${c.arguments}'), ['setLocked:true']);

    await tester.pumpWidget(const MaterialApp(home: SizedBox()));
    expect(calls.map((c) => '${c.method}:${c.arguments}'), [
      'setLocked:true',
      'setLocked:false',
    ]);
  });

  test('a phone without the platform side is fine', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(ScreenPrivacyService.channel, null);
    await ScreenPrivacyService.instance.setLocked(true);
    await ScreenPrivacyService.instance.syncAppLock(true);
  });
}
