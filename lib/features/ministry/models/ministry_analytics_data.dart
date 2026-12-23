import '../../../models/report_status.dart';

/// How far back Analytics looks. A null [days] is everything.
enum AnalyticsPeriod {
  month('30 days', 30),
  quarter('90 days', 90),
  all('All time', null);

  const AnalyticsPeriod(this.label, this.days);

  final String label;
  final int? days;
}

/// Reports counted over equal stretches of days, the last one ending today.
class ReportTrend {
  const ReportTrend({
    required this.values,
    required this.labels,
    required this.description,
  });

  final List<int> values;

  /// The start, the middle and "Today".
  final List<String> labels;

  /// Every point in words, for a screen reader.
  final String description;
}

/// What Analytics shows for one period and region.
class MinistryAnalyticsData {
  const MinistryAnalyticsData({
    required this.totalReports,
    required this.days,
    required this.busiestDay,
    required this.dayNote,
    required this.trend,
    required this.trendTitle,
    required this.trendNote,
    required this.categories,
    required this.categoryNote,
    required this.resolutionPercent,
    required this.categoryRates,
    required this.statuses,
    required this.insight,
  });

  final int totalReports;

  /// Monday to Sunday.
  final List<({String name, int count})> days;

  /// Null when two days or more are equally busy.
  final int? busiestDay;
  final String? dayNote;
  final ReportTrend trend;
  final String trendTitle;
  final String? trendNote;

  /// Each category's share of the reports, largest first.
  final List<({String label, int percent})> categories;
  final String? categoryNote;
  final int resolutionPercent;

  /// How much of each category is resolved, highest first.
  final List<({String label, int percent})> categoryRates;

  /// Every stage in order, also the ones with no reports.
  final List<({ReportStatus status, int count})> statuses;

  /// One line that leads to Report Insights.
  final String insight;
}
