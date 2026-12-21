import 'dart:math' as math;

import 'package:civic_voice/core/theme/app_theme.dart';
import 'package:civic_voice/core/widgets/ghana_refresh_indicator.dart';
import 'package:custom_refresh_indicator/custom_refresh_indicator.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _maxPull = GhanaRefreshIndicator.indicatorHeight * 1.5;

class _Harness {
  _Harness(this.tester);
  final WidgetTester tester;
  int refreshes = 0;
  final scroll = ScrollController();

  Future<void> pump({bool reduceMotion = false}) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: MediaQuery(
          data: MediaQueryData(disableAnimations: reduceMotion),
          child: Scaffold(
            body: GhanaRefreshIndicator(
              onRefresh: () async => refreshes++,
              child: ListView.builder(
                controller: scroll,
                physics: const AlwaysScrollableScrollPhysics(),
                itemCount: 60,
                itemBuilder: (_, i) =>
                    SizedBox(height: 56, child: Text('Row $i')),
              ),
            ),
          ),
        ),
      ),
    );
  }

  IndicatorController get controller => tester
      .state<CustomRefreshIndicatorState>(find.byType(CustomRefreshIndicator))
      .controller;

  /// Moves in small steps, one frame each, like a slow finger.
  Future<void> move(TestGesture gesture, double dy, {int steps = 20}) async {
    for (var i = 0; i < steps; i++) {
      await gesture.moveBy(Offset(0, dy / steps));
      await tester.pump(const Duration(milliseconds: 16));
    }
  }

  Future<TestGesture> grab() =>
      tester.startGesture(tester.getCenter(find.byType(ListView)));
}

void main() {
  group('rubber band', () {
    test('starts 1:1, approaches the cap, and inverts exactly', () {
      final early = GhanaPullPhysics.pullForFinger(4, _maxPull);
      expect(early, closeTo(4, 0.1));
      expect(
        GhanaPullPhysics.pullForFinger(2000, _maxPull),
        lessThan(_maxPull),
      );
      for (final finger in [0.0, 10.0, 80.0, 132.0, 300.0]) {
        final pull = GhanaPullPhysics.pullForFinger(finger, _maxPull);
        expect(
          GhanaPullPhysics.fingerForPull(pull, _maxPull),
          closeTo(finger, 0.5),
        );
      }
      // Threshold (80px of pull) needs about 132px of finger travel.
      expect(
        GhanaPullPhysics.fingerForPull(
          GhanaRefreshIndicator.indicatorHeight,
          _maxPull,
        ),
        closeTo(_maxPull * math.log(3), 0.5),
      );
    });
  });

  final platforms = TargetPlatformVariant(<TargetPlatform>{
    TargetPlatform.android,
    TargetPlatform.iOS,
  });
  {
    group('gesture', () {
      testWidgets('armed release refreshes exactly once', (tester) async {
        final h = _Harness(tester);
        await h.pump();
        final g = await h.grab();
        await h.move(g, 260);
        expect(h.controller.isArmed, isTrue);
        expect(h.scroll.offset, 0, reason: 'list holds; only content moves');
        await g.up();
        await tester.pumpAndSettle();
        expect(h.refreshes, 1);
        expect(h.controller.isIdle, isTrue);
      }, variant: platforms);

      testWidgets('slow return below threshold cancels without fetching', (
        tester,
      ) async {
        final h = _Harness(tester);
        await h.pump();
        final g = await h.grab();
        await h.move(g, 260);
        expect(h.controller.isArmed, isTrue);
        final armedValue = h.controller.value;

        // Ease back up slowly; the star must shrink continuously, not snap.
        var last = armedValue;
        for (var i = 0; i < 15; i++) {
          await h.move(g, -10, steps: 2);
          expect(h.controller.isCanceling, isFalse);
          expect(h.controller.value, lessThanOrEqualTo(last));
          last = h.controller.value;
        }
        expect(h.controller.isDragging, isTrue);
        expect(h.controller.value, lessThan(1.0));
        expect(h.controller.value, greaterThan(0.0));
        expect(h.scroll.offset, 0);

        await g.up();
        await tester.pumpAndSettle();
        expect(h.refreshes, 0);
        expect(h.controller.isIdle, isTrue);
      }, variant: platforms);

      testWidgets('re-crossing the threshold in one hold re-arms', (
        tester,
      ) async {
        final h = _Harness(tester);
        await h.pump();
        final g = await h.grab();
        await h.move(g, 260);
        await h.move(g, -140);
        expect(h.controller.isDragging, isTrue);
        await h.move(g, 160);
        expect(h.controller.isArmed, isTrue);
        await g.up();
        await tester.pumpAndSettle();
        expect(h.refreshes, 1);
      }, variant: platforms);

      testWidgets('giving back the whole pull hands over to normal scroll', (
        tester,
      ) async {
        final h = _Harness(tester);
        await h.pump();
        final g = await h.grab();
        await h.move(g, 100);
        expect(h.controller.value, greaterThan(0));
        await h.move(g, -300);
        expect(h.controller.value, 0);
        expect(h.scroll.offset, greaterThan(100));
        await g.up();
        await tester.pumpAndSettle();
        expect(h.refreshes, 0);
      }, variant: platforms);

      testWidgets('a fling into the top keeps the platform edge behavior', (
        tester,
      ) async {
        final h = _Harness(tester);
        await h.pump();
        h.scroll.jumpTo(600);
        await tester.pump();
        await tester.fling(find.byType(ListView), const Offset(0, 500), 3000);
        await tester.pumpAndSettle();
        expect(h.scroll.offset, 0);
        expect(h.refreshes, 0);
        expect(h.controller.isIdle, isTrue);
      }, variant: platforms);
    });
  }

  testWidgets('reduced motion: no spin, cancel lands in one frame', (
    tester,
  ) async {
    final h = _Harness(tester);
    await h.pump(reduceMotion: true);
    final g = await h.grab();
    await h.move(g, 60);
    final rotations = tester
        .widgetList<Transform>(
          find.descendant(
            of: find.byType(CustomRefreshIndicator),
            matching: find.byType(Transform),
          ),
        )
        .where((t) => t.transform.getRotation().entry(0, 1).abs() > 1e-6);
    expect(rotations, isEmpty);
    await g.up();
    await tester.pump();
    await tester.pump();
    expect(h.controller.isIdle, isTrue);
    expect(h.refreshes, 0);
  });

  testWidgets('a pull opens the dark panel with the CivicVoice mark', (
    tester,
  ) async {
    final h = _Harness(tester);
    await h.pump();
    final g = await h.grab();
    await h.move(g, 40);
    await tester.pump();
    final indicator = find.byType(CustomRefreshIndicator);
    expect(
      tester
          .widgetList<ColoredBox>(
            find.descendant(of: indicator, matching: find.byType(ColoredBox)),
          )
          .any((box) => box.color == const Color(0xFF121212)),
      isTrue,
    );
    expect(
      find.descendant(of: indicator, matching: find.byType(Image)),
      findsOneWidget,
    );
    await g.up();
    await tester.pumpAndSettle();
  });

  testWidgets('armed mark glows Ghana gold', (tester) async {
    final h = _Harness(tester);
    await h.pump();
    final g = await h.grab();
    await h.move(g, 260);
    await tester.pump(const Duration(milliseconds: 300));
    final boxes = tester.widgetList<DecoratedBox>(
      find.descendant(
        of: find.byType(CustomRefreshIndicator),
        matching: find.byType(DecoratedBox),
      ),
    );
    expect(
      boxes.any((d) {
        final shadows = (d.decoration as BoxDecoration?)?.boxShadow;
        return shadows != null &&
            shadows.isNotEmpty &&
            shadows.first.color.a > 0.4 &&
            shadows.first.color.withValues(alpha: 1) == AppColors.ghanaGold;
      }),
      isTrue,
    );
    await g.up();
    await tester.pumpAndSettle();
  });
}
