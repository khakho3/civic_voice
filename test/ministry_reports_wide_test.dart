import 'package:civic_voice/core/theme/app_theme.dart';
import 'package:civic_voice/features/ministry/screens/ministry_reports_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'ministry_widget_test.dart' show ministryReportsFixture;

void main() {
  Future<void> pumpAt(WidgetTester tester, double width) async {
    tester.view.physicalSize = Size(width, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: MinistryReportsScreen(
          data: ministryReportsFixture(),
          onViewReportInsights: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder inPane(String text) => find.descendant(
    of: find.byKey(const ValueKey('ministry-reports-pane')),
    matching: find.text(text),
  );

  testWidgets('wide reports show the first report in a review pane', (
    tester,
  ) async {
    await pumpAt(tester, 1440);
    expect(find.byKey(const ValueKey('ministry-reports-split')), findsOne);
    expect(inPane('Pothole on Main Street'), findsOne);
    expect(inPane('Handled by'), findsOne);
    expect(inPane('Open Report Insights'), findsOne);
    expect(tester.takeException(), isNull);
  });

  testWidgets('tapping a report shows it in the pane', (tester) async {
    await pumpAt(tester, 1440);
    await tester.tap(find.text('Broken Streetlight').first);
    await tester.pumpAndSettle();
    expect(inPane('Broken Streetlight'), findsOne);
    expect(inPane('Kumasi Metropolitan'), findsOne);
  });

  testWidgets('phone reports keep one column', (tester) async {
    await pumpAt(tester, 428);
    expect(find.byKey(const ValueKey('ministry-reports-split')), findsNothing);
    expect(find.byKey(const ValueKey('ministry-reports-pane')), findsNothing);
  });
}
