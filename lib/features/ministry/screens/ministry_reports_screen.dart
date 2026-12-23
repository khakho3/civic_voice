import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/ghana_refresh_indicator.dart';
import '../../../models/region.dart';
import '../../../widgets/app_state_message.dart';
import '../../../widgets/compact_records.dart';
import '../../../widgets/detail_header.dart';
import '../../../widgets/journey_history.dart';
import '../../../widgets/report_rows.dart';
import '../models/ministry_reports_data.dart';
import '../widgets/ministry_scaffold.dart';
import '../widgets/region_picker_chip.dart';

/// Every report in the country, read-only (Figma 63:580 and 62:576).
enum MinistryReportsViewState {
  loading,
  loaded,
  empty,
  offline,
  error,
  unauthorized,
}

class MinistryReportsScreen extends StatefulWidget {
  const MinistryReportsScreen({
    super.key,
    this.initialState = MinistryReportsViewState.loaded,
    this.onNavigateToDashboard,
    this.onNavigateToAnalytics,
    this.onNavigateToMunicipalities,
    this.onProfileTap,
    this.onNotificationsTap,
    this.onViewReportInsights,
    this.data,
    this.onRefresh,
  });

  final MinistryReportsViewState initialState;

  /// Wired by the app shell so the bottom nav can switch tabs.
  final VoidCallback? onNavigateToDashboard;
  final VoidCallback? onNavigateToAnalytics;
  final VoidCallback? onNavigateToMunicipalities;

  /// Opens MIN-006 Ministry Profile — wired to the header's profile avatar.
  final VoidCallback? onProfileTap;

  /// Opens Ministry Notifications — wired to the header's bell icon.
  final VoidCallback? onNotificationsTap;

  /// Opens MIN-005 Report Insights — the spec'd exit point for this
  /// screen's "View Report Insights" action. Nullable: MIN-005 isn't built
  /// yet, matching this module's other unwired forward-references.
  final VoidCallback? onViewReportInsights;
  final MinistryReportsData? data;

  /// Pull-to-refresh — omitted (falls back to a plain, non-refreshable
  /// view) when there's no real backend session to refresh against, e.g.
  /// tests/previews.
  final Future<void> Function()? onRefresh;

  @override
  State<MinistryReportsScreen> createState() => _MinistryReportsScreenState();
}

class _MinistryReportsScreenState extends State<MinistryReportsScreen> {
  late MinistryReportsViewState _state = widget.initialState;
  MinistryReportsData? get _data => widget.data;
  ReportStatusFilter _filter = ReportStatusFilter.all;
  String _query = '';

  /// Null means every region — narrows the national report list the same
  /// way MIN-003 Municipal Performance's own region picker does, reusing
  /// the same "chip opens a bottom sheet of all 16 regions" pattern.
  Region? _region;

  @override
  void didUpdateWidget(covariant MinistryReportsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialState != widget.initialState) {
      _state = widget.initialState;
    }
  }

  Future<void> _retry() async {
    final refresh = widget.onRefresh;
    if (refresh == null) return;
    try {
      await refresh();
      // The parent owns authoritative state/data. A completed refresh request
      // is not evidence that a new confirmed snapshot is available yet.
    } catch (_) {
      if (mounted) setState(() => _state = MinistryReportsViewState.error);
    }
  }

  void _clearFilters() {
    setState(() {
      _query = '';
      _filter = ReportStatusFilter.all;
      _region = null;
    });
  }

  Future<void> _pickRegion() async {
    final selection = await pickRegion(
      context,
      current: _region,
      regions: regionsIn(
        (_data?.reports ?? const []).map((report) => report.region),
        current: _region,
      ),
    );
    if (!mounted || selection == null) return;
    setState(() => _region = selection.region);
  }

  Future<void> _refresh() async {
    try {
      await widget.onRefresh!();
    } catch (_) {
      if (mounted) setState(() => _state = MinistryReportsViewState.error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final chrome = MinistryScaffold.contentPadding(context);
    final reports = _data?.reports ?? const <ReportSummaryItem>[];
    final retry = widget.onRefresh == null ? null : _retry;
    Widget message(AppStateMessage message) =>
        ReportListMessage(chrome: chrome, message: message);
    return MinistryScaffold(
      selectedTab: MinistryTab.reports,
      onNotificationsTap: widget.onNotificationsTap,
      onProfileTap: widget.onProfileTap,
      onTabSelected: (tab) {
        if (tab == MinistryTab.dashboard) widget.onNavigateToDashboard?.call();
        if (tab == MinistryTab.analytics) widget.onNavigateToAnalytics?.call();
        if (tab == MinistryTab.municipalities) {
          widget.onNavigateToMunicipalities?.call();
        }
      },
      body: switch (_state) {
        MinistryReportsViewState.loading => Padding(
          padding: chrome,
          child: const GhanaLoadingIndicator(label: 'Loading reports…'),
        ),
        MinistryReportsViewState.loaded when reports.isNotEmpty => _list(
          reports,
          chrome,
        ),
        MinistryReportsViewState.loaded ||
        MinistryReportsViewState.empty => message(
          AppStateMessage(
            icon: AppIcons.noDataFile,
            badgeColor: AppColors.primary,
            title: 'No Reports',
            message: 'Reports from every municipality appear here.',
            primaryActionLabel: 'Refresh',
            onPrimaryAction: retry,
          ),
        ),
        MinistryReportsViewState.offline => message(
          AppStateMessage(
            icon: AppIcons.offline,
            badgeColor: AppColors.error,
            title: 'You\'re offline',
            message: 'Check your connection and try again.',
            primaryActionLabel: 'Retry connection',
            onPrimaryAction: retry,
            primaryActionColor: AppColors.error,
          ),
        ),
        MinistryReportsViewState.error => message(
          AppStateMessage(
            icon: AppIcons.warning,
            badgeColor: AppColors.error,
            title: 'Unable to Load Reports',
            message: 'The reports could not be loaded. Try again.',
            primaryActionLabel: 'Try again',
            onPrimaryAction: retry,
            primaryActionColor: AppColors.error,
          ),
        ),
        MinistryReportsViewState.unauthorized => message(
          const AppStateMessage(
            icon: AppIcons.permissionDenied,
            badgeColor: AppColors.error,
            title: 'Unauthorized Access',
            message: 'You need a Ministry account to see this.',
          ),
        ),
      },
    );
  }

  Widget _list(List<ReportSummaryItem> reports, EdgeInsets chrome) {
    final inRegion = [
      for (final report in reports)
        if (_region == null || report.region == _region) report,
    ];
    ReportSummaryItem byKey(String key) =>
        reports.firstWhere((report) => report.key == key);
    return ReportBrowser<ReportStatusFilter>(
      screenKey: 'ministry-reports',
      searchLabel: 'Search all reports',
      query: _query,
      onQueryChanged: (value) => setState(() => _query = value),
      filters: [
        for (final filter in ReportStatusFilter.values)
          ReportFilter(
            filter,
            filter.label,
            inRegion.where((report) => filter.matches(report.status)).length,
          ),
      ],
      filter: _filter,
      onFilterChanged: (value) => setState(() => _filter = value),
      extra: [
        RegionPickerChip(
          label: _region?.label ?? 'All regions',
          active: _region != null,
          onTap: _pickRegion,
        ),
      ],
      rows: (query) => [
        for (final report in inRegion)
          if (_filter.matches(report.status) && report.matchesSearch(query))
            ReportRowData.of(
              report.status,
              id: report.key,
              title: report.title,
              place: report.municipality,
              when: report.day,
            ),
      ],
      noMatches: 'No matching reports',
      onClear: _clearFilters,
      onOpen: (key) => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => _MinistryReportPage(report: byKey(key)),
        ),
      ),
      onRefresh: widget.onRefresh == null ? null : _refresh,
      rowKey: 'ministry-report-card-',
      paneKey: 'ministry-report-pane-',
      chrome: chrome,
      footer: CompactRecordRow(
        title: 'Report Insights',
        onTap: widget.onViewReportInsights,
      ),
      detailBuilder: (key, padding) =>
          _MinistryReport(report: byKey(key), padding: padding),
    );
  }
}

/// One report on a phone, where there is no room beside the list.
class _MinistryReportPage extends StatelessWidget {
  const _MinistryReportPage({required this.report});

  final ReportSummaryItem report;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Stack(
      children: [
        Positioned.fill(
          child: _MinistryReport(
            report: report,
            padding: EdgeInsets.fromLTRB(
              AppSpacing.md,
              DetailHeader.topInset(context) + AppSpacing.md,
              AppSpacing.md,
              MediaQuery.paddingOf(context).bottom + AppSpacing.xl,
            ),
          ),
        ),
        Align(
          alignment: Alignment.topCenter,
          child: DetailHeader(
            title: 'Report',
            onBack: () => Navigator.of(context).maybePop(),
          ),
        ),
      ],
    ),
  );
}

/// The Ministry reads reports and never sees who sent them.
class _MinistryReport extends StatelessWidget {
  const _MinistryReport({required this.report, required this.padding});

  final ReportSummaryItem report;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => ReportPane(
    padding: padding,
    children: [
      ReportSummaryCard(
        title: report.title,
        description: report.description,
        statusLabel: report.status.label,
        statusColor: report.status.color,
        facts: [report.referenceId, report.category, report.day],
      ),
      PaneCard(
        icon: AppIcons.municipality,
        title: 'Handled by',
        children: [
          PaneLead(report.municipality),
          if (report.region != null) PaneFacts([report.region!.label]),
        ],
      ),
      if (report.apiId != null)
        ReportHistoryCard(reportId: report.apiId!, reloadKey: report.status),
    ],
  );
}
