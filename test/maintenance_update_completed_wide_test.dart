import 'package:civic_voice/core/theme/app_theme.dart';
import 'package:civic_voice/features/maintenance/models/maintenance_task.dart';
import 'package:civic_voice/features/maintenance/screens/task_completed_screen.dart';
import 'package:civic_voice/features/maintenance/screens/update_progress_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  MaintenanceTask task(String status) => MaintenanceTask.fromApi({
    'id': 'T-9',
    'title': 'Broken traffic light',
    'description': 'Signal stuck on red.',
    'location': 'Chantan Junction',
    'status': status,
  });

  Future<void> pumpAt(WidgetTester tester, double width, Widget home) async {
    tester.view.physicalSize = Size(width, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(theme: AppTheme.light, home: home));
    await tester.pump();
  }

  testWidgets('wide Update Progress puts the actions beside the form', (
    tester,
  ) async {
    await pumpAt(tester, 1440, UpdateProgressScreen(task: task('IN_PROGRESS')));
    expect(find.byKey(const ValueKey('maintenance-update-split')), findsOne);
    final status = tester.getTopLeft(find.text('Current Status'));
    final save = tester.getTopLeft(find.text('Save Update'));
    expect(save.dx, greaterThan(status.dx + 400));
    expect(tester.takeException(), isNull);
  });

  testWidgets('phone Update Progress keeps one column', (tester) async {
    await pumpAt(tester, 428, UpdateProgressScreen(task: task('IN_PROGRESS')));
    expect(
      find.byKey(const ValueKey('maintenance-update-split')),
      findsNothing,
    );
  });

  testWidgets('wide Task Completed puts notes beside the summary', (
    tester,
  ) async {
    await pumpAt(
      tester,
      1440,
      TaskCompletedScreen(task: task('RESOLVED'), onNavigateToDashboard: () {}),
    );
    expect(find.byKey(const ValueKey('maintenance-completed-split')), findsOne);
    final summary = tester.getTopLeft(find.text('Task Summary'));
    final notes = tester.getTopLeft(find.text('Completion Notes'));
    expect(notes.dx, greaterThan(summary.dx + 400));
    expect(tester.takeException(), isNull);
  });

  testWidgets('phone Task Completed keeps one column', (tester) async {
    await pumpAt(
      tester,
      428,
      TaskCompletedScreen(task: task('RESOLVED'), onNavigateToDashboard: () {}),
    );
    expect(
      find.byKey(const ValueKey('maintenance-completed-split')),
      findsNothing,
    );
  });
}
