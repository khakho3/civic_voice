import 'package:civic_voice/core/theme/app_theme.dart';
import 'package:civic_voice/features/admin/models/admin_system_settings_data.dart';
import 'package:civic_voice/features/admin/screens/admin_system_settings_screen.dart';
import 'package:civic_voice/features/admin/services/admin_system_settings_directory.dart';
import 'package:civic_voice/services/maintenance_status_service.dart';
import 'package:civic_voice/widgets/maintenance_gate.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _settings = {
  'sessionTimeout': '30 minutes',
  'auditLogging': true,
  'allowNewAccountCreation': true,
  'maintenanceMode': false,
  'maintenanceMessage': null,
};

Widget _gate(MaintenanceStatusService service) => MaterialApp(
  builder: (context, child) => MaintenanceGate(
    service: service,
    isSuperAdmin: () => false,
    onAdminSignIn: () async {},
    onOpenSettings: () {},
    child: child!,
  ),
  home: const Scaffold(body: Text('App content')),
);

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

  group('support contact from the status read', () {
    test('is trimmed, and only read while maintenance mode is on', () {
      final on = MaintenanceStatus.fromJson({
        'maintenanceMode': true,
        'support': {'email': ' help@example.com ', 'phone': '  '},
      })!;
      expect(on.supportEmail, 'help@example.com');
      expect(on.supportPhone, isNull);
      expect(on.hasSupport, isTrue);
      final off = MaintenanceStatus.fromJson({
        'maintenanceMode': false,
        'support': {'email': 'help@example.com', 'phone': '+233 30 000 0000'},
      })!;
      expect(off.hasSupport, isFalse);
    });

    testWidgets('the maintenance page shows the contact when one is set', (
      tester,
    ) async {
      final service = MaintenanceStatusService(
        readStatus: () async => {
          'maintenanceMode': true,
          'support': {'email': 'help@example.com', 'phone': '+233 30 000 0000'},
        },
      );
      await service.refresh();
      await tester.pumpWidget(_gate(service));
      expect(find.text('Need help?'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('maintenance-support-email')),
        findsOneWidget,
      );
      expect(find.text('+233 30 000 0000'), findsOneWidget);
    });

    testWidgets('the maintenance page shows no contact line without one', (
      tester,
    ) async {
      final service = MaintenanceStatusService(
        readStatus: () async => {'maintenanceMode': true},
      );
      await service.refresh();
      await tester.pumpWidget(_gate(service));
      expect(find.text('CivicVoice is under maintenance'), findsOneWidget);
      expect(find.byKey(const ValueKey('maintenance-support')), findsNothing);
    });
  });

  group('System Settings support contact', () {
    test('checks the same rules as the API', () {
      expect(supportEmailError(''), isNull);
      expect(supportEmailError('help@example.com'), isNull);
      expect(supportEmailError('not an email'), isNotNull);
      expect(supportPhoneError('+233 (30) 000-0000'), isNull);
      expect(supportPhoneError('12'), isNotNull);
      expect(supportPhoneError('call me'), isNotNull);
    });

    test('parses, stays hidden on an older API, and blanks clear', () async {
      expect(
        SystemSettingsData.fromApi(_settings).supportContactSupported,
        isFalse,
      );
      expect(
        () => SystemSettingsData.fromApi({
          ..._settings,
          'supportEmail': 7,
          'supportPhone': null,
        }),
        throwsFormatException,
      );
      final sent = <Map<String, dynamic>>[];
      final directory = AdminSystemSettingsDirectory.forTesting(
        firebaseAvailable: () => true,
        tokenProvider: () async => 'test-token',
        settingsFetcher: (_) async => {
          ..._settings,
          'supportEmail': null,
          'supportPhone': '+233 30 000 0000',
        },
        sessionSettingsFetcher: (_) async => {'sessionTimeout': '30 minutes'},
        settingsUpdater: (_, fields) async {
          sent.add(fields);
          return {..._settings, ...fields};
        },
      );
      await directory.refresh();
      expect(directory.settings.value.supportPhone, '+233 30 000 0000');
      await directory.save(
        directory.settings.value.copyWith(
          supportEmail: ' help@example.com ',
          supportPhone: '  ',
        ),
      );
      expect(sent.last, containsPair('supportEmail', 'help@example.com'));
      expect(sent.last, containsPair('supportPhone', null));
      expect(directory.settings.value.supportEmail, 'help@example.com');
      expect(directory.settings.value.supportPhone, '');
    });

    testWidgets('both fields show when the API sends them', (tester) async {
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
        'supportEmail': 'help@example.com',
        'supportPhone': null,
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
      // The contact shows as a summary until its section is opened.
      expect(find.text('help@example.com'), findsOneWidget);
      expect(find.byKey(const ValueKey('support-email-field')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('settings-section-support')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('support-email-field')), findsOneWidget);
      expect(find.byKey(const ValueKey('support-phone-field')), findsOneWidget);
      final email = tester.widget<TextField>(
        find.byKey(const ValueKey('support-email-field')),
      );
      expect(email.controller!.text, 'help@example.com');
    });
  });
}
