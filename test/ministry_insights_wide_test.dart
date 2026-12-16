import 'package:civic_voice/core/theme/app_theme.dart';
import 'package:civic_voice/features/ministry/screens/ministry_report_insights_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'ministry_widget_test.dart' show ministryReportInsightsFixture;

void main() {
  Future<void> pumpAt(WidgetTester tester, double width) async {
    tester.view.physicalSize = Size(width, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: MinistryReportInsightsScreen(
          data: ministryReportInsightsFixture(),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('wide insights put strategic focus beside critical insights', (
    tester,
  ) async {
    await pumpAt(tester, 1440);
    expect(find.byKey(const ValueKey('ministry-insights-split')), findsOne);
    final critical = tester.getTopLeft(find.text('Critical Insights'));
    final focus = tester.getTopLeft(find.text('Strategic Focus'));
    expect(focus.dx, greaterThan(critical.dx + 300));
    expect(tester.takeException(), isNull);
  });

  testWidgets('phone insights keep one column', (tester) async {
    await pumpAt(tester, 428);
    expect(find.byKey(const ValueKey('ministry-insights-split')), findsNothing);
  });
}
