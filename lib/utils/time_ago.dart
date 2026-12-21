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

/// Short "how long ago" for lists: Just now, 5 min ago, 2 hr ago, Yesterday,
/// 3 days ago, then the date (Dec 14). Same rules as the web's timeAgo.
String timeAgo(DateTime at, {DateTime? now}) {
  final elapsed = (now ?? DateTime.now()).difference(at);
  final minutes = elapsed.isNegative ? 0 : elapsed.inMinutes;
  if (minutes < 1) return 'Just now';
  if (minutes < 60) return '$minutes min ago';
  final hours = minutes ~/ 60;
  if (hours < 24) return '$hours hr ago';
  final days = hours ~/ 24;
  if (days < 2) return 'Yesterday';
  if (days < 7) return '$days days ago';
  final local = at.toLocal();
  return '${_months[local.month - 1]} ${local.day}';
}
