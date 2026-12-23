import 'dart:async';

import 'package:civic_voice/core/constants/app_assets.dart';
import 'package:civic_voice/widgets/launch_reveal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Finder mark() => find.image(const AssetImage(AppAssets.splashIcon));

  /// Runs [time] in ordinary frames; one slow frame would move it on less.
  Future<void> play(WidgetTester tester, Duration time) async {
    const frame = Duration(milliseconds: 10);
    for (var passed = Duration.zero; passed < time; passed += frame) {
      await tester.pump(frame);
    }
  }

  Widget app({required bool enabled, bool reduce = false}) => MediaQuery(
    data: MediaQueryData(disableAnimations: reduce),
    child: MaterialApp(
      home: LaunchReveal(enabled: enabled, child: const Text('Home')),
    ),
  );

  testWidgets('cold start: dips, grows, then gets out of the way', (
    tester,
  ) async {
    await tester.pumpWidget(app(enabled: true));
    expect(mark(), findsOneWidget);
    expect(find.text('Home'), findsOneWidget);
    // Dip: smaller than its starting size a moment in.
    await tester.pump(const Duration(milliseconds: 1));
    await play(tester, const Duration(milliseconds: 150));
    final dipped = tester.widget<Transform>(
      find.descendant(
        of: find.byKey(const ValueKey('launch-reveal')),
        matching: find.byType(Transform),
      ),
    );
    expect(dipped.transform.storage[0], lessThan(0.9));
    // While the mark grows and fades, the splash colour still covers the
    // app: the app only comes in once the mark has gone.
    await play(tester, const Duration(milliseconds: 200));
    final cover = tester.widget<ColoredBox>(
      find.descendant(
        of: find.byKey(const ValueKey('launch-reveal')),
        matching: find.byType(ColoredBox),
      ),
    );
    expect(cover.color.a, 1);
    // Whole thing is over well under a second.
    await play(tester, LaunchReveal.duration);
    await tester.pump(const Duration(milliseconds: 50));
    expect(mark(), findsNothing);
    expect(find.text('Home'), findsOneWidget);
  });

  double scale(WidgetTester tester) => tester
      .widget<Transform>(
        find.descendant(
          of: find.byKey(const ValueKey('launch-reveal')),
          matching: find.byType(Transform),
        ),
      )
      .transform
      .storage[0];

  Widget waiting(Future<void> firstFrame) => MaterialApp(
    home: LaunchReveal(
      enabled: true,
      firstFrame: firstFrame,
      child: const Text('Home'),
    ),
  );

  testWidgets('waits until the app is on the screen before it moves', (
    tester,
  ) async {
    final firstFrame = Completer<void>();
    await tester.pumpWidget(waiting(firstFrame.future));
    await tester.pump(const Duration(milliseconds: 900));
    expect(mark(), findsOneWidget);
    expect(scale(tester), 1);

    firstFrame.complete();
    await tester.pump();
    await play(tester, const Duration(milliseconds: 250));
    expect(scale(tester), lessThan(0.9));
    await play(tester, const Duration(milliseconds: 550));
    expect(mark(), findsNothing);
  });

  testWidgets('slow frames while the first screen loads do not skip it', (
    tester,
  ) async {
    await tester.pumpWidget(waiting(Future.value()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1));
    // One frame longer than the whole animation.
    await tester.pump(const Duration(milliseconds: 700));
    expect(mark(), findsOneWidget);
    expect(scale(tester), 1);
  });

  testWidgets('never keeps the app covered for more than two seconds', (
    tester,
  ) async {
    await tester.pumpWidget(waiting(Completer<void>().future));
    await tester.pump(LaunchReveal.limit);
    await tester.pump();
    expect(mark(), findsNothing);
    expect(find.text('Home'), findsOneWidget);
  });

  testWidgets('reduce motion: a short fade only', (tester) async {
    await tester.pumpWidget(app(enabled: true, reduce: true));
    await tester.pump(const Duration(milliseconds: 1));
    await play(tester, LaunchReveal.reducedDuration);
    await tester.pump(const Duration(milliseconds: 50));
    expect(mark(), findsNothing);
  });

  testWidgets('off outside a cold start', (tester) async {
    await tester.pumpWidget(app(enabled: false));
    expect(mark(), findsNothing);
  });
}
