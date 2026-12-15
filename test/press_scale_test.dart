import 'package:civic_voice/core/widgets/press_scale.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

double _scale(WidgetTester tester) =>
    tester.widget<AnimatedScale>(find.byType(AnimatedScale)).scale;

Widget _app({bool enabled = true, bool reduceMotion = false, VoidCallback? onPressed}) {
  return MaterialApp(
    home: MediaQuery(
      data: MediaQueryData(disableAnimations: reduceMotion),
      child: Scaffold(
        body: ListView(
          children: [
            const SizedBox(height: 100),
            Center(
              child: PressScale(
                child: FilledButton(onPressed: enabled ? (onPressed ?? () {}) : null, child: const Text('Submit')),
              ),
            ),
            const SizedBox(height: 2000),
          ],
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('shrinks on pointer-down, before release, and lets go on release', (tester) async {
    var taps = 0;
    await tester.pumpWidget(_app(onPressed: () => taps++));
    final gesture = await tester.startGesture(tester.getCenter(find.text('Submit')));
    await tester.pump();
    expect(_scale(tester), 0.97);
    expect(tester.widget<AnimatedScale>(find.byType(AnimatedScale)).duration, const Duration(milliseconds: 80));
    await gesture.up();
    await tester.pump();
    expect(_scale(tester), 1.0);
    expect(tester.widget<AnimatedScale>(find.byType(AnimatedScale)).duration, const Duration(milliseconds: 150));
    await tester.pumpAndSettle();
    expect(taps, 1);
  });

  testWidgets('lets go as soon as the touch turns into a scroll', (tester) async {
    var taps = 0;
    await tester.pumpWidget(_app(onPressed: () => taps++));
    final gesture = await tester.startGesture(tester.getCenter(find.text('Submit')));
    await tester.pump();
    expect(_scale(tester), 0.97);
    await gesture.moveBy(const Offset(0, -40));
    await tester.pump();
    expect(_scale(tester), 1.0);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(taps, 0);
  });

  testWidgets('keeps still when disabled or under reduced motion', (tester) async {
    await tester.pumpWidget(_app(enabled: false));
    var gesture = await tester.startGesture(tester.getCenter(find.text('Submit')));
    await tester.pump();
    expect(_scale(tester), 1.0);
    await gesture.up();

    await tester.pumpWidget(_app(reduceMotion: true));
    gesture = await tester.startGesture(tester.getCenter(find.text('Submit')));
    await tester.pump();
    expect(_scale(tester), 1.0);
    await gesture.up();
  });
}
