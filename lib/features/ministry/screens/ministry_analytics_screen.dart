import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../models/region.dart';
import '../../../widgets/app_state_message.dart';
import '../../../widgets/chart_card.dart';
import '../../../widgets/civic_filter_chip.dart';
import '../../../widgets/line_chart.dart';
import '../../../widgets/ranked_bar.dart';
import '../../../widgets/simple_bar_chart.dart';
import '../../municipal/models/incoming_report.dart';
import '../models/ministry_analytics_data.dart';
import '../services/ministry_analytics.dart';
import '../widgets/ministry_scaffold.dart';
import '../widgets/ministry_tab_page.dart';
import '../widgets/region_picker_chip.dart';

/// MIN-002: when reports come in and what they are about (Figma 62:221 and
/// 63:347).
class MinistryAnalyticsScreen extends StatefulWidget {
  const MinistryAnalyticsScreen({
    super.key,
    this.state = MinistryPageState.loaded,
    this.reports = const [],
    this.asOf,
    this.onRefresh,
    this.onTabSelected,
    this.onProfileTap,
    this.onNotificationsTap,
  });

  /// Below this the first two charts sit under each other.
  static const double pairWidth = 720;

  final MinistryPageState state;
  final List<IncomingReportItem> reports;

  /// Now, unless a test says otherwise.
  final DateTime? asOf;
  final Future<void> Function()? onRefresh;
  final ValueChanged<MinistryTab>? onTabSelected;
  final VoidCallback? onProfileTap;
  final VoidCallback? onNotificationsTap;

  @override
  State<MinistryAnalyticsScreen> createState() =>
      _MinistryAnalyticsScreenState();
}

class _MinistryAnalyticsScreenState extends State<MinistryAnalyticsScreen> {
  AnalyticsPeriod _period = AnalyticsPeriod.month;

  /// Null means every region.
  Region? _region;

  Future<void> _pickRegion() async {
    final selection = await pickRegion(
      context,
      current: _region,
      regions: regionsIn(
        widget.reports.map((report) => report.region),
        current: _region,
      ),
    );
    if (!mounted || selection == null) return;
    setState(() => _region = selection.region);
  }

  @override
  Widget build(BuildContext context) => MinistryTabPage(
    tab: MinistryTab.analytics,
    state: widget.state,
    noun: 'analytics',
    empty: widget.reports.isEmpty
        ? 'Charts appear here once reports come in.'
        : null,
    onRefresh: widget.onRefresh,
    onTabSelected: widget.onTabSelected,
    onProfileTap: widget.onProfileTap,
    onNotificationsTap: widget.onNotificationsTap,
    filters: [
      for (final period in AnalyticsPeriod.values)
        CivicFilterChip(
          label: period.label,
          selected: period == _period,
          onTap: () => setState(() => _period = period),
        ),
      RegionPickerChip(
        label: _region?.label ?? 'All regions',
        active: _region != null,
        onTap: _pickRegion,
      ),
    ],
    children: _charts,
  );

  List<Widget> _charts(BuildContext context, double width) {
    final data = ministryAnalytics(
      widget.reports,
      period: _period,
      region: _region,
      asOf: widget.asOf ?? DateTime.now(),
    );
    if (data.totalReports == 0) {
      return [
        AppStateMessage(
          icon: AppIcons.noFilterMatch,
          badgeColor: AppColors.primary,
          title: 'No reports in this period',
          primaryActionLabel: 'Show all time',
          onPrimaryAction: () => setState(() {
            _period = AnalyticsPeriod.all;
            _region = null;
          }),
        ),
      ];
    }
    final byDay = ChartCard(
      title: 'Reports by day',
      takeaway: data.dayNote,
      child: SimpleBarChart(
        values: [for (final day in data.days) day.count],
        labels: [for (final day in data.days) day.name.substring(0, 3)],
        highlightIndex: data.busiestDay ?? -1,
        showValue: true,
        itemLabel: (count, index) =>
            '${data.days[index].name}: ${reportCount(count)}',
      ),
    );
    final overTime = ChartCard(
      title: data.trendTitle,
      takeaway: data.trendNote,
      child: LineChart(
        values: data.trend.values,
        labels: data.trend.labels,
        semanticLabel: '${data.trendTitle}. ${data.trend.description}',
      ),
    );
    return [
      if (width >= MinistryAnalyticsScreen.pairWidth)
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: AppSpacing.md,
          children: [
            Expanded(child: byDay),
            Expanded(child: overTime),
          ],
        )
      else ...[
        byDay,
        overTime,
      ],
      ChartCard(
        title: 'Reports by category',
        takeaway: data.categoryNote,
        child: Column(
          spacing: AppSpacing.md,
          children: [
            for (final category in data.categories)
              RankedBar(label: category.label, value: category.percent),
          ],
        ),
      ),
    ];
  }
}
