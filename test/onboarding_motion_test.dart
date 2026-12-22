import 'package:civic_voice/core/theme/app_theme.dart';
import 'package:civic_voice/features/authentication/screens/welcome_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _welcome({bool reduceMotion = false}) {
  return MaterialApp(
    theme: AppTheme.light,
    home: Builder(
      builder: (context) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: reduceMotion),
        child: WelcomeScreen(
          onGetStarted: () {},
          onContinueAsGuest: () {},
          onLogin: () {},
        ),
      ),
    ),
  );
}

Finder _next() => find.widgetWithText(FilledButton, 'Next');

void main() {
  testWidgets('rapid Next taps advance one page each and never overshoot', (
    tester,
  ) async {
    await tester.pumpWidget(_welcome());
    await tester.pumpAndSettle();

    await tester.tap(_next());
    await tester.pump(const Duration(milliseconds: 60));
    await tester.tap(_next(), warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 60));
    await tester.tap(_next(), warnIfMissed: false);
    await tester.pumpAndSettle();

    expect(find.text('Resolve.'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Get Started'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('no Previous button; swiping back returns to Report', (
    tester,
  ) async {
    await tester.pumpWidget(_welcome());
    await tester.pumpAndSettle();
    expect(find.text('Previous'), findsNothing);

    await tester.tap(_next());
    await tester.pumpAndSettle();
    expect(find.text('Track.'), findsOneWidget);
    expect(find.text('Previous'), findsNothing);

    await tester.fling(find.byType(PageView), const Offset(400, 0), 1000);
    await tester.pumpAndSettle();
    expect(find.text('Report.'), findsOneWidget);
  });

  testWidgets('picture, dots and Next stay put between pages', (tester) async {
    await tester.pumpWidget(_welcome());
    await tester.pumpAndSettle();
    final art = find.byKey(const ValueKey('onboarding-artwork'));
    final reportArt = tester.getRect(art);
    final reportNext = tester.getRect(_next());

    await tester.tap(_next());
    await tester.pumpAndSettle();

    expect(tester.getRect(art), reportArt);
    expect(tester.getRect(_next()), reportNext);
  });

  testWidgets('Next fades fully out before Get Started fades in', (
    tester,
  ) async {
    await tester.pumpWidget(_welcome());
    await tester.pumpAndSettle();
    await tester.tap(_next());
    await tester.pumpAndSettle();
    await tester.tap(_next());
    // Mid-way through the swap the two labels never show together.
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 25));
      final next = find.text('Next');
      final started = find.text('Get Started');
      if (next.evaluate().isNotEmpty && started.evaluate().isNotEmpty) {
        double opacityOf(Finder f) {
          var o = 1.0;
          for (final fade in tester.widgetList<FadeTransition>(
            find.ancestor(of: f, matching: find.byType(FadeTransition)),
          )) {
            o *= fade.opacity.value;
          }
          return o;
        }

        expect(
          opacityOf(next) == 0 || opacityOf(started) == 0,
          isTrue,
          reason: 'Next and Get Started overlapped at ${(i + 1) * 25} ms',
        );
      }
    }
    await tester.pumpAndSettle();
    expect(find.widgetWithText(FilledButton, 'Get Started'), findsOneWidget);
  });

  testWidgets('Skip travels to the final slide with its actions', (
    tester,
  ) async {
    await tester.pumpWidget(_welcome());
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(TextButton, 'Skip'));
    await tester.pumpAndSettle();

    expect(find.text('Resolve.'), findsOneWidget);
    expect(
      find.widgetWithText(TextButton, 'Continue as Guest'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('reduced motion jumps between slides without animating', (
    tester,
  ) async {
    await tester.pumpWidget(_welcome(reduceMotion: true));
    await tester.pumpAndSettle();

    await tester.tap(_next());
    await tester.pump();
    // No page animation runs: one frame later Track is already centred.
    final screenCentre = tester.getSize(find.byType(Scaffold)).width / 2;
    expect(
      tester.getCenter(find.text('Track.')).dx,
      moreOrLessEquals(screenCentre, epsilon: 1),
    );

    await tester.tap(find.widgetWithText(TextButton, 'Skip'));
    await tester.pumpAndSettle();
    expect(find.text('Resolve.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
