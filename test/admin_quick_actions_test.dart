import 'package:civic_voice/core/theme/app_theme.dart';
import 'package:civic_voice/features/admin/models/admin_overview.dart';
import 'package:civic_voice/features/admin/screens/admin_overview_screen.dart';
import 'package:civic_voice/features/admin/services/admin_resource.dart';
import 'package:civic_voice/widgets/quick_actions.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'admin_live_overview_test.dart' show overviewFixture;

Future<List<String>> _pump(
  WidgetTester tester, {
  required bool superAdmin,
  bool dark = false,
  double width = 390,
  double textScale = 1,
  int unrouted = 0,
}) async {
  tester.view.physicalSize = Size(width, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final opened = <String>[];
  final source = AdminResource<AdminOverview>(
    fetch: (_) async => {
      ...overviewFixture(),
      'reportsWithoutDistrict': unrouted,
    },
    parse: AdminOverview.parse,
    owner: () => 'fixture-admin',
    credential: () async => 'fixture',
  );
  addTearDown(source.dispose);
  await tester.pumpWidget(
    MaterialApp(
      theme: dark ? AppTheme.dark : AppTheme.light,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      routes: {
        '/admin/report-routing': (_) => const Scaffold(body: Text('Routing')),
      },
      home: AdminOverviewScreen(
        directory: source,
        superAdmin: superAdmin,
        onUsers: () => opened.add('users'),
        onTeams: () => opened.add('teams'),
        onActivity: () => opened.add('activity'),
        onAlerts: () => opened.add('alerts'),
        onRoles: () => opened.add('roles'),
        onSettings: () => opened.add('settings'),
        onProfile: () {},
        onNotifications: () {},
        onRouting: () => opened.add('routing'),
      ),
    ),
  );
  for (var i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  return opened;
}

void main() {
  testWidgets('reports without a district are shown to a Super Admin only', (
    tester,
  ) async {
    await _pump(tester, superAdmin: false, unrouted: 2);
    expect(find.text('2 reports have no district'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    final opened = await _pump(tester, superAdmin: true, unrouted: 2);
    expect(find.text('2 reports have no district'), findsOneWidget);
    await tester.tap(find.text('Open Report Routing'));
    expect(opened, ['routing']);
  });

  for (final dark in [false, true]) {
    testWidgets('Super Admin home: four quick actions dark=$dark', (
      tester,
    ) async {
      final opened = await _pump(tester, superAdmin: true, dark: dark);
      expect(find.text('Quick actions'), findsOneWidget);
      expect(find.text('Management'), findsNothing);
      // Users and Settings are on the bottom bar, not repeated here.
      expect(find.text('User Management'), findsNothing);
      expect(find.text('System Settings'), findsNothing);
      for (final label in [
        'Role Management',
        'Maintenance Teams',
        'Report Routing',
        'Help Desk',
      ]) {
        expect(
          find.descendant(
            of: find.byType(QuickActions),
            matching: find.text(label),
          ),
          findsOneWidget,
        );
      }
      await tester.tap(find.text('Role Management'));
      await tester.tap(find.text('Maintenance Teams'));
      expect(opened, ['roles', 'teams']);
      await tester.tap(find.text('Report Routing'));
      await tester.pumpAndSettle();
      expect(find.text('Routing'), findsOneWidget);
    });
  }

  testWidgets('four tiles sit two by two on a phone, one row when wide', (
    tester,
  ) async {
    double top(String label) => tester.getTopLeft(find.text(label)).dy;
    await _pump(tester, superAdmin: true);
    expect(top('Role Management'), top('Maintenance Teams'));
    expect(top('Help Desk'), greaterThan(top('Role Management')));
    await tester.pumpWidget(const SizedBox());
    await _pump(tester, superAdmin: true, width: 700);
    expect(top('Help Desk'), top('Role Management'));
  });

  testWidgets('Assembly Admin home keeps the Management list', (tester) async {
    await _pump(tester, superAdmin: false);
    expect(find.text('Quick actions'), findsNothing);
    expect(find.text('Management'), findsOneWidget);
    expect(find.text('User Management'), findsOneWidget);
    expect(find.text('Maintenance Teams'), findsOneWidget);
    expect(find.text('Role Management'), findsNothing);
  });

  testWidgets('tiles fit a 320 px phone with large text', (tester) async {
    await _pump(tester, superAdmin: true, width: 320, textScale: 2);
    expect(tester.takeException(), isNull);
  });
}
