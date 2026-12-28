import 'dart:async';
import 'dart:math' as math;

import 'package:civic_voice/core/theme/app_theme.dart';
import 'package:civic_voice/core/widgets/ghana_refresh_indicator.dart';
import 'package:civic_voice/services/app_cache_service.dart';
import 'package:civic_voice/services/app_haptics.dart';
import 'package:civic_voice/widgets/collapsible_list_header.dart';
import 'package:custom_refresh_indicator/custom_refresh_indicator.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _maxPull = GhanaRefreshIndicator.indicatorHeight * 1.5;

class _Harness {
  _Harness(this.tester);
  final WidgetTester tester;
  int refreshes = 0;
  final scroll = ScrollController();

  Future<void> pump({bool reduceMotion = false, bool header = false}) async {
    final list = ListView.builder(
      controller: scroll,
      physics: const AlwaysScrollableScrollPhysics(),
      itemCount: 60,
      itemBuilder: (_, i) => SizedBox(height: 56, child: Text('Row $i')),
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light.copyWith(platform: defaultTargetPlatform),
        home: MediaQuery(
          data: MediaQueryData(disableAnimations: reduceMotion),
          child: Scaffold(
            body: GhanaRefreshIndicator(
              onRefresh: () async => refreshes++,
              child: header
                  ? CollapsibleListHeader(
                      header: const SizedBox(height: 60, child: Text('Chips')),
                      child: list,
                    )
                  : list,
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

  group('haptic', () {
    late int pulses;
    Future<_Harness> start(WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({});
      await AppCacheService.instance.initialize();
      AppHaptics.resetForTest();
      pulses = 0;
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'HapticFeedback.vibrate') pulses++;
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
      );
      final h = _Harness(tester);
      await h.pump();
      return h;
    }

    testWidgets('one pulse when the pull is far enough, none on release', (
      tester,
    ) async {
      final h = await start(tester);
      final g = await h.grab();
      await h.move(g, 60);
      expect(pulses, 0);
      await h.move(g, 200);
      expect(pulses, 1);
      await g.up();
      await tester.pumpAndSettle();
      expect(h.refreshes, 1);
      expect(pulses, 1);
    }, variant: platforms);

    testWidgets('silent for a short pull and for a refresh by code', (
      tester,
    ) async {
      final h = await start(tester);
      final g = await h.grab();
      await h.move(g, 60);
      await g.up();
      await tester.pumpAndSettle();
      final refresh = tester
          .state<CustomRefreshIndicatorState>(
            find.byType(CustomRefreshIndicator),
          )
          .refresh();
      await tester.pumpAndSettle();
      await refresh;
      expect(h.refreshes, 1);
      expect(pulses, 0);
    }, variant: platforms);

    testWidgets('silent when haptic feedback is off', (tester) async {
      final h = await start(tester);
      await AppCacheService.instance.setHapticFeedbackEnabled(false);
      final g = await h.grab();
      await h.move(g, 260);
      expect(h.controller.isArmed, isTrue);
      expect(pulses, 0);
      await g.up();
      await tester.pumpAndSettle();
    }, variant: platforms);
  });

  group('letting go and pulling again', () {
    const panel = ValueKey('ghana-refresh-panel');
    double height(WidgetTester tester) => find.byKey(panel).evaluate().isEmpty
        ? 0
        : tester.getSize(find.byKey(panel)).height;

    testWidgets('the panel keeps following past the threshold, both ways', (
      tester,
    ) async {
      final h = _Harness(tester);
      await h.pump();
      final g = await h.grab();
      await h.move(g, 260);
      final open = height(tester);
      expect(open, greaterThan(GhanaRefreshIndicator.indicatorHeight));
      await h.move(g, -20, steps: 2);
      expect(height(tester), lessThan(open));
      await g.up();
      await tester.pumpAndSettle();
      expect(h.refreshes, 1);
    }, variant: platforms);

    testWidgets('a small pull settles softly, not at once', (tester) async {
      final h = _Harness(tester);
      await h.pump();
      final g = await h.grab();
      await h.move(g, 60);
      final open = height(tester);
      await g.up();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(height(tester), inExclusiveRange(0, open));
      await tester.pumpAndSettle();
      expect(height(tester), 0);
      expect(h.refreshes, 0);
    }, variant: platforms);

    testWidgets('it can be caught on the way back, from where it got to', (
      tester,
    ) async {
      final h = _Harness(tester);
      await h.pump();
      var g = await h.grab();
      await h.move(g, 120);
      await g.up();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      expect(h.controller.isIdle, isTrue, reason: 'ready for the next pull');

      g = await h.grab();
      // Past the touch slop, a few pixels of pull.
      await g.moveBy(const Offset(0, 24));
      await tester.pump();
      final caught = height(tester);
      expect(caught, greaterThan(20), reason: 'not from nothing again');
      // It stays under the finger instead of carrying on closing.
      await tester.pump(const Duration(milliseconds: 500));
      expect(height(tester), caught);
      await h.move(g, 200);
      expect(h.controller.isArmed, isTrue);
      await g.up();
      await tester.pumpAndSettle();
      expect(h.refreshes, 1);
    }, variant: platforms);

    Future<void> pullTwice(
      WidgetTester tester, {
      bool header = false,
      bool reduceMotion = false,
    }) async {
      final h = _Harness(tester);
      await h.pump(header: header, reduceMotion: reduceMotion);
      final g = await h.grab();
      for (var round = 0; round < 3; round++) {
        await h.move(g, 160);
        expect(height(tester), greaterThan(40), reason: 'round $round');
        // Past where it started: the list scrolls a little.
        await h.move(g, -260);
        expect(h.scroll.offset, greaterThan(10));
        await tester.pump(const Duration(milliseconds: 500));
        expect(height(tester), 0);
        // Back to where the hold began, and a little further.
        await h.move(g, 130);
        expect(h.scroll.offset, 0, reason: 'stops at the top');
      }
      expect(h.refreshes, 0);
      await h.move(g, 260);
      expect(h.controller.isArmed, isTrue);
      await g.up();
      await tester.pumpAndSettle();
      expect(h.refreshes, 1);
      expect(h.scroll.offset, 0);
    }

    testWidgets('one hold can pull, send it back and pull again', (
      tester,
    ) async {
      await pullTwice(tester);
    }, variant: platforms);

    testWidgets('so it can under a header that hides', (tester) async {
      await pullTwice(tester, header: true);
    }, variant: platforms);

    testWidgets('so it can with reduced motion', (tester) async {
      await pullTwice(tester, reduceMotion: true);
    }, variant: platforms);

    testWidgets('a scroll that reaches the top does not open the panel', (
      tester,
    ) async {
      final h = _Harness(tester);
      await h.pump();
      // After a pull was given back in an earlier hold.
      var g = await h.grab();
      await h.move(g, 100);
      await h.move(g, -300);
      await g.up();
      await tester.pumpAndSettle();
      expect(h.scroll.offset, greaterThan(50));
      g = await h.grab();
      await h.move(g, 500);
      expect(height(tester), 0);
      await g.up();
      await tester.pumpAndSettle();
      expect(h.refreshes, 0);
      expect(h.scroll.offset, 0);
    }, variant: platforms);

    testWidgets('a new pull works as soon as a refresh is done', (
      tester,
    ) async {
      final h = _Harness(tester);
      await h.pump();
      var g = await h.grab();
      await h.move(g, 260);
      await g.up();
      // Settle (200 ms) and the refresh, not the flag bar leaving.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 220));
      await tester.pump(const Duration(milliseconds: 16));
      expect(h.refreshes, 1);
      expect(h.controller.isIdle, isTrue);
      g = await h.grab();
      await h.move(g, 260);
      await g.up();
      await tester.pumpAndSettle();
      expect(h.refreshes, 2);
    }, variant: platforms);
  });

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

  Iterable<CustomPaint> stars(WidgetTester tester) => tester
      .widgetList<CustomPaint>(
        find.descendant(
          of: find.byType(CustomRefreshIndicator),
          matching: find.byType(CustomPaint),
        ),
      )
      .where((p) => p.painter.runtimeType.toString() == '_StarPainter');

  double starTurn(WidgetTester tester) {
    final star = find
        .descendant(
          of: find.byType(CustomRefreshIndicator),
          matching: find.byType(CustomPaint),
        )
        .evaluate()
        .firstWhere(
          (e) =>
              (e.widget as CustomPaint).painter.runtimeType.toString() ==
              '_StarPainter',
        );
    final turn = star
        .findAncestorWidgetOfExactType<Transform>()!
        .transform
        .getRotation();
    return math.atan2(turn.entry(1, 0), turn.entry(0, 0));
  }

  testWidgets('a pull opens the dark panel with the green star, no logo', (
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
    expect(stars(tester), hasLength(1));
    // The flag bar waits for the release.
    expect(find.byKey(const ValueKey('ghana-refresh-bar')), findsNothing);
    expect(
      find.descendant(of: indicator, matching: find.byType(Image)),
      findsNothing,
    );
    await g.up();
    await tester.pumpAndSettle();
  });

  testWidgets('the star turns with the finger', (tester) async {
    final h = _Harness(tester);
    await h.pump();
    final g = await h.grab();
    await h.move(g, 30);
    final early = starTurn(tester);
    await h.move(g, 30);
    final later = starTurn(tester);
    expect(later.abs(), greaterThan(early.abs()));
    await g.up();
    await tester.pumpAndSettle();
  });

  testWidgets('on release the content eases back while the star spins, and '
      'the flag bar runs pinned under the top bar until done', (tester) async {
    final done = Completer<void>();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light.copyWith(platform: defaultTargetPlatform),
        home: Scaffold(
          body: GhanaRefreshIndicator(
            onRefresh: () => done.future,
            child: ListView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              itemCount: 60,
              itemBuilder: (_, i) =>
                  SizedBox(height: 56, child: Text('Row $i')),
            ),
          ),
        ),
      ),
    );
    double offset() => tester
        .widget<Transform>(find.byKey(const ValueKey('ghana-refresh-content')))
        .transform
        .getTranslation()
        .y;
    final bar = find.byKey(const ValueKey('ghana-refresh-bar'));
    final g = await tester.startGesture(
      tester.getCenter(find.byType(ListView)),
    );
    for (var i = 0; i < 20; i++) {
      await g.moveBy(const Offset(0, 13));
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(bar, findsNothing);
    await g.up();
    // Settle, then the return: sample every frame.
    final steps = <double>[];
    final turns = <double>[];
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      steps.add(offset());
      if (stars(tester).isNotEmpty) turns.add(starTurn(tester));
    }
    expect(offset(), 0, reason: 'content is back under the top bar');
    var biggest = 0.0;
    for (var i = 1; i < steps.length; i++) {
      biggest = math.max(biggest, steps[i - 1] - steps[i]);
    }
    expect(biggest, lessThan(GhanaRefreshIndicator.indicatorHeight / 3));
    expect(steps.where((y) => y > 0 && y < 70).length, greaterThan(4));
    // The star kept turning while the panel closed over it.
    expect(turns.toSet().length, greaterThan(3));
    // The bar runs pinned at the top while the refresh is still going.
    expect(bar, findsOneWidget);
    expect(tester.getTopLeft(bar).dy, 0);
    expect(tester.getSize(bar).height, 4);
    // Never see-through: no Opacity between the bar and the page.
    expect(
      find.ancestor(of: bar, matching: find.byType(Opacity)),
      findsNothing,
    );
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.getTopLeft(bar).dy, 0);

    done.complete();
    await tester.pumpAndSettle();
    expect(bar, findsNothing);
    expect(offset(), 0);
  });
}
