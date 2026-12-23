import 'package:civic_voice/core/theme/app_theme.dart';
import 'package:civic_voice/widgets/contact_actions.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:url_launcher_platform_interface/link.dart';
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';

class _Launcher extends UrlLauncherPlatform {
  _Launcher(this.answer);

  /// What the device says; null throws, as one without the app does.
  final bool? answer;
  final opened = <String>[];

  @override
  LinkDelegate? get linkDelegate => null;

  @override
  Future<bool> launchUrl(String url, LaunchOptions options) async {
    opened.add(url);
    return answer ?? (throw StateError('no app for $url'));
  }
}

/// Message and Call beside officers, crews and citizens, for every role.
void main() {
  Future<_Launcher> show(
    WidgetTester tester, {
    bool? answer = true,
    String? phone = '+233 24 555 0101',
  }) async {
    final original = UrlLauncherPlatform.instance;
    final launcher = _Launcher(answer);
    UrlLauncherPlatform.instance = launcher;
    addTearDown(() => UrlLauncherPlatform.instance = original);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: ContactActions(name: 'Sample Officer', phone: phone),
        ),
      ),
    );
    return launcher;
  }

  testWidgets('Call and Message open the number without its spaces', (
    tester,
  ) async {
    final launcher = await show(tester);
    await tester.tap(find.byTooltip('Call Sample Officer'));
    await tester.tap(find.byTooltip('Message Sample Officer'));
    await tester.pumpAndSettle();
    expect(launcher.opened, ['tel:+233245550101', 'sms:+233245550101']);
    expect(find.textContaining('Could not open'), findsNothing);
  });

  for (final answer in [false, null]) {
    testWidgets('a device that cannot call says so answer=$answer', (
      tester,
    ) async {
      await show(tester, answer: answer);
      await tester.tap(find.byTooltip('Call Sample Officer'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(tester.takeException(), isNull);
      expect(find.text('Could not open tel on this device.'), findsOneWidget);
      await tester.pumpAndSettle(const Duration(seconds: 10));
    });
  }

  testWidgets('no number means no buttons', (tester) async {
    for (final phone in [null, '', 'Not recorded']) {
      await show(tester, phone: phone);
      expect(find.byType(IconButton), findsNothing);
    }
  });
}
