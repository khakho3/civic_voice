import 'dart:async';

import 'package:civic_voice/features/admin/services/admin_resource.dart';
import 'package:civic_voice/features/admin/services/admin_system_settings_directory.dart';
import 'package:civic_voice/features/admin/services/admin_user_directory.dart';
import 'package:civic_voice/models/app_role.dart';
import 'package:civic_voice/services/api_client.dart';
import 'package:civic_voice/services/live_reads.dart';
import 'package:civic_voice/services/live_records.dart';
import 'package:civic_voice/services/live_updates.dart';
import 'package:civic_voice/services/maintenance_status_service.dart';
import 'package:civic_voice/services/notification_inbox_directory.dart';
import 'package:civic_voice/services/screen_hold.dart';
import 'package:flutter_test/flutter_test.dart';

class _Updates extends LiveUpdates {
  void Function(LiveChanges)? hear;
  Object? session;
  int wakes = 0;
  bool isLive = true;

  @override
  bool get live => isLive;
  @override
  void Function() subscribe(void Function(LiveChanges) listener) {
    hear = listener;
    return () => hear = null;
  }

  @override
  void follow(Object? session) => this.session = session;
  @override
  void setVisible(bool visible) {}
  @override
  void wake() => wakes++;
}

Map<String, dynamic> _settings(String timeout) => {
  'sessionTimeout': timeout,
  'auditLogging': false,
  'allowNewAccountCreation': true,
};

void main() {
  group('what the app keeps up to date', () {
    late _Updates updates;
    late MaintenanceStatusService status;
    late Map<String, dynamic> answer;
    late int statusReads, reads;
    late bool superAdmin;
    late LiveRecords live;

    void start(WidgetTester tester) {
      updates = _Updates();
      answer = {'maintenanceMode': false};
      statusReads = reads = 0;
      superAdmin = false;
      final now = tester.binding.clock.now;
      final hold = ScreenHold(now: now);
      status = MaintenanceStatusService(
        now: now,
        readStatus: () async {
          statusReads++;
          return answer;
        },
      );
      live = LiveRecords(
        updates: updates,
        status: status,
        role: () => AppRole.citizen,
        superAdmin: () => superAdmin,
        random: () => 0,
        hold: hold,
        readsFor: (_) => [
          LiveRead(
            topics: const {'reports'},
            hold: hold,
            read: () async => reads++,
          ),
        ],
      )..start();
      addTearDown(live.dispose);
    }

    testWidgets('nothing is read for an account that signed out', (
      tester,
    ) async {
      start(tester);
      updates.hear!({'reports': true});
      await tester.pump();
      expect(reads, 0);
      live.follow('a');
      expect(updates.session, 'a');
      updates.hear!({'reports': true});
      await tester.pump();
      expect(reads, 1);
      live.follow(null);
      expect(updates.session, isNull);
      updates.hear!({'reports': true});
      await tester.pump();
      expect(reads, 1);
      live.dispose();
    });

    testWidgets('maintenance stops the reads, except for a Super Admin', (
      tester,
    ) async {
      start(tester);
      live.follow('a');
      answer = {'maintenanceMode': true};
      updates.hear!({'status': true});
      await tester.pump();
      expect(status.status.value.maintenanceMode, isTrue);
      updates.hear!(null);
      await tester.pump();
      expect(reads, 0);
      superAdmin = true;
      updates.hear!({'reports': true});
      await tester.pump();
      expect(reads, 1);

      answer = {'maintenanceMode': false};
      updates.hear!({'status': true});
      await tester.pump();
      expect(updates.wakes, 1, reason: 'goes live again at once');
      live.dispose();
    });

    testWidgets('without a connection the status is read once a minute', (
      tester,
    ) async {
      start(tester);
      await tester.pump(const Duration(minutes: 5));
      expect(statusReads, 0, reason: 'the connection brings it');
      updates.isLive = false;
      await tester.pump(const Duration(seconds: 65));
      expect(statusReads, 1);
      live.setVisible(false);
      await tester.pump(const Duration(minutes: 5));
      expect(statusReads, 1);
      live.dispose();
    });

    testWidgets('a status read from before the change is not the last word', (
      tester,
    ) async {
      start(tester);
      final early = Completer<Map<String, dynamic>>();
      var first = true;
      status = MaintenanceStatusService(
        readStatus: () async {
          if (!first) return {'maintenanceMode': true};
          first = false;
          return early.future;
        },
      );
      live.dispose();
      live = LiveRecords(
        updates: updates,
        status: status,
        role: () => null,
        random: () => 0,
        hold: ScreenHold(now: tester.binding.clock.now),
      )..start();
      unawaited(status.refresh());
      updates.hear!({'status': true});
      await tester.pump();
      early.complete({'maintenanceMode': false});
      await tester.pump();
      expect(status.status.value.maintenanceMode, isTrue);
      live.dispose();
    });
  });

  group('AdminResource.check', () {
    late Future<Map<String, dynamic>> Function() answer;
    late AdminResource<int> resource;
    setUp(() {
      resource = AdminResource<int>(
        owner: () => 'me',
        credential: () async => 'token',
        fetch: (_) => answer(),
        parse: (raw) => raw['n'] as int,
      );
    });
    tearDown(() => resource.dispose());

    test('brings what is new without a loader', () async {
      answer = () async => {'n': 1};
      await resource.check();
      expect(resource.data, isNull, reason: 'nothing was opened yet');
      await resource.load();
      var loaders = 0;
      resource.addListener(() => loaders += resource.loading ? 1 : 0);
      answer = () async => {'n': 2};
      await resource.check();
      expect(resource.data, 2);
      expect(loaders, 0);
    });

    test('keeps what is shown when the service does not answer', () async {
      answer = () async => {'n': 1};
      await resource.load();
      answer = () async =>
          throw const ApiException(statusCode: 503, message: 'down');
      await resource.check();
      expect(resource.data, 1);
      expect(resource.failure, isNull);
    });

    test('takes away what is no longer theirs to see', () async {
      answer = () async => {'n': 1};
      await resource.load();
      answer = () async =>
          throw const ApiException(statusCode: 403, message: 'no');
      await resource.check();
      expect(resource.data, isNull);
    });

    test('an answer from before a normal refresh is dropped', () async {
      answer = () async => {'n': 1};
      await resource.load();
      final slow = Completer<Map<String, dynamic>>();
      answer = () => slow.future;
      final check = resource.check();
      await Future<void>.delayed(Duration.zero);
      answer = () async => {'n': 3};
      await resource.load();
      slow.complete({'n': 2});
      await check;
      expect(resource.data, 3);
    });
  });

  test('the notification list is read again without a loader', () async {
    var unread = 1;
    var fails = false;
    final inbox = NotificationInboxDirectory(
      owner: () => const InboxOwner('a:1', AppRole.citizen),
      token: () async => 'token',
      list: (_, _) async {
        if (fails) throw StateError('down');
        return {
          'notifications': <Object?>[],
          'unreadCount': unread,
          'nextCursor': null,
        };
      },
      write: (_, _, _) async => {},
    );
    addTearDown(inbox.dispose);
    await inbox.refresh();
    unread = 2;
    final seen = <InboxStatus>{};
    inbox.addListener(() => seen.add(inbox.status));
    await inbox.check();
    expect(inbox.page!.unreadCount, 2);
    expect(seen, {InboxStatus.ready});
    fails = true;
    await expectLater(inbox.check(), throwsStateError);
    expect(inbox.page!.unreadCount, 2);
    expect(inbox.status, InboxStatus.ready);
  });

  test('settings saved elsewhere show without a loader', () async {
    var timeout = '30 minutes';
    final directory = AdminSystemSettingsDirectory.forTesting(
      firebaseAvailable: () => true,
      tokenProvider: () async => 'token',
      settingsFetcher: (_) async => _settings(timeout),
      sessionSettingsFetcher: (_) async => _settings(timeout),
      settingsUpdater: (_, _) async => _settings('60 minutes'),
    );
    await directory.check();
    expect(directory.hasLiveSnapshot, isFalse);
    await directory.refresh();
    timeout = '15 minutes';
    var loaders = 0;
    directory.loading.addListener(() => loaders++);
    await directory.check();
    expect(directory.settings.value.sessionTimeout, '15 minutes');
    expect(loaders, 0);
  });

  test('a quiet users read keeps the list when it fails', () async {
    final directory = AdminUserDirectory.instance;
    addTearDown(() {
      directory.invalidateAndClear();
      directory.firebaseAvailableForTesting = null;
      directory.tokenProviderForTesting = null;
      directory.listUsersForTesting = null;
    });
    var reads = 0;
    directory.firebaseAvailableForTesting = true;
    directory.tokenProviderForTesting = () async => 'token';
    directory.listUsersForTesting = (_) async {
      reads++;
      if (reads > 1) throw const ApiException(statusCode: 503, message: 'down');
      return [];
    };
    await directory.refresh(quiet: true);
    expect(reads, 0, reason: 'nothing was opened yet');
    await directory.refresh();
    var loaders = 0;
    directory.loading.addListener(() => loaders++);
    await expectLater(directory.refresh(quiet: true), throwsA(anything));
    expect(directory.hasLiveSnapshot, isTrue);
    expect(directory.state.value, AdminUserDirectoryState.loaded);
    expect(loaders, 0);
  });
}
