import 'package:civic_voice/core/theme/app_theme.dart';
import 'package:civic_voice/features/municipal/models/incoming_report.dart';
import 'package:civic_voice/features/municipal/models/team_performance.dart';
import 'package:civic_voice/features/municipal/widgets/team_performance_card.dart';
import 'package:civic_voice/models/report_status.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

final _now = DateTime.utc(2026, 12, 21, 12);
DateTime _ago(int days) => _now.subtract(Duration(days: days));

IncomingReportItem _report(
  ReportStatus status, {
  String? team,
  String? teamId,
  DateTime? assignedAt,
  DateTime? approvedAt,
  int sendBackCount = 0,
}) => IncomingReportItem(
  referenceId: 'CV-1',
  title: 'Report',
  description: '',
  locationLabel: '',
  category: ReportCategory.infrastructure,
  status: status,
  timeAgo: 'now',
  teamName: team,
  assignedTeamId: teamId,
  assignedAt: assignedAt,
  approvedAt: approvedAt,
  sendBackCount: sendBackCount,
);

void main() {
  test('works out each team from the report list, slowest first', () {
    final rows = teamPerformanceFor([
      _report(
        ReportStatus.resolved,
        team: 'Roads',
        teamId: 'a',
        assignedAt: _ago(10),
        approvedAt: _ago(6),
      ),
      _report(
        ReportStatus.resolved,
        team: 'Roads',
        teamId: 'a',
        assignedAt: _ago(5),
        approvedAt: _ago(3),
        sendBackCount: 1,
      ),
      _report(
        ReportStatus.inProgress,
        team: 'Drains',
        teamId: 'b',
        assignedAt: _ago(9),
      ),
      _report(
        ReportStatus.assigned,
        team: 'Drains',
        teamId: 'b',
        assignedAt: _ago(2),
      ),
      _report(
        ReportStatus.pendingApproval,
        team: 'Lights',
        teamId: 'c',
        assignedAt: _ago(30),
      ),
      _report(ReportStatus.submitted),
    ], now: _now);

    expect(rows.map((r) => r.teamName), ['Drains', 'Roads', 'Lights']);
    expect(rows[0].overdue, 1);
    expect(rows[0].open, 2);
    expect(rows[0].avgDays, isNull);
    expect(rows[1].avgDays, 3);
    expect(rows[1].sentBack, 1);
    // Waiting on the officer's approval is not the crew's overdue work.
    expect(rows[2].overdue, 0);
  });

  test('formats the average time to resolve like web', () {
    expect(formatResolveTime(null), 'No data yet');
    expect(formatResolveTime(0.4), 'Under a day');
    expect(formatResolveTime(1), '1 day');
    expect(formatResolveTime(3), '3 days');
    expect(formatResolveTime(3.24), '3.2 days');
  });

  test('reads sendBackCount from the API', () {
    final item = IncomingReportItem.fromApi({
      'id': 'r1',
      'publicReference': 'CV-1',
      'title': 't',
      'description': '',
      'category': 'ROADS',
      'status': 'IN_PROGRESS',
      'createdAt': '2026-12-01T00:00:00Z',
      'sendBackCount': 2,
    });
    expect(item.sendBackCount, 2);
  });

  final rows = [
    for (final (i, name) in [(0, 'A'), (1, 'B'), (2, 'C'), (3, 'D')])
      TeamPerformanceRow(
        key: name,
        teamName: 'Team $name',
        resolved: 2,
        avgDays: 4.0 - i,
        open: 1,
        overdue: 3 - i,
        sentBack: 0,
      ),
  ];

  testWidgets('shows three teams and See all opens every team', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: SingleChildScrollView(child: TeamPerformanceCard(rows: rows)),
        ),
      ),
    );
    expect(find.text('Team C'), findsOneWidget);
    expect(find.text('Team D'), findsNothing);
    expect(find.text('4 days'), findsOneWidget);
    await tester.tap(find.text('See all'));
    await tester.pumpAndSettle();
    expect(find.text('All 4 teams, slowest first.'), findsOneWidget);
    expect(find.text('Team D'), findsOneWidget);
  });

  testWidgets('empty and small phone at large text', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: const Scaffold(body: TeamPerformanceCard(rows: [])),
      ),
    );
    expect(find.text('No team has had work here yet.'), findsOneWidget);
    expect(find.text('See all'), findsNothing);

    tester.view.physicalSize = const Size(320, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(
          size: Size(320, 1000),
          textScaler: TextScaler.linear(1.3),
        ),
        child: MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: SingleChildScrollView(child: TeamPerformanceCard(rows: rows)),
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
  });
}
