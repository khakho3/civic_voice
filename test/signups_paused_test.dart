import 'dart:convert';

import 'package:civic_voice/core/theme/app_theme.dart';
import 'package:civic_voice/features/admin/models/admin_system_settings_data.dart';
import 'package:civic_voice/features/admin/screens/admin_system_settings_screen.dart';
import 'package:civic_voice/features/admin/services/admin_system_settings_directory.dart';
import 'package:civic_voice/features/authentication/screens/welcome_screen.dart';
import 'package:civic_voice/services/api_client.dart';
import 'package:civic_voice/services/auth_failure_message.dart';
import 'package:civic_voice/services/maintenance_status_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _settings = {
  'sessionTimeout': '30 minutes',
  'auditLogging': true,
  'allowNewAccountCreation': true,
  'maintenanceMode': false,
  'maintenanceMessage': null,
};

void main() {
  late MaintenanceStatusService original;
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    original = MaintenanceStatusService.instance;
    MaintenanceStatusService.instance = MaintenanceStatusService(
      readStatus: () async => {'maintenanceMode': false},
    );
  });
  tearDown(() => MaintenanceStatusService.instance = original);

  group('paused sign-ups', () {
    test('the public status read sets and clears the pause', () async {
      var body = <String, dynamic>{
        'maintenanceMode': false,
        'signupsPaused': true,
      };
      final service = MaintenanceStatusService(readStatus: () async => body);
      await service.refresh();
      expect(service.signupsPaused.value, isTrue);
      body = {'maintenanceMode': false, 'signupsPaused': false};
      await service.refresh();
      expect(service.signupsPaused.value, isFalse);
    });

    test(
      'a refused sign-up becomes a clear error and sets the pause',
      () async {
        ApiException? caught;
        await http.runWithClient(
          () async {
            try {
              await ApiClient.instance.sendRegistrationOtp('0240000001');
            } on ApiException catch (error) {
              caught = error;
            }
          },
          () => MockClient(
            (_) async => http.Response(
              jsonEncode({
                'error': 'x',
                'code': 'SIGNUPS_PAUSED',
                'signupsPaused': true,
              }),
              503,
            ),
          ),
        );
        expect(caught?.code, 'SIGNUPS_PAUSED');
        expect(MaintenanceStatusService.instance.signupsPaused.value, isTrue);
        expect(authFailureMessage(caught!), signupsPausedMessage);
      },
    );

    testWidgets('Welcome keeps Get Started and Guest closed, Log in open', (
      tester,
    ) async {
      var started = 0, guest = 0, login = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: WelcomeScreen(
            initialPage: 2,
            signupsPaused: true,
            onGetStarted: () => started++,
            onContinueAsGuest: () => guest++,
            onLogin: () => login++,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.text('New sign-ups are paused for now. You can still log in.'),
        findsOneWidget,
      );
      await tester.tap(find.text('Get Started'));
      await tester.tap(find.text('Continue as Guest'));
      await tester.tap(find.textContaining('Already have an account?'));
      expect((started, guest, login), (0, 0, 1));
    });
  });

  group('System Settings sign-up switch', () {
    test('stays hidden when the API sends none, and is sent back', () async {
      expect(
        SystemSettingsData.fromApi(_settings).signupsPausedSupported,
        isFalse,
      );
      expect(
        () => SystemSettingsData.fromApi({..._settings, 'signupsPaused': 1}),
        throwsFormatException,
      );
      final sent = <Map<String, dynamic>>[];
      final directory = AdminSystemSettingsDirectory.forTesting(
        firebaseAvailable: () => true,
        tokenProvider: () async => 'test-token',
        settingsFetcher: (_) async => {..._settings, 'signupsPaused': false},
        sessionSettingsFetcher: (_) async => {'sessionTimeout': '30 minutes'},
        settingsUpdater: (_, fields) async {
          sent.add(fields);
          return {..._settings, ...fields};
        },
      );
      await directory.refresh();
      await directory.save(
        directory.settings.value.copyWith(signupsPaused: true),
      );
      expect(sent.last, containsPair('signupsPaused', true));
      expect(directory.settings.value.signupsPaused, isTrue);
    });

    testWidgets('pausing asks first', (tester) async {
      final directory = AdminSystemSettingsDirectory.instance;
      final previous = directory.settings.value;
      final state = directory.state.value;
      final live = directory.hasLiveSnapshot;
      addTearDown(() {
        directory.settings.value = previous;
        directory.state.value = state;
        directory.hasLiveSnapshot = live;
      });
      directory.settings.value = SystemSettingsData.fromApi({
        ..._settings,
        'signupsPaused': false,
      });
      directory.hasLiveSnapshot = true;
      directory.state.value = AdminSystemSettingsDirectoryState.loaded;
      tester.view.physicalSize = const Size(428, 3200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: const AdminSystemSettingsScreen(),
        ),
      );
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('settings-section-access')));
      await tester.pump();
      expect(find.text('Pause new sign-ups'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('signups-paused-switch')));
      await tester.pump();
      await tester.tap(find.widgetWithText(FilledButton, 'Save Changes'));
      await tester.pumpAndSettle();
      expect(find.text('Pause new sign-ups?'), findsOneWidget);
    });
  });
}
