import 'package:civic_voice/core/theme/app_scroll_behavior.dart';
import 'package:civic_voice/core/theme/app_theme.dart';
import 'package:civic_voice/widgets/collapsible_list_header.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// The Ministry pages: a header that hides on the way down, over a list.
Future<ScrollController> _pump(WidgetTester tester, double content) async {
  tester.view.physicalSize = const Size(400, 600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final controller = ScrollController();
  addTearDown(controller.dispose);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      scrollBehavior: const AppScrollBehavior(),
      home: Scaffold(
        body: CollapsibleListHeader(
          header: const SizedBox(height: 80, child: Text('Filters')),
          child: ListView(
            controller: controller,
            padding: EdgeInsets.zero,
            children: [
              SizedBox(height: content - 40),
              const SizedBox(height: 40, child: Text('Last')),
            ],
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return controller;
}

Future<void> _scrollDown(WidgetTester tester) async {
  await tester.drag(find.byType(ListView), const Offset(0, -300));
  await tester.pumpAndSettle();
}

void main() {
  // The viewport under the header is 520 high.
  final platforms = TargetPlatformVariant({
    TargetPlatform.android,
    TargetPlatform.iOS,
  });

  // Shorter past the screen than the header is high, and just over it: hiding
  // the header would leave nothing to scroll and jump back to the top.
  for (final over in [20.0, 60.0, 82.0]) {
    testWidgets('the end of a list $over past the screen can be read', (
      tester,
    ) async {
      final controller = await _pump(tester, 520 + over);
      await _scrollDown(tester);
      expect(controller.offset, greaterThan(0), reason: 'snapped to the top');
      expect(
        tester.getBottomLeft(find.text('Last')).dy,
        lessThanOrEqualTo(600),
      );
      // Again, as someone trying a second time would.
      await _scrollDown(tester);
      expect(
        tester.getBottomLeft(find.text('Last')).dy,
        lessThanOrEqualTo(600),
      );
    }, variant: platforms);
  }

  // Longer, so the header does hide. A finger moves in many small steps and is
  // still down when the list runs out; on letting go the list glides back.
  for (final over in [90.0, 120.0, 200.0]) {
    testWidgets('letting go past the end of a list $over over keeps the end', (
      tester,
    ) async {
      await _pump(tester, 520 + over);
      double open() => tester
          .getSize(find.byKey(const ValueKey('collapsible_header')))
          .height;
      for (var swipe = 0; swipe < 3; swipe++) {
        final finger = await tester.startGesture(const Offset(200, 400));
        for (var step = 0; step < 14; step++) {
          await finger.moveBy(const Offset(0, -20));
          await tester.pump(const Duration(milliseconds: 16));
        }
        await tester.pump(const Duration(milliseconds: 200));
        await finger.up();
        await tester.pumpAndSettle();
        expect(open(), 0);
        expect(
          tester.getBottomLeft(find.text('Last')).dy,
          moreOrLessEquals(600, epsilon: 1),
        );
      }
      // Scrolling up on purpose still brings the header back.
      await tester.drag(find.byType(ListView), const Offset(0, 100));
      await tester.pumpAndSettle();
      expect(open(), 80);
    }, variant: platforms);
  }

  testWidgets('a long list still hides the header and brings it back', (
    tester,
  ) async {
    final controller = await _pump(tester, 1600);
    double open() =>
        tester.getSize(find.byKey(const ValueKey('collapsible_header'))).height;
    await _scrollDown(tester);
    expect(open(), 0);
    expect(controller.offset, greaterThan(0));
    await tester.drag(find.byType(ListView), const Offset(0, 100));
    await tester.pumpAndSettle();
    expect(open(), 80);
  }, variant: platforms);
}
