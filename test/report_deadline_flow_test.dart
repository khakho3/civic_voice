import 'package:civic_voice/core/theme/app_theme.dart';
import 'package:civic_voice/features/admin/models/admin_maintenance_team_data.dart';
import 'package:civic_voice/models/ghana_assemblies_data.dart';
import 'package:civic_voice/features/admin/services/admin_maintenance_team_directory.dart';
import 'package:civic_voice/features/maintenance/models/maintenance_task.dart';
import 'package:civic_voice/features/maintenance/screens/task_details_screen.dart';
import 'package:civic_voice/features/maintenance/services/maintenance_task_directory.dart';
import 'package:civic_voice/features/municipal/models/incoming_report.dart';
import 'package:civic_voice/features/municipal/screens/municipal_active_reports_screen.dart';
import 'package:civic_voice/features/municipal/screens/municipal_assign_team_screen.dart';
import 'package:civic_voice/features/municipal/screens/municipal_report_progress_screen.dart';
import 'package:civic_voice/features/municipal/services/municipal_report_directory.dart';
import 'package:civic_voice/models/region.dart';
import 'package:civic_voice/utils/report_deadline.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// 17:00 in Ghana, [days] from today.
DateTime _due(int days) =>
    deadlineOnDay(DateTime.now().toUtc().add(Duration(days: days)));

Map<String, dynamic> _json(
  String status, {
  DateTime? dueAt,
  bool deadlines = true,
  bool mine = true,
}) {
  final open = status == 'ASSIGNED' || status == 'IN_PROGRESS';
  return {
    'id': 'r1',
    'publicReference': 'CV-1',
    'title': 'Broken traffic light',
    'location': 'Oxford St, Osu',
    'category': 'Infrastructure',
    'description': 'Dark at night.',
    'status': status,
    'createdAt': DateTime.utc(2026, 12).toIso8601String(),
    if (status != 'UNDER_REVIEW') ...{
      'assignedTeamId': 'T1',
      'assignedTeamName': 'Roads Team A',
      'assignedAt': _due(-2).toIso8601String(),
    },
    'verifiedAt': _due(-3).toIso8601String(),
    'reviewedByCurrentUser': mine,
    'resolutionNotes': 'Fixed.',
    'photoUrls': <String>[],
    if (deadlines) ...{
      'dueAt': dueAt?.toIso8601String(),
      'overdue': open && dueAt != null && dueAt.isBefore(DateTime.now()),
      'overdueAt': open ? (dueAt ?? _due(5)).toIso8601String() : null,
    },
  };
}

void main() {
  final reports = MunicipalReportDirectory.instance.reports;
  final teams = MaintenanceTeamDirectory.instance.teams;

  setUp(() {
    final previous = (reports.value, teams.value);
    addTearDown(() {
      reports.value = previous.$1;
      teams.value = previous.$2;
    });
    teams.value = [
      MaintenanceTeam(
        teamId: 'T1',
        name: 'Roads Team A',
        region: Region.ashanti,
        assembly: assemblyNamed(Region.ashanti, 'Kumasi'),
        memberUserIds: const [],
        createdAt: DateTime.utc(2026),
      ),
    ];
  });

  Future<void> show(
    WidgetTester tester,
    Widget screen, {
    double width = 390,
    double scale = 1,
  }) async {
    tester.view.physicalSize = Size(width, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: screen,
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> pickTeam(WidgetTester tester) =>
      tap(tester, find.byKey(const ValueKey('assign-team-T1')));

  bool enabled(WidgetTester tester, String label) =>
      tester
          .widget<ButtonStyleButton>(
            find.ancestor(
              of: find.text(label),
              matching: find.bySubtype<ButtonStyleButton>(),
            ),
          )
          .onPressed !=
      null;

  void useReport(Map<String, dynamic> json) =>
      reports.value = [IncomingReportItem.fromApi(json)];
  ReportDeadline? saved() => reports.value.single.deadline;

  testWidgets('assigning with a deadline confirms and saves it', (
    tester,
  ) async {
    useReport(_json('UNDER_REVIEW'));
    await show(tester, const MunicipalAssignTeamScreen(referenceId: 'CV-1'));
    await pickTeam(tester);
    expect(find.text('Deadline (optional)'), findsOneWidget);
    await tap(tester, find.text('In 3 days'));
    final when = formatDeadline(_due(3));
    expect(find.text('Due $when'), findsOneWidget);
    await tap(tester, find.widgetWithText(FilledButton, 'Assign Roads Team A'));
    expect(find.textContaining('Due $when.'), findsOneWidget);
    await tester.tap(find.text('Assign'));
    await tester.pumpAndSettle();
    expect(
      find.text('Roads Team A has this report now. Due $when.'),
      findsOneWidget,
    );
    expect(saved()!.dueAt, _due(3));
  });

  testWidgets('a date must be picked before assigning with one', (
    tester,
  ) async {
    useReport(_json('UNDER_REVIEW'));
    await show(tester, const MunicipalAssignTeamScreen(referenceId: 'CV-1'));
    await pickTeam(tester);
    await tap(tester, find.text('Pick a date'));
    // The day picker opens at once.
    expect(find.byType(DatePickerDialog), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(enabled(tester, 'Assign Roads Team A'), isFalse);
    await tap(tester, find.byKey(const ValueKey('deadline-day')));
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    final first = pickableDays(DateTime.now()).min;
    expect(
      find.text('Due ${formatDeadline(deadlineOnDay(first))}'),
      findsOneWidget,
    );
    expect(enabled(tester, 'Assign Roads Team A'), isTrue);
  });

  testWidgets('an API without deadlines gets a form without them', (
    tester,
  ) async {
    useReport(_json('UNDER_REVIEW', deadlines: false));
    await show(tester, const MunicipalAssignTeamScreen(referenceId: 'CV-1'));
    await pickTeam(tester);
    expect(find.text('Deadline (optional)'), findsNothing);
    expect(enabled(tester, 'Assign Roads Team A'), isTrue);

    useReport(_json('IN_PROGRESS', deadlines: false));
    await show(
      tester,
      const MunicipalReportProgressScreen(referenceId: 'CV-1'),
    );
    expect(find.text('Deadline'), findsNothing);
  });

  testWidgets('the reviewing officer changes and removes the deadline', (
    tester,
  ) async {
    useReport(_json('IN_PROGRESS', dueAt: _due(2)));
    await show(
      tester,
      const MunicipalReportProgressScreen(referenceId: 'CV-1'),
    );
    expect(find.text(formatDeadline(_due(2))), findsOneWidget);
    await tap(tester, find.text('Change'));
    expect(find.text('Now ${formatDeadline(_due(2))}.'), findsOneWidget);
    // Nothing is picked for the officer, so Save can't remove it by accident.
    expect(enabled(tester, 'Save'), isFalse);
    await tap(tester, find.text('In a week'));
    await tap(tester, find.text('Save'));
    expect(saved()!.dueAt, _due(7));
    expect(find.text('Deadline saved.'), findsOneWidget);
    expect(find.text(formatDeadline(_due(7))), findsOneWidget);

    await tap(tester, find.text('Change'));
    await tap(tester, find.text('Remove deadline'));
    await tap(tester, find.text('Save'));
    expect(saved()!.dueAt, isNull);
    expect(find.text('Deadline removed.'), findsOneWidget);
    expect(find.text('No deadline'), findsOneWidget);
    await tap(tester, find.text('Set deadline'));
    expect(find.text('Remove deadline'), findsNothing);
  });

  testWidgets('another officer sees the deadline but cannot change it', (
    tester,
  ) async {
    useReport(_json('IN_PROGRESS', dueAt: _due(-1), mine: false));
    await show(
      tester,
      const MunicipalReportProgressScreen(referenceId: 'CV-1'),
    );
    expect(find.text('1 day overdue'), findsOneWidget);
    expect(find.text('Change'), findsNothing);
  });

  testWidgets('sending back says what happens to a deadline that passed', (
    tester,
  ) async {
    useReport(_json('PENDING_APPROVAL', dueAt: _due(-1)));
    await show(
      tester,
      const MunicipalReportProgressScreen(referenceId: 'CV-1'),
    );
    // Waiting for the officer is not the team being late.
    expect(find.textContaining('overdue'), findsNothing);
    expect(find.text('Change'), findsNothing);
    await tap(tester, find.text('Send back'));
    expect(find.text('Keep current'), findsOneWidget);
    expect(find.textContaining('goes back as overdue.'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Still dark.');
    await tap(tester, find.text('Tomorrow'));
    await tap(tester, find.widgetWithText(FilledButton, 'Send back'));
    expect(saved()!.dueAt, _due(1));
  });

  testWidgets('sending back without a new deadline keeps the current one', (
    tester,
  ) async {
    useReport(_json('PENDING_APPROVAL', dueAt: _due(4)));
    await show(
      tester,
      const MunicipalReportProgressScreen(referenceId: 'CV-1'),
    );
    await tap(tester, find.text('Send back'));
    expect(find.text('Stays ${formatDeadline(_due(4))}'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Still dark.');
    await tap(tester, find.widgetWithText(FilledButton, 'Send back'));
    expect(find.text('Sent back to Roads Team A'), findsOneWidget);
    expect(saved()!.dueAt, _due(4));
  });

  testWidgets('officer list and crew page show the badge, small phone too', (
    tester,
  ) async {
    useReport(_json('IN_PROGRESS', dueAt: _due(-1)));
    await show(
      tester,
      const MunicipalActiveReportsScreen(),
      width: 320,
      scale: 1.3,
    );
    expect(find.text('1 day overdue'), findsOneWidget);
    expect(tester.takeException(), isNull);

    final tasks = MaintenanceTaskDirectory.instance.tasks;
    final previous = tasks.value;
    addTearDown(() => tasks.value = previous);
    final task = MaintenanceTask.fromApi(_json('IN_PROGRESS', dueAt: _due(-1)));
    tasks.value = [task];
    await show(tester, TaskDetailsScreen(task: task), width: 320, scale: 1.3);
    expect(find.text('Deadline'), findsOneWidget);
    expect(find.text(formatDeadline(_due(-1))), findsOneWidget);
    expect(find.text('1 day overdue'), findsOneWidget);
    expect(find.text('Change'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the assign and change forms fit a small phone at large text', (
    tester,
  ) async {
    useReport(_json('UNDER_REVIEW'));
    await show(
      tester,
      const MunicipalAssignTeamScreen(referenceId: 'CV-1'),
      width: 320,
      scale: 1.3,
    );
    expect(tester.takeException(), isNull);
    useReport(_json('IN_PROGRESS'));
    await show(
      tester,
      const MunicipalReportProgressScreen(referenceId: 'CV-1'),
      width: 320,
      scale: 1.3,
    );
    await tap(tester, find.text('Set deadline'));
    expect(find.text('Set a deadline'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
