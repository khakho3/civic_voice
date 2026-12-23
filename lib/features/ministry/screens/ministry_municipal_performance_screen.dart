import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/press_scale.dart';
import '../../../models/region.dart';
import '../../../widgets/chart_card.dart';
import '../../../widgets/glass_card.dart';
import '../../../widgets/ranked_bar.dart';
import '../../municipal/models/incoming_report.dart';
import '../models/municipal_performance_data.dart';
import '../services/ministry_analytics.dart';
import '../widgets/assembly_trend_card.dart';
import '../widgets/ministry_scaffold.dart';
import '../widgets/ministry_tab_page.dart';
import '../widgets/region_picker_chip.dart';

/// MIN-003: assemblies ranked by how fast they resolve reports (Figma 62:461
/// and 63:475). Ghana has 261 assemblies, so the list starts short.
class MinistryMunicipalPerformanceScreen extends StatefulWidget {
  const MinistryMunicipalPerformanceScreen({
    super.key,
    this.state = MinistryPageState.loaded,
    this.reports = const [],
    this.areas = const [],
    this.onRefresh,
    this.onOpenAssembly,
    this.onTabSelected,
    this.onProfileTap,
    this.onNotificationsTap,
  });

  static const int firstRows = 10;

  /// From here an assembly opens beside the ranking, under four figures.
  static const double wideWidth = 860;

  final MinistryPageState state;
  final List<IncomingReportItem> reports;
  final List<AssemblyArea> areas;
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
    ],
    children: _content,
  );

  List<Widget> _content(BuildContext context, double width) {
    final ranking = AssemblyRanking(widget.areas, region: _region);
    final wide = width >= MinistryMunicipalPerformanceScreen.wideWidth;
    final areas = ranking.areas;
    final picked =
        areas
            .where((area) => (area.region, area.name) == _picked)
            .firstOrNull ??
        areas.firstOrNull;
    final list = _ranking(context, ranking, picked: wide ? picked : null);
    if (!wide) return [list];
    final open = openReports([
      for (final report in widget.reports)
        if (_region == null || report.region == _region) report,
    ]);
    return [
      IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpacing.md,
          children: [
            for (final (label, value) in [
              ('Assemblies', groupedNumber(areas.length)),
              if (ranking.best != null) ('Best 48 h rate', '${ranking.best}%'),
              if (ranking.lowest != null)
                ('Lowest 48 h rate', '${ranking.lowest}%'),
              ('Open reports', groupedNumber(open)),
            ])
              Expanded(
                child: _Figure(label: label, value: value),
              ),
          ],
        ),
      ),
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
    ];
  }

  Widget _ranking(
    BuildContext context,
    AssemblyRanking ranking, {
    AssemblyArea? picked,
  }) {
    const first = MinistryMunicipalPerformanceScreen.firstRows;
    final areas = ranking.areas;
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
          if (areas.isEmpty) const Text('No reports'),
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
