import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:civic_voice/core/constants/app_assets.dart';
import 'package:civic_voice/features/authentication/screens/login_screen.dart';
import 'package:civic_voice/features/citizen/screens/citizen_dashboard_screen.dart';
import 'package:civic_voice/main.dart';
import 'package:civic_voice/models/app_role.dart';
import 'package:civic_voice/services/api_client.dart';
import 'package:civic_voice/services/app_cache_service.dart';
import 'package:civic_voice/services/mock_auth_service.dart';
import 'package:civic_voice/services/startup_connection.dart';
import 'package:civic_voice/widgets/offline_session_banner.dart';
import 'package:civic_voice/widgets/startup_unreachable_view.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Launch must never wait on the network (prod bug, Dec 22): with no
/// network, a slow network or the API down, the app opens on the saved
/// session, Login, or a clear "Can't reach CivicVoice" state.
void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppCacheService.instance.initialize();
    await MockAuthService().initialize();
    await MockAuthService().clearUser();
    await AppCacheService.instance.markOnboardingComplete();
    await AppCacheService.instance.setBiometricLockEnabled(false);
    StartupConnection.instance.reset();
    ApiClient.baseUrl = 'http://127.0.0.1:1';
  });

  Finder splash() => find.image(const AssetImage(AppAssets.splashIcon));

  testWidgets('slow network: opens on the saved session after the budget', (
    tester,
  ) async {
    await MockAuthService().selectRole(AppRole.citizen);
    final restore = Completer<void>();
    var releases = 0;
    await tester.pumpWidget(
      CivicVoiceApp.startup(
        restoreSession: (_) => restore.future,
        releaseLaunchFrame: () => releases++,
        configureNotifications: () async {},
        startupBudget: const Duration(seconds: 4),
        hasSignedInIdentity: () => true,
      ),
    );
    await tester.pump(const Duration(seconds: 3));
    expect(find.byType(CitizenDashboardScreen), findsNothing);

    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    // Opening animation over the home, then it goes.
    for (var i = 0; i < 70; i++) {
      await tester.pump(const Duration(milliseconds: 10));
    }
    expect(splash(), findsNothing);
    expect(find.byType(CitizenDashboardScreen), findsOneWidget);
    expect(releases, 1);

    // The check finishes later and confirms the same session: no jump.
    restore.complete();
    await tester.pumpAndSettle();
    expect(find.byType(CitizenDashboardScreen), findsOneWidget);
  });

  testWidgets('API down: saved session opens with the offline banner', (
    tester,
  ) async {
    await MockAuthService().selectRole(AppRole.citizen);
    var attempts = 0;
    await tester.pumpWidget(
      CivicVoiceApp.startup(
        restoreSession: (_) async {
          attempts++;
          if (attempts == 1) {
            StartupConnection.instance.markUnreachable();
          } else {
            StartupConnection.instance.markReached();
          }
        },
        releaseLaunchFrame: () {},
        configureNotifications: () async {},
        hasSignedInIdentity: () => true,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(CitizenDashboardScreen), findsOneWidget);
    expect(find.byType(OfflineSessionBanner), findsOneWidget);
    expect(find.text("Can't reach CivicVoice. Showing saved data."), findsOne);

    await tester.tap(find.byKey(const ValueKey('offline-session-retry')));
    await tester.pumpAndSettle();
    expect(attempts, 2);
    expect(
      find.text("Can't reach CivicVoice. Showing saved data."),
      findsNothing,
    );
    expect(find.byType(CitizenDashboardScreen), findsOneWidget);
  });

  testWidgets(
    'no network and no saved session: shows Can\'t reach with Retry',
    (tester) async {
      var attempts = 0;
      await tester.pumpWidget(
        CivicVoiceApp.startup(
          restoreSession: (_) async {
            attempts++;
            if (attempts == 1) {
              StartupConnection.instance.markUnreachable();
              return;
            }
            StartupConnection.instance.markReached();
            await MockAuthService().selectRole(AppRole.citizen);
          },
          releaseLaunchFrame: () {},
          configureNotifications: () async {},
          hasSignedInIdentity: () => true,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(StartupUnreachableView), findsOneWidget);
      expect(find.text("Can't reach CivicVoice"), findsOneWidget);
      expect(splash(), findsNothing);

      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(attempts, 2);
      expect(find.byType(StartupUnreachableView), findsNothing);
      expect(find.byType(CitizenDashboardScreen), findsOneWidget);
    },
  );

  testWidgets('Can\'t reach screen: Sign in again opens Login', (tester) async {
    final restore = Completer<void>();
    await tester.pumpWidget(
      CivicVoiceApp.startup(
        restoreSession: (_) => restore.future,
        releaseLaunchFrame: () {},
        configureNotifications: () async {},
        startupBudget: const Duration(seconds: 4),
        hasSignedInIdentity: () => true,
      ),
    );
    // Slow network with nothing saved: the budget shows the state too.
    await tester.pump(const Duration(seconds: 4));
    await tester.pump();
    expect(find.byType(StartupUnreachableView), findsOneWidget);

    await tester.tap(find.text('Sign in again'));
    await tester.pumpAndSettle();
    expect(find.byType(LoginScreen), findsOneWidget);
    restore.complete();
    await tester.pumpAndSettle();
    expect(find.byType(LoginScreen), findsOneWidget);
  });

  testWidgets('an unexpected startup error never leaves the splash up', (
    tester,
  ) async {
    await MockAuthService().selectRole(AppRole.citizen);
    await tester.pumpWidget(
      CivicVoiceApp.startup(
        restoreSession: (_) async => throw StateError('handshake failed'),
        releaseLaunchFrame: () {},
        configureNotifications: () async {},
        hasSignedInIdentity: () => true,
      ),
    );
    await tester.pumpAndSettle();
    expect(splash(), findsNothing);
    expect(find.byType(CitizenDashboardScreen), findsOneWidget);
  });

  testWidgets('a late check that ends the session moves to Login', (
    tester,
  ) async {
    await MockAuthService().selectRole(AppRole.citizen);
    final restore = Completer<void>();
    await tester.pumpWidget(
      CivicVoiceApp.startup(
        restoreSession: (_) async {
          await restore.future;
          await MockAuthService().clearUser();
        },
        releaseLaunchFrame: () {},
        configureNotifications: () async {},
        startupBudget: const Duration(seconds: 4),
        hasSignedInIdentity: () => false,
      ),
    );
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    expect(find.byType(CitizenDashboardScreen), findsOneWidget);

    restore.complete();
    await tester.pumpAndSettle();
    expect(find.byType(LoginScreen), findsOneWidget);
  });

  testWidgets('signed out with no network opens Login, not a wait', (
    tester,
  ) async {
    await tester.pumpWidget(
      CivicVoiceApp.startup(
        restoreSession: (_) async {
          StartupConnection.instance.markUnreachable();
        },
        releaseLaunchFrame: () {},
        configureNotifications: () async {},
        hasSignedInIdentity: () => false,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.byType(OfflineSessionBanner), findsOneWidget);
    expect(
      find.text("Can't reach CivicVoice. Showing saved data."),
      findsNothing,
    );
  });
}
