import 'package:civic_voice/features/maintenance/models/maintenance_task.dart';
import 'package:civic_voice/features/municipal/models/incoming_report.dart';
import 'package:civic_voice/features/municipal/models/team_performance.dart';
import 'package:civic_voice/models/report_status.dart';
import 'package:civic_voice/utils/report_deadline.dart';
import 'package:flutter_test/flutter_test.dart';

// Same cases as web's reportDeadline.test.js. A Tuesday.
final _now = DateTime.utc(2026, 12, 22, 10);
DateTime _at(String iso) => DateTime.parse(iso);

void main() {
  test('quick picks land at 17:00 Ghana time on the chosen day', () {
    DateTime? due(DeadlineChoice? choice, {DateTime? now, DateTime? day}) =>
        DeadlinePick(choice, day).dueAt(now ?? _now);
    expect(due(DeadlineChoice.none), isNull);
    expect(due(null), isNull);
    expect(due(DeadlineChoice.tomorrow), _at('2026-12-23T17:00:00Z'));
    expect(due(DeadlineChoice.inThreeDays), _at('2026-12-25T17:00:00Z'));
    expect(due(DeadlineChoice.inAWeek), _at('2026-12-29T17:00:00Z'));
    expect(
      due(DeadlineChoice.tomorrow, now: _at('2026-12-31T23:59:00Z')),
      _at('2027-01-01T17:00:00Z'),
    );
    // The phone's own zone: 02:00 on the 23rd at +05:00 is still the 22nd.
    expect(
      due(DeadlineChoice.tomorrow, now: _at('2026-12-23T02:00:00+05:00')),
      _at('2026-12-23T17:00:00Z'),
    );
    expect(
      due(DeadlineChoice.date, day: DateTime(2027, 1, 5)),
      _at('2027-01-05T17:00:00Z'),
    );
  });

  test('refuses a day that is unset or that the API would refuse', () {
    bool ready(DateTime? day) =>
        DeadlinePick(DeadlineChoice.date, day).ready(_now);
    expect(ready(null), isFalse);
    expect(ready(DateTime.utc(2026, 12, 21)), isFalse);
    expect(ready(DateTime.utc(2026, 12, 22)), isTrue);
    expect(ready(DateTime.utc(2027, 6, 19)), isTrue);
    expect(ready(DateTime.utc(2027, 6, 20)), isFalse);
    expect(DeadlinePick.none.ready(_now), isTrue);
    expect(DeadlinePick.nothing.ready(_now), isFalse);
  });

  test('offers today until 16:00, and stops at 180 days to the minute', () {
    expect(pickableDays(_now), (
      min: DateTime.utc(2026, 12, 22),
      max: DateTime.utc(2027, 6, 19),
    ));
    expect(pickableDays(_at('2026-12-22T15:59:00Z')).min.day, 22);
    expect(pickableDays(_at('2026-12-22T16:00:00Z')).min.day, 23);
    expect(
      pickableDays(_at('2026-12-22T17:00:00Z')).max,
      DateTime.utc(2027, 6, 20),
    );
  });

  test('writes a deadline in full, with the year when it is another one', () {
    expect(
      formatDeadline(_at('2026-12-24T17:00:00Z'), _now),
      'Thu 24 Dec, 17:00',
    );
    expect(
      formatDeadline(_at('2027-01-05T17:00:00Z'), _now),
      'Tue 5 Jan 2027, 17:00',
    );
    expect(
      formatDeadline(_at('2027-09-06T17:00:00Z'), _now),
      'Mon 6 Sep 2027, 17:00',
    );
  });

  test('words a row from the API fields only', () {
    String? label(String? due, {String? since, bool overdue = false}) =>
        ReportDeadline.fromApi({
          'dueAt': due,
          'overdueAt': since ?? due,
          'overdue': overdue,
        })!.label(_now)?.text;
    expect(label('2026-12-24T17:00:00Z'), 'due 24 Dec');
    expect(label('2026-12-22T17:00:00Z'), 'due today');
    expect(label('2026-12-22T09:00:00Z', overdue: true), 'overdue today');
    expect(label('2026-12-21T23:59:00Z', overdue: true), '1 day overdue');
    expect(label('2026-12-19T17:00:00Z', overdue: true), '3 days overdue');
    // No deadline: silent until the API's 7-day rule makes it overdue.
    expect(label(null, since: '2026-12-27T09:00:00Z'), isNull);
    expect(
      label(null, since: '2026-12-20T09:00:00Z', overdue: true),
      '2 days overdue',
    );
    // Waiting for approval or closed: the API sends no overdueAt.
    expect(ReportDeadline(dueAt: _now).label(_now), isNull);
    // An API from before deadlines.
    expect(ReportDeadline.fromApi({'dueAt': null}), isNull);
  });

  test('counts a week as ending on Sunday night', () {
    bool week(String due, {bool overdue = false, DateTime? now}) =>
        ReportDeadline(
          dueAt: _at(due),
          overdueAt: _at(due),
          overdue: overdue,
        ).isDueThisWeek(now ?? _now);
    expect(week('2026-12-27T17:00:00Z'), isTrue);
    expect(week('2026-12-28T00:00:00Z'), isFalse);
    expect(
      week('2026-12-27T17:00:00Z', now: _at('2026-12-27T08:00:00Z')),
      isTrue,
    );
    expect(week('2026-12-21T17:00:00Z', overdue: true), isFalse);
    expect(
      ReportDeadline(dueAt: _at('2026-12-24T17:00:00Z')).isDueThisWeek(_now),
      isFalse,
    );
    expect(const ReportDeadline().isDueThisWeek(_now), isFalse);
  });

  Map<String, dynamic> json(Map<String, dynamic> extra) => {
    'id': 'r1',
    'publicReference': 'CV-1',
    'status': 'ASSIGNED',
    'createdAt': '2026-12-01T00:00:00Z',
    'assignedAt': '2026-12-01T00:00:00Z',
    'assignedTeamName': 'Roads',
    ...extra,
  };

  test('both staff models read the deadline and keep it when copied', () {
    final fields = {
      'dueAt': '2026-12-24T17:00:00.000Z',
      'overdueAt': '2026-12-24T17:00:00.000Z',
      'overdue': false,
    };
    final report = IncomingReportItem.fromApi(
      json(fields),
    ).copyWith(progressPercent: 5);
    final task = MaintenanceTask.fromApi(
      json(fields),
    ).copyWith(progressPercent: 5);
    expect(report.deadline!.dueAt, _at('2026-12-24T17:00:00Z'));
    expect(task.deadline!.dueAt, _at('2026-12-24T17:00:00Z'));
    expect(IncomingReportItem.fromApi(json({})).deadline, isNull);
    expect(MaintenanceTask.fromApi(json({})).deadline, isNull);
  });

  test("Team performance counts the API's overdue, or 7 days without it", () {
    int overdue(Map<String, dynamic> extra) => teamPerformanceFor([
      IncomingReportItem.fromApi(json(extra)),
    ], now: _now).single.overdue;
    // Assigned 21 days ago, but the officer gave it until the 24th.
    expect(overdue({'dueAt': '2026-12-24T17:00:00Z', 'overdue': false}), 0);
    expect(overdue({'overdue': true}), 1);
    expect(overdue({}), 1);
    expect(overdue({'assignedAt': '2026-12-20T00:00:00Z'}), 0);
    expect(
      overdue({'overdue': false, 'status': 'PENDING_APPROVAL'}),
      0,
      reason: ReportStatus.pendingApproval.label,
    );
  });
}
