import 'package:civic_voice/core/theme/app_theme.dart';
import 'package:civic_voice/features/ministry/screens/ministry_municipal_performance_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'ministry_widget_test.dart' show ministryMunicipalPerformanceFixture;

void main() {
  Future<void> pumpAt(WidgetTester tester, double width) async {
    tester.view.physicalSize = Size(width, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: MinistryMunicipalPerformanceScreen(
          data: ministryMunicipalPerformanceFixture(),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('wide performance puts stats in one row and leaders beside', (
    tester,
  ) async {
    await pumpAt(tester, 1440);
    expect(
      find.byKey(const ValueKey('ministry-municipalities-split')),
      findsOne,
    );
    final response = tester.getTopLeft(find.text('Avg Response'));
    final backlog = tester.getTopLeft(find.text('Backlog'));
    expect((backlog.dy - response.dy).abs(), lessThan(4));
    final leaders = tester.getTopLeft(find.text('Regional Leaders'));
    final trend = tester.getTopLeft(find.text('Efficiency Trend'));
    expect(trend.dx, greaterThan(leaders.dx + 300));
    expect(tester.takeException(), isNull);
  });

  testWidgets('phone performance keeps one column', (tester) async {
    await pumpAt(tester, 428);
    expect(
      find.byKey(const ValueKey('ministry-municipalities-split')),
      findsNothing,
    );
  });
}
