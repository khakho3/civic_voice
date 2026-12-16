import 'package:civic_voice/core/theme/app_theme.dart';
import 'package:civic_voice/features/municipal/screens/municipal_dashboard_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> pumpAt(WidgetTester tester, double width) async {
    tester.view.physicalSize = Size(width, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const MunicipalDashboardScreen(
          initialState: MunicipalDashboardViewState.loaded,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('wide dashboard puts recent reports beside the team summary', (
    tester,
  ) async {
    await pumpAt(tester, 1440);
    expect(find.byKey(const ValueKey('municipal-dashboard-split')), findsOne);
    final recent = tester.getTopLeft(find.text('Recent Reports'));
    final summary = tester.getTopLeft(find.text('Assignment Summary'));
    expect(summary.dx, greaterThan(recent.dx));
    expect((summary.dy - recent.dy).abs(), lessThan(40));
    expect(tester.takeException(), isNull);
  });

  testWidgets('phone dashboard stacks them', (tester) async {
    await pumpAt(tester, 428);
    expect(
      find.byKey(const ValueKey('municipal-dashboard-split')),
      findsNothing,
    );
  });
}
