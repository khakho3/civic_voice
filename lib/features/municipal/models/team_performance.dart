import '../../../models/report_status.dart';
import 'incoming_report.dart';

/// Used only while the API sends no deadlines: assigned work still open after
/// this many days counts as overdue, the API's own rule for a job without one.
const int teamOverdueAfterDays = 7;

/// One maintenance team on Municipal home's Team performance card. Worked
/// out from the assembly's own report list, the same way as the web's
/// `teamPerformance`, so both clients show the same figures.
class TeamPerformanceRow {
  const TeamPerformanceRow({
    required this.key,
    required this.teamName,
    required this.resolved,
    required this.avgDays,
    required this.open,
    required this.overdue,
    required this.sentBack,
  });

  final String key;
  final String teamName;
  final int resolved;

  /// Assignment to the officer's approval, averaged over resolved reports.
  /// Null until the team has a resolved report with both dates.
  final double? avgDays;
  final int open;

  /// Assigned or In Progress, and overdue by the API's rule: past the
  /// deadline, or 7 days after assignment when there is none.
  final int overdue;

  /// Reports whose completion was returned for rework at least once.
  final int sentBack;
}

/// Teams slowest first: most overdue, then longest average time to resolve,
/// then most sent back.
List<TeamPerformanceRow> teamPerformanceFor(
  Iterable<IncomingReportItem> reports, {
  DateTime? now,
  int overdueAfterDays = teamOverdueAfterDays,
}) {
  final at = now ?? DateTime.now();
  final teams = <String, _Totals>{};
  for (final report in reports) {
    final name = report.teamName?.trim();
    if (name == null || name.isEmpty) continue;
    final key = report.assignedTeamId ?? name;
    final team = teams.putIfAbsent(key, () => _Totals(key, name));
    final assigned = report.assignedAt;
    if (report.status == ReportStatus.resolved) {
      final approved = report.approvedAt;
      if (assigned != null &&
          approved != null &&
          !approved.isBefore(assigned)) {
        team.resolved++;
        team.totalDays +=
            approved.difference(assigned).inMilliseconds /
            Duration.millisecondsPerDay;
      }
    } else if (report.status == ReportStatus.assigned ||
        report.status == ReportStatus.inProgress) {
      team.open++;
      final overdue =
          report.deadline?.overdue ??
          (assigned != null &&
              at.difference(assigned) > Duration(days: overdueAfterDays));
      if (overdue) team.overdue++;
    }
    if (report.sendBackCount > 0) team.sentBack++;
  }
  final rows = [
    for (final t in teams.values)
      TeamPerformanceRow(
        key: t.key,
        teamName: t.name,
        resolved: t.resolved,
        avgDays: t.resolved == 0 ? null : t.totalDays / t.resolved,
        open: t.open,
        overdue: t.overdue,
        sentBack: t.sentBack,
      ),
  ];
  rows.sort((a, b) {
    final overdue = b.overdue.compareTo(a.overdue);
    if (overdue != 0) return overdue;
    final days = (b.avgDays ?? -1).compareTo(a.avgDays ?? -1);
    if (days != 0) return days;
    final sentBack = b.sentBack.compareTo(a.sentBack);
    if (sentBack != 0) return sentBack;
    return a.teamName.compareTo(b.teamName);
  });
  return rows;
}

/// "3.2 days", "1 day", "Under a day" or "No data yet".
String formatResolveTime(double? avgDays) {
  if (avgDays == null || !avgDays.isFinite) return 'No data yet';
  if (avgDays < 1) return 'Under a day';
  final rounded = (avgDays * 10).round() / 10;
  final text = rounded == rounded.roundToDouble()
      ? rounded.round().toString()
      : rounded.toString();
  return '$text ${rounded == 1 ? 'day' : 'days'}';
}

class _Totals {
  _Totals(this.key, this.name);
  final String key;
  final String name;
  int resolved = 0;
  double totalDays = 0;
  int open = 0;
  int overdue = 0;
  int sentBack = 0;
}
