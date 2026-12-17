import 'package:civic_voice/features/admin/models/admin_system_settings_data.dart';
import 'package:civic_voice/features/admin/services/admin_system_settings_directory.dart';
import 'package:civic_voice/services/maintenance_status_service.dart';
import 'package:civic_voice/widgets/maintenance_gate.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _base = {
  'sessionTimeout': '30 minutes',
  'auditLogging': true,
  'allowNewAccountCreation': true,
  'maintenanceMode': false,
  'maintenanceMessage': null,
};

Widget _app(MaintenanceStatusService service, {bool superAdmin = false}) =>
    MaterialApp(
      builder: (context, child) => MaintenanceGate(
        service: service,
        isSuperAdmin: () => superAdmin,
        onAdminSignIn: () async {},
        onOpenSettings: () {},
        child: child!,
      ),
      home: const Scaffold(body: Text('App content')),
    );

String _iso(DateTime time) => time.toUtc().toIso8601String();

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('MaintenanceStatus.fromJson planned window', () {
    test('reads upcoming only while off, and endsAt only while on', () {
      final start = DateTime.now().add(const Duration(hours: 3));
      final end = start.add(const Duration(hours: 2));
      final upcoming = {'startsAt': _iso(start), 'endsAt': _iso(end)};
      final off = MaintenanceStatus.fromJson({
        'maintenanceMode': false,
        'message': 'Database upgrade.',
        'upcoming': upcoming,
      })!;
      expect(off.hasUpcoming, isTrue);
      expect(off.message, 'Database upgrade.');
      expect(off.nextChange!.isAtSameMomentAs(start), isTrue);
      final on = MaintenanceStatus.fromJson({
        'maintenanceMode': true,
        'endsAt': _iso(end),
        'upcoming': upcoming,
      })!;
      expect(on.hasUpcoming, isFalse);
      expect(on.nextChange!.isAtSameMomentAs(end), isTrue);
      expect(
        MaintenanceStatus.fromJson({
          'maintenanceMode': false,
          'upcoming': {'startsAt': 'soon'},
        })!.hasUpcoming,
        isFalse,
      );
    });
  });

  testWidgets('shows everyone a closable notice before a planned window', (
    tester,
  ) async {
    final start = DateTime.now().add(const Duration(hours: 3));
    final service = MaintenanceStatusService(
      readStatus: () async => {
        'maintenanceMode': false,
        'message': 'Database upgrade.',
        'upcoming': {
          'startsAt': _iso(start),
          'endsAt': _iso(start.add(const Duration(hours: 2))),
        },
      },
    );
    await service.refresh();
    await tester.pumpWidget(_app(service));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('maintenance-notice')), findsOneWidget);
    expect(find.textContaining('Database upgrade.'), findsOneWidget);
    expect(find.text('App content'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('maintenance-notice-dismiss')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('maintenance-notice')), findsNothing);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('maintenance_notice_dismissed'), isNotNull);
    service.dispose();
  });

  testWidgets('re-reads the status when a planned window starts', (
    tester,
  ) async {
    var now = DateTime(2026, 12, 17, 12);
    final start = now.add(const Duration(minutes: 1));
    final end = start.add(const Duration(hours: 2));
    var reads = 0;
    var reply = <String, dynamic>{
      'maintenanceMode': false,
      'upcoming': {'startsAt': _iso(start), 'endsAt': _iso(end)},
    };
    final service = MaintenanceStatusService(
      readStatus: () async {
        reads += 1;
        return reply;
      },
      now: () => now,
    );
    await service.refresh();
    await tester.pumpWidget(_app(service));
    expect(reads, 1);

    reply = {'maintenanceMode': true, 'endsAt': _iso(end)};
    now = start;
    await tester.pump(const Duration(seconds: 62));
    await tester.pumpAndSettle();
    expect(reads, 2);
    expect(find.text('CivicVoice is under maintenance'), findsOneWidget);
    expect(find.textContaining('Expected back'), findsOneWidget);
    service.dispose();
  });

  group('System Settings planned window', () {
    test('validates like the API', () {
      final now = DateTime(2026, 12, 17, 12);
      SystemSettingsData at(DateTime? start, DateTime? end) =>
          mockSystemSettings().copyWith(
            maintenanceWindowStart: start,
            maintenanceWindowEnd: end,
          );
      final tomorrow = DateTime(2026, 12, 18, 10);
      expect(at(null, null).maintenanceWindowError(now), isNull);
      expect(at(tomorrow, null).maintenanceWindowError(now), contains('both'));
      expect(
        at(
          tomorrow,
          tomorrow.subtract(const Duration(hours: 1)),
        ).maintenanceWindowError(now),
        contains('after it starts'),
      );
      expect(
        at(
          DateTime(2026, 12, 17, 8),
          DateTime(2026, 12, 17, 10),
        ).maintenanceWindowError(now),
        contains('future'),
      );
      expect(
        at(
          DateTime(2027, 4, 1, 10),
          DateTime(2027, 4, 1, 12),
        ).maintenanceWindowError(now),
        contains('90 days'),
      );
      expect(
        at(
          tomorrow,
          tomorrow.add(const Duration(days: 8)),
        ).maintenanceWindowError(now),
        contains('7 days'),
      );
      expect(
        at(
          tomorrow,
          tomorrow.add(const Duration(hours: 2)),
        ).maintenanceWindowError(now),
        isNull,
      );
    });

    test(
      'sends maintenanceWindow only when it changed, and null to cancel',
      () async {
        final sentBodies = <Map<String, dynamic>>[];
        var stored = <String, dynamic>{
          ..._base,
          'maintenanceWindowStart': null,
          'maintenanceWindowEnd': null,
        };
        final directory = AdminSystemSettingsDirectory.forTesting(
          firebaseAvailable: () => true,
          tokenProvider: () async => 'test-token',
          settingsFetcher: (_) async => stored,
          sessionSettingsFetcher: (_) async => {'sessionTimeout': '30 minutes'},
          settingsUpdater: (_, fields) async {
            sentBodies.add(Map.of(fields));
            final next = Map<String, dynamic>.of(fields);
            final hasWindow = next.containsKey('maintenanceWindow');
            final window = next.remove('maintenanceWindow') as Map?;
            stored = {
              ...stored,
              ...next,
              if (hasWindow) 'maintenanceWindowStart': window?['startsAt'],
              if (hasWindow) 'maintenanceWindowEnd': window?['endsAt'],
            };
            return stored;
          },
        );
        await directory.refresh();
        final loaded = directory.settings.value;
        expect(loaded.maintenanceWindowSupported, isTrue);

        final start = DateTime.now().add(const Duration(days: 2));
        final end = start.add(const Duration(hours: 2));
        await directory.save(
          loaded.copyWith(
            maintenanceWindowStart: start,
            maintenanceWindowEnd: end,
          ),
        );
        expect(sentBodies.last['maintenanceWindow'], {
          'startsAt': _iso(start),
          'endsAt': _iso(end),
        });
        final scheduled = directory.settings.value;
        expect(scheduled.hasMaintenanceWindow, isTrue);

        await directory.save(scheduled.copyWith(auditLogging: false));
        expect(sentBodies.last.containsKey('maintenanceWindow'), isFalse);

        await directory.save(
          directory.settings.value.copyWith(clearMaintenanceWindow: true),
        );
        expect(sentBodies.last.containsKey('maintenanceWindow'), isTrue);
        expect(sentBodies.last['maintenanceWindow'], isNull);
      },
    );

    test('loads a window that already ended as no window', () {
      final data = SystemSettingsData.fromApi({
        ..._base,
        'maintenanceWindowStart': '2026-01-01T10:00:00.000Z',
        'maintenanceWindowEnd': '2026-01-01T12:00:00.000Z',
      });
      expect(data.maintenanceWindowSupported, isTrue);
      expect(data.hasMaintenanceWindow, isFalse);
    });
  });
}
