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

String _dayLabel(DateTime date) =>
    '${_weekdays[date.weekday - 1]}, ${_months[date.month - 1]} ${date.day}';

String formatCivicDate(DateTime? value) {
  if (value == null) return 'Not recorded';
  final date = value.toUtc();
  return '${_dayLabel(date)}, ${date.year}';
}

String formatCivicTime(DateTime value, {bool precise = false}) {
  final date = value.toUtc();
  final hour = (date.hour + 11) % 12 + 1;
  final period = date.hour < 12 ? 'AM' : 'PM';
  final minute = date.minute.toString().padLeft(2, '0');
  final seconds = precise ? ':${date.second.toString().padLeft(2, '0')}' : '';
  return '$hour:$minute$seconds $period';
}

/// Recorded instants use Ghana time regardless of the device timezone.
String formatCivicTimestamp(
  DateTime? value, {
  bool precise = false,
  String fallback = 'Not recorded',
}) {
  if (value == null) return fallback;
  final date = value.toUtc();
  final day = precise || date.year != DateTime.now().toUtc().year
      ? formatCivicDate(date)
      : _dayLabel(date);
  return '$day · ${formatCivicTime(date, precise: precise)}';
}

String _two(int value) => value.toString().padLeft(2, '0');

/// `Today`, `Yesterday`, `11 Dec`, or `11 Dec 2025` in another year, in Ghana
/// time. The heading over a day's records.
String formatCivicDay(DateTime value, {DateTime? now}) {
  final date = value.toUtc(), today = (now ?? DateTime.now()).toUtc();
  final days = DateTime.utc(
    today.year,
    today.month,
    today.day,
  ).difference(DateTime.utc(date.year, date.month, date.day)).inDays;
  if (days == 0) return 'Today';
  if (days == 1) return 'Yesterday';
  final day = '${date.day} ${_months[date.month - 1]}';
  return date.year == today.year ? day : '$day ${date.year}';
}

/// `12 Dec` in Ghana time, for a recent day inside a sentence.
String formatCivicShortDay(DateTime value) {
  final date = value.toUtc();
  return '${date.day} ${_months[date.month - 1]}';
}

/// A date with its year, e.g. `2 Mar 2026`, for a record's facts.
String formatCivicFullDay(DateTime value) {
  final date = value.toUtc();
  return '${date.day} ${_months[date.month - 1]} ${date.year}';
}

/// 24-hour Ghana time, e.g. `10:42`.
String formatCivicClock(DateTime value) {
  final date = value.toUtc();
  return '${_two(date.hour)}:${_two(date.minute)}';
}

/// Short moment for lists, e.g. `Today 10:42` or `11 Dec 17:20`.
String formatCivicMoment(DateTime value, {DateTime? now}) =>
    '${formatCivicDay(value, now: now)} ${formatCivicClock(value)}';

/// Full moment for a detail page, e.g. `13 Dec 2026, 10:42:18 GMT`.
String formatCivicFullMoment(DateTime value) {
  final date = value.toUtc();
  return '${date.day} ${_months[date.month - 1]} ${date.year}, '
      '${formatCivicClock(date)}:${_two(date.second)} GMT';
}

/// The shortest time for a row that isn't grouped by day: "10:42" today, then
/// "Yesterday" or "11 Dec".
String formatCivicWhen(DateTime value, {DateTime? now}) {
  final day = formatCivicDay(value, now: now);
  return day == 'Today' ? formatCivicClock(value) : day;
}

/// How long a record has waited: "Today", "1 day", "3 days". Counts whole
/// days, so a report from last night isn't a day old in the morning.
String formatCivicAge(DateTime since, {DateTime? now}) {
  final days = (now ?? DateTime.now()).difference(since).inDays;
  return days < 1 ? 'Today' : '$days ${days == 1 ? 'day' : 'days'}';
}
