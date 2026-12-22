import 'package:civic_voice/features/admin/models/admin_system_settings_data.dart';
import 'package:civic_voice/features/admin/services/admin_system_settings_directory.dart';
import 'package:civic_voice/services/maintenance_status_service.dart';
import 'package:civic_voice/widgets/maintenance_gate.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _base = {
  'sessionTimeout': '30 minutes',
  'auditLogging': true,
  'allowNewAccountCreation': true,
};

Widget _app(
  MaintenanceStatusService service, {
  bool superAdmin = false,
  Future<void> Function()? onAdminSignIn,
}) => MaterialApp(
  builder: (context, child) => MaintenanceGate(
    service: service,
    isSuperAdmin: () => superAdmin,
    onAdminSignIn: onAdminSignIn ?? () async {},
    onOpenSettings: () {},
    child: child!,
  ),
  home: const Scaffold(body: Text('App content')),
);

void main() {
  group('MaintenanceStatus.fromJson', () {
    test('reads the public status and ignores the message when off', () {
      final on = MaintenanceStatus.fromJson({
        'maintenanceMode': true,
        'message': ' Back by 3 PM. ',
        'startedAt': '2026-12-17T10:00:00.000Z',
      })!;
      expect(on.maintenanceMode, isTrue);
      expect(on.message, 'Back by 3 PM.');
      expect(on.startedAt, isNotNull);
      final off = MaintenanceStatus.fromJson({
        'maintenanceMode': false,
        'message': 'stale',
      })!;
      expect(off.message, isNull);
      expect(MaintenanceStatus.fromJson({'ok': true}), isNull);
    });
  });

  testWidgets('lets everyone through while maintenance mode is off', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(MaintenanceStatusService(readStatus: () async => {})),
    );
    expect(find.text('App content'), findsOneWidget);
    expect(find.byKey(const ValueKey('maintenance-page')), findsNothing);
  });

  testWidgets(
    'shows the maintenance page to non-Super-Admins and Retry reads again',
    (tester) async {
      var reply = <String, dynamic>{
        'maintenanceMode': true,
        'message': 'Upgrading the database.',
      };
      final service = MaintenanceStatusService(readStatus: () async => reply);
      await service.refresh();
      await tester.pumpWidget(_app(service));
      expect(find.text('CivicVoice is under maintenance'), findsOneWidget);
      expect(find.textContaining('Upgrading the database.'), findsOneWidget);
      expect(find.text('App content'), findsNothing);

      reply = {'maintenanceMode': false};
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(find.text('App content'), findsOneWidget);
    },
  );

  testWidgets(
    'Administrator sign-in lets the app through until the next 503 MAINTENANCE',
    (tester) async {
      final service = MaintenanceStatusService(
        readStatus: () async => {'maintenanceMode': true},
      );
      await service.refresh();
      var signIns = 0;
      await tester.pumpWidget(
        _app(service, onAdminSignIn: () async => signIns++),
      );
      await tester.tap(find.text('Administrator sign-in'));
      await tester.pumpAndSettle();
      expect(signIns, 1);
      expect(find.text('App content'), findsOneWidget);

      service.reportBlocked({'code': 'MAINTENANCE', 'maintenanceMode': true});
      await tester.pumpAndSettle();
      expect(find.text('CivicVoice is under maintenance'), findsOneWidget);
    },
  );

  testWidgets('a Super Admin keeps the app under a banner', (tester) async {
    final service = MaintenanceStatusService(
      readStatus: () async => {'maintenanceMode': true},
    );
    await service.refresh();
    await tester.pumpWidget(_app(service, superAdmin: true));
    expect(find.byKey(const ValueKey('maintenance-banner')), findsOneWidget);
    expect(find.text('App content'), findsOneWidget);
    expect(find.text('Settings'), findsOneWidget);
  });

  testWidgets('a failed status read keeps the app open', (tester) async {
    final service = MaintenanceStatusService(
      readStatus: () async => throw Exception('offline'),
    );
    await service.refresh();
    await tester.pumpWidget(_app(service));
    expect(find.text('App content'), findsOneWidget);
  });

  group('System Settings maintenance fields', () {
    test('stay a Coming Soon row when the API sends none', () {
      final data = SystemSettingsData.fromApi(_base);
      expect(data.maintenanceSupported, isFalse);
      expect(data.maintenanceMode, isFalse);
    });

    test('are read and sent back when the API supports them', () async {
      Map<String, dynamic>? sent;
      final directory = AdminSystemSettingsDirectory.forTesting(
        firebaseAvailable: () => true,
        tokenProvider: () async => 'test-token',
        settingsFetcher: (_) async => {
          ..._base,
          'maintenanceMode': false,
          'maintenanceMessage': null,
        },
        sessionSettingsFetcher: (_) async => {'sessionTimeout': '30 minutes'},
        settingsUpdater: (_, fields) async {
          sent = fields;
          return {..._base, ...fields};
        },
      );
      await directory.refresh();
      final loaded = directory.settings.value;
      expect(loaded.maintenanceSupported, isTrue);

      await directory.save(
        loaded.copyWith(
          maintenanceMode: true,
          maintenanceMessage: '  Back by 3 PM. ',
        ),
      );
      expect(sent, containsPair('maintenanceMode', true));
      expect(sent, containsPair('maintenanceMessage', 'Back by 3 PM.'));
      expect(directory.settings.value.maintenanceMode, isTrue);
    });

    test('rejects a malformed maintenance field', () {
      expect(
        () => SystemSettingsData.fromApi({..._base, 'maintenanceMode': 'yes'}),
        throwsFormatException,
      );
    });
  });
}
