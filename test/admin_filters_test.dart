import 'package:civic_voice/core/theme/app_theme.dart';
import 'package:civic_voice/features/admin/models/admin_maintenance_team_data.dart';
import 'package:civic_voice/features/admin/models/admin_role_management_data.dart';
import 'package:civic_voice/features/admin/models/admin_user_management_data.dart';
import 'package:civic_voice/features/admin/screens/admin_maintenance_teams_screen.dart';
import 'package:civic_voice/features/admin/screens/admin_user_management_screen.dart';
import 'package:civic_voice/features/admin/services/admin_user_directory.dart';
import 'package:civic_voice/features/admin/services/admin_maintenance_team_directory.dart';
import 'package:civic_voice/models/app_role.dart';
import 'package:civic_voice/models/ghana_assemblies_data.dart';
import 'package:civic_voice/models/region.dart';
import 'package:civic_voice/services/mock_auth_service.dart';
import 'package:civic_voice/widgets/app_dropdown_field.dart';
import 'package:civic_voice/widgets/civic_filter_chip.dart';
import 'package:civic_voice/widgets/compact_records.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void _seed() {
  final users = AdminUserDirectory.instance;
  final teams = MaintenanceTeamDirectory.instance;
  final before = (
    users.users.value,
    users.state.value,
    users.hasLiveSnapshot,
    teams.teams.value,
    teams.state.value,
  );
  addTearDown(() {
    users.users.value = before.$1;
    users.state.value = before.$2;
    users.hasLiveSnapshot = before.$3;
    teams.teams.value = before.$4;
    teams.state.value = before.$5;
  });
  users.users.value = mockAdminUsers();
  users.state.value = AdminUserDirectoryState.loaded;
  users.hasLiveSnapshot = true;
  teams.teams.value = mockMaintenanceTeams();
  teams.state.value = MaintenanceTeamDirectoryState.loaded;
}

Future<void> _signIn(AdminTier tier) => MockAuthService().selectRole(
  AppRole.systemAdministrator,
  adminTier: tier,
  region: Region.ashanti,
  assembly: assemblyNamed(Region.ashanti, 'Kumasi'),
);

Future<void> _pump(
  WidgetTester tester,
  Widget screen, {
  Size size = const Size(375, 900),
  double text = 1,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(text)),
        child: child!,
      ),
      home: screen,
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _open(WidgetTester tester) async {
  await tester.tap(find.byType(FilterCountButton));
  await tester.pumpAndSettle();
}

Finder _field(String label) => find.byWidgetPredicate(
  (widget) => widget is AppDropdownField && widget.label == label,
);

Future<void> _choose(WidgetTester tester, String field, String option) async {
  await tester.tap(
    find.descendant(
      of: _field(field),
      matching: find.byIcon(AppIcons.chevronDown),
    ),
  );
  await tester.pumpAndSettle();
  final choice = find.text(option).last;
  await tester.ensureVisible(choice);
  await tester.pumpAndSettle();
  await tester.tap(choice);
  await tester.pumpAndSettle();
}

int _rows(WidgetTester tester) =>
    tester.widgetList(find.byType(CompactRecordRow)).length;

void main() {
  setUpAll(() async {
    final fonts = FontLoader(AppTypography.fontFamily);
    for (final weight in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
      fonts.addFont(rootBundle.load('assets/fonts/Inter-$weight.ttf'));
    }
    await fonts.load();
  });
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('A chip and the sheet always say the same thing', () {
    const none = AdminUserFilters();
    expect(none.chip, AdminUserFilter.all);
    for (final chip in AdminUserFilter.values) {
      expect(none.withChip(chip).chip, chip);
      expect(none.withChip(chip).count, 0, reason: '$chip shows itself');
      for (final user in mockAdminUsers()) {
        expect(none.withChip(chip).matches(user), chip.matches(user));
      }
    }
    final crews = none
        .withChip(AdminUserFilter.admins)
        .withRole(AdminUserRoleFilter.maintenance);
    expect(crews.chip, isNull);
    expect(crews.count, 1);
    // A chip keeps the place.
    expect(
      crews
          .withPlace(Region.ashanti, null)
          .withChip(AdminUserFilter.all)
          .region,
      Region.ashanti,
    );
  });

  testWidgets('A Super Admin filters users by role, status and region', (
    tester,
  ) async {
    await _signIn(AdminTier.superAdmin);
    _seed();
    await _pump(tester, const AdminUserManagementScreen());
    await _open(tester);
    expect(find.text('Filter users'), findsOneWidget);
    expect(find.text('Show 8 users'), findsOneWidget);
    expect(_field('Region'), findsOneWidget);
    expect(_field('Assembly'), findsNothing);

    await _choose(tester, 'Region', 'Ashanti');
    expect(_field('Assembly'), findsOneWidget);
    expect(find.text('Show 3 users'), findsOneWidget);
    await _choose(tester, 'Role', 'Maintenance Teams');
    expect(find.text('Show 2 users'), findsOneWidget);
    await tester.tap(find.text('Show 2 users'));
    await tester.pumpAndSettle();
    expect(_rows(tester), 2);
    expect(
      tester.widget<FilterCountButton>(find.byType(FilterCountButton)).count,
      2,
    );

    await _open(tester);
    await tester.tap(find.text('Reset'));
    await tester.pumpAndSettle();
    expect(find.text('Show 8 users'), findsOneWidget);
  });

  testWidgets('Filters that match no user offer to clear themselves', (
    tester,
  ) async {
    await _signIn(AdminTier.superAdmin);
    _seed();
    await _pump(tester, const AdminUserManagementScreen());
    await _open(tester);
    await _choose(tester, 'Role', 'Citizens');
    await _choose(tester, 'Status', 'Inactive');
    await tester.tap(find.text('Show 0 users'));
    await tester.pumpAndSettle();
    expect(find.text('No matching users'), findsOneWidget);
    await tester.tap(find.text('Clear filters'));
    await tester.pumpAndSettle();
    expect(find.text('No matching users'), findsNothing);
    expect(
      tester.widget<FilterCountButton>(find.byType(FilterCountButton)).count,
      0,
    );
  });

  testWidgets('A Super Admin filters teams by crew and region', (tester) async {
    await _signIn(AdminTier.superAdmin);
    _seed();
    await _pump(tester, const AdminMaintenanceTeamsScreen());
    final teams = mockMaintenanceTeams();
    await _open(tester);
    expect(find.text('Filter teams'), findsOneWidget);
    expect(_field('Region'), findsOneWidget);
    final region = teams.first.region;
    await _choose(tester, 'Region', region.label);
    final left = teams.where((team) => team.region == region).length;
    await tester.tap(find.text(left == 1 ? 'Show 1 team' : 'Show $left teams'));
    await tester.pumpAndSettle();
    expect(_rows(tester), left);
  });

  testWidgets('Every admin narrows teams to the ones missing people', (
    tester,
  ) async {
    await _signIn(AdminTier.admin);
    _seed();
    final team = mockMaintenanceTeams().first;
    MaintenanceTeamDirectory.instance.teams.value = [
      team,
      MaintenanceTeam(
        teamId: 'TEAM-0002',
        name: 'Second crew',
        region: team.region,
        assembly: team.assembly,
        memberUserIds: const [],
        createdAt: team.createdAt,
      ),
    ];
    await _pump(tester, const AdminMaintenanceTeamsScreen());
    // One assembly to look at, so no region and nothing behind a button.
    expect(find.byType(FilterCountButton), findsNothing);
    expect(_rows(tester), 2);
    await tester.tap(find.widgetWithText(CivicFilterChip, 'No members'));
    await tester.pumpAndSettle();
    expect(find.text('Second crew'), findsOneWidget);
    expect(_rows(tester), 1);
  });

  testWidgets('An assembly Admin filters users with no region', (tester) async {
    await _signIn(AdminTier.admin);
    _seed();
    await _pump(tester, const AdminUserManagementScreen());
    await _open(tester);
    expect(_field('Role'), findsOneWidget);
    expect(_field('Region'), findsNothing);
    expect(_field('Assembly'), findsNothing);
  });

  for (final (name, screen) in [
    ('users', const AdminUserManagementScreen()),
    ('teams', const AdminMaintenanceTeamsScreen()),
  ]) {
    for (final (size, text) in [
      (const Size(320, 640), 2.0),
      (const Size(820, 1180), 1.0),
    ]) {
      testWidgets('The $name filters fit ${size.width} at ${text}x text', (
        tester,
      ) async {
        await _signIn(AdminTier.superAdmin);
        _seed();
        await _pump(tester, screen, size: size, text: text);
        await _open(tester);
        expect(find.text('Filter $name'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  }
}
