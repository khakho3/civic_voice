import 'package:civic_voice/core/theme/app_theme.dart';
import 'package:civic_voice/features/authentication/screens/about_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher_platform_interface/link.dart';
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';

class _RecordingLauncher extends UrlLauncherPlatform {
  final launches = <(String, PreferredLaunchMode)>[];
  @override
  LinkDelegate? get linkDelegate => null;
  @override
  Future<bool> supportsMode(PreferredLaunchMode mode) async => true;
  @override
  Future<bool> launchUrl(String url, LaunchOptions options) async {
    launches.add((url, options.mode));
    return true;
  }
}

void main() {
  testWidgets(
    'About > Privacy Notice opens the public notice in an in-app tab',
    (tester) async {
      tester.view.physicalSize = const Size(428, 3000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final old = UrlLauncherPlatform.instance;
      final launcher = _RecordingLauncher();
      UrlLauncherPlatform.instance = launcher;
      addTearDown(() => UrlLauncherPlatform.instance = old);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: AboutScreen(
            packageInfoLoader: () async => PackageInfo(
              appName: 'CivicVoice',
              packageName: 'x',
              version: '1.0.4',
              buildNumber: '5',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Privacy Notice'));
      await tester.pump();

      expect(launcher.launches, [
        (
          'https://civicvoice.eraaxis.com/privacy',
          PreferredLaunchMode.inAppBrowserView,
        ),
      ]);
    },
  );
}
