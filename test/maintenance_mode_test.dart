import 'package:civic_voice/features/admin/models/admin_system_settings_data.dart';
import 'package:civic_voice/features/admin/services/admin_system_settings_directory.dart';
import 'package:civic_voice/services/maintenance_status_service.dart';
import 'package:civic_voice/widgets/breathing_dot.dart';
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
  ValueNotifier<bool>? signedIn,
  bool signingIn = false,
  ValueNotifier<bool>? settingsOpen,
  VoidCallback? onReopened,
  Widget home = const Scaffold(body: Text('App content')),
}) => MaterialApp(
  builder: (context, child) => MaintenanceGate(
    service: service,
    isSuperAdmin: () => superAdmin,
    onAdminSignIn: onAdminSignIn ?? () async {},
    onOpenSettings: () {},
    settingsOpen: settingsOpen,
    isSignedIn: () => signedIn?.value ?? false,
    isSigningIn: () => signingIn,
    onReopened: onReopened,
    roleChanges: signedIn,
    child: child!,
  ),
  home: home,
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

      // The rings around the wrench keep breathing, so this never settles.
      reply = {'maintenanceMode': false};
      await tester.tap(find.text('Retry'));
      await tester.pump();
      await tester.pumpAndSettle();
      expect(find.text('App content'), findsOneWidget);
    },
  );

  testWidgets(
    'Go to sign-in lets the app through until the next 503 MAINTENANCE',
    (tester) async {
      final service = MaintenanceStatusService(
        readStatus: () async => {'maintenanceMode': true},
      );
      await service.refresh();
      var signIns = 0;
      await tester.pumpWidget(
        _app(service, onAdminSignIn: () async => signIns++),
      );
      await tester.tap(find.text('Go to sign-in'));
      await tester.pumpAndSettle();
      expect(signIns, 1);
      expect(find.text('App content'), findsOneWidget);
      const notice = "Under maintenance. You can't sign in or report yet.";
      expect(find.text(notice), findsOneWidget);
      expect(find.text('Settings'), findsNothing);

      service.reportBlocked({'code': 'MAINTENANCE', 'maintenanceMode': true});
      await tester.pump();
      expect(find.text('CivicVoice is under maintenance'), findsOneWidget);
      expect(find.text(notice), findsNothing);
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

  testWidgets('the banner drops its Settings link on System Settings', (
    tester,
  ) async {
    final service = MaintenanceStatusService(
      readStatus: () async => {'maintenanceMode': true},
    );
    await service.refresh();
    final open = ValueNotifier(false);
    await tester.pumpWidget(
      _app(service, superAdmin: true, settingsOpen: open),
    );
    final bar = find.byKey(const ValueKey('maintenance-banner'));
    final height = tester.getSize(bar).height;
    expect(find.text('Settings').hitTestable(), findsOneWidget);
    open.value = true;
    await tester.pump();
    expect(find.text('Settings').hitTestable(), findsNothing);
    expect(find.bySemanticsLabel('Settings'), findsNothing);
    expect(tester.getSize(bar).height, height);
    open.value = false;
    await tester.pump();
    expect(find.text('Settings').hitTestable(), findsOneWidget);
  });

  testWidgets(
    'an ordinary account signing in gets the page, never its dashboard',
    (tester) async {
      final service = MaintenanceStatusService(
        readStatus: () async => {'maintenanceMode': true},
      );
      await service.refresh();
      final signedIn = ValueNotifier(false);
      await tester.pumpWidget(_app(service, signedIn: signedIn));
      await tester.tap(find.text('Go to sign-in'));
      await tester.pump();
      expect(find.text('App content'), findsOneWidget);
      signedIn.value = true;
      await tester.pump();
      expect(find.text('App content'), findsNothing);
      expect(find.byKey(const ValueKey('maintenance-page')), findsOneWidget);
    },
  );

  testWidgets('a status read during sign-in leaves the sign-in screen up', (
    tester,
  ) async {
    final service = MaintenanceStatusService(
      readStatus: () async => {'maintenanceMode': true},
    );
    await tester.pumpWidget(_app(service, signingIn: true));
    await service.refresh();
    await tester.pump();
    expect(find.text('App content'), findsOneWidget);
  });

  testWidgets('what was being typed survives maintenance', (tester) async {
    var reply = {'maintenanceMode': false};
    var reopened = 0;
    final service = MaintenanceStatusService(readStatus: () async => reply);
    await tester.pumpWidget(
      _app(
        service,
        onReopened: () => reopened++,
        home: const Scaffold(body: TextField()),
      ),
    );
    await tester.enterText(find.byType(TextField), 'Broken pipe');
    reply = {'maintenanceMode': true};
    await service.refresh();
    await tester.pump();
    expect(find.text('Broken pipe'), findsNothing);
    expect(reopened, 0);
    reply = {'maintenanceMode': false};
    await service.refresh();
    await tester.pumpAndSettle();
    expect(find.text('Broken pipe'), findsOneWidget);
    expect(reopened, 1);
  });

  testWidgets('the wrench rings stand still with reduced motion', (
    tester,
  ) async {
    final service = MaintenanceStatusService(
      readStatus: () async => {'maintenanceMode': true},
    );
    await service.refresh();
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pumpWidget(_app(service));
    await tester.pumpAndSettle();
    expect(find.byType(BreathingBadge), findsOneWidget);
  });

  test(
    'a recent status read is not repeated, and one read is shared',
    () async {
      var reads = 0;
      var now = DateTime(2026, 12, 24, 12);
      final service = MaintenanceStatusService(
        readStatus: () async {
          reads++;
          return {'maintenanceMode': false};
        },
        now: () => now,
      );
      await Future.wait([service.refresh(), service.refresh()]);
      await service.refreshIfOlder(const Duration(seconds: 10));
      expect(reads, 1);
      now = now.add(const Duration(seconds: 11));
      await service.refreshIfOlder(const Duration(seconds: 10));
      expect(reads, 2);
    },
  );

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
