import 'package:civic_voice/core/constants/app_assets.dart';
import 'package:civic_voice/widgets/launch_reveal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Finder mark() => find.image(const AssetImage(AppAssets.splashIcon));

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
    await tester.pump(const Duration(milliseconds: 150));
    final dipped = tester.widget<Transform>(
      find.descendant(
        of: find.byKey(const ValueKey('launch-reveal')),
        matching: find.byType(Transform),
      ),
    );
    expect(dipped.transform.storage[0], lessThan(0.9));
    // While the mark grows and fades, the splash colour still covers the
    // app: the app only comes in once the mark has gone.
    await tester.pump(const Duration(milliseconds: 200));
    final cover = tester.widget<ColoredBox>(
      find.descendant(
        of: find.byKey(const ValueKey('launch-reveal')),
        matching: find.byType(ColoredBox),
      ),
    );
    expect(cover.color.a, 1);
    // Whole thing is over well under a second.
    await tester.pump(LaunchReveal.duration);
    await tester.pump(const Duration(milliseconds: 50));
    expect(mark(), findsNothing);
    expect(find.text('Home'), findsOneWidget);
  });

  testWidgets('reduce motion: a short fade only', (tester) async {
    await tester.pumpWidget(app(enabled: true, reduce: true));
    await tester.pump(const Duration(milliseconds: 1));
    await tester.pump(LaunchReveal.reducedDuration);
    await tester.pump(const Duration(milliseconds: 50));
    expect(mark(), findsNothing);
  });

  testWidgets('off outside a cold start', (tester) async {
    await tester.pumpWidget(app(enabled: false));
    expect(mark(), findsNothing);
  });
}
