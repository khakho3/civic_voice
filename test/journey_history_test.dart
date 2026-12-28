import 'package:civic_voice/core/theme/app_theme.dart';
import 'package:civic_voice/models/report_status.dart';
import 'package:civic_voice/utils/report_steps.dart';
import 'package:civic_voice/widgets/journey_history.dart';
import 'package:civic_voice/widgets/report_detail.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const raw = [
  {
    'kind': 'SUBMITTED',
    'actorRole': 'CITIZEN',
    'at': '2026-12-01T08:00:00.000Z',
  },
  {
    'kind': 'ASSIGNED',
    'teamName': 'Crew A',
    'actorRole': 'MUNICIPAL',
    'at': '2026-12-01T10:00:00.000Z',
  },
  {
    'kind': 'STAGE',
    'progressPercent': 50,
    'actorRole': 'MAINTENANCE',
    'at': '2026-12-01T12:00:00.000Z',
  },
  {
    'kind': 'FIELD_ISSUE',
    'note': 'Waiting for a pipe part',
    'actorRole': 'MAINTENANCE',
    'at': '2026-12-01T13:00:00.000Z',
  },
  {'kind': 'HACKED', 'at': '2026-12-01T13:00:00.000Z'},
  {'kind': 'RESOLVED', 'at': 'not a date'},
];

void main() {
  testWidgets('says a place once when the community is named as its assembly', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const Scaffold(
          body: ReportHead(
            title: 'Blocked drain',
            facts: ['Drainage', 'Ga Central', 'Ga Central'],
          ),
        ),
      ),
    );
    expect(find.text('Drainage · Ga Central'), findsOneWidget);
  });

  test('drops malformed entries and keeps the order', () {
    expect(JourneyStep.listFrom(raw).map((s) => s.kind), [
      'SUBMITTED',
      'ASSIGNED',
      'STAGE',
      'FIELD_ISSUE',
    ]);
    expect(JourneyStep.listFrom(null), isEmpty);
  });

  testWidgets(
    'closed shows the latest step; tapping opens every step with notes',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: SingleChildScrollView(
              child: ReportHistoryCard(
                reportId: 'r1',
                loader: (_) async => JourneyStep.listFrom(raw),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Full history'), findsOne);
      expect(find.textContaining('Problem on site'), findsOne);
      expect(find.textContaining('4 steps'), findsOne);
      expect(find.text('Assigned to Crew A'), findsNothing);
      await tester.tap(find.byKey(const ValueKey('report-history-toggle')));
      await tester.pumpAndSettle();
      expect(find.text('Report submitted'), findsOne);
      expect(find.text('Assigned to Crew A'), findsOne);
      expect(find.text('Work 50% done'), findsOne);
      expect(find.text('Waiting for a pipe part'), findsOne);
      expect(find.textContaining('Maintenance team'), findsWidgets);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('a failed load shows no card', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ReportHistoryCard(
            reportId: 'r1',
            loader: (_) async => throw Exception('offline'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('report-history-card')), findsNothing);
  });

  testWidgets(
    'stage changes get icons, updates inside a stage get dots, current stage is larger',
    (tester) async {
      final steps = JourneyStep.listFrom(raw);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: SingleChildScrollView(
              child: JourneyHistoryView(
                steps: steps,
                open: true,
                onToggle: () {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('journey-stage-SUBMITTED')),
        findsOneWidget,
      );
      // The assignment is the latest stage change; progress and the field
      // issue after it are updates inside that stage.
      final current = find.byKey(const ValueKey('journey-current-stage'));
      expect(current, findsOneWidget);
      expect(
        tester.getSize(current).width,
        greaterThan(
          tester
              .getSize(find.byKey(const ValueKey('journey-stage-SUBMITTED')))
              .width,
        ),
      );
      expect(find.byKey(const ValueKey('journey-sub-dot')), findsNWidgets(2));
      expect(JourneyStep.currentStageIndex(steps), 1);
      expect(tester.takeException(), isNull);
    },
  );

  List<JourneyStep> steps(List<(String, String?, String?)> rows) =>
      JourneyStep.listFrom([
        for (final (kind, team, note) in rows)
          {
            'kind': kind,
            'at': '2026-12-24T10:00:00Z',
            'teamName': team,
            'note': note,
          },
      ]);

  test('names every step the API records, in the same words as the web', () {
    final all = steps([
      ('TEAM_CHANGED', 'Drains Crew', null),
      ('TAKEN_BACK', 'Roads Crew', null),
      ('TEAM_CHANGED', null, null),
      ('TAKEN_BACK', null, null),
      ('COMBINED_INTO', null, 'CV-2026-A'),
      ('COMBINED_FROM', null, null),
      ('COMBINE_UNDONE', null, null),
      ('COMPLETION_SUBMITTED', null, null),
      ('UNHEARD_OF', null, null),
    ]);
    expect(all.map((step) => step.title), [
      'Moved to Drains Crew',
      'Taken back from Roads Crew',
      'Moved to another team',
      'Taken back for review',
      'Combined with CV-2026-A',
      'Another report was combined with this one',
      'No longer combined',
      'Work finished, awaiting confirmation',
    ]);
    // The number is in the title already.
    expect(all[4].note, isNull);
    expect(JourneyStep.currentStageIndex(all.sublist(4, 6)), 0);
  });

  test('leaves what an earlier team did to the history', () {
    final updates = JourneyStep.workUpdates(
      steps([
        ('STAGE', null, null),
        ('TEAM_CHANGED', 'Drains Crew', null),
        ('WORK_STARTED', null, null),
        ('WORK_NOTE', null, 'On it'),
        ('COMBINED_FROM', null, null),
      ]),
    );
    expect(updates.map((step) => step.kind), ['WORK_NOTE']);
  });

  for (final (width, scale) in [(320.0, 2.0), (390.0, 1.0)]) {
    testWidgets('Progress gives stages their icon and updates a dot, newest '
        'three only, at $width/$scale', (tester) async {
      tester.view.physicalSize = Size(width, 3000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      JourneyStep update(int hour, String kind, {int? percent, String? note}) =>
          JourneyStep(
            kind: kind,
            at: DateTime.utc(2026, 12, 1, hour),
            progressPercent: percent,
            note: note,
          );
      ReportHistoryCard.debugLoader = (_) async => [
        update(1, 'WORK_STARTED'),
        update(2, 'STAGE', percent: 25),
        update(3, 'WORK_NOTE', note: 'Waiting for asphalt.'),
        update(4, 'FIELD_ISSUE', note: 'Truck is late.'),
        update(5, 'STAGE', percent: 50),
      ];
      addTearDown(() => ReportHistoryCard.debugLoader = null);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(scale)),
            child: child!,
          ),
          home: Scaffold(
            body: SingleChildScrollView(
              child: ReportJourney(
                historyId: 'r1',
                steps: reportSteps(
                  status: ReportStatus.inProgress,
                  note: 'Waiting for asphalt.',
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      for (final icon in [
        AppIcons.statusSubmitted,
        AppIcons.statusUnderReview,
        AppIcons.statusAssigned,
        AppIcons.statusInProgress,
        AppIcons.statusPendingApproval,
        AppIcons.statusResolved,
      ]) {
        expect(find.byIcon(icon), findsOneWidget);
      }
      expect(find.byIcon(AppIcons.sent), findsNothing);
      expect(find.byKey(const ValueKey('journey-sub-dot')), findsNWidgets(3));
      expect(find.text('1 earlier in Full history'), findsOneWidget);
      expect(find.text('Work 25% done'), findsNothing);
      // The note is on its own update, not repeated under the stage.
      expect(find.text('Waiting for asphalt.'), findsOneWidget);
      final stage = tester.getTopLeft(find.text('In Progress')).dy;
      final last = tester.getTopLeft(find.text('Work 50% done')).dy;
      expect(last, greaterThan(stage));
      expect(
        tester.getTopLeft(find.text('Awaiting Confirmation')).dy,
        greaterThan(last),
      );
      final sizes = [
        for (final status in [ReportStatus.inProgress, ReportStatus.assigned])
          tester
              .getSize(find.byKey(ValueKey('report-step-${status.name}')))
              .width,
      ];
      expect(sizes[0], greaterThan(sizes[1]));
    });
  }
}
