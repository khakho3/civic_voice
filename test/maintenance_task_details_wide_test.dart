import 'package:civic_voice/core/theme/app_theme.dart';
import 'package:civic_voice/features/maintenance/models/maintenance_task.dart';
import 'package:civic_voice/features/maintenance/screens/task_details_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> pumpAt(WidgetTester tester, double width) async {
    tester.view.physicalSize = Size(width, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final task = MaintenanceTask.fromApi({
      'id': 'T-9',
      'title': 'Broken traffic light',
      'description': 'Signal stuck on red.',
      'location': 'Chantan Junction',
      'status': 'IN_PROGRESS',
    });
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: TaskDetailsScreen(task: task),
      ),
    );
    await tester.pump();
  }

  testWidgets('wide details put the evidence beside location and timeline', (
    tester,
  ) async {
    await pumpAt(tester, 1440);
    expect(
      find.byKey(const ValueKey('maintenance-task-details-split')),
      findsOne,
    );
    final description = tester.getTopLeft(find.text('Problem Description'));
    final location = tester.getTopLeft(find.text('Problem Location'));
    expect(location.dx, greaterThan(description.dx + 400));
    expect((location.dy - description.dy).abs(), lessThan(40));
    expect(tester.takeException(), isNull);
  });

  testWidgets('phone details keep one column', (tester) async {
    await pumpAt(tester, 428);
    expect(
      find.byKey(const ValueKey('maintenance-task-details-split')),
      findsNothing,
    );
    final description = tester.getTopLeft(find.text('Problem Description'));
    final location = tester.getTopLeft(find.text('Problem Location'));
    expect(location.dy, greaterThan(description.dy));
  });
}
