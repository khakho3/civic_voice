import 'package:civic_voice/core/theme/app_theme.dart';
import 'package:civic_voice/features/maintenance/models/maintenance_task.dart';
import 'package:civic_voice/features/maintenance/screens/assigned_tasks_screen.dart';
import 'package:civic_voice/features/maintenance/services/maintenance_task_directory.dart';
import 'package:civic_voice/features/municipal/models/incoming_report.dart';
import 'package:civic_voice/features/municipal/screens/municipal_active_reports_screen.dart';
import 'package:civic_voice/features/municipal/services/municipal_report_directory.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> report(String title, {DateTime? due, bool? overdue}) => {
  'id': title,
  'publicReference': 'CV-$title',
  'title': title,
  'description': 'A made-up report.',
  'location': 'Market Road',
  'category': 'Sanitation',
  'status': 'IN_PROGRESS',
  'createdAt': '2026-11-01T10:00:00Z',
  'updatedAt': '2026-11-14T10:00:00Z',
  'assignedTeamId': 'TEAM-1',
  'assignedTeamName': 'Drain crew',
  'overdue': ?overdue,
  'dueAt': ?due?.toIso8601String(),
  'overdueAt': ?due?.toIso8601String(),
};

void main() {
  final now = DateTime.now().toUtc();
  final late = report(
    'Late',
    due: now.subtract(const Duration(days: 2)),
    overdue: true,
  );
  final today = report('Today', due: now, overdue: false);
  final open = report('Open', overdue: false);

  Future<void> pump(WidgetTester tester, Widget screen) async {
    tester.view.physicalSize = const Size(700, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(theme: AppTheme.light, home: screen));
    await tester.pumpAndSettle();
  }

  Future<void> checkChips(WidgetTester tester) async {
    expect(find.text('2 days overdue'), findsOne);
    expect(find.text('due today'), findsOne);

    await tester.tap(find.text('Due this week 1'));
    await tester.pumpAndSettle();
    expect(find.text('Today'), findsOne);
    expect(find.text('Late'), findsNothing);

    await tester.tap(find.text('Overdue 1'));
    await tester.pumpAndSettle();
    expect(find.text('Late'), findsOne);
    expect(find.text('Open'), findsNothing);
  }

  void useReports(List<Map<String, dynamic>> rows) {
    final directory = MunicipalReportDirectory.instance;
    final previous = directory.reports.value;
    final live = directory.hasLiveSnapshot;
    addTearDown(() {
      directory.reports.value = previous;
      directory.hasLiveSnapshot = live;
    });
    directory.hasLiveSnapshot = true;
    directory.reports.value = [
      for (final row in rows) IncomingReportItem.fromApi(row),
    ];
  }

  testWidgets('Active Reports shows deadlines and filters by them', (
    tester,
  ) async {
    useReports([late, today, open]);
    await pump(tester, const MunicipalActiveReportsScreen());
    await checkChips(tester);
  });

  testWidgets('an older API without deadlines gets no deadline chips', (
    tester,
  ) async {
    useReports([report('Plain')]);
    await pump(tester, const MunicipalActiveReportsScreen());
    expect(find.text('Plain'), findsOne);
    expect(find.textContaining('Due this week'), findsNothing);
    expect(find.textContaining('Overdue'), findsNothing);
  });

  testWidgets('My Tasks shows deadlines and filters by them', (tester) async {
    final directory = MaintenanceTaskDirectory.instance;
    final previous = directory.tasks.value;
    addTearDown(() => directory.tasks.value = previous);
    directory.tasks.value = [
      for (final row in [late, today, open]) MaintenanceTask.fromApi(row),
    ];
    await pump(tester, const AssignedTasksScreen());
    await checkChips(tester);
  });
}
