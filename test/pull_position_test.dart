import 'package:civic_voice/core/theme/app_theme.dart';
import 'package:civic_voice/core/widgets/ghana_refresh_indicator.dart';
import 'package:civic_voice/features/admin/models/admin_maintenance_team_data.dart';
import 'package:civic_voice/features/admin/models/admin_role_management_data.dart';
import 'package:civic_voice/features/admin/models/admin_user_management_data.dart';
import 'package:civic_voice/features/admin/screens/admin_maintenance_teams_screen.dart';
import 'package:civic_voice/features/admin/screens/admin_overview_screen.dart';
import 'package:civic_voice/features/admin/screens/admin_user_management_screen.dart';
import 'package:civic_voice/features/admin/services/admin_maintenance_team_directory.dart';
import 'package:civic_voice/features/admin/services/admin_user_directory.dart';
import 'package:civic_voice/features/citizen/models/civic_report.dart';
import 'package:civic_voice/features/citizen/screens/citizen_dashboard_screen.dart';
import 'package:civic_voice/features/citizen/screens/citizen_reports_screen.dart';
import 'package:civic_voice/features/citizen/services/report_crud_service.dart';
import 'package:civic_voice/features/maintenance/screens/assigned_tasks_screen.dart';
import 'package:civic_voice/features/maintenance/screens/dashboard_screen.dart';
import 'package:civic_voice/features/ministry/screens/ministry_analytics_screen.dart';
import 'package:civic_voice/features/ministry/screens/ministry_dashboard_screen.dart';
import 'package:civic_voice/features/ministry/screens/ministry_municipal_performance_screen.dart';
import 'package:civic_voice/features/ministry/screens/ministry_reports_screen.dart';
import 'package:civic_voice/features/municipal/screens/municipal_active_reports_screen.dart';
import 'package:civic_voice/features/municipal/screens/municipal_dashboard_screen.dart';
import 'package:civic_voice/features/municipal/screens/municipal_inbox_screen.dart';
import 'package:civic_voice/features/municipal/screens/municipal_resolved_reports_screen.dart';
import 'package:civic_voice/features/citizen/widgets/civic_app_chrome.dart';
import 'package:civic_voice/models/app_role.dart';
import 'package:civic_voice/services/app_cache_service.dart';
import 'package:civic_voice/services/mock_auth_service.dart';
import 'package:civic_voice/widgets/announcement_banner.dart';
import 'package:civic_voice/widgets/civic_filter_chip.dart';
import 'package:civic_voice/widgets/notification_inbox_panel.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'ministry_review_fixtures.dart';
import 'ministry_widget_test.dart'
    show ministryDashboardFixture, ministryReportsFixture;

const _panel = ValueKey('ghana-refresh-panel');

/// Pull to refresh opens right under the app bar and takes everything below
/// it along, also with a notice above the app.
void main() {
  Future<void> none() async {}
  void nothing() {}
  final screens = <String, (AppRole, Widget Function())>{
    'Citizen Home': (AppRole.citizen, () => const CitizenDashboardScreen()),
    'Citizen Reports': (AppRole.citizen, () => const CitizenReportsScreen()),
    'Live notifications': (
      AppRole.citizen,
      () => Builder(
        builder: (context) {
          final top = civicContentPadding(context).top;
          return NotificationInboxPanel(
            role: AppRole.citizen,
            topOffset: top,
            padding: EdgeInsets.only(top: top + AppSpacing.lg),
          );
        },
      ),
    ),
    'Officer Home': (
      AppRole.municipalOfficer,
      () => const MunicipalDashboardScreen(),
    ),
    'Officer Inbox': (
      AppRole.municipalOfficer,
      () => const MunicipalInboxScreen(),
    ),
    'Officer Active': (
      AppRole.municipalOfficer,
      () => const MunicipalActiveReportsScreen(),
    ),
    'Officer Resolved': (
      AppRole.municipalOfficer,
      () => const MunicipalResolvedReportsScreen(),
    ),
    'Maintenance Home': (
      AppRole.maintenanceTeam,
      () => const DashboardScreen(),
    ),
    'Maintenance Tasks': (
      AppRole.maintenanceTeam,
      () => const AssignedTasksScreen(),
    ),
    'Ministry Home': (
      AppRole.ministrySupervisor,
      () => MinistryDashboardScreen(
        data: ministryDashboardFixture(),
        onRefresh: none,
      ),
    ),
    'Ministry Analytics': (
      AppRole.ministrySupervisor,
      () => MinistryAnalyticsScreen(
        reports: reviewDirectory().reports,
        asOf: reviewNow,
        onRefresh: none,
      ),
    ),
    'Ministry Municipalities': (
      AppRole.ministrySupervisor,
      () => MinistryMunicipalPerformanceScreen(
        reports: reviewDirectory().reports,
        areas: const [],
        onRefresh: none,
      ),
    ),
    'Ministry Reports': (
      AppRole.ministrySupervisor,
      () => MinistryReportsScreen(
        data: ministryReportsFixture(),
        onRefresh: none,
      ),
    ),
    'Admin Home': (
      AppRole.systemAdministrator,
      () => AdminOverviewScreen(
        superAdmin: true,
        onUsers: nothing,
        onTeams: nothing,
        onActivity: nothing,
        onAlerts: nothing,
        onRoles: nothing,
        onSettings: nothing,
        onProfile: nothing,
        onNotifications: nothing,
      ),
    ),
    'Admin Users': (
      AppRole.systemAdministrator,
      () => const AdminUserManagementScreen(),
    ),
    'Admin Teams': (
      AppRole.systemAdministrator,
      () => const AdminMaintenanceTeamsScreen(),
    ),
    // Admin Activity: admin_activity_ptr_test.dart.
  };

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppCacheService.instance.initialize(accountId: 'pull');
    ReportCrudService.instance.reports.value = const [
      CivicReport(
        id: 'a',
        referenceNumber: 'CV-1',
        title: 'Blocked drain',
        location: 'Madina',
        timeLabel: 'Now',
        status: ReportStatus.underReview,
      ),
    ];
    addTearDown(() => ReportCrudService.instance.reports.value = const []);
    AdminUserDirectory.instance
      ..users.value = mockAdminUsers()
      ..state.value = AdminUserDirectoryState.loaded
      ..hasLiveSnapshot = true
      ..firebaseAvailableForTesting = true;
    addTearDown(
      () => AdminUserDirectory.instance.firebaseAvailableForTesting = null,
    );
    MaintenanceTeamDirectory.instance
      ..teams.value = mockMaintenanceTeams()
      ..state.value = MaintenanceTeamDirectoryState.loaded;
  });

  for (final notice in [false, true]) {
    for (final MapEntry(key: name, value: (role, screen)) in screens.entries) {
      testWidgets('$name${notice ? ' under a notice' : ''}', (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1;
        tester.view.padding = const FakeViewPadding(top: 40, bottom: 24);
        addTearDown(tester.view.reset);
        await MockAuthService().selectRole(
          role,
          adminTier: role == AppRole.systemAdministrator
              ? AdminTier.superAdmin
              : null,
        );
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            builder: (_, child) => notice
                ? NoticeBar(
                    icon: AppIcons.announcement,
                    message: 'Water works on Friday.',
                    closeLabel: 'Close',
                    onClose: () {},
                    child: child!,
                  )
                : child!,
            home: screen(),
          ),
        );
        await tester.pump(const Duration(seconds: 1));
        await tester.pump(const Duration(seconds: 1));

        final page = tester.getRect(find.byType(GhanaRefreshIndicator).first);
        final chips = find.byType(CivicFilterChip).hitTestable();
        final chipTop = chips.evaluate().isEmpty
            ? null
            : tester.getTopLeft(chips.first).dy;
        final finger = await tester.startGesture(page.center);
        for (var i = 0; i < 10; i++) {
          await finger.moveBy(const Offset(0, 9));
          await tester.pump(const Duration(milliseconds: 16));
        }

        final navigator = tester.getTopLeft(find.byType(Navigator).first).dy;
        final bar = navigator + (notice ? 0 : 40) + AppDimensions.headerHeight;
        final panel = tester.getRect(find.byKey(_panel));
        expect(panel.top, bar);
        expect(panel.height, greaterThan(30));
        if (chipTop != null) {
          expect(
            tester.getTopLeft(chips.first).dy - chipTop,
            moreOrLessEquals(panel.height, epsilon: 0.5),
          );
        }

        await finger.moveBy(const Offset(0, -200));
        await finger.up();
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 1));
      });
    }
  }
}
