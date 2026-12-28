import 'package:civic_voice/core/theme/app_scroll_behavior.dart';
import 'package:civic_voice/core/theme/app_theme.dart';
import 'package:civic_voice/core/widgets/ghana_refresh_indicator.dart';
import 'package:civic_voice/features/citizen/models/civic_report.dart';
import 'package:civic_voice/features/citizen/screens/citizen_reports_screen.dart';
import 'package:civic_voice/features/citizen/services/report_crud_service.dart';
import 'package:civic_voice/models/app_role.dart';
import 'package:civic_voice/services/app_cache_service.dart';
import 'package:civic_voice/services/mock_auth_service.dart';
import 'package:civic_voice/widgets/search_filter_list.dart';
import 'package:custom_refresh_indicator/custom_refresh_indicator.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A list whose search folds away, inside pull to refresh: the search always
/// comes back first and all the way, and only a pull with it open refreshes.
class _Page {
  _Page(this.tester);
  final WidgetTester tester;
  int refreshes = 0;
  late double open;

  Future<void> show({int rows = 40}) => pump(
    GhanaRefreshIndicator(
      onRefresh: () async => refreshes++,
      child: SearchFilterList(
        header: SearchFilterHeader(
          screenKey: 'search-pull',
          hintText: 'Search',
          query: '',
          onQueryChanged: (_) {},
          results: (_) => const [],
          filters: const SizedBox(height: 48, child: Text('Chips')),
        ),
        child: ListView.builder(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.zero,
          itemCount: rows,
          itemBuilder: (_, i) => SizedBox(height: 60, child: Text('Row $i')),
        ),
      ),
    ),
  );

  Future<void> pump(Widget body, {double height = 800}) async {
    tester.view.physicalSize = Size(400, height);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light.copyWith(platform: defaultTargetPlatform),
        scrollBehavior: const AppScrollBehavior(),
        home: Scaffold(body: body),
      ),
    );
    await settle();
    open = header;
  }

  Future<void> settle() async {
    for (var i = 0; i < 150; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
  }

  double get header =>
      tester.getSize(find.byKey(const ValueKey('collapsible_header'))).height;

  double get panel {
    final panel = find.byKey(const ValueKey('ghana-refresh-panel'));
    return panel.evaluate().isEmpty ? 0 : tester.getSize(panel).height;
  }

  double get offset => tester
      .state<ScrollableState>(
        find
            .descendant(
              of: find.byType(CustomRefreshIndicator),
              matching: find.byWidgetPredicate(
                (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
              ),
            )
            .first,
      )
      .position
      .pixels;

  Offset get middle => tester.getCenter(find.byType(CustomRefreshIndicator));

  /// Moves in steps, one frame each. The panel may never show over a search
  /// that is still folded.
  Future<void> move(TestGesture finger, double dy, {int steps = 20}) async {
    for (var i = 0; i < steps; i++) {
      final wasFolded = header < open;
      final before = panel;
      await finger.moveBy(Offset(0, dy / steps));
      await tester.pump(const Duration(milliseconds: 16));
      if (wasFolded && header < open) {
        expect(panel, lessThanOrEqualTo(before), reason: 'refresh too early');
      }
    }
  }

  Future<void> drag(double dy, {int steps = 20}) async {
    final finger = await tester.startGesture(middle);
    await move(finger, dy, steps: steps);
    // Rests before it lets go, so nothing glides on.
    await tester.pump(const Duration(milliseconds: 200));
    await finger.up(timeStamp: const Duration(seconds: 9));
    await settle();
  }

  void expectOpenAtTop() {
    expect(header, open, reason: 'the search is fully open');
    expect(offset, 0, reason: 'the list is at its top');
  }
}

void main() {
  final platforms = TargetPlatformVariant({
    TargetPlatform.android,
    TargetPlatform.iOS,
  });

  testWidgets('a flick up brings the search and the top back', (tester) async {
    final page = _Page(tester);
    await page.show();
    await page.drag(-400);
    expect(page.header, lessThan(page.open));
    await tester.flingFrom(page.middle, const Offset(0, 200), 4000);
    await page.settle();
    page.expectOpenAtTop();
    expect(page.refreshes, 0);
    // The very next pull refreshes.
    await page.drag(260);
    expect(page.refreshes, 1);
  }, variant: platforms);

  testWidgets('a slow drag that only just reaches the top opens it all', (
    tester,
  ) async {
    final page = _Page(tester);
    await page.show();
    await page.drag(-400);
    final far = page.offset;
    await page.drag(far + 45, steps: 60);
    page.expectOpenAtTop();
  }, variant: platforms);

  for (final steps in [6, 60]) {
    testWidgets('a pull on a folded search opens it, in $steps moves', (
      tester,
    ) async {
      final page = _Page(tester);
      await page.show();
      await page.drag(-page.open);
      expect(page.header, lessThan(page.open));
      expect(page.offset, 0);
      await page.drag(260, steps: steps);
      page.expectOpenAtTop();
      expect(page.refreshes, 0);
      await page.drag(260, steps: steps);
      expect(page.refreshes, 1);
    }, variant: platforms);
  }

  testWidgets('a short list opens its search from any pull', (tester) async {
    for (final rows in [12, 13, 14]) {
      final page = _Page(tester);
      await page.show(rows: rows);
      await page.drag(-300);
      // Folds only where there is enough to scroll, and then stays folded.
      expect(page.header, rows == 12 ? page.open : 64);
      await page.drag(90);
      page.expectOpenAtTop();
      expect(page.refreshes, 0);
      await tester.pumpWidget(const SizedBox());
    }
  }, variant: platforms);

  testWidgets('one hold: pull, send back, pull again', (tester) async {
    final page = _Page(tester);
    await page.show();
    final finger = await tester.startGesture(page.middle);
    await page.move(finger, 100);
    expect(page.panel, greaterThan(40));
    await page.move(finger, -200);
    expect(page.header, lessThan(page.open));
    await page.move(finger, 340, steps: 40);
    expect(page.header, page.open);
    expect(page.panel, greaterThan(GhanaRefreshIndicator.indicatorHeight));
    await finger.up();
    await page.settle();
    expect(page.refreshes, 1);
  }, variant: platforms);

  testWidgets('a pull straight after one sent back is not lost', (
    tester,
  ) async {
    final page = _Page(tester);
    await page.show();
    var finger = await tester.startGesture(page.middle);
    await page.move(finger, 100);
    await page.move(finger, -120);
    await finger.up();
    await tester.pump(const Duration(milliseconds: 32));
    finger = await tester.startGesture(page.middle);
    await page.move(finger, 320, steps: 40);
    expect(page.panel, greaterThan(GhanaRefreshIndicator.indicatorHeight));
    await finger.up();
    await page.settle();
    expect(page.refreshes, 1);
  }, variant: platforms);

  testWidgets('the rows follow the finger both ways', (tester) async {
    final page = _Page(tester);
    await page.show();
    final finger = await tester.startGesture(page.middle);
    await page.move(finger, -24, steps: 3);
    double row() => tester.getTopLeft(find.text('Row 6')).dy;
    for (final dy in [-7.0, 7.0, -7.0, 7.0]) {
      // Stops short of where the hold began, where a pull would start.
      for (var i = 0; i < (dy < 0 ? 24 : 20); i++) {
        final before = row();
        await finger.moveBy(Offset(0, dy));
        await tester.pump(const Duration(milliseconds: 16));
        expect(row() - before, moreOrLessEquals(dy, epsilon: 0.5));
      }
    }
    await finger.up();
    await page.settle();
  }, variant: platforms);

  testWidgets('a drag that starts on the search moves the page too', (
    tester,
  ) async {
    final page = _Page(tester);
    await page.show();
    Future<void> dragHeader(double dy) async {
      final finger = await tester.startGesture(
        tester.getCenter(find.byKey(const ValueKey('collapsible_header'))),
      );
      await page.move(finger, dy);
      await tester.pump(const Duration(milliseconds: 200));
      await finger.up(timeStamp: const Duration(seconds: 9));
      await page.settle();
    }

    await dragHeader(260);
    expect(page.refreshes, 1);
    await dragHeader(-300);
    expect(page.header, lessThan(page.open));
    expect(page.offset, greaterThan(100));
    // Again on the compact search, back to the top.
    await dragHeader(500);
    page.expectOpenAtTop();
    expect(page.refreshes, 1);
  }, variant: platforms);

  testWidgets('citizen reports', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await AppCacheService.instance.initialize(accountId: 'search-pull');
    await MockAuthService().selectRole(AppRole.citizen);
    ReportCrudService.instance.reports.value = [
      for (var i = 0; i < 12; i++)
        CivicReport(
          id: 'r$i',
          referenceNumber: 'CV-$i',
          title: 'Blocked drain $i',
          location: 'Madina',
          timeLabel: 'Now',
          status: ReportStatus.underReview,
        ),
    ];
    addTearDown(() => ReportCrudService.instance.reports.value = const []);
    final page = _Page(tester);
    await page.pump(const CitizenReportsScreen());
    await page.drag(-400);
    expect(page.header, lessThan(page.open));
    await tester.flingFrom(page.middle, const Offset(0, 200), 4000);
    await page.settle();
    page.expectOpenAtTop();
    await page.drag(-page.open - 20);
    await page.drag(200, steps: 5);
    page.expectOpenAtTop();
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  }, variant: platforms);
}
