import 'package:civic_voice/core/theme/app_theme.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _app({required bool reduced, required TargetPlatform platform}) =>
    MaterialApp(
      theme: AppTheme.light.copyWith(platform: platform),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: reduced),
        child: child!,
      ),
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) =>
                      const Scaffold(body: Center(child: Text('Detail'))),
                ),
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );

void main() {
  testWidgets('iOS pages slide in and swipe back from the edge', (
    tester,
  ) async {
    await tester.pumpWidget(_app(reduced: false, platform: TargetPlatform.iOS));
    await tester.tap(find.text('Open'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    // Mid-push the new page is still sliding in from the right.
    expect(tester.getTopLeft(find.text('Detail')).dx, greaterThan(400));
    await tester.pumpAndSettle();
    expect(find.text('Detail'), findsOneWidget);

    final gesture = await tester.startGesture(const Offset(5, 300));
    await gesture.moveBy(const Offset(400, 0));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();
    expect(find.text('Detail'), findsNothing);
    expect(find.text('Open'), findsOneWidget);
  });

  testWidgets('iOS pages cross-fade without sliding under reduced motion', (
    tester,
  ) async {
    await tester.pumpWidget(_app(reduced: true, platform: TargetPlatform.iOS));
    final centre = tester.getCenter(find.text('Open')).dx;
    await tester.tap(find.text('Open'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.getCenter(find.text('Detail')).dx, closeTo(centre, 1));
    expect(find.byType(CupertinoPageTransition), findsNothing);
    await tester.pumpAndSettle();
  });

  testWidgets('Android keeps Fade-Forwards', (tester) async {
    await tester.pumpWidget(
      _app(reduced: false, platform: TargetPlatform.android),
    );
    await tester.tap(find.text('Open'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(CupertinoPageTransition), findsNothing);
    await tester.pumpAndSettle();
    expect(find.text('Detail'), findsOneWidget);
  });
}
