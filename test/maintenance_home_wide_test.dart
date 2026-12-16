import 'package:civic_voice/core/theme/app_theme.dart';
import 'package:civic_voice/features/maintenance/models/maintenance_task.dart';
import 'package:civic_voice/features/maintenance/screens/dashboard_screen.dart';
import 'package:civic_voice/features/maintenance/services/maintenance_task_directory.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> pumpAt(WidgetTester tester, double width) async {
    tester.view.physicalSize = Size(width, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final directory = MaintenanceTaskDirectory.instance.tasks;
    final original = directory.value;
    addTearDown(() => directory.value = original);
    directory.value = [
      MaintenanceTask.fromApi({
        'id': 'T-1',
        'title': 'Drain inspection',
        'location': 'Main Avenue',
        'status': 'IN_PROGRESS',
      }),
    ];
    await tester.pumpWidget(
      MaterialApp(theme: AppTheme.light, home: const DashboardScreen()),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('wide home puts the stats in one row and work beside the chart', (
    tester,
  ) async {
    await pumpAt(tester, 1440);
    expect(find.byKey(const ValueKey('maintenance-home-split')), findsOne);
    final assigned = tester.getTopLeft(find.text('Assigned Tasks'));
    final rework = tester.getTopLeft(find.text('Needs Rework'));
    expect((rework.dy - assigned.dy).abs(), lessThan(4));
    final scheduled = tester.getTopLeft(find.text('Scheduled Work'));
    final chart = tester.getTopLeft(find.text('Weekly Completion'));
    expect(chart.dx, greaterThan(scheduled.dx + 400));
    expect((chart.dy - scheduled.dy).abs(), lessThan(40));
    expect(tester.takeException(), isNull);
  });

  testWidgets('phone home keeps the two-by-two stats and stacks the rest', (
    tester,
  ) async {
    await pumpAt(tester, 390);
    expect(find.byKey(const ValueKey('maintenance-home-split')), findsNothing);
    final assigned = tester.getTopLeft(find.text('Assigned Tasks'));
    final rework = tester.getTopLeft(find.text('Needs Rework'));
    expect(rework.dy, greaterThan(assigned.dy + 40));
  });
}
