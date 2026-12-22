import 'package:civic_voice/core/navigation/tab_route.dart';
import 'package:civic_voice/core/theme/app_theme.dart';
import 'package:civic_voice/features/municipal/widgets/municipal_scaffold.dart';
import 'package:civic_voice/widgets/nav_selected_pill.dart';
import 'package:civic_voice/widgets/unread_dot_badge.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _page(BuildContext context, MunicipalTab tab) => MunicipalScaffold(
  selectedTab: tab,
  body: Center(child: Text('Page ${tab.label}')),
  onTabSelected: (next) {
    if (next == tab) return;
    Navigator.of(
      context,
    ).pushReplacement(tabRoute<void>(context, (c) => _page(c, next)));
  },
);

double _pillOpen(WidgetTester tester, MunicipalTab tab) {
  final pill = find
      .byWidgetPredicate((w) => w is NavPillIcon && w.id == tab)
      .last;
  final transform = tester.widget<Transform>(
    find.descendant(of: pill, matching: find.byType(Transform)).first,
  );
  return (transform.transform.storage[0] - 0.3) / 0.7;
}

void main() {
  setUp(NavPillIcon.reset);

  testWidgets('switching tabs keeps the bar still and grows the new pill', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Builder(builder: (c) => _page(c, MunicipalTab.dashboard)),
      ),
    );
    await tester.pumpAndSettle();
    final rest = tester.getRect(find.text('Inbox').last);
    expect(_pillOpen(tester, MunicipalTab.dashboard), closeTo(1, 0.01));

    await tester.tap(find.text('Inbox').last);
    await tester.pump();
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 40));
      // The bar flies over the page transition at its own place: every
      // bar label drawn during the switch sits exactly where it was.
      for (final label in find.text('Inbox').evaluate()) {
        final box = label.renderObject! as RenderBox;
        final rect = box.localToGlobal(Offset.zero) & box.size;
        expect(rect.top, closeTo(rest.top, 0.5));
        expect(rect.left, closeTo(rest.left, 0.5));
        expect(rect.height, closeTo(rest.height, 0.5));
      }
    }
    await tester.pumpAndSettle();
    expect(find.text('Page Inbox'), findsOneWidget);
    expect(_pillOpen(tester, MunicipalTab.inbox), closeTo(1, 0.01));
    expect(_pillOpen(tester, MunicipalTab.dashboard), closeTo(0, 0.01));
  });

  testWidgets('the new pill grows rather than appearing at once', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Builder(builder: (c) => _page(c, MunicipalTab.dashboard)),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Inbox').last);
    await tester.pump();
    // The grow starts on the first frame after the switch.
    await tester.pump(const Duration(milliseconds: 16));
    await tester.pump(const Duration(milliseconds: 60));
    final mid = _pillOpen(tester, MunicipalTab.inbox);
    expect(mid, greaterThan(0));
    expect(mid, lessThan(1));
    await tester.pumpAndSettle();
  });

  testWidgets(
    'a slow frame while the next page builds does not skip the grow',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Builder(builder: (c) => _page(c, MunicipalTab.dashboard)),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Inbox').last);
      await tester.pump();
      // Each frame takes longer than the whole 240 ms grow.
      final seen = <double>[];
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 300));
        seen.add(_pillOpen(tester, MunicipalTab.inbox));
      }
      expect(seen.first, closeTo(0, 0.01));
      expect(
        seen.where((open) => open > 0.02 && open < 0.98).length,
        greaterThanOrEqualTo(5),
      );
      expect(seen.last, closeTo(1, 0.01));
    },
  );

  testWidgets('reduced motion shows the new pill open at once', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: true),
          child: child!,
        ),
        home: Builder(builder: (c) => _page(c, MunicipalTab.dashboard)),
      ),
    );
    await tester.tap(find.text('Inbox').last);
    await tester.pump();
    await tester.pump();
    expect(_pillOpen(tester, MunicipalTab.inbox), closeTo(1, 0.01));
  });

  testWidgets('an unread dot on a new bar shows at once, and pops only when '
      'it appears', (tester) async {
    double dotOpacity() => tester
        .widget<Opacity>(
          find.descendant(
            of: find.byType(UnreadDotBadge),
            matching: find.byType(Opacity),
          ),
        )
        .opacity;
    Widget badge(bool show) => MaterialApp(
      theme: AppTheme.light,
      home: Center(
        child: UnreadDotBadge(show: show, child: const Icon(Icons.inbox)),
      ),
    );
    await tester.pumpWidget(badge(true));
    expect(dotOpacity(), 1);

    await tester.pumpWidget(badge(false));
    await tester.pumpWidget(badge(true));
    expect(dotOpacity(), lessThan(1));
    await tester.pumpAndSettle();
    expect(dotOpacity(), 1);
  });
}
