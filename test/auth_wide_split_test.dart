import 'package:civic_voice/core/theme/app_theme.dart';
import 'package:civic_voice/features/authentication/screens/forgot_password_screen.dart';
import 'package:civic_voice/features/authentication/screens/login_screen.dart';
import 'package:civic_voice/features/authentication/screens/otp_verification_screen.dart';
import 'package:civic_voice/features/authentication/screens/registration_screen.dart';
import 'package:flutter/gestures.dart';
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

  testWidgets('wide auth is a card in the middle of the photo', (tester) async {
    await pumpAt(tester, 1440);
    expect(tester.getSize(find.byType(AuthIllustrationHero)).width, 1440);
    final card = tester.getRect(find.byKey(const ValueKey('auth-wide-card')));
    expect(card.center.dx, 720);
    expect(find.byType(AuthBrandMark), findsOne);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a wide card stays above the keyboard and scrolls', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    tester.view.viewInsets = const FakeViewPadding(bottom: 360);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: RegistrationScreen(onBack: () {}),
      ),
    );
    await tester.pump();
    final card = tester.getRect(find.byKey(const ValueKey('auth-wide-card')));
    expect(card.bottom, lessThanOrEqualTo(800 - 360));
    expect(tester.takeException(), isNull);
  });

  testWidgets('tablet and phone auth keep their layout', (tester) async {
    for (final width in [390.0, 820.0]) {
      await pumpAt(tester, width);
      expect(find.byKey(const ValueKey('auth-wide')), findsNothing);
    }
  });

  for (final (name, screen) in [
    ('Login', LoginScreen(onBack: () {})),
    ('Create Account', RegistrationScreen(onBack: () {})),
  ]) {
    testWidgets('wide $name keeps the flag photo full screen behind the form', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(theme: AppTheme.light, home: screen));
      await tester.pump();
      expect(find.byKey(const ValueKey('auth-wide')), findsOne);
      expect(tester.getRect(find.byType(AuthIllustrationHero)).width, 1440);
      final card = tester.getRect(find.byKey(const ValueKey('auth-wide-card')));
      expect(card.width, lessThan(1440 / 2));
      expect(card.center, const Offset(720, 450));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('the SMS-delayed code is a tap-to-dial link', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: OtpVerificationScreen(
          phoneNumber: '0554624062',
          purpose: OtpPurpose.registration,
          onVerify: (_) async => true,
          expiresAt: DateTime.now().add(const Duration(minutes: 10)),
        ),
      ),
    );
    await tester.pump();
    final text = tester.widget<Text>(
      find.descendant(
        of: find.byKey(const ValueKey('otp-ussd-fallback')),
        matching: find.byType(Text),
      ),
    );
    final spans = <InlineSpan>[];
    text.textSpan!.visitChildren((span) {
      spans.add(span);
      return true;
    });
    final link = spans.whereType<TextSpan>().singleWhere(
      (span) => span.recognizer != null,
    );
    expect(link.text, '*920*331#');
    expect(link.recognizer, isA<TapGestureRecognizer>());
  });
}
