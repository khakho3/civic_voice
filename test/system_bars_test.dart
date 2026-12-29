import 'package:civic_voice/core/theme/app_system_bars.dart';
import 'package:civic_voice/core/theme/app_theme.dart';
import 'package:civic_voice/core/theme/theme_controller.dart';
import 'package:civic_voice/features/admin/models/admin_role_management_data.dart';
import 'package:civic_voice/main.dart' as app;
import 'package:civic_voice/models/app_role.dart';
import 'package:civic_voice/models/ghana_assemblies_data.dart';
import 'package:civic_voice/models/region.dart';
import 'package:civic_voice/services/app_cache_service.dart';
import 'package:civic_voice/services/maintenance_status_service.dart';
import 'package:civic_voice/services/mock_auth_service.dart';
import 'package:civic_voice/widgets/evidence_image_viewer.dart';
import 'package:civic_voice/widgets/nav_selected_pill.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// What the phone was last told: dark icons on a light bar, or the reverse.
Brightness? get _icons => SystemChrome.latestStyle?.statusBarIconBrightness;

const _darkIcons = Brightness.dark;
const _lightIcons = Brightness.light;

void main() {
  void phone(WidgetTester tester) {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1;
    tester.view.padding = const FakeViewPadding(top: 48, bottom: 24);
    addTearDown(tester.view.reset);
  }

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    NavPillIcon.reset();
    addTearDown(() {
      MockAuthService().clearUser();
      ThemeController.mode.value = ThemeMode.system;
      final service = MaintenanceStatusService.instance;
      service.status.value = MaintenanceStatus.off;
      service.announcement.value = null;
    });
  });

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  // Android keeps the last style it was given. The sign-in screens ask for
  // light icons over their photo, so every screen after them has to ask again.
  Future<void> signInTo(WidgetTester tester, String route) async {
    await AppCacheService.instance.initialize(accountId: 'bars');
    await tester.pumpWidget(
      const app.CivicVoiceApp(initialRoute: app.AppRoutes.login),
    );
    await settle(tester);
    expect(_icons, _lightIcons);
    tester
        .state<NavigatorState>(find.byType(Navigator).first)
        .pushNamedAndRemoveUntil(route, (_) => false);
    await settle(tester);
  }

  final homes = <String, (AppRole, AdminTier?, String)>{
    'Citizen': (AppRole.citizen, null, app.AppRoutes.citizenDashboard),
    'Officer': (
      AppRole.municipalOfficer,
      null,
      app.AppRoutes.municipalDashboard,
    ),
    'Crew': (AppRole.maintenanceTeam, null, app.AppRoutes.maintenanceDashboard),
    'Ministry': (
      AppRole.ministrySupervisor,
      null,
      app.AppRoutes.ministryDashboard,
    ),
    'assembly Admin': (
      AppRole.systemAdministrator,
      AdminTier.admin,
      app.AppRoutes.adminDashboard,
    ),
    'Super Admin': (
      AppRole.systemAdministrator,
      AdminTier.superAdmin,
      app.AppRoutes.adminDashboard,
    ),
  };

  for (final MapEntry(key: role, value: (appRole, tier, route))
      in homes.entries) {
    for (final mode in [ThemeMode.light, ThemeMode.dark]) {
      testWidgets('$role home has readable icons after sign-in, ${mode.name}', (
        tester,
      ) async {
        phone(tester);
        await MockAuthService().initialize();
        await MockAuthService().selectRole(
          appRole,
          adminTier: tier,
          region: tier == AdminTier.admin ? Region.ashanti : null,
          assembly: tier == AdminTier.admin
              ? assemblyNamed(Region.ashanti, 'Kumasi')
              : null,
        );
        ThemeController.mode.value = mode;
        await signInTo(tester, route);
        expect(_icons, mode == ThemeMode.light ? _darkIcons : _lightIcons);
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 1));
      });
    }
  }

  testWidgets('a notice bar at the top keeps them readable', (tester) async {
    phone(tester);
    await MockAuthService().initialize();
    await MockAuthService().selectRole(
      AppRole.systemAdministrator,
      adminTier: AdminTier.superAdmin,
    );
    ThemeController.mode.value = ThemeMode.light;
    final service = MaintenanceStatusService.instance;
    await signInTo(tester, app.AppRoutes.adminDashboard);
    service.status.value = const MaintenanceStatus(maintenanceMode: true);
    await settle(tester);
    expect(find.byKey(const ValueKey('maintenance-banner')), findsOne);
    expect(_icons, _darkIcons);

    service.status.value = MaintenanceStatus.off;
    service.announcement.value = const Announcement(id: 'a1', message: 'Hello');
    await settle(tester);
    expect(find.byKey(const ValueKey('announcement-banner')), findsOne);
    expect(_icons, _darkIcons);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('sign-in keeps light icons over its photo', (tester) async {
    phone(tester);
    await AppCacheService.instance.initialize(accountId: 'bars');
    ThemeController.mode.value = ThemeMode.light;
    await tester.pumpWidget(
      const app.CivicVoiceApp(initialRoute: app.AppRoutes.login),
    );
    await settle(tester);
    expect(_icons, _lightIcons);

    // Changing the theme on the next screen follows at once.
    tester
        .state<NavigatorState>(find.byType(Navigator).first)
        .pushNamed(app.AppRoutes.forgotPassword);
    await settle(tester);
    expect(_icons, _darkIcons);
    ThemeController.mode.value = ThemeMode.dark;
    await settle(tester);
    expect(_icons, _lightIcons);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('onboarding is bright in the dark theme too', (tester) async {
    phone(tester);
    ThemeController.mode.value = ThemeMode.dark;
    await tester.pumpWidget(
      const app.CivicVoiceApp(initialRoute: app.AppRoutes.welcome),
    );
    await settle(tester);
    expect(_icons, _darkIcons);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the photo viewer has light icons, and gives them back', (
    tester,
  ) async {
    phone(tester);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        builder: (context, child) => AppSystemBars(child: child!),
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => EvidenceImageViewer.open(context, 'missing.png'),
            child: const Text('Open'),
          ),
        ),
      ),
    );
    expect(_icons, _darkIcons);
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(_icons, _lightIcons);
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(_icons, _darkIcons);
  });
}
