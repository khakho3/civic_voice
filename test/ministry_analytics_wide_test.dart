import 'package:civic_voice/core/theme/app_theme.dart';
import 'package:civic_voice/features/ministry/screens/ministry_analytics_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'ministry_widget_test.dart' show ministryAnalyticsFixture;

void main() {
  Future<void> pumpAt(WidgetTester tester, double width) async {
    tester.view.physicalSize = Size(width, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: MinistryAnalyticsScreen(data: ministryAnalyticsFixture()),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('wide analytics puts trends beside the distribution', (
    tester,
  ) async {
    await pumpAt(tester, 1440);
    expect(find.byKey(const ValueKey('ministry-analytics-split')), findsOne);
    final trends = tester.getTopLeft(find.text('Report Trends'));
    final status = tester.getTopLeft(find.text('Report Status'));
    expect(status.dy, greaterThan(trends.dy));
    expect(tester.takeException(), isNull);
  });

  testWidgets('phone analytics keeps one column', (tester) async {
    await pumpAt(tester, 428);
    expect(
      find.byKey(const ValueKey('ministry-analytics-split')),
      findsNothing,
    );
  });
}
