import 'package:civic_voice/core/theme/app_theme.dart';
import 'package:civic_voice/features/admin/models/admin_system_settings_data.dart';
import 'package:civic_voice/features/admin/screens/admin_system_settings_screen.dart';
import 'package:civic_voice/features/admin/services/admin_system_settings_directory.dart';
import 'package:civic_voice/services/maintenance_status_service.dart';
import 'package:civic_voice/widgets/announcement_banner.dart';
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

Map<String, dynamic> _posted(String id, String message) => {
  'maintenanceMode': false,
  'announcement': {'id': id, 'message': message, 'postedAt': id},
};

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('Announcement', () {
    test('reads a valid announcement and ignores a broken one', () {
      expect(
        Announcement.fromJson({
          'id': '2026-12-18T10:00:00.000Z',
          'message': '  Water works on Friday. ',
        }),
        const Announcement(
          id: '2026-12-18T10:00:00.000Z',
          message: 'Water works on Friday.',
        ),
      );
      expect(Announcement.fromJson(null), isNull);
      expect(Announcement.fromJson({'id': 'soon', 'message': 'Hi'}), isNull);
      expect(
        Announcement.fromJson({'id': '2026-12-18T10:00:00Z', 'message': ' '}),
        isNull,
      );
    });

    test('the public status read sets and clears it', () async {
      var body = _posted('2026-12-18T10:00:00.000Z', 'Water works on Friday.');
      final service = MaintenanceStatusService(readStatus: () async => body);
      await service.refresh();
      expect(service.announcement.value?.message, 'Water works on Friday.');
      body = {'maintenanceMode': false, 'announcement': null};
      await service.refresh();
      expect(service.announcement.value, isNull);
    });
  });

  group('banner', () {
    Future<MaintenanceStatusService> pumpBanner(
      WidgetTester tester,
      Map<String, dynamic> body,
    ) async {
      final service = MaintenanceStatusService(readStatus: () async => body);
      await service.loadDismissedNotice();
      await service.refresh();
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: AnnouncementBanner(
            service: service,
            child: const Scaffold(body: Text('app body')),
          ),
        ),
      );
      return service;
    }

    testWidgets('shows above the app and stays closed for that one', (
      tester,
    ) async {
      final service = await pumpBanner(
        tester,
        _posted('2026-12-18T10:00:00.000Z', 'Water works on Friday.'),
      );
      expect(find.text('Water works on Friday.'), findsOneWidget);
      expect(find.text('app body'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('announcement-dismiss')));
      await tester.pump();
      expect(find.byKey(const ValueKey('announcement-banner')), findsNothing);

      // A fresh start remembers the closed one.
      await pumpBanner(
        tester,
        _posted('2026-12-18T10:00:00.000Z', 'Water works on Friday.'),
      );
      await tester.pump();
      expect(find.byKey(const ValueKey('announcement-banner')), findsNothing);
      expect(service.dismissedAnnouncement.value, '2026-12-18T10:00:00.000Z');
    });

    testWidgets(
      'sits above the app bar at the top, read out, with a full-size close',
      (tester) async {
        tester.view.padding = const FakeViewPadding(top: 90);
        addTearDown(tester.view.resetPadding);
        final semantics = tester.ensureSemantics();
        await pumpBanner(
          tester,
          _posted('2026-12-18T10:00:00.000Z', 'Water works on Friday.'),
        );
        final bar = tester.getRect(
          find.byKey(const ValueKey('announcement-banner')),
        );
        expect(bar.top, 0);
        expect(
          tester.getTopLeft(find.text('app body')).dy,
          greaterThanOrEqualTo(
            tester
                .getBottomLeft(
                  find.byKey(const ValueKey('announcement-dismiss')),
                )
                .dy,
          ),
        );
        expect(
          tester.getSemantics(find.text('Water works on Friday.')),
          isSemantics(isLiveRegion: true, label: 'Water works on Friday.'),
        );
        expect(find.bySemanticsLabel('Close announcement'), findsOneWidget);
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(textContrastGuideline));
        semantics.dispose();
      },
    );

    testWidgets('a long one in a large font leaves most of the screen', (
      tester,
    ) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await pumpBanner(
        tester,
        _posted('2026-12-18T10:00:00.000Z', 'Water works on Friday. ' * 40),
      );
      expect(tester.takeException(), isNull);
      expect(
        tester.getSize(find.byType(Scaffold)).height,
        greaterThan(tester.view.physicalSize.height * .6 / 3),
      );
      expect(
        find.byKey(const ValueKey('announcement-dismiss')).hitTestable(),
        findsOneWidget,
      );
    });

    testWidgets('a changed announcement shows again', (tester) async {
      SharedPreferences.setMockInitialValues({
        'announcement_dismissed': '2026-12-18T10:00:00.000Z',
      });
      await pumpBanner(
        tester,
        _posted('2026-12-18T11:00:00.000Z', 'Water works moved to Saturday.'),
      );
      await tester.pump();
      expect(find.text('Water works moved to Saturday.'), findsOneWidget);
    });
  });

  group('System Settings announcement', () {
    test('stays hidden when the API sends none', () {
      final data = SystemSettingsData.fromApi(_settings);
      expect(data.announcementSupported, isFalse);
    });

    test('sends a push only for a new or changed message', () async {
      final sent = <Map<String, dynamic>>[];
      final original = MaintenanceStatusService.instance;
      MaintenanceStatusService.instance = MaintenanceStatusService(
        readStatus: () async => {'maintenanceMode': false},
      );
      addTearDown(() => MaintenanceStatusService.instance = original);
      final directory = AdminSystemSettingsDirectory.forTesting(
        firebaseAvailable: () => true,
        tokenProvider: () async => 'test-token',
        settingsFetcher: (_) async => {
          ..._settings,
          'announcementMessage': null,
        },
        sessionSettingsFetcher: (_) async => {'sessionTimeout': '30 minutes'},
        settingsUpdater: (_, fields) async {
          sent.add(fields);
          final saved = Map<String, dynamic>.of(fields)
            ..remove('sendAnnouncementPush');
          return {..._settings, ...saved};
        },
      );
      await directory.refresh();
      final loaded = directory.settings.value;
      expect(loaded.announcementSupported, isTrue);
      await directory.save(
        loaded.copyWith(
          announcementMessage: ' Water works on Friday. ',
          sendAnnouncementPush: true,
        ),
      );
      expect(
        sent.last,
        containsPair('announcementMessage', 'Water works on Friday.'),
      );
      expect(sent.last, containsPair('sendAnnouncementPush', true));
      final saved = directory.settings.value;
      expect(saved.announcementMessage, 'Water works on Friday.');
      expect(saved.sendAnnouncementPush, isFalse);

      // Same text with the switch still on sends no push.
      await directory.save(saved.copyWith(sendAnnouncementPush: true));
      expect(sent.last.containsKey('sendAnnouncementPush'), isFalse);

      await directory.save(
        directory.settings.value.copyWith(announcementMessage: ''),
      );
      expect(sent.last, containsPair('announcementMessage', null));
    });

    test('rejects a malformed announcement', () {
      expect(
        () => SystemSettingsData.fromApi({
          ..._settings,
          'announcementMessage': 5,
        }),
        throwsFormatException,
      );
    });

    testWidgets(
      'the phone switch shows only for a new message, then confirms',
      (tester) async {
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
          'announcementMessage': null,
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

        final pushSwitch = find.byKey(
          const ValueKey('announcement-push-switch'),
        );
        await tester.tap(
          find.byKey(const ValueKey('settings-section-availability')),
        );
        await tester.pump();
        expect(find.text('Announcement'), findsOneWidget);
        expect(pushSwitch, findsNothing);
        // The announcement shows as a summary until it is opened.
        expect(
          find.byKey(const ValueKey('announcement-message-field')),
          findsNothing,
        );
        await tester.tap(
          find.byKey(const ValueKey('settings-more-announcement')),
        );
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const ValueKey('announcement-message-field')),
          'Water works on Friday.',
        );
        // The open row grows to show the switch.
        await tester.pumpAndSettle();
        expect(pushSwitch, findsOneWidget);
        await tester.tap(pushSwitch);
        await tester.pump();
        await tester.tap(find.widgetWithText(FilledButton, 'Save Changes'));
        await tester.pumpAndSettle();
        expect(find.text('Post and notify everyone?'), findsOneWidget);
      },
    );
  });
}
