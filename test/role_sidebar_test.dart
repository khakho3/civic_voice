import 'package:civic_voice/core/theme/app_theme.dart';
import 'package:civic_voice/features/admin/models/admin_role_management_data.dart';
import 'package:civic_voice/features/admin/widgets/admin_scaffold.dart';
import 'package:civic_voice/features/maintenance/widgets/maintenance_scaffold.dart';
import 'package:civic_voice/features/ministry/widgets/ministry_scaffold.dart';
import 'package:civic_voice/features/municipal/widgets/municipal_scaffold.dart';
import 'package:civic_voice/models/app_role.dart';
import 'package:civic_voice/services/mock_auth_service.dart';
import 'package:civic_voice/widgets/count_badge.dart';
import 'package:civic_voice/widgets/role_sidebar.dart';
import 'package:civic_voice/widgets/unread_dot_badge.dart';
import 'package:civic_voice/widgets/wide_top_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  Future<MunicipalTab?> pumpAt(WidgetTester tester, double width) async {
    tester.view.physicalSize = Size(width, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    MunicipalTab? picked;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: MunicipalScaffold(
          body: const SizedBox(),
          selectedTab: MunicipalTab.dashboard,
          onTabSelected: (tab) => picked = tab,
        ),
      ),
    );
    final rail = width >= 768 && width < RoleSidebar.extendedBreakpoint;
    await tester.tap(rail ? find.byTooltip('Inbox') : find.text('Inbox'));
    return picked;
  }

  testWidgets('phones keep the bottom nav', (tester) async {
    final picked = await pumpAt(tester, 390);
    expect(find.byType(RoleSidebar), findsNothing);
    expect(picked, MunicipalTab.inbox);
  });

  for (final entry in {
    834.0: RoleSidebar.railWidth,
    1280.0: RoleSidebar.extendedWidth,
  }.entries) {
    testWidgets('tablet and desktop use the sidebar at ${entry.key}', (
      tester,
    ) async {
      final picked = await pumpAt(tester, entry.key);
      expect(find.byType(RoleSidebar), findsOneWidget);
      expect(tester.getSize(find.byType(RoleSidebar)).width, entry.value);
      // The rail shows icons only; the label is its tooltip.
      expect(
        find.text('Inbox'),
        entry.key < RoleSidebar.extendedBreakpoint
            ? findsNothing
            : findsOneWidget,
      );
      expect(find.byType(WideTopBar), findsOneWidget);
      expect(picked, MunicipalTab.inbox);
    });
  }

  for (final entry in <String, Widget>{
    'Ministry': MinistryScaffold(
      body: const SizedBox(),
      selectedTab: MinistryTab.dashboard,
      onTabSelected: (_) {},
    ),
    'Maintenance': MaintenanceScaffold(
      body: const SizedBox(),
      selectedTab: MaintenanceTab.dashboard,
      onTabSelected: (_) {},
    ),
  }.entries) {
    testWidgets('${entry.key} swaps the bottom nav for the sidebar', (
      tester,
    ) async {
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      tester.view.devicePixelRatio = 1;
      for (final width in [390.0, 834.0]) {
        tester.view.physicalSize = Size(width, 900);
        await tester.pumpWidget(
          MaterialApp(theme: AppTheme.light, home: entry.value),
        );
        expect(
          find.byType(RoleSidebar),
          width < 768 ? findsNothing : findsOneWidget,
        );
      }
    });
  }

  for (final entry in <String, Widget>{
    'Inbox': MunicipalScaffold(
      body: const SizedBox(),
      selectedTab: MunicipalTab.dashboard,
      onNotificationsTap: () {},
      onTabSelected: (_) {},
    ),
    'Tasks': MaintenanceScaffold(
      body: const SizedBox(),
      selectedTab: MaintenanceTab.dashboard,
      onNotificationsTap: () {},
      onTabSelected: (_) {},
    ),
  }.entries) {
    testWidgets('unread news marks the bell, not the ${entry.key} tab', (
      tester,
    ) async {
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 900);
      await tester.pumpWidget(
        MaterialApp(theme: AppTheme.light, home: entry.value),
      );
      final dot = tester.widget<UnreadDotBadge>(find.byType(UnreadDotBadge));
      expect(dot.show, isTrue);
      tester.view.physicalSize = const Size(1280, 900);
      await tester.pumpAndSettle();
      expect(find.byType(CountBadge), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(RoleSidebar),
          matching: find.byType(CountBadge),
        ),
        findsNothing,
      );
    });
  }

  testWidgets('counts show in the sidebar and on the bell, not at zero', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final count = ValueNotifier(0);
    var opened = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: Scaffold(
          body: RoleShellLayout(
            body: const SizedBox(),
            bottomNav: null,
            header: WideTopBar(
              title: 'Inbox',
              unread: LiveCount(count, () => count.value),
              onNotifications: () => opened++,
            ),
            sidebarItems: [
              RoleSidebarItem(
                icon: AppIcons.inbox,
                label: 'Inbox',
                selected: true,
                onTap: () {},
                count: LiveCount(count, () => count.value),
              ),
            ],
          ),
        ),
      ),
    );
    expect(find.byType(CountBadge), findsNothing);
    count.value = 3;
    await tester.pump();
    expect(find.text('3'), findsNWidgets(2));
    expect(find.bySemanticsLabel('Notifications, 3 unread'), findsOneWidget);
    count.value = 140;
    await tester.pump();
    expect(find.text('99+'), findsNWidgets(2));
    await tester.tap(find.byTooltip('Notifications'));
    expect(opened, 1);
  });

  testWidgets('page content lines up with the title and stops at 1200', (
    tester,
  ) async {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1;
    const body = Key('body');
    for (final (width, left, contentWidth) in [
      (1920.0, 264.0, 1152.0),
      (1280.0, 264.0, 992.0),
      (834.0, 80.0, 746.0),
    ]) {
      tester.view.physicalSize = Size(width, 900);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: const MunicipalScaffold(
            body: SizedBox.expand(key: body),
            selectedTab: MunicipalTab.inbox,
          ),
        ),
      );
      expect(tester.getTopLeft(find.byKey(body)).dx, left);
      expect(tester.getSize(find.byKey(body)).width, contentWidth);
      // Pages pad 16 themselves.
      expect(
        tester.getTopLeft(find.text('Incoming Reports')).dx,
        left + AppSpacing.md,
      );
    }
  });

  testWidgets('a detail page names its parent and goes back', (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    await MockAuthService().initialize();
    await MockAuthService().selectRole(
      AppRole.systemAdministrator,
      adminTier: AdminTier.superAdmin,
    );
    addTearDown(() => MockAuthService().clearUser());
    var backs = 0;
    Widget page({String? parent}) => MaterialApp(
      theme: AppTheme.dark,
      home: AdminPage(
        title: parent == null ? 'Alerts' : 'Alert review',
        parent: parent,
        destination: AdminDrawerDestination.alerts,
        onBack: parent == null ? null : () => backs++,
        appBar: AppBar(title: const Text('phone bar')),
        body: const TextField(),
      ),
    );
    await tester.pumpWidget(page());
    expect(find.text('phone bar'), findsNothing);
    // The sidebar already leads away from a page it lists.
    expect(find.byTooltip('Back'), findsNothing);
    expect(find.text('Report Routing'), findsOneWidget);
    await tester.pumpWidget(page(parent: 'Alerts'));
    expect(find.text('Alert review'), findsOneWidget);
    await tester.tap(find.byTooltip('Back'));
    expect(backs, 1);
    // What was typed survives the window becoming phone sized.
    await tester.enterText(find.byType(TextField), 'half a note');
    tester.view.physicalSize = const Size(500, 900);
    await tester.pump();
    expect(find.text('phone bar'), findsOneWidget);
    expect(find.text('half a note'), findsOneWidget);
  });

  test('initials use the first and last name', () {
    expect(accountInitials('Ama Mensah'), 'AM');
    expect(accountInitials(' kofi  Adu Boateng '), 'KB');
    expect(accountInitials('Efua'), 'E');
    expect(accountInitials('  '), '');
  });
}
