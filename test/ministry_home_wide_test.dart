import 'package:civic_voice/core/theme/app_theme.dart';
import 'package:civic_voice/features/ministry/screens/ministry_dashboard_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'ministry_review_fixtures.dart';

void main() {
  Future<void> pumpAt(WidgetTester tester, double width) async {
    tester.view.physicalSize = Size(width, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: MinistryDashboardScreen(data: reviewDirectory().dashboard),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('wide home puts stats in one row and municipalities beside', (
    tester,
  ) async {
    await pumpAt(tester, 1440);
    expect(find.byKey(const ValueKey('ministry-home-split')), findsOne);
    final total = tester.getTopLeft(find.text('Total Reports'));
    final munis = tester.getTopLeft(find.text('Municipalities').first);
    expect((munis.dy - total.dy).abs(), lessThan(4));
    final chart = tester.getTopLeft(find.text('Report Statistics'));
    final performance = tester.getTopLeft(
      find.text('Municipality Performance'),
    );
    expect(performance.dx, greaterThan(chart.dx + 400));
    expect(tester.takeException(), isNull);
  });

  testWidgets('phone home keeps two rows of stats and one column', (
    tester,
  ) async {
    await pumpAt(tester, 428);
    expect(find.byKey(const ValueKey('ministry-home-split')), findsNothing);
    final total = tester.getTopLeft(find.text('Total Reports'));
    final resolved = tester.getTopLeft(find.text('Resolved').first);
    expect(resolved.dy, greaterThan(total.dy + 20));
  });
}
