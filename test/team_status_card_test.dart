import 'package:civic_voice/core/theme/app_theme.dart';
import 'package:civic_voice/features/maintenance/widgets/team_status_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

CrewTeamStatus status(String availability, {bool lead = true, int jobs = 0}) =>
    CrewTeamStatus.fromApi({
      'name': 'Crew A',
      'availability': availability,
      'openJobs': jobs,
      'isLead': lead,
    })!;

Future<void> pump(WidgetTester tester, Widget card) => tester.pumpWidget(
  MaterialApp(
    theme: AppTheme.light,
    home: Scaffold(body: card),
  ),
);

void main() {
  test('labels Busy with its job count', () {
    expect(status('BUSY', jobs: 1).label, 'Busy · 1 open job');
    expect(status('BUSY', jobs: 3).label, 'Busy · 3 open jobs');
    expect(status('AVAILABLE').label, 'Available');
    expect(
      CrewTeamStatus.fromApi({'name': 'x', 'availability': 'NAP'}),
      isNull,
    );
  });

  testWidgets('a crew member sees the status with no buttons', (tester) async {
    await pump(
      tester,
      MaintenanceTeamStatusCard(
        loader: () async => status('BUSY', lead: false, jobs: 2),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Busy · 2 open jobs'), findsOne);
    expect(find.text('Set Off duty'), findsNothing);
    // How the status works sits behind the info icon.
    expect(find.textContaining('Your team lead can set'), findsNothing);
    await tester.tap(find.byTooltip('About Team status'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Your team lead can set'), findsOne);
  });

  testWidgets('the lead sets Off duty until turned back, then back on duty', (
    tester,
  ) async {
    final calls = <(bool, DateTime?)>[];
    await pump(
      tester,
      MaintenanceTeamStatusCard(
        loader: () async => status('AVAILABLE'),
        saver: (offDuty, until) async {
          calls.add((offDuty, until));
          return status(offDuty ? 'OFF_DUTY' : 'AVAILABLE');
        },
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Set Off duty'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Until I turn it back'));
    await tester.pumpAndSettle();
    expect(calls.single, (true, null));
    expect(find.text('Off duty'), findsOne);
    await tester.tap(find.text('Back on duty'));
    await tester.pumpAndSettle();
    expect(calls.last, (false, null));
    expect(find.text('Available'), findsOne);
  });

  testWidgets('shows nothing when the status cannot load', (tester) async {
    await pump(
      tester,
      MaintenanceTeamStatusCard(loader: () async => throw Exception('offline')),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('maintenance-team-status')), findsNothing);
  });
}
