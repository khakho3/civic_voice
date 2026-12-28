import 'package:civic_voice/features/authentication/screens/login_screen.dart';
import 'package:civic_voice/models/app_role.dart';
import 'package:civic_voice/main.dart' as app;
import 'package:civic_voice/services/app_cache_service.dart';
import 'package:civic_voice/services/maintenance_status_service.dart';
import 'package:civic_voice/services/mock_auth_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final status = MaintenanceStatusService.instance;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppCacheService.instance.initialize();
    await AppCacheService.instance.markOnboardingComplete();
    await MockAuthService().clearUser();
  });
  tearDown(() async {
    status.status.value = const MaintenanceStatus(maintenanceMode: false);
    await MockAuthService().clearUser();
  });

  // A guest is a citizen account here.
  for (final (who, role, home) in [
    ('a signed-out person', null, app.AppRoutes.login),
    ('a citizen or guest', AppRole.citizen, app.AppRoutes.citizenDashboard),
    ('an officer', AppRole.municipalOfficer, app.AppRoutes.municipalDashboard),
    (
      'a crew member',
      AppRole.maintenanceTeam,
      app.AppRoutes.maintenanceDashboard,
    ),
  ]) {
    testWidgets('one tap opens sign-in for $who, with no screen in between', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      if (role != null) await MockAuthService().selectRole(role);
      await tester.pumpWidget(app.CivicVoiceApp(initialRoute: home));
      await tester.pump(const Duration(seconds: 1));
      status.reportBlocked({'code': 'MAINTENANCE', 'maintenanceMode': true});
      await tester.pump(const Duration(seconds: 1));
      final page = find.byKey(const ValueKey('maintenance-page'));
      expect(page, findsOneWidget);

      // The API answers the sign-out itself with "under maintenance".
      void refuseSignOut() {
        if (MockAuthService().getCurrentRole() == null) {
          MockAuthService().changes.removeListener(refuseSignOut);
          status.reportBlocked({'maintenanceMode': true});
        }
      }

      if (role != null) MockAuthService().changes.addListener(refuseSignOut);
      await tester.tap(find.text('Go to sign-in'));
      for (var frame = 0; frame < 90; frame++) {
        await tester.pump(const Duration(milliseconds: 16));
        if (page.evaluate().isEmpty) break;
      }
      expect(page, findsNothing);
      expect(MockAuthService().getCurrentRole(), isNull);
      expect(find.byType(Scaffold), findsOneWidget);
      expect(find.byType(LoginScreen).hitTestable(), findsOneWidget);
      const notice = "Under maintenance. You can't sign in or report yet.";
      expect(find.text(notice), findsOneWidget);

      // It goes by itself when CivicVoice is back; sign-in stays.
      status.status.value = const MaintenanceStatus(maintenanceMode: false);
      await tester.pump(const Duration(milliseconds: 16));
      expect(find.text(notice), findsNothing);
      expect(find.byType(LoginScreen).hitTestable(), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });
  }
}
