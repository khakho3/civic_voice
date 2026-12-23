import '../../../models/region.dart';
import '../../../models/report_status.dart';
import '../../municipal/models/incoming_report.dart';
import '../models/ministry_analytics_data.dart';
import '../models/municipal_performance_data.dart';

/// The figures behind Analytics and Municipalities. The web's
/// `services/ministryAnalytics.js` holds the same rules. Days are whole days
/// in Ghana, whose clock is UTC.

const _weekdays = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];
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

DateTime _startOfDay(DateTime time) {
  final utc = time.toUtc();
  return DateTime.utc(utc.year, utc.month, utc.day);
}

String _dayMonth(DateTime day) => '${day.day} ${_months[day.month - 1]}';

/// 1234 as "1,234".
String groupedNumber(int value) => '$value'.replaceAllMapped(
  RegExp(r'(\d)(?=(\d{3})+$)'),
  (match) => '${match[1]},',
);

String reportCount(int count) =>
    '${groupedNumber(count)} ${count == 1 ? 'report' : 'reports'}';

List<DateTime> _sentTimes(Iterable<IncomingReportItem> reports, DateTime asOf) {
  return [
    for (final report in reports)
      if (report.createdAt case final time? when !time.isAfter(asOf))
        time.toUtc(),
  ];
}

int _percent(int part, int whole) =>
    whole == 0 ? 0 : (part / whole * 100).round();

/// Everyone tied at the top. More than two is no lead at all.
List<T> _leaders<T>(List<T> items, int Function(T) count) {
  final top = items.fold(0, (best, item) {
    final value = count(item);
    return value > best ? value : best;
  });
  final tied = [
    for (final item in items)
      if (count(item) == top) item,
  ];
  return top > 0 && tied.length < 3 ? tied : const [];
}

/// Reports sent in each stretch of [daysEach] days, the last one ending today,
/// so every point covers the same number of days.
ReportTrend reportsOverTime(
  Iterable<IncomingReportItem> reports,
  DateTime asOf,
  int count, {
  int daysEach = 7,
}) {
  final end = _startOfDay(asOf).add(const Duration(days: 1));
  final start = end.subtract(Duration(days: count * daysEach));
  final values = List.filled(count, 0);
  for (final time in _sentTimes(reports, asOf)) {
    if (!time.isBefore(start)) {
      values[time.difference(start).inDays ~/ daysEach]++;
    }
  }
  final middle = start.add(Duration(hours: end.difference(start).inHours ~/ 2));
  return ReportTrend(
    values: values,
    labels: [_dayMonth(start), _dayMonth(middle), 'Today'],
    description: [
      for (final (index, value) in values.indexed)
        '${_dayMonth(start.add(Duration(days: index * daysEach)))} to '
            '${_dayMonth(start.add(Duration(days: (index + 1) * daysEach - 1)))}'
            ': ${reportCount(value)}.',
    ].join(' '),
  );
}

/// Everything on Analytics: reports sent in the period, from the region.
MinistryAnalyticsData ministryAnalytics(
  List<IncomingReportItem> reports, {
  required AnalyticsPeriod period,
  Region? region,
  required DateTime asOf,
}) {
  final all = [
    for (final report in reports)
      if (region == null || report.region == region) report,
  ];
  final end = _startOfDay(asOf).add(const Duration(days: 1));
  final length = period.days == null ? null : Duration(days: period.days!);
  final from = length == null ? null : end.subtract(length);
  final selected = [
    for (final report in all)
      if (report.createdAt case final time?
          when !time.isAfter(asOf) && (from == null || !time.isBefore(from)))
        report,
  ];
  final total = selected.length;
  final sent = _sentTimes(selected, asOf);

  final days = List.filled(7, 0);
  for (final time in sent) {
    days[time.weekday - 1]++;
  }
  final busiest = _leaders([0, 1, 2, 3, 4, 5, 6], (day) => days[day]);

  // A month is four whole weeks and a quarter is thirteen. A long history is
  // drawn in stretches of four weeks, so the line stays readable.
  final oldest = sent.fold(asOf, (a, b) => b.isBefore(a) ? b : a);
  final weeks = switch (period) {
    AnalyticsPeriod.month => 4,
    AnalyticsPeriod.quarter => 13,
    AnalyticsPeriod.all =>
      (end.difference(_startOfDay(oldest)).inDays / 7).ceil().clamp(4, 100000),
  };
  final long = weeks > 26;

  int? change;
  if (from != null) {
    final earlier = from.subtract(length!);
    final before = _sentTimes(
      all,
      asOf,
    ).where((time) => !time.isBefore(earlier) && time.isBefore(from)).length;
    if (before > 0) change = ((total - before) / before * 100).round();
  }

  final counts = <String, int>{};
  for (final report in selected) {
    counts.update(report.category.label, (n) => n + 1, ifAbsent: () => 1);
  }
  final ranked = counts.entries.toList()
    ..sort((a, b) {
      final byCount = b.value.compareTo(a.value);
      return byCount != 0 ? byCount : a.key.compareTo(b.key);
    });
  final top = ranked.length > 1
      ? _leaders(ranked, (entry) => entry.value)
      : const <MapEntry<String, int>>[];

  final resolved = [
    for (final report in selected)
      if (report.status == ReportStatus.resolved) report,
  ];
  final waiting = selected
      .where((report) => report.status == ReportStatus.pendingApproval)
      .length;

  return MinistryAnalyticsData(
    totalReports: total,
    days: [
      for (final (index, count) in days.indexed)
        (name: _weekdays[index], count: count),
    ],
    busiestDay: busiest.length == 1 ? busiest.single : null,
    dayNote: busiest.isEmpty
        ? null
        : 'Busiest on '
              '${busiest.map((day) => '${_weekdays[day]}s').join(' and ')}',
    trend: long
        ? reportsOverTime(all, asOf, (weeks / 4).ceil(), daysEach: 28)
        : reportsOverTime(all, asOf, weeks),
    trendTitle: long ? 'Reports every 4 weeks' : 'Reports per week',
    trendNote: switch (change) {
      null => null,
      0 => 'Same as the ${period.days} days before',
      final change =>
        '${change > 0 ? 'Up' : 'Down'} ${change.abs()}% on the '
            '${period.days} days before',
    },
    categories: [
      for (final entry in ranked)
        (label: entry.key, percent: _percent(entry.value, total)),
    ],
    categoryNote: top.isEmpty
        ? null
        : '${top.map((entry) => entry.key).join(' and ')} '
              '${top.length > 1 ? 'lead with' : 'leads with'} '
              '${_percent(top.first.value, total)}%'
              '${top.length > 1 ? ' each' : ''}',
    resolutionPercent: _percent(resolved.length, total),
    categoryRates:
        [
          for (final entry in ranked)
            (
              label: entry.key,
              percent: _percent(
                resolved
                    .where((report) => report.category.label == entry.key)
                    .length,
                entry.value,
              ),
            ),
        ]..sort((a, b) {
          final byRate = b.percent.compareTo(a.percent);
          return byRate != 0 ? byRate : a.label.compareTo(b.label);
        }),
    statuses: [
      for (final status in ReportStatus.values)
        (
          status: status,
          count: selected.where((report) => report.status == status).length,
        ),
    ],
    insight:
        '${groupedNumber(resolved.length)} of ${reportCount(total)} '
        '${total == 1 ? 'is' : 'are'} resolved.'
        '${waiting == 0 ? '' : ' ${reportCount(waiting)} '
                  '${waiting == 1 ? 'is' : 'are'} awaiting confirmation.'}',
  );
}

/// The headline figures over the assemblies, and what happened on each of the
/// last 7 days.
MunicipalPerformanceData municipalPerformance(
  List<IncomingReportItem> reports,
  DateTime asOf,
) {
  const length = 7;
  final start = _startOfDay(asOf).subtract(const Duration(days: length - 1));
  List<int> perDay(Iterable<DateTime> times) {
    final counts = List.filled(length, 0);
    for (final time in times) {
      if (!time.isBefore(start) && !time.isAfter(asOf)) {
        counts[time.difference(start).inDays]++;
      }
    }
    return counts;
  }

  return MunicipalPerformanceData(
    firstReviewHours: firstReviewHours(reports),
    resolutionPercent: reports.isEmpty
        ? null
        : _percent(
            reports
                .where((report) => report.status == ReportStatus.resolved)
                .length,
            reports.length,
          ),
    quickRate: quickRate(reports, asOf),
    open: openReports(reports),
    days: [
      for (var day = 0; day < length; day++)
        _dayMonth(start.add(Duration(days: day))),
    ],
    firstReviews: perDay([
      for (final report in reports)
        if ((report.createdAt, report.reviewedAt) case (
          final sent?,
          final reviewed?,
        ) when !reviewed.isBefore(sent))
          reviewed,
    ]),
    confirmedFixes: perDay([
      for (final report in reports)
        if (report.status == ReportStatus.resolved)
          if ((report.createdAt, report.approvedAt) case (
            final sent?,
            final approved?,
          ) when !approved.isBefore(sent))
            approved,
    ]),
  );
}

/// The average wait for a first review. Null when none has both times.
double? firstReviewHours(Iterable<IncomingReportItem> reports) {
  final waits = [
    for (final report in reports)
      if ((report.createdAt, report.reviewedAt) case (
        final sent?,
        final reviewed?,
      ) when !reviewed.isBefore(sent))
        reviewed.difference(sent).inMinutes / 60,
  ];
  return waits.isEmpty ? null : waits.reduce((a, b) => a + b) / waits.length;
}

/// 16.5 as "16.5h", 16 as "16h".
String hoursLabel(double hours) {
  final text = hours.toStringAsFixed(1);
  return '${text.endsWith('.0') ? text.substring(0, text.length - 2) : text}h';
}

/// Of an assembly's resolved reports, how many were approved within 48 hours
/// of being sent. Null when none has both times.
int? quickRate(Iterable<IncomingReportItem> reports, DateTime asOf) {
  var timed = 0;
  var quick = 0;
  for (final report in reports) {
    final sent = report.createdAt;
    final approved = report.approvedAt;
    if (report.status != ReportStatus.resolved ||
        sent == null ||
        approved == null ||
        approved.isBefore(sent) ||
        approved.isAfter(asOf)) {
      continue;
    }
    timed++;
    if (approved.difference(sent) <= const Duration(hours: 48)) quick++;
  }
  return timed == 0 ? null : _percent(quick, timed);
}

/// One assembly's figures.
AssemblyArea assemblyArea({
  required Region region,
  required String name,
  required List<IncomingReportItem> reports,
  required List<MinistryOfficerContact> officers,
  required DateTime asOf,
}) {
  final resolved = reports
      .where((report) => report.status == ReportStatus.resolved)
      .length;
  final month = _startOfDay(asOf).subtract(const Duration(days: 29));
  return AssemblyArea(
    name: name,
    region: region,
    total: reports.length,
    open: openReports(reports),
    resolvedPercent: _percent(resolved, reports.length),
    quickRate: quickRate(reports, asOf),
    recent: _sentTimes(
      reports,
      asOf,
    ).where((time) => !time.isBefore(month)).length,
    firstReviewHours: firstReviewHours(reports),
    trend: reportsOverTime(reports, asOf, 12),
    officers: officers,
  );
}

/// Reports not closed yet.
int openReports(Iterable<IncomingReportItem> reports) => reports
    .where(
      (report) =>
          report.status != ReportStatus.resolved &&
          report.status != ReportStatus.rejected,
    )
    .length;

/// Assemblies ranked by [AssemblyArea.quickRate]. One without a rate goes last.
class AssemblyRanking {
  AssemblyRanking(Iterable<AssemblyArea> areas, {Region? region})
    : areas =
          [
            for (final area in areas)
              if (region == null || area.region == region) area,
          ]..sort((a, b) {
            final byRate = (b.quickRate ?? -1).compareTo(a.quickRate ?? -1);
            return byRate != 0 ? byRate : a.name.compareTo(b.name);
          });

  final List<AssemblyArea> areas;

  List<int> get _rates => [for (final area in areas) ?area.quickRate];
  int? get best => _rates.firstOrNull;

  String? get note {
    final leading = [
      for (final area in areas)
        if (area.quickRate != null && area.quickRate == best) area.name,
    ];
    if (_rates.length < 2 || leading.length > 2) return null;
    return '${leading.join(' and ')} '
        '${leading.length > 1 ? 'lead' : 'leads'} at $best%';
  }
}
