import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/press_scale.dart';
import '../../../models/region.dart';
import '../../../models/report_status.dart';
import '../../../models/ministry_summary.dart';
import '../../../services/ministry_summary_service.dart';
import '../../../services/kept_read.dart';
import '../../../services/live_reads.dart';
import '../../../widgets/app_state_message.dart';
import '../../../widgets/brief_wait.dart';
import '../../../widgets/chart_card.dart';
import '../../../widgets/civic_filter_chip.dart';
import '../../../widgets/ministry_summary.dart';
import '../../../widgets/glass_card.dart';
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
    this.onOpenInsights,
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
  final VoidCallback? onOpenInsights;

  @override
  State<MinistryAnalyticsScreen> createState() =>
      _MinistryAnalyticsScreenState();
}

class _MinistryAnalyticsScreenState extends State<MinistryAnalyticsScreen>
    with LiveScreen {
  @override
  LiveRead get liveRead =>
      LiveRead(topics: const {'summary'}, read: _readSummary);

  AnalyticsPeriod _period = AnalyticsPeriod.month;

  /// Null means every region.
  Region? _region;

  /// The last summary read, for opening the page again.
  static final _kept = KeptRead<({MinistrySummary? summary})>();
  late ({MinistrySummary? summary})? _summary = _kept.value;

  /// Whether the page opened with the summary. It sits above the charts, so it
  /// comes with them or not at all: a late one would push down what is being
  /// read. It is there the next time.
  bool? _openedWithSummary;

  @override
  void initState() {
    super.initState();
    _readSummary();
  }

  Future<void> _readSummary() async {
    final ticket = KeptRead.ticket;
    final summary = await MinistrySummaryService.instance.latest();
    // No answer never replaces an earlier one.
    if (summary == null && _kept.value != null) return;
    _kept.keep((summary: summary), ticket);
    if (mounted) setState(() => _summary = (summary: summary));
  }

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
  Widget build(BuildContext context) => BriefWait(
    waiting: widget.state == MinistryPageState.loaded && _summary == null,
    builder: (context, hold) => _page(hold),
  );

  Widget _page(bool hold) => MinistryTabPage(
    tab: MinistryTab.analytics,
    state: hold ? MinistryPageState.loading : widget.state,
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
    _openedWithSummary ??= _summary?.summary != null;
    final summary = _openedWithSummary! ? _summary?.summary : null;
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
      range: '${data.trend.labels.first} – today',
      total: '${groupedNumber(data.totalReports)} total',
      child: LineChart(
        values: data.trend.values,
        labels: data.trend.labels,
        semanticLabel: '${data.trendTitle}. ${data.trend.description}',
      ),
    );
    final byCategory = ChartCard(
      title: 'Reports by category',
      takeaway: data.categoryNote,
      child: Column(
        spacing: AppSpacing.md,
        children: [
          for (final category in data.categories)
            RankedBar(label: category.label, value: category.percent),
        ],
      ),
    );
    final resolved = ChartCard(
      title: 'Resolution rate by category',
      child: Column(
        spacing: AppSpacing.md,
        children: [
          for (final category in data.categoryRates)
            RankedBar(label: category.label, value: category.percent),
        ],
      ),
    );
    List<Widget> pair(Widget a, Widget b) =>
        width < MinistryAnalyticsScreen.pairWidth
        ? [a, b]
        : [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: AppSpacing.md,
              children: [
                Expanded(child: a),
                Expanded(child: b),
              ],
            ),
          ];
    return [
      _TrendInsights(text: data.insight, onTap: widget.onOpenInsights),
      IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpacing.sm,
          children: [
            Expanded(
              child: _Figure(
                label: 'Total reports',
                value: groupedNumber(data.totalReports),
              ),
            ),
            Expanded(
              child: _Figure(
                label: 'Resolution rate',
                value: '${data.resolutionPercent}%',
              ),
            ),
          ],
        ),
      ),
      if (summary != null) MinistrySummaryCard(summary: summary),
      ...pair(byDay, overTime),
      ...pair(byCategory, resolved),
      ChartCard(
        title: 'Report status',
        // The stages count the reports of the period, not what happened in it.
        takeaway: _period.days == null
            ? 'Every report sent so far'
            : 'Sent in the last ${_period.days} days',
        icon: AppIcons.chartBreakdown,
        child: _StatusBreakdown(data.statuses),
      ),
    ];
  }
}

class _Figure extends StatelessWidget {
  const _Figure({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return MergeSemantics(
      child: GlassCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(value, style: theme.textTheme.headlineSmall),
          ],
        ),
      ),
    );
  }
}

typedef _StatusCount = ({ReportStatus status, int count});

/// A ring beside the number of reports at each stage.
class _StatusBreakdown extends StatelessWidget {
  const _StatusBreakdown(this.statuses);

  final List<_StatusCount> statuses;

  static const double _ring = 96;
  static const double _columnWidth = 176;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodyMedium;
    final ring = SizedBox.square(
      dimension: _ring,
      child: CustomPaint(painter: _StatusRingPainter(statuses)),
    );
    final scale = MediaQuery.textScalerOf(context).scale(1);
    return LayoutBuilder(
      builder: (context, constraints) {
        // Large text needs the whole width for the list.
        final beside =
            constraints.maxWidth - _ring - AppSpacing.lg >=
            _columnWidth * scale;
        final width =
            constraints.maxWidth - (beside ? _ring + AppSpacing.lg : 0);
        final columns = math.max(
          1,
          ((width + AppSpacing.xl) / (_columnWidth * scale + AppSpacing.xl))
              .floor(),
        );
        final list = Wrap(
          spacing: AppSpacing.xl,
          runSpacing: AppSpacing.xs,
          children: [
            for (final (:status, :count) in statuses)
              SizedBox(
                width: ((width - AppSpacing.xl * (columns - 1)) / columns)
                    .floorToDouble(),
                child: MergeSemantics(
                  child: Row(
                    children: [
                      Container(
                        width: AppSpacing.sm,
                        height: AppSpacing.sm,
                        decoration: BoxDecoration(
                          color: status.color,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      Expanded(child: Text(status.label, style: style)),
                      const SizedBox(width: AppSpacing.sm),
                      Text(
                        groupedNumber(count),
                        style: style?.copyWith(
                          fontWeight: AppFontWeight.semiBold,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );
        return beside
            ? Row(
                children: [
                  ring,
                  const SizedBox(width: AppSpacing.lg),
                  Expanded(child: list),
                ],
              )
            : Column(spacing: AppSpacing.md, children: [ring, list]);
      },
    );
  }
}

class _StatusRingPainter extends CustomPainter {
  const _StatusRingPainter(this.statuses);

  final List<_StatusCount> statuses;

  @override
  void paint(Canvas canvas, Size size) {
    final total = statuses.fold(0, (sum, item) => sum + item.count);
    if (total == 0) return;
    final stroke = size.shortestSide * 0.22;
    final rect = Rect.fromCircle(
      center: size.center(Offset.zero),
      radius: (size.shortestSide - stroke) / 2,
    );
    var start = -math.pi / 2;
    for (final (:status, :count) in statuses) {
      final sweep = count / total * 2 * math.pi;
      canvas.drawArc(
        rect,
        start,
        sweep,
        false,
        Paint()
          ..color = status.color
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke,
      );
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(_StatusRingPainter old) => old.statuses != statuses;
}

/// Leads to Report Insights and the focus summary, so it comes first.
class _TrendInsights extends StatelessWidget {
  const _TrendInsights({required this.text, required this.onTap});

  final String text;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ink = AppSemanticColors.of(context).actionText;
    return MergeSemantics(
      child: Semantics(
        button: true,
        child: PressScale(
          child: Material(
            color: AppColors.primary.withValues(alpha: 0.08),
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(
              borderRadius: AppComponentRadius.card,
              side: BorderSide(
                color: AppColors.primary.withValues(alpha: 0.16),
              ),
            ),
            child: InkWell(
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: AppSpacing.xs,
                  children: [
                    Row(
                      spacing: AppSpacing.xs,
                      children: [
                        Icon(
                          AppIcons.trendUp,
                          size: AppIconSize.md,
                          color: ink,
                        ),
                        Expanded(
                          child: Text(
                            'Trend Insights',
                            style: theme.textTheme.titleSmall?.copyWith(
                              color: ink,
                            ),
                          ),
                        ),
                        Icon(
                          AppIcons.chevronRight,
                          size: AppIconSize.md,
                          color: ink,
                        ),
                      ],
                    ),
                    Text(text, style: theme.textTheme.bodyMedium),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
