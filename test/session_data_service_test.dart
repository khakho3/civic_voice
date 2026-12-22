import 'dart:async';

import 'package:civic_voice/features/admin/services/admin_system_activity_directory.dart';
import 'package:civic_voice/features/admin/services/admin_system_settings_directory.dart';
import 'package:civic_voice/features/admin/services/admin_user_directory.dart';
import 'package:civic_voice/models/app_role.dart';
import 'package:civic_voice/services/session_data_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('starts every role load before any of them finishes', () async {
    final started = <String>[];
    final first = Completer<void>();
    final second = Completer<void>();

    final run = SessionDataService.loadIndependently([
      () {
        started.add('users');
        return first.future;
      },
      () {
        started.add('teams');
        return second.future;
      },
      () async {
        started.add('activity');
      },
    ]);

    // A screen opened in the same frame sees every directory already loading.
    expect(started, ['users', 'teams', 'activity']);

    var settled = false;
    unawaited(run.then((_) => settled = true));
    second.complete();
    await Future<void>.delayed(Duration.zero);
    expect(settled, isFalse, reason: 'waits for the slowest load');

    first.complete();
    await run;
    expect(settled, isTrue);
  });

  test('one failed load does not stop or fail the others', () async {
    final finished = <String>[];

    await SessionDataService.loadIndependently([
      () async => throw StateError('Users request failed'),
      () async => finished.add('teams'),
      () => Future<void>.error(StateError('Activity request failed')),
      () async => finished.add('settings'),
    ]);

    expect(finished, ['teams', 'settings']);
  });

  test(
    'an Admin sign-in still loads Activity and Settings when Users fails',
    () async {
      final users = AdminUserDirectory.instance;
      final activity = AdminSystemActivityDirectory.instance;
      final settings = AdminSystemSettingsDirectory.instance;
      users.invalidateAndClear();
      activity.invalidateAndClear();
      settings.invalidateAndClear();
      users.firebaseAvailableForTesting = false;
      addTearDown(() {
        users.firebaseAvailableForTesting = null;
        users.invalidateAndClear();
        activity.invalidateAndClear();
        settings.invalidateAndClear();
      });

      await SessionDataService.refreshForRole(AppRole.systemAdministrator);

      // Firebase is absent in this fixture, so each load fails on its own
      // terms. Before, the Users failure ended the sequence and Activity was
      // never asked, leaving it with no error to show.
      expect(users.error.value, isNotNull);
      expect(activity.error.value, isNotNull);
      expect(
        activity.state.value,
        AdminSystemActivityDirectoryState.unavailable,
      );
    },
  );
}
