import 'package:civic_voice/core/theme/app_theme.dart';
import 'package:civic_voice/widgets/journey_history.dart';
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
}
