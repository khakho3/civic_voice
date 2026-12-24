import 'package:civic_voice/core/navigation/tab_route.dart';
import 'package:civic_voice/core/theme/app_theme.dart';
import 'package:civic_voice/features/admin/models/admin_role_management_data.dart';
import 'package:civic_voice/features/admin/widgets/admin_scaffold.dart';
import 'package:civic_voice/features/maintenance/screens/team_screen.dart';
import 'package:civic_voice/features/maintenance/widgets/team_status_card.dart';
import 'package:civic_voice/features/municipal/widgets/municipal_scaffold.dart';
import 'package:civic_voice/main.dart' as app;
import 'package:civic_voice/models/app_role.dart';
import 'package:civic_voice/models/ghana_assemblies_data.dart';
import 'package:civic_voice/models/region.dart';
import 'package:civic_voice/services/kept_read.dart';
import 'package:civic_voice/services/mock_auth_service.dart';
import 'package:civic_voice/widgets/account_menu_button.dart';
import 'package:civic_voice/widgets/nav_selected_pill.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void _phone(WidgetTester tester, {Size size = const Size(412, 915)}) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Future<void> _signIn(AppRole role, {AdminTier? tier}) async {
  SharedPreferences.setMockInitialValues({});
  await MockAuthService().initialize();
  await MockAuthService().selectRole(
    role,
    adminTier: tier,
    region: tier == AdminTier.admin ? Region.ashanti : null,
    assembly: tier == AdminTier.admin
        ? assemblyNamed(Region.ashanti, 'Kumasi')
        : null,
  );
  addTearDown(() => MockAuthService().clearUser());
}

Finder _tab(String label) => find
    .descendant(of: find.byType(StillBottomNav), matching: find.text(label))
    .last;

/// Taps [label] and returns how far the arriving page sits from its place a
/// moment later: positive is to the right.
Future<double> _switchTo(WidgetTester tester, String label) async {
  await tester.tap(_tab(label));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 16));
  final page = find.byType(Scaffold).last;
  final offset = tester.getTopLeft(page).dx;
  await tester.pump(const Duration(milliseconds: 250));
  await tester.pump(const Duration(milliseconds: 250));
  return offset;
}

ModalRoute<Object?> _top(WidgetTester tester) =>
    ModalRoute.of(tester.element(find.byType(Scaffold).last))!;

void main() {
  setUp(() {
    NavPillIcon.reset();
    MaintenanceTeamStatusCard.debugLoader = () async => null;
    addTearDown(() => MaintenanceTeamStatusCard.debugLoader = null);
  });

  final bars = <String, (AppRole, AdminTier?, String, List<(String, String)>)>{
    'Citizen': (
      AppRole.citizen,
      null,
      app.AppRoutes.citizenDashboard,
      [
        ('Reports', app.AppRoutes.citizenReports),
        ('Alerts', app.AppRoutes.citizenAlerts),
        ('Profile', app.AppRoutes.citizenProfile),
      ],
    ),
    'assembly Admin': (
      AppRole.systemAdministrator,
      AdminTier.admin,
      app.AppRoutes.adminDashboard,
      [
        ('Users', app.AppRoutes.adminUserManagement),
        ('Activity', app.AppRoutes.adminSystemActivity),
        ('Teams', app.AppRoutes.adminMaintenanceTeams),
      ],
    ),
    'Super Admin': (
      AppRole.systemAdministrator,
      AdminTier.superAdmin,
      app.AppRoutes.adminDashboard,
      [
        ('Users', app.AppRoutes.adminUserManagement),
        ('Activity', app.AppRoutes.adminSystemActivity),
        ('Settings', app.AppRoutes.adminSystemSettings),
      ],
    ),
    'Municipal': (
      AppRole.municipalOfficer,
      null,
      app.AppRoutes.municipalDashboard,
      [
        ('Inbox', app.AppRoutes.municipalInbox),
        ('Active', app.AppRoutes.municipalActiveReports),
        ('Closed', app.AppRoutes.municipalResolvedReports),
      ],
    ),
    'Ministry': (
      AppRole.ministrySupervisor,
      null,
      app.AppRoutes.ministryDashboard,
      [
        ('Analytics', app.AppRoutes.ministryAnalytics),
        ('Municipalities', app.AppRoutes.ministryMunicipalPerformance),
        ('Reports', app.AppRoutes.ministryReports),
      ],
    ),
    'Maintenance crew': (
      AppRole.maintenanceTeam,
      null,
      app.AppRoutes.maintenanceDashboard,
      [
        ('Tasks', app.AppRoutes.maintenanceAssignedTasks),
        ('Team', app.AppRoutes.maintenanceTeam),
        ('Profile', app.AppRoutes.maintenanceProfile),
      ],
    ),
  };

  for (final MapEntry(key: name, value: (role, tier, home, tabs))
      in bars.entries) {
    testWidgets('$name: every tab switches the same way, both ways', (
      tester,
    ) async {
      _phone(tester);
      await _signIn(role, tier: tier);
      await tester.pumpWidget(app.CivicVoiceApp(initialRoute: home));
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      for (final (label, route) in tabs) {
        expect(await _switchTo(tester, label), greaterThan(1), reason: label);
        expect(_top(tester).settings.name, route);
        expect(_top(tester), isA<PageRouteBuilder<Object?>>());
        expect(
          Navigator.of(tester.element(find.byType(Scaffold).last)).canPop(),
          // Android's Back leaves a citizen tab for Home; staff tabs hold no
          // page beneath them.
          role == AppRole.citizen,
          reason: label,
        );
      }
      for (final (label, route) in tabs.reversed.skip(1)) {
        expect(await _switchTo(tester, label), lessThan(-1), reason: label);
        expect(_top(tester).settings.name, route);
      }
      await tester.pumpWidget(const SizedBox());
    });
  }

  for (final (tier, isTab) in [
    (AdminTier.admin, true),
    (AdminTier.superAdmin, false),
  ]) {
    testWidgets(
      'Maintenance Teams is a ${isTab ? 'tab without Back' : 'page with Back'} '
      'for ${tier.name}',
      (tester) async {
        _phone(tester);
        await _signIn(AppRole.systemAdministrator, tier: tier);
        await tester.pumpWidget(
          const app.CivicVoiceApp(initialRoute: app.AppRoutes.adminDashboard),
        );
        await tester.pump(const Duration(seconds: 1));
        tester
            .widget<AdminScaffold>(find.byType(AdminScaffold).last)
            .onOpenMaintenanceTeams!();
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        expect(_top(tester).settings.name, app.AppRoutes.adminMaintenanceTeams);
        expect(_top(tester).canPop, !isTab);
        expect(_top(tester) is PageRouteBuilder, isTab);
        expect(
          find.byType(AccountMenuButton),
          isTab ? findsOneWidget : findsNothing,
        );
        await tester.pumpWidget(const SizedBox());
      },
    );
  }

  testWidgets('the pill leaves from the old tab, never showing on the new one '
      'first', (tester) async {
    _phone(tester);
    await _signIn(AppRole.municipalOfficer);
    await tester.pumpWidget(
      const app.CivicVoiceApp(initialRoute: app.AppRoutes.municipalDashboard),
    );
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(_tab('Inbox'));
    await tester.pump();
    double pill(MunicipalTab tab) => tester
        .widget<Opacity>(
          find
              .descendant(
                of: find.byWidgetPredicate(
                  (widget) => widget is NavPillIcon && widget.id == tab,
                ),
                matching: find.byType(Opacity),
              )
              .first,
        )
        .opacity;
    expect(pill(MunicipalTab.dashboard), 1);
    expect(pill(MunicipalTab.inbox), 0);
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpWidget(const SizedBox());
  });

  test('direction follows the bar, and only within one bar', () {
    expect(tabDirection('/citizen/dashboard', '/citizen/profile'), 1);
    expect(tabDirection('/citizen/alerts', '/citizen/reports'), -1);
    expect(tabDirection('/citizen/report-tracking', '/citizen/reports'), 0);
    expect(tabDirection('/admin/dashboard', '/ministry/reports'), 0);
    expect(tabDirection(null, '/admin/dashboard'), 0);
  });

  for (final (name, size, reduced) in [
    ('reduced motion', const Size(412, 915), true),
    ('the tablet sidebar', const Size(1000, 800), false),
  ]) {
    testWidgets('with $name a tab only fades', (tester) async {
      _phone(tester, size: size);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: reduced),
            child: child!,
          ),
          routes: {
            '/municipal/dashboard': (context) => Scaffold(
              body: TextButton(
                onPressed: () => Navigator.of(context).pushReplacement(
                  tabRoute<void>(
                    context,
                    (_) => const Scaffold(body: Text('Inbox page')),
                    routeName: '/municipal/inbox',
                  ),
                ),
                child: const Text('Go'),
              ),
            ),
          },
          initialRoute: '/municipal/dashboard',
        ),
      );
      await tester.tap(find.text('Go'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 30));
      expect(tester.getTopLeft(find.text('Inbox page')).dx, 0);
      final fade = tester.widget<FadeTransition>(
        find
            .ancestor(
              of: find.text('Inbox page'),
              matching: find.byType(FadeTransition),
            )
            .first,
      );
      expect(fade.opacity.value, inExclusiveRange(0, 1));
      await tester.pumpAndSettle();
    });
  }

  group('the crew Team tab', () {
    Map<String, dynamic> team(String member) => {
      'name': 'Roads crew',
      'isLead': false,
      'canUpdate': true,
      'availability': 'AVAILABLE',
      'openJobs': 2,
      'members': [
        {'publicId': 'M-1', 'fullName': member, 'isLead': true},
      ],
    };
    Future<void> open(
      WidgetTester tester,
      KeptRead<CrewTeam> kept,
      Future<CrewTeam?> Function() loader,
    ) => tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: TeamScreen(key: UniqueKey(), kept: kept, loader: loader),
      ),
    );

    testWidgets('opens on what it last showed and survives a failed check', (
      tester,
    ) async {
      _phone(tester);
      final kept = KeptRead<CrewTeam>();
      await open(tester, kept, () async => CrewTeam.fromApi(team('Ama Lead')));
      expect(find.text('Ama Lead'), findsNothing);
      await tester.pumpAndSettle();
      expect(find.text('Ama Lead'), findsOneWidget);

      await open(tester, kept, () async => throw Exception('offline'));
      expect(find.text('Ama Lead'), findsOneWidget);
      await tester.pumpAndSettle();
      expect(find.text('Ama Lead'), findsOneWidget);
      expect(find.textContaining('Could not refresh'), findsOneWidget);

      await open(tester, kept, () async => CrewTeam.fromApi(team('Kofi Lead')));
      await tester.pumpAndSettle();
      expect(find.text('Kofi Lead'), findsOneWidget);
      expect(find.textContaining('Could not refresh'), findsNothing);
    });

    testWidgets('keeps nothing past a sign-out', (tester) async {
      _phone(tester);
      final kept = KeptRead<CrewTeam>();
      await open(tester, kept, () async => CrewTeam.fromApi(team('Ama Lead')));
      await tester.pumpAndSettle();
      final late = KeptRead.ticket, value = kept.value!;
      KeptRead.forgetAll();
      kept.keep(value, late);
      expect(kept.value, isNull);
      await open(tester, kept, () async => throw Exception('offline'));
      await tester.pumpAndSettle();
      expect(find.text('Ama Lead'), findsNothing);
      expect(find.text('Unable to load your team'), findsOneWidget);
    });
  });
}
