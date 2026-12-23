import 'package:civic_voice/features/ministry/models/ministry_report_insights_data.dart';
import 'package:civic_voice/features/ministry/services/ministry_data_directory.dart';
import 'package:civic_voice/features/municipal/models/incoming_report.dart';
import 'package:civic_voice/features/municipal/services/municipal_report_directory.dart';
import 'package:civic_voice/models/region.dart';
import 'package:civic_voice/models/report_status.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late List<IncomingReportItem> previous;

  setUp(() {
    previous = MunicipalReportDirectory.instance.reports.value;
    final now = DateTime.now();
    MunicipalReportDirectory.instance.reports.value = [
      IncomingReportItem(
        referenceId: 'CV-LIVE-1',
        title: 'Resolved drain',
        description: '',
        locationLabel: 'Accra',
        category: ReportCategory.sanitation,
        status: ReportStatus.resolved,
        timeAgo: 'Today',
        region: Region.greaterAccra,
        assembly: 'Accra',
        createdAt: now.subtract(const Duration(days: 2)),
        updatedAt: now.subtract(const Duration(days: 1)),
      ),
      IncomingReportItem(
        referenceId: 'CV-LIVE-2',
        title: 'Open road issue',
        description: '',
        locationLabel: 'Kumasi',
        category: ReportCategory.infrastructure,
        status: ReportStatus.inProgress,
        timeAgo: 'Today',
        region: Region.ashanti,
        assembly: 'Kumasi',
        createdAt: now.subtract(const Duration(days: 5)),
        updatedAt: now.subtract(const Duration(days: 3)),
      ),
      IncomingReportItem(
        referenceId: 'CV-OLD-1',
        title: 'Old safety report',
        description: '',
        locationLabel: 'Accra',
        category: ReportCategory.safety,
        status: ReportStatus.rejected,
        timeAgo: 'Old',
        region: Region.greaterAccra,
        assembly: 'Accra',
        createdAt: now.subtract(const Duration(days: 120)),
        updatedAt: now.subtract(const Duration(days: 118)),
      ),
    ];
  });

  tearDown(() {
    MunicipalReportDirectory.instance.reports.value = previous;
  });

  test('all ministry surfaces derive from the shared live report snapshot', () {
    final directory = MinistryDataDirectory.instance;
    final reports = directory.reportOverview;

    expect(directory.dashboard.stats.totalReports, 3);
    expect(reports.reports, hasLength(3));
    expect(reports.reports, hasLength(3));
    expect(
      reports.reports.map((report) => report.status),
      containsAll(<ReportStatus>[
        ReportStatus.resolved,
        ReportStatus.inProgress,
        ReportStatus.rejected,
      ]),
    );
    expect(directory.regionalLeaders, hasLength(2));
    expect(directory.assemblies(), hasLength(2));
    expect(directory.insights.resolutionPercent, 33);
  });

  test('insights filters change their data', () {
    final directory = MinistryDataDirectory.instance;

    final allInsights = directory.insightsFor(
      dateRange: InsightsDateRange.allTime,
      category: InsightsCategoryFilter.all,
      status: InsightsStatusFilter.all,
    );
    expect(allInsights.totalReports, 3);
    final filtered = directory.insightsFor(
      dateRange: InsightsDateRange.last7Days,
      category: InsightsCategoryFilter.sanitation,
      status: InsightsStatusFilter.resolved,
    );
    expect(filtered.categoryPeakLabel, 'Sanitation');
    expect(filtered.resolutionPercent, 100);
  });

  test('dashboard chart totals only the six labeled UTC months', () {
    final now = DateTime.now().toUtc();
    final first = DateTime.utc(now.year, now.month - 5);
    final last = DateTime.utc(now.year, now.month);
    final dates = [
      first.subtract(const Duration(seconds: 1)),
      first,
      last,
      now.add(const Duration(hours: 1)),
    ];
    MunicipalReportDirectory.instance.reports.value = [
      for (final (index, date) in dates.indexed)
        IncomingReportItem(
          referenceId: 'CV-MONTH-$index',
          title: 'Calendar boundary fixture',
          description: '',
          locationLabel: 'Accra',
          category: ReportCategory.sanitation,
          status: ReportStatus.submitted,
          timeAgo: '',
          createdAt: date,
        ),
    ];

    final dashboard = MinistryDataDirectory.instance.dashboard;
    final chart = dashboard.reportStatistics;
    expect(dashboard.stats.totalReports, 4);
    expect(chart.months.map((month) => month.count), [1, 0, 0, 0, 0, 1]);
    expect(chart.months.first.year, first.year);
    expect(chart.months.last.year, last.year);
    expect(chart.total, 2);
  });

  test('insights preserve all seven statuses in genuine report data', () {
    final now = DateTime.now();
    final reports = MunicipalReportDirectory.instance.reports.value;
    MunicipalReportDirectory.instance.reports.value = [
      ...reports,
      IncomingReportItem(
        referenceId: 'CV-LIVE-3',
        title: 'Awaiting confirmation',
        description: '',
        locationLabel: 'Tamale',
        category: ReportCategory.other,
        status: ReportStatus.pendingApproval,
        timeAgo: 'Today',
        region: Region.northern,
        assembly: 'Tamale',
        createdAt: now.subtract(const Duration(days: 1)),
        updatedAt: now,
      ),
    ];

    final insights = MinistryDataDirectory.instance.insights;
    expect(insights.statusCounts.keys, containsAll(ReportStatus.values));
    expect(insights.count(ReportStatus.pendingApproval), 1);
    expect(insights.count(ReportStatus.rejected), 1);
    expect(insights.openBacklog, 2);
    expect(
      insights.criticalInsights.last.subtitle,
      contains('Awaiting Confirmation'),
    );
    expect(insights.strategicFocusText, isNot(contains('MapEntry')));

    final awaitingConfirmation = MinistryDataDirectory.instance.insightsFor(
      dateRange: InsightsDateRange.last7Days,
      category: InsightsCategoryFilter.all,
      status: InsightsStatusFilter.pendingApproval,
    );
    expect(awaitingConfirmation.totalReports, 1);
    expect(awaitingConfirmation.count(ReportStatus.pendingApproval), 1);
    expect(awaitingConfirmation.openBacklog, 1);
  });
}
