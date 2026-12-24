import 'package:civic_voice/features/maintenance/services/maintenance_session.dart';
import 'package:civic_voice/features/maintenance/services/maintenance_task_directory.dart';
import 'package:civic_voice/models/app_role.dart';
import 'package:civic_voice/services/record_freshness.dart';
import 'package:flutter_test/flutter_test.dart';

import 'maintenance_scope_freshness_test.dart' show report, signIn, user;

void main() {
  test('reads for the signed-in role, not again at once, and always when '
      'something is known to have changed', () async {
    AppRole? role;
    var now = DateTime.utc(2026, 12, 24, 10);
    final reads = <AppRole>[];
    final subject = RecordFreshness(
      role: () => role,
      read: (value) async => reads.add(value),
      now: () => now,
    );
    await subject.check(force: true);
    expect(reads, isEmpty);
    role = AppRole.municipalOfficer;
    await subject.check();
    await subject.check();
    expect(reads, hasLength(1));
    await subject.check(force: true);
    expect(reads, hasLength(2));
    now = now.add(RecordFreshness.minimumGap);
    await subject.check();
    expect(reads, hasLength(3));
    // Another account never waits for the last one's gap.
    role = AppRole.citizen;
    await subject.check();
    expect(reads.last, AppRole.citizen);
  });

  test("a citizen's rating is read with their reports, for no one else, even "
      'when the reports fail', () async {
    var ratings = 0;
    var role = AppRole.citizen;
    final subject = RecordFreshness(
      role: () => role,
      readRating: () async => ratings++,
    );
    await subject.check(force: true);
    expect(ratings, 1);
    role = AppRole.ministrySupervisor;
    await subject.check(force: true);
    expect(ratings, 1);
  });

  test('a failed read is quiet, and the next page tries again', () async {
    var reads = 0;
    final subject = RecordFreshness(
      role: () => AppRole.citizen,
      read: (_) async => throw StateError('offline ${++reads}'),
    );
    await subject.check();
    await subject.check();
    expect(reads, 2);
  });

  test('a quiet read never shows a loader or an error, and still brings the '
      'news', () async {
    var fail = false, status = 'ASSIGNED';
    final session = MaintenanceSession.forTesting(
      owner: () => 'uid-a',
      read: () async => user(),
    );
    signIn(session);
    final directory = MaintenanceTaskDirectory.forTesting(
      session: session,
      owner: () => 'uid-a',
      fetch: () async => fail
          ? throw StateError('offline')
          : [
              {...report('TEAM-A'), 'status': status},
            ],
    );
    addTearDown(directory.dispose);
    addTearDown(session.dispose);
    await directory.refresh();
    final shown = <Object?>[];
    directory.loading.addListener(() => shown.add(directory.loading.value));
    directory.error.addListener(() => shown.add(directory.error.value));
    final before = directory.tasks.value.single.status;
    status = 'IN_PROGRESS';
    await directory.refresh(quiet: true);
    expect(directory.tasks.value.single.status, isNot(before));
    fail = true;
    await expectLater(directory.refresh(quiet: true), throwsStateError);
    expect(directory.tasks.value, hasLength(1));
    expect(shown, isEmpty);
  });
}
