import 'package:civic_voice/core/theme/app_theme.dart';
import 'package:civic_voice/features/admin/models/admin_system_settings_data.dart';
import 'package:civic_voice/features/admin/screens/admin_system_settings_screen.dart';
import 'package:civic_voice/features/admin/services/admin_system_settings_directory.dart';
import 'package:civic_voice/features/citizen/screens/photo_upload_screen.dart';
import 'package:civic_voice/services/maintenance_status_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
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

  group('report photo limits from the status read', () {
    test('only whole numbers within the API ceilings are taken', () {
      expect(
        EvidenceLimits.fromJson({
          'minReportPhotos': 2,
          'maxReportPhotos': 3,
          'maxPhotoSizeMb': 4,
        }),
        const EvidenceLimits(
          minReportPhotos: 2,
          maxReportPhotos: 3,
          maxPhotoSizeMb: 4,
        ),
      );
      expect(EvidenceLimits.fromJson(null), isNull);
      expect(
        EvidenceLimits.fromJson({
          'minReportPhotos': 2,
          'maxReportPhotos': 9,
          'maxPhotoSizeMb': 4,
        }),
        isNull,
      );
      expect(
        EvidenceLimits.fromJson({
          'minReportPhotos': 2,
          'maxReportPhotos': 3,
          'maxPhotoSizeMb': '4',
        }),
        isNull,
      );
    });

    test('refresh keeps the defaults until the API sends limits', () async {
      var body = <String, dynamic>{'maintenanceMode': false};
      final service = MaintenanceStatusService(readStatus: () async => body);
      await service.refresh();
      expect(service.evidenceLimits.value, EvidenceLimits.defaults);
      body = {
        'maintenanceMode': false,
        'evidenceLimits': {
          'minReportPhotos': 2,
          'maxReportPhotos': 3,
          'maxPhotoSizeMb': 1,
        },
      };
      await service.refresh();
      expect(service.evidenceLimits.value.maxReportPhotos, 3);
      expect(service.evidenceLimits.value.maxPhotoBytes, 1024 * 1024);
    });

    testWidgets('the photo step counts against the saved maximum', (
      tester,
    ) async {
      MaintenanceStatusService.instance.evidenceLimits.value =
          const EvidenceLimits(
            minReportPhotos: 2,
            maxReportPhotos: 3,
            maxPhotoSizeMb: 1,
          );
      tester.view.physicalSize = const Size(428, 2600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: PhotoUploadScreen(
            initialPhotos: [XFile('a.jpg'), XFile('b.jpg')],
            initialPhotoIsFromCamera: const [true, false],
          ),
        ),
      );
      await tester.pump();
      expect(find.text('2 of 3 added.'), findsOneWidget);

      FilledButton next() => tester.widget<FilledButton>(
        find.ancestor(
          of: find.text('Continue'),
          matching: find.byWidgetPredicate((w) => w is FilledButton),
        ),
      );
      expect(next().onPressed, isNotNull);
      MaintenanceStatusService.instance.evidenceLimits.value =
          const EvidenceLimits(
            minReportPhotos: 1,
            maxReportPhotos: 1,
            maxPhotoSizeMb: 1,
          );
      await tester.pump();
      expect(find.text('2 of 1 added. Remove 1 to continue.'), findsOneWidget);
      expect(next().onPressed, isNull);
    });
  });

  group('System Settings photo limits', () {
    test('parse, stay hidden on an older API, and are sent back', () async {
      expect(
        SystemSettingsData.fromApi(_settings).evidenceLimitsSupported,
        isFalse,
      );
      expect(
        () => SystemSettingsData.fromApi({
          ..._settings,
          'maxReportPhotos': 6,
          'maxPhotoSizeMb': 10,
        }),
        throwsFormatException,
      );
      final sent = <Map<String, dynamic>>[];
      final directory = AdminSystemSettingsDirectory.forTesting(
        firebaseAvailable: () => true,
        tokenProvider: () async => 'test-token',
        settingsFetcher: (_) async => {
          ..._settings,
          'maxReportPhotos': 5,
          'maxPhotoSizeMb': 10,
        },
        sessionSettingsFetcher: (_) async => {'sessionTimeout': '30 minutes'},
        settingsUpdater: (_, fields) async {
          sent.add(fields);
          return {..._settings, ...fields};
        },
      );
      await directory.refresh();
      await directory.save(
        directory.settings.value.copyWith(
          maxReportPhotos: 3,
          maxPhotoSizeMb: 4,
        ),
      );
      expect(sent.last, containsPair('maxReportPhotos', 3));
      expect(sent.last, containsPair('maxPhotoSizeMb', 4));
      expect(directory.settings.value.maxReportPhotos, 3);
      expect(directory.settings.value.maxPhotoSizeMb, 4);
    });

    testWidgets('both rows show when the API sends the limits', (tester) async {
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
        'maxReportPhotos': 4,
        'maxPhotoSizeMb': 6,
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
      await tester.tap(find.byKey(const ValueKey('settings-section-photos')));
      await tester.pump();
      expect(find.byKey(const ValueKey('max-report-photos')), findsOneWidget);
      expect(find.byKey(const ValueKey('max-photo-size')), findsOneWidget);
      expect(find.text('Up to 4'), findsOneWidget);
      expect(find.text('6 MB'), findsOneWidget);
    });
  });
}
