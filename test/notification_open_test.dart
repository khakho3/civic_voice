import 'dart:async';

import 'package:civic_voice/models/app_role.dart';
import 'package:civic_voice/services/notification_inbox_directory.dart';
import 'package:civic_voice/services/notification_navigation.dart';
import 'package:civic_voice/services/notification_open.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _row(String destination, [Map<String, dynamic>? data]) => {
  'id': 'n1',
  'title': 'New help request',
  'body': 'It is waiting.',
  'destination': destination,
  'createdAt': '2026-10-23T10:00:00Z',
  'readAt': null,
  'data': ?data,
};

void main() {
  late List<(String, Object?)> opened;
  late List<String> writes;

  setUp(() {
    opened = [];
    writes = [];
  });

  Future<void> open(
    AppRole role,
    Map<String, dynamic> row, {
    Object id = 'n1',
    int updated = 1,
    bool Function()? canOpen,
  }) {
    final inbox = NotificationInboxDirectory(
      owner: () => InboxOwner('owner', role),
      token: () async => 'token',
      list: (token, cursor) async => {
        'notifications': [row],
        'unreadCount': 1,
        'nextCursor': null,
      },
      write: (token, ids, action) async {
        writes.add('$action ${ids.join(',')}');
        return {'updated': updated};
      },
    );
    return openNotification(
      inbox: inbox,
      id: id,
      role: role,
      fallback: '/notifications',
      canOpen: canOpen ?? () => true,
      push: (route, arguments) => opened.add((route, arguments)),
      resolve: (item, role) =>
          resolveInboxNotification(item, role, canOpenHelpDesk: true),
    );
  }

  test('a new help request opens on the Help Desk, read', () async {
    await open(
      AppRole.systemAdministrator,
      _row('/app/admin/activity', {'type': 'help-new', 'helpId': 'help1'}),
    );
    expect(opened, [('/admin/help-desk/request', 'help1')]);
    expect(writes, ['read n1']);
  });

  test('a reply or a close opens the sender’s request', () async {
    await open(
      AppRole.ministrySupervisor,
      _row('/app/ministry/reports', {'type': 'help-reply', 'helpId': 'help1'}),
    );
    expect(opened, [('/help/request', 'help1')]);
  });

  // Tapping the phone's notification also brings the app to the front, which
  // reads the inbox again while the tap's own read is still out.
  test('the read made on coming back doesn’t lose the tapped item', () async {
    final reads = <Completer<Map<String, dynamic>>>[];
    final inbox = NotificationInboxDirectory(
      owner: () => const InboxOwner('owner', AppRole.systemAdministrator),
      token: () async => 'token',
      list: (token, cursor) {
        reads.add(Completer());
        return reads.last.future;
      },
      write: (token, ids, action) async => {'updated': 1},
    );
    final page = <String, dynamic>{
      'notifications': [
        _row('/app/admin/activity', {'type': 'help-new', 'helpId': 'help1'}),
      ],
      'unreadCount': 1,
      'nextCursor': null,
    };
    final done = openNotification(
      inbox: inbox,
      id: 'n1',
      role: AppRole.systemAdministrator,
      fallback: '/notifications',
      canOpen: () => true,
      push: (route, arguments) => opened.add((route, arguments)),
      resolve: (item, role) =>
          resolveInboxNotification(item, role, canOpenHelpDesk: true),
    );
    await pumpEventQueue();
    final resumed = inbox.refresh();
    await pumpEventQueue();
    reads[0].complete(page);
    await pumpEventQueue();
    reads[1].complete(page);
    await pumpEventQueue();
    // The read after marking it read.
    for (final read in reads.skip(2)) {
      read.complete(page);
    }
    await resumed;
    await done;
    expect(opened, [('/admin/help-desk/request', 'help1')]);
  });

  test('a row that isn’t in the inbox opens the notifications page', () async {
    await open(
      AppRole.citizen,
      _row('/app/reports', {'type': 'help-reply', 'helpId': 'help1'}),
      id: 'gone',
    );
    expect(opened, [('/notifications', null)]);
    expect(writes, isEmpty);
  });

  test('an unconfirmed read opens the notifications page', () async {
    await open(
      AppRole.citizen,
      _row('/app/reports', {'type': 'help-reply', 'helpId': 'help1'}),
      updated: 0,
    );
    expect(opened, [('/notifications', null)]);
  });

  test('nothing opens once the person has changed', () async {
    await open(AppRole.citizen, _row('/app/reports'), canOpen: () => false);
    expect(opened, isEmpty);
    expect(writes, isEmpty);
  });
}
