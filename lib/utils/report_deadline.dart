/// Report deadlines (Dec 22). Web has the same file, with the same behaviour
/// and wording: `src/utils/reportDeadline.js`.
///
/// The API alone decides what is overdue. It sends `overdue` and `overdueAt`
/// (the officer's deadline, or 7 days after assignment); this file only words
/// them. All days and times are Ghana's (UTC+0, no daylight saving), whatever
/// the phone's time zone.
library;

const _maxDays = 180;

/// A deadline picked by day ends with the working day.
const _dueHour = 17;

const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

const deadlineInfo =
    'The team and the officer get a reminder the day before and when it '
    'passes. Without a deadline, a job counts as overdue 7 days after it was '
    'assigned.';

/// The choices of the deadline field, in the order it shows them.
enum DeadlineChoice {
  none('No deadline'),
  tomorrow('Tomorrow', days: 1),
  inThreeDays('In 3 days', days: 3),
  inAWeek('In a week', days: 7),
  date('Pick a date');

  const DeadlineChoice(this.label, {this.days});

  final String label;
  final int? days;
}

DateTime _dayStart(DateTime value) {
  final at = value.toUtc();
  return DateTime.utc(at.year, at.month, at.day);
}

/// 17:00 Ghana time on the calendar day [day] names; its time and zone are
/// ignored, so a day from the phone's date picker stays that day.
DateTime deadlineOnDay(DateTime day) =>
    DateTime.utc(day.year, day.month, day.day, _dueHour);

/// First and last day the API accepts: 17:00 at least an hour and at most 180
/// days away.
({DateTime min, DateTime max}) pickableDays(DateTime now) => (
  min: _dayStart(now.add(const Duration(hours: 1 + 24 - _dueHour))),
  max: _dayStart(
    now
        .add(const Duration(days: _maxDays))
        .subtract(const Duration(hours: _dueHour)),
  ),
);

/// What the deadline field holds: a choice, and the day once one is picked.
class DeadlinePick {
  const DeadlinePick(this.choice, [this.day]);

  /// Where the assign and send-back forms start.
  static const none = DeadlinePick(DeadlineChoice.none);

  /// Changing a deadline starts with nothing picked, so Save can't remove it
  /// by accident.
  static const nothing = DeadlinePick(null);

  final DeadlineChoice? choice;
  final DateTime? day;

  /// The deadline picked, or null for none, an unset day or a day the API
  /// would refuse.
  DateTime? dueAt([DateTime? now]) {
    final at = now ?? DateTime.now();
    if (choice == DeadlineChoice.date) {
      final day = this.day;
      if (day == null) return null;
      final due = deadlineOnDay(day);
      final range = pickableDays(at);
      final picked = _dayStart(due);
      return picked.isBefore(range.min) || picked.isAfter(range.max)
          ? null
          : due;
    }
    final days = choice?.days;
    return days == null
        ? null
        : deadlineOnDay(at.toUtc().add(Duration(days: days)));
  }

  /// Whether the form can go on.
  bool ready([DateTime? now]) =>
      choice == DeadlineChoice.none || dueAt(now) != null;
}

/// "24 Dec", with the year when it isn't this one.
String formatDeadlineDay(DateTime value, [DateTime? now]) {
  final at = value.toUtc();
  final year = (now ?? DateTime.now()).toUtc().year;
  return '${at.day} ${_months[at.month - 1]}'
      '${at.year == year ? '' : ' ${at.year}'}';
}

/// "Thu 24 Dec, 17:00", for forms and details.
String formatDeadline(DateTime value, [DateTime? now]) {
  final at = value.toUtc();
  String two(int n) => n.toString().padLeft(2, '0');
  return '${_weekdays[at.weekday - 1]} ${formatDeadlineDay(at, now)}, '
      '${two(at.hour)}:${two(at.minute)}';
}

/// A report's deadline as the API sends it to staff.
class ReportDeadline {
  const ReportDeadline({this.dueAt, this.overdueAt, this.overdue = false});

  /// Null when the API doesn't know deadlines yet (it sends no `overdue`).
  /// The forms then leave the deadline out.
  static ReportDeadline? fromApi(Map<String, dynamic> json) {
    final overdue = json['overdue'];
    if (overdue is! bool) return null;
    return ReportDeadline(
      dueAt: DateTime.tryParse(json['dueAt'] as String? ?? ''),
      overdueAt: DateTime.tryParse(json['overdueAt'] as String? ?? ''),
      overdue: overdue,
    );
  }

  /// The officer's deadline, or null when none is set.
  final DateTime? dueAt;

  /// When the job is or was overdue. Null once the team no longer has it.
  final DateTime? overdueAt;
  final bool overdue;

  /// What a row says: "due 24 Dec", "due today", "1 day overdue" or "overdue
  /// today". Null when there is nothing to say: no deadline and not overdue,
  /// or the team no longer has the job.
  ({String text, bool overdue})? label([DateTime? now]) {
    final since = overdueAt;
    if (since == null) return null;
    final today = _dayStart(now ?? DateTime.now());
    if (overdue) {
      final days = today.difference(_dayStart(since)).inDays;
      return (
        text: days >= 1
            ? '$days ${days == 1 ? 'day' : 'days'} overdue'
            : 'overdue today',
        overdue: true,
      );
    }
    final due = dueAt;
    if (due == null) return null;
    return (
      text: _dayStart(due) == today
          ? 'due today'
          : 'due ${formatDeadlineDay(due, now)}',
      overdue: false,
    );
  }

  /// Due from now until Sunday night, and not overdue. For the "Due this
  /// week" filter.
  bool isDueThisWeek([DateTime? now]) {
    final due = dueAt;
    if (due == null || overdueAt == null || overdue) return false;
    final today = _dayStart(now ?? DateTime.now());
    return due.isBefore(today.add(Duration(days: 8 - today.weekday)));
  }
}
