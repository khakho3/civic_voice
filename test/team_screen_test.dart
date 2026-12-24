import 'dart:async';

import 'package:civic_voice/core/theme/app_theme.dart';
import 'package:civic_voice/features/maintenance/screens/dashboard_screen.dart';
import 'package:civic_voice/features/maintenance/screens/team_screen.dart';
import 'package:civic_voice/features/maintenance/widgets/team_status_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> teamJson({required bool lead, bool canUpdate = false}) => {
  'name': 'Crew A',
  'availability': 'AVAILABLE',
  'openJobs': 0,
  'isLead': lead,
  'canUpdate': lead || canUpdate,
  'members': [
    {
      'publicId': 'MNT-1',
      'fullName': 'Ama Lead',
      'phone': '+233200000001',
      'isLead': true,
      'canUpdate': true,
      'isYou': lead,
    },
    {
      'publicId': 'MNT-2',
      'fullName': 'Kofi Crew',
      'phone': '+233200000002',
      'isLead': false,
      'canUpdate': false,
      'isYou': !lead,
    },
  ],
};

Future<void> pump(WidgetTester tester, Widget child) async {
  tester.view.physicalSize = const Size(390, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  MaintenanceTeamStatusCard.debugLoader = () async => null;
  addTearDown(() => MaintenanceTeamStatusCard.debugLoader = null);
  await tester.pumpWidget(MaterialApp(theme: AppTheme.light, home: child));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('the lead sees a switch per member and can let them update', (
    tester,
  ) async {
    final saved = <(String, bool)>[];
    await pump(
      tester,
      TeamScreen(
        loader: () async => CrewTeam.fromApi(teamJson(lead: true)),
        saver: (id, value) async {
          saved.add((id, value));
          return true;
        },
      ),
    );
    expect(find.text('Ama Lead'), findsOne);
    expect(find.byType(Switch), findsOne);
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(saved.single, ('MNT-2', true));
    expect(find.text('Can update reports'), findsOne);
  });

  testWidgets('other members see the team read-only', (tester) async {
    await pump(
      tester,
      TeamScreen(loader: () async => CrewTeam.fromApi(teamJson(lead: false))),
    );
    expect(find.byType(Switch), findsNothing);
    expect(find.textContaining('Only your team lead'), findsOne);
    expect(find.byTooltip('Call Ama Lead'), findsOne);
  });

  testWidgets('crew without update rights see the note instead of the action', (
    tester,
  ) async {
    await pump(
      tester,
      Scaffold(
        body: CrewUpdateGate(
          loader: () async => CrewTeamStatus.fromApi(teamJson(lead: false)),
          child: const Text('Update Progress'),
        ),
      ),
    );
    expect(find.text('Update Progress'), findsNothing);
    expect(find.text(notDelegatedMessage), findsOne);
  });

  testWidgets('the lead keeps the action', (tester) async {
    await pump(
      tester,
      Scaffold(
        body: CrewUpdateGate(
          loader: () async => CrewTeamStatus.fromApi(teamJson(lead: true)),
          child: const Text('Update Progress'),
        ),
      ),
    );
    expect(find.text('Update Progress'), findsOne);
  });

  for (final home in [true, false]) {
    testWidgets(
      '${home ? 'Maintenance Home' : 'Team'} opens once, with the team status',
      (tester) async {
        final page = home
            ? const DashboardScreen()
            : TeamScreen(
                loader: () async => CrewTeam.fromApi(teamJson(lead: true)),
              );
        final content = find.text(home ? 'Open Tasks' : 'Ama Lead');
        Future<Completer<CrewTeamStatus?>> open() async {
          final status = Completer<CrewTeamStatus?>();
          MaintenanceTeamStatusCard.debugLoader = () => status.future;
          await tester.pumpWidget(const SizedBox());
          await tester.pumpWidget(
            MaterialApp(theme: AppTheme.light, home: page),
          );
          await tester.pump(const Duration(milliseconds: 300));
          expect(content, findsNothing);
          return status;
        }

        tester.view.physicalSize = const Size(390, 1400);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        addTearDown(() => MaintenanceTeamStatusCard.debugLoader = null);

        final quick = await open();
        quick.complete(CrewTeamStatus.fromApi(teamJson(lead: true)));
        await tester.pumpAndSettle();
        expect(content, findsOne);
        expect(find.text('Set Off duty'), findsOne);

        // A slow one doesn't keep the page away, and still arrives.
        final slow = await open();
        await tester.pump(const Duration(seconds: 1));
        expect(content, findsOne);
        slow.complete(CrewTeamStatus.fromApi(teamJson(lead: true)));
        await tester.pumpAndSettle();
        expect(find.text('Set Off duty'), findsOne);
      },
    );
  }
}
