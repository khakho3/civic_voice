import 'package:civic_voice/core/theme/app_theme.dart';
import 'package:civic_voice/features/authentication/screens/forgot_password_screen.dart';
import 'package:civic_voice/features/authentication/widgets/auth_presentation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> pumpAt(WidgetTester tester, double width) async {
    tester.view.physicalSize = Size(width, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: ForgotPasswordScreen(
          onBack: () {},
          onBackToLogin: () {},
          onSendCode: (_) {},
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('wide auth shows the photo beside a form column', (tester) async {
    await pumpAt(tester, 1440);
    expect(find.byKey(const ValueKey('auth-wide-split')), findsOne);
    expect(find.byType(AuthIllustrationHero), findsOne);
    final hero = tester.getRect(find.byType(AuthIllustrationHero));
    expect(hero.width, 1440 - AuthScreenLayout.wideFormColumnWidth);
    expect(tester.takeException(), isNull);
  });

  testWidgets('tablet and phone auth keep their layout', (tester) async {
    for (final width in [390.0, 820.0]) {
      await pumpAt(tester, width);
      expect(find.byKey(const ValueKey('auth-wide-split')), findsNothing);
    }
  });
}
