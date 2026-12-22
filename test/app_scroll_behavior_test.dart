import 'package:civic_voice/core/theme/app_scroll_behavior.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Future<BuildContext> _pump(
  WidgetTester tester, {
  required TargetPlatform platform,
  bool reduceMotion = false,
}) async {
  late BuildContext captured;
  await tester.pumpWidget(
    MaterialApp(
      scrollBehavior: const AppScrollBehavior(),
      theme: ThemeData(platform: platform),
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: reduceMotion),
        child: Builder(
          builder: (context) {
            captured = context;
            return ListView(
              children: [for (var i = 0; i < 40; i++) Text('Row $i')],
            );
          },
        ),
      ),
    ),
  );
  return captured;
}

void main() {
  testWidgets('iOS lists bounce at the edge', (tester) async {
    final context = await _pump(tester, platform: TargetPlatform.iOS);
    expect(
      const AppScrollBehavior().getScrollPhysics(context),
      isA<BouncingScrollPhysics>(),
    );
    expect(find.byType(StretchingOverscrollIndicator), findsNothing);
  });

  testWidgets('Android lists stop at the edge and stretch', (tester) async {
    final context = await _pump(tester, platform: TargetPlatform.android);
    expect(
      const AppScrollBehavior().getScrollPhysics(context),
      isA<ClampingScrollPhysics>(),
    );
    expect(find.byType(StretchingOverscrollIndicator), findsOneWidget);
  });

  testWidgets('reduce motion drops the bounce and the stretch', (tester) async {
    for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
      final context = await _pump(
        tester,
        platform: platform,
        reduceMotion: true,
      );
      expect(
        const AppScrollBehavior().getScrollPhysics(context),
        isA<ClampingScrollPhysics>(),
      );
      expect(find.byType(StretchingOverscrollIndicator), findsNothing);
      expect(find.byType(GlowingOverscrollIndicator), findsNothing);
    }
  });

  testWidgets('a fling keeps moving after the finger lifts', (tester) async {
    await _pump(tester, platform: TargetPlatform.android);
    final position = tester
        .state<ScrollableState>(find.byType(Scrollable))
        .position;
    await tester.fling(find.byType(ListView), const Offset(0, -300), 2000);
    final afterLift = position.pixels;
    await tester.pumpAndSettle();
    expect(position.pixels, greaterThan(afterLift));
  });

  testWidgets('a second flick the same way adds to the first (Android)', (
    tester,
  ) async {
    Future<double> secondFlick({required bool pause}) async {
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        MaterialApp(
          scrollBehavior: const AppScrollBehavior(),
          theme: ThemeData(platform: TargetPlatform.android),
          home: ListView(
            children: [
              for (var i = 0; i < 2000; i++) const SizedBox(height: 60),
            ],
          ),
        ),
      );
      final list = find.byType(ListView);
      await tester.fling(list, const Offset(0, -200), 2000);
      await tester.pump(const Duration(milliseconds: 100));
      if (pause) await tester.pumpAndSettle();
      final position = tester
          .state<ScrollableState>(find.byType(Scrollable))
          .position;
      final from = position.pixels;
      await tester.fling(list, const Offset(0, -200), 2000);
      await tester.pumpAndSettle();
      return position.pixels - from;
    }

    final fromRest = await secondFlick(pause: true);
    final rolling = await secondFlick(pause: false);
    expect(rolling, greaterThan(fromRest * 1.5));
  });
}
