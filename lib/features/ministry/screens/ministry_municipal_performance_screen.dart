import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/press_scale.dart';
import '../../../models/region.dart';
import '../../../widgets/app_state_message.dart';
import '../../../widgets/chart_card.dart';
import '../../../widgets/civic_filter_chip.dart';
import '../../../widgets/ranked_bar.dart';
import '../../../widgets/simple_bar_chart.dart';
import '../../../widgets/stat_cell.dart';
import '../../municipal/models/incoming_report.dart';
import '../models/municipal_performance_data.dart';
import '../services/ministry_analytics.dart';
import '../widgets/assembly_trend_card.dart';
import '../widgets/ministry_scaffold.dart';
import '../widgets/ministry_tab_page.dart';
import '../widgets/region_picker_chip.dart';

/// Which assemblies the ranking lists.
enum _Scope {
  all('All'),
  top10('Top 10'),
  needsAttention('Needs attention');

  const _Scope(this.label);

  final String label;

  List<AssemblyArea> of(List<AssemblyArea> areas) => switch (this) {
    all => areas,
    top10 => [
      for (final area in areas.take(10))
        if (area.quickRate != null) area,
    ],
    needsAttention => [
      for (final area in areas)
        if (area.isLow) area,
    ],
  };
}

/// MIN-003: assemblies ranked by how fast they resolve reports (Figma 62:461
/// and 63:475). Ghana has 261 assemblies, so the list starts short.
class MinistryMunicipalPerformanceScreen extends StatefulWidget {
  const MinistryMunicipalPerformanceScreen({
    super.key,
    this.state = MinistryPageState.loaded,
    this.reports = const [],
    this.areas = const [],
    this.asOf,
    this.onRefresh,
    this.onOpenAssembly,
    this.onTabSelected,
    this.onProfileTap,
    this.onNotificationsTap,
  });

  static const int firstRows = 10;

  /// From here an assembly opens beside the ranking.
  static const double wideWidth = 860;

  final MinistryPageState state;
  final List<IncomingReportItem> reports;
  final List<AssemblyArea> areas;

  /// Now, unless a test says otherwise.
  final DateTime? asOf;
  final Future<void> Function()? onRefresh;
  final ValueChanged<AssemblyArea>? onOpenAssembly;
  final ValueChanged<MinistryTab>? onTabSelected;
  final VoidCallback? onProfileTap;
  final VoidCallback? onNotificationsTap;

  @override
  State<MinistryMunicipalPerformanceScreen> createState() =>
      _MinistryMunicipalPerformanceScreenState();
}

class _MinistryMunicipalPerformanceScreenState
    extends State<MinistryMunicipalPerformanceScreen> {
  /// Null means every region.
  Region? _region;
  (Region, String)? _picked;
  bool _showAll = false;
  _Scope _scope = _Scope.all;

  Future<void> _pickRegion() async {
    final selection = await pickRegion(
      context,
      current: _region,
      regions: regionsIn([
        for (final report in widget.reports) report.region,
        for (final area in widget.areas) area.region,
      ], current: _region),
    );
    if (!mounted || selection == null) return;
    setState(() {
      _region = selection.region;
      _picked = null;
    });
  }

  void _pickScope(_Scope scope) => setState(() {
    _scope = scope;
    _picked = null;
  });

  @override
  Widget build(BuildContext context) => MinistryTabPage(
    tab: MinistryTab.municipalities,
    state: widget.state,
    noun: 'municipalities',
    empty: widget.reports.isEmpty && widget.areas.isEmpty
        ? 'Assemblies appear here once reports come in.'
        : null,
    onRefresh: widget.onRefresh,
    onTabSelected: widget.onTabSelected,
    onProfileTap: widget.onProfileTap,
    onNotificationsTap: widget.onNotificationsTap,
    filters: [
      RegionPickerChip(
        label: _region?.label ?? 'All regions',
        active: _region != null,
        onTap: _pickRegion,
      ),
      for (final scope in _Scope.values)
        CivicFilterChip(
          label: scope.label,
          selected: scope == _scope,
          onTap: () => _pickScope(scope),
        ),
    ],
    children: _content,
  );

  List<Widget> _content(BuildContext context, double width) {
    final ranking = AssemblyRanking(widget.areas, region: _region);
    final wide = width >= MinistryMunicipalPerformanceScreen.wideWidth;
    final areas = _scope.of(ranking.areas);
    final picked =
        areas
            .where((area) => (area.region, area.name) == _picked)
            .firstOrNull ??
        areas.firstOrNull;
    final list = _ranking(
      context,
      ranking,
      areas,
      picked: wide ? picked : null,
    );
    final data = municipalPerformance([
      for (final report in widget.reports)
        if (_region == null || report.region == _region) report,
    ], widget.asOf ?? DateTime.now());
    String percent(int? value) => value == null ? 'Not recorded' : '$value%';
    return [
      StatCellGrid(
        columns: wide ? 4 : 2,
        cells: [
          StatCell(
            value: switch (data.firstReviewHours) {
              null => 'Not recorded',
              final hours => hoursLabel(hours),
            },
            label: 'Avg response',
            icon: AppIcons.responseTime,
            accent: AppColors.primary,
          ),
          StatCell(
            value: percent(data.resolutionPercent),
            label: 'Resolution',
            icon: AppIcons.resolutionGauge,
            accent: AppColors.statusResolved,
          ),
          StatCell(
            value: percent(data.quickRate),
            label: 'Resolved within 48h',
            icon: AppIcons.achievement,
            accent: AppColors.statusAssigned,
          ),
          StatCell(
            value: groupedNumber(data.open),
            label: 'Backlog',
            icon: AppIcons.warning,
            accent: AppColors.statusUnderReview,
          ),
        ],
      ),
      if (!wide)
        list
      else
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: AppSpacing.md,
          children: [
            Expanded(flex: 2, child: list),
            if (picked != null)
              Expanded(
                flex: 3,
                child: AssemblyTrendCard(
                  key: const ValueKey('ministry-assembly-pane'),
                  area: picked,
                  action: PressScale(
                    child: OutlinedButton(
                      onPressed: () => widget.onOpenAssembly?.call(picked),
                      child: const Text('View contacts'),
                    ),
                  ),
                ),
              ),
          ],
        ),
      _EfficiencyTrend(data),
    ];
  }

  Widget _ranking(
    BuildContext context,
    AssemblyRanking ranking,
    List<AssemblyArea> areas, {
    AssemblyArea? picked,
  }) {
    const first = MinistryMunicipalPerformanceScreen.firstRows;
    return ChartCard(
      title: 'Resolved within 48 hours',
      takeaway: ranking.note,
      info:
          'Of the reports an assembly has resolved, how many were approved '
          'within 48 hours of being sent. Under ${AssemblyArea.lowRate}% is '
          'red.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (areas.isEmpty)
            AppStateMessage(
              icon: AppIcons.noFilterMatch,
              title: 'No matching assemblies',
              primaryActionLabel: 'Show all',
              onPrimaryAction: () => _pickScope(_Scope.all),
            ),
          for (final area in _showAll ? areas : areas.take(first))
            RankedBar(
              key: ValueKey('assembly-${area.region.name}-${area.name}'),
              label: area.name,
              value: area.quickRate,
              valueLabel: area.quickRate != null
                  ? null
                  : area.total > 0
                  ? 'None resolved yet'
                  : 'No reports',
              belowTarget: area.isLow,
              selected: picked == null ? null : identical(area, picked),
              onTap: () => picked == null
                  ? widget.onOpenAssembly?.call(area)
                  : setState(() => _picked = (area.region, area.name)),
            ),
          if (!_showAll && areas.length > first)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: PressScale(
                child: TextButton(
                  onPressed: () => setState(() => _showAll = true),
                  child: Text('Show all ${areas.length}'),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// First reviews or confirmed fixes on each of the last 7 days.
class _EfficiencyTrend extends StatefulWidget {
  const _EfficiencyTrend(this.data);

  final MunicipalPerformanceData data;

  @override
  State<_EfficiencyTrend> createState() => _EfficiencyTrendState();
}

class _EfficiencyTrendState extends State<_EfficiencyTrend> {
  bool _fixes = false;

  @override
  Widget build(BuildContext context) {
    final data = widget.data;
    final values = _fixes ? data.confirmedFixes : data.firstReviews;
    return ChartCard(
      title: 'Efficiency trend',
      takeaway: '${_fixes ? 'Confirmed fixes' : 'First reviews'} · last 7 days',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.sm,
        children: [
          Wrap(
            spacing: AppSpacing.sm,
            children: [
              for (final (label, fixes) in [
                ('Response', false),
                ('Resolution', true),
              ])
                CivicFilterChip(
                  label: label,
                  selected: fixes == _fixes,
                  onTap: () => setState(() => _fixes = fixes),
                ),
            ],
          ),
          SimpleBarChart(
            values: values.every((count) => count == 0) ? const [] : values,
            labels: data.days,
            showValue: true,
            itemLabel: (count, index) => '${data.days[index]}: $count',
          ),
        ],
      ),
    );
  }
}
