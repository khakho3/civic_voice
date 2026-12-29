import 'dart:convert';

import 'package:civic_voice/core/theme/app_theme.dart';
import 'package:civic_voice/features/admin/models/admin_system_settings_data.dart';
import 'package:civic_voice/features/admin/screens/admin_system_settings_screen.dart';
import 'package:civic_voice/features/admin/services/admin_system_settings_directory.dart';
import 'package:civic_voice/services/api_client.dart';
import 'package:civic_voice/services/app_version.dart';
import 'package:civic_voice/services/maintenance_status_service.dart';
import 'package:civic_voice/widgets/app_update_gate.dart';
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
  tearDown(() {
    MaintenanceStatusService.instance = original;
    ApiClient.appVersion = null;
  });

  group('app versions', () {
    test('parse as semver and ignore a build suffix', () {
      expect(parseAppVersion('1.10.0')!.core, [1, 10, 0]);
      expect(parseAppVersion(' 1.4.0+12 ')!.core, [1, 4, 0]);
      expect(parseAppVersion('1.4.0-beta.2')!.prerelease, ['beta', '2']);
      for (final bad in ['1.4', 'v1.4.0', '01.4.0', '1.04.0', '1.4.0-01']) {
        expect(parseAppVersion(bad), isNull, reason: bad);
      }
      expect(parseAppVersion(null), isNull);
    });

    test('prereleases sort before their release', () {
      const ordered = [
        '1.0.0-alpha',
        '1.0.0-alpha.1',
        '1.0.0-alpha.beta',
        '1.0.0-beta',
        '1.0.0-beta.2',
        '1.0.0-beta.11',
        '1.0.0-rc.1',
        '1.0.0',
      ];
      for (var i = 1; i < ordered.length; i++) {
        final older = parseAppVersion(ordered[i - 1])!;
        final newer = parseAppVersion(ordered[i])!;
        expect(older.compareTo(newer), isNegative, reason: ordered[i]);
      }
      expect(
        appUpdateRequired(installed: '1.4.0-beta.3', minimum: '1.4.0'),
        isTrue,
      );
      expect(
        appUpdateRequired(installed: '1.4.1-beta.1', minimum: '1.4.0'),
        isFalse,
      );
    });

    test('only an older readable install has to update', () {
      expect(appUpdateRequired(installed: '1.9.0', minimum: '1.10.0'), isTrue);
      expect(appUpdateRequired(installed: '1.10.0', minimum: '1.9.0'), isFalse);
      expect(appUpdateRequired(installed: '1.4.0', minimum: '1.4.0'), isFalse);
      expect(appUpdateRequired(installed: null, minimum: '9.0.0'), isFalse);
      expect(appUpdateRequired(installed: '1.0.0', minimum: 'soon'), isFalse);
      expect(appUpdateRequired(installed: '1.0.0', minimum: null), isFalse);
    });
  });

  group('status and requests', () {
    test('the public status read sets and clears the minimum', () async {
      var body = <String, dynamic>{
        'maintenanceMode': false,
        'minAppVersion': ' 1.4.0 ',
      };
      final service = MaintenanceStatusService(readStatus: () async => body);
      await service.refresh();
      expect(service.minAppVersion.value, '1.4.0');
      body = {'maintenanceMode': false, 'minAppVersion': null};
      await service.refresh();
      expect(service.minAppVersion.value, isNull);
    });

    test('every request names this app version', () async {
      ApiClient.appVersion = '1.2.3';
      String? sent;
      await http.runWithClient(
        () => ApiClient.instance.getStatus(),
        () => MockClient((request) async {
          sent = request.headers['X-CivicVoice-App-Version'];
          return http.Response(jsonEncode({'maintenanceMode': false}), 200);
        }),
      );
      expect(sent, '1.2.3');
    });

    test('a 426 becomes a clear error and shows the update page', () async {
      await http.runWithClient(
        () async {
          await expectLater(
            ApiClient.instance.getStatus(),
            throwsA(
              isA<ApiException>()
                  .having((e) => e.statusCode, 'status', 426)
                  .having((e) => e.code, 'code', 'APP_UPDATE_REQUIRED'),
            ),
          );
        },
        () => MockClient(
          (_) async => http.Response(
            jsonEncode({
              'error': 'Update CivicVoice to keep using it.',
              'code': 'APP_UPDATE_REQUIRED',
              'minAppVersion': '2.0.0',
            }),
            426,
          ),
        ),
      );
      expect(MaintenanceStatusService.instance.minAppVersion.value, '2.0.0');
    });
  });

  group('update page', () {
    Future<void> pumpGate(
      WidgetTester tester, {
      required String? installed,
      Uri? storeUrl,
      Future<bool> Function(Uri)? openStore,
    }) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: AppUpdateGate(
            installedVersion: installed,
            storeUrl: storeUrl,
            openStore: openStore,
            child: const Text('app body'),
          ),
        ),
      );
    }

    testWidgets('stays out of the way when this install is new enough', (
      tester,
    ) async {
      MaintenanceStatusService.instance.minAppVersion.value = '1.4.0';
      await pumpGate(tester, installed: '1.4.0');
      expect(find.text('app body'), findsOneWidget);
      expect(find.byKey(const ValueKey('app-update-page')), findsNothing);
    });

    testWidgets('blocks an older install and opens the store', (tester) async {
      Uri? opened;
      MaintenanceStatusService.instance.minAppVersion.value = '2.0.0';
      await pumpGate(
        tester,
        installed: '1.4.0',
        storeUrl: Uri.parse('https://play.google.com/store/apps/details'),
        openStore: (url) async {
          opened = url;
          return true;
        },
      );
      expect(find.text('app body'), findsNothing);
      expect(find.text('Update CivicVoice'), findsOneWidget);
      expect(find.textContaining('Update to 2.0.0'), findsOneWidget);
      await tester.tap(find.text('Update now'));
      await tester.pump();
      expect(opened?.host, 'play.google.com');
      expect(find.text('Check again'), findsOneWidget);
    });

    testWidgets('without a store link it only offers to check again', (
      tester,
    ) async {
      MaintenanceStatusService.instance.minAppVersion.value = '2.0.0';
      await pumpGate(tester, installed: '1.4.0');
      expect(find.text('Update now'), findsNothing);
      await tester.tap(find.text('Check again'));
      await tester.pumpAndSettle();
      // The fake status read sends no minimum, so the old one stays.
      expect(find.byKey(const ValueKey('app-update-page')), findsOneWidget);
    });
  });

  group('System Settings minimum version', () {
    test('stays hidden when the API sends none', () {
      final data = SystemSettingsData.fromApi(_settings);
      expect(data.minAppVersionSupported, isFalse);
      expect(data.minAppVersion, '');
    });

    test('is read and sent back trimmed, or as null when empty', () async {
      final sent = <Map<String, dynamic>>[];
      final directory = AdminSystemSettingsDirectory.forTesting(
        firebaseAvailable: () => true,
        tokenProvider: () async => 'test-token',
        settingsFetcher: (_) async => {..._settings, 'minAppVersion': null},
        sessionSettingsFetcher: (_) async => {'sessionTimeout': '30 minutes'},
        settingsUpdater: (_, fields) async {
          sent.add(fields);
          return {..._settings, ...fields};
        },
      );
      await directory.refresh();
      final loaded = directory.settings.value;
      expect(loaded.minAppVersionSupported, isTrue);
      await directory.save(loaded.copyWith(minAppVersion: ' 1.4.0 '));
      expect(sent.last, containsPair('minAppVersion', '1.4.0'));
      expect(directory.settings.value.minAppVersion, '1.4.0');
      await directory.save(
        directory.settings.value.copyWith(minAppVersion: '  '),
      );
      expect(sent.last, containsPair('minAppVersion', null));
    });

    test('rejects a malformed minimum', () {
      expect(
        () => SystemSettingsData.fromApi({..._settings, 'minAppVersion': 140}),
        throwsFormatException,
      );
    });

    test('the field accepts only a plain version', () {
      expect(minAppVersionError(''), isNull);
      expect(minAppVersionError('1.4.0'), isNull);
      expect(minAppVersionError('1.4'), isNotNull);
      expect(minAppVersionError('1.4.0+3'), isNotNull);
      expect(minAppVersionError('1.4.0-beta.1'), isNotNull);
      expect(minAppVersionError('01.4.0'), isNotNull);
    });

    testWidgets('a bad version shows why and blocks Save', (tester) async {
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
        'minAppVersion': null,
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

      final field = find.byKey(const ValueKey('min-app-version-field'));
      await tester.tap(find.byKey(const ValueKey('settings-section-access')));
      await tester.pump();
      expect(find.text('Minimum app version'), findsOneWidget);
      expect(field, findsNothing);
      await tester.tap(
        find.byKey(const ValueKey('settings-more-min-app-version')),
      );
      await tester.pumpAndSettle();
      await tester.enterText(field, '1.4');
      await tester.pump();
      expect(find.text('Use a version like 1.4.0.'), findsOneWidget);
      FilledButton save() => tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'Save Changes'),
      );
      expect(save().onPressed, isNull);

      await tester.enterText(field, '1.4.0');
      await tester.pump();
      expect(find.text('Use a version like 1.4.0.'), findsNothing);
      expect(save().onPressed, isNotNull);
    });
  });
}
