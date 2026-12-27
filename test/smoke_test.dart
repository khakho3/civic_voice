// A short check that the app still opens, and that each role can sign in and
// reach its Home: flutter test test/smoke_test.dart
//
// Sign-in is faked and the API address can't answer (test/flutter_test_config),
// so nothing leaves this computer.
import 'package:civic_voice/features/admin/screens/admin_dashboard_screen.dart';
import 'package:civic_voice/features/authentication/screens/login_screen.dart';
import 'package:civic_voice/features/authentication/screens/registration_screen.dart';
import 'package:civic_voice/features/citizen/screens/citizen_dashboard_screen.dart';
import 'package:civic_voice/features/maintenance/screens/dashboard_screen.dart';
import 'package:civic_voice/features/ministry/screens/ministry_dashboard_screen.dart';
import 'package:civic_voice/features/municipal/screens/municipal_dashboard_screen.dart';
import 'package:civic_voice/main.dart';
import 'package:civic_voice/services/app_cache_service.dart';
import 'package:civic_voice/services/idle_session_timer.dart';
import 'package:civic_voice/services/mock_auth_service.dart';
import 'package:civic_voice/services/notification_directory.dart';
import 'package:civic_voice/services/password_session_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'password_session_test.dart' show account;

/// Some screens keep a loading orb turning, so wait a set time, not for
/// everything to settle.
Future<void> _wait(WidgetTester tester) async {
  for (var frame = 0; frame < 30; frame++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppCacheService.instance.initialize();
    await NotificationDirectory.instance.initialize();
    await MockAuthService().initialize();
    await MockAuthService().clearUser();
    addTearDown(IdleSessionTimer.instance.cancel);
  });

  testWidgets('the sign-in and create account screens open', (tester) async {
    await tester.pumpWidget(
      const CivicVoiceApp(initialRoute: AppRoutes.login),
    );
    await _wait(tester);
    expect(find.byType(LoginScreen), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(
      const CivicVoiceApp(
        key: ValueKey('register'),
        initialRoute: AppRoutes.registration,
      ),
    );
    await _wait(tester);
    expect(find.byType(RegistrationScreen), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    expect(tester.takeException(), isNull);
  });

  for (final (role, home) in [
    ('CITIZEN', CitizenDashboardScreen),
    ('MUNICIPAL', MunicipalDashboardScreen),
    ('MAINTENANCE', DashboardScreen),
    ('MINISTRY', MinistryDashboardScreen),
    ('ADMIN', AdminDashboardScreen),
  ]) {
    testWidgets('$role signs in and reaches Home', (tester) async {
      final sessions = PasswordSessionService(
        passwordLogin: (_, _) async => 'handoff',
        exchange: (_) async =>
            const PasswordIdentity(uid: 'smoke-uid', idToken: 'smoke-token'),
        sync: (_) async => account(role: role, uid: 'smoke-uid'),
      );
      await tester.pumpWidget(
        CivicVoiceApp(
          initialRoute: AppRoutes.login,
          passwordSessions: sessions,
        ),
      );
      await _wait(tester);
      tester.widget<LoginScreen>(find.byType(LoginScreen)).onSignIn!(
        '0240000000',
        'smoke-password',
        true,
      );
      await _wait(tester);
      expect(find.byType(home), findsOneWidget);
      expect(find.byType(LoginScreen), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
      expect(tester.takeException(), isNull);
    });
  }
}
