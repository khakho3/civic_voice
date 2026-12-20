import 'package:flutter/material.dart';
import 'package:civic_voice/widgets/journey_history.dart';

import '../../../widgets/civic_filter_chip.dart';
import '../../../widgets/search_filter_list.dart';
import '../../../widgets/focused_search.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/ghana_refresh_indicator.dart';
import '../../../models/region.dart';
import '../../../widgets/app_state_message.dart';
import '../../../widgets/glass_card.dart';
import '../../../widgets/status_badge.dart';
import '../models/ministry_reports_data.dart';
import '../widgets/ministry_scaffold.dart';
import '../widgets/region_picker_chip.dart';

/// MIN-004 — Reports Overview.
///
/// Approved states (Figma "04/Overview" export): Default, Loading, Empty
/// ("No Reports"), No Results, Offline, Error ("Unable to Load Reports"),
/// Unauthorized — the same seven-state shape as MIN-002/MIN-003, including
/// the search+filter chrome staying visible and interactive across
/// Default/Empty/No Results and disabled (not removed) for Offline/Error/
/// Unauthorized.
///
/// The approved frame's body — a "Status Distribution" donut, "Top
/// Categories" bars, and "Regional Hotspots" map — is a near-exact reuse of
/// MIN-002 Analytics Dashboard's own body (down to matching figures), with
/// only the top chrome (search field + status chips instead of dimension
/// chips + date range) and header (hamburger + bell instead of a title)
/// changed. Per the spec ("17 CivicVoice - Ministry Supervisor Screen
/// Specifications", MIN-004), this screen's actual job is a *consolidated
/// list of reports* ("Report Summary Cards"), a distinct concern from
/// MIN-002's analytics visualizations and MIN-005 Report Insights' trend/
/// category/resolution analysis — so the body here is a real searchable,
/// filterable report list rather than a second copy of Analytics' charts.
/// Confirmed with the user rather than assumed silently, given how much of
/// the frame this departs from. The header/nav mismatches are the same
/// category of copy/paste slip corrected on every other screen this
/// session: [MinistryScaffold]'s existing rule stands (title + bell +
/// profile avatar for every non-Dashboard tab), and the Figma title text
/// itself ("Reports Overview") already matches [MinistryTab.reports].
enum MinistryReportsViewState {
  loading,
  loaded,
  empty,
  noResults,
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
  final TextEditingController _searchController = TextEditingController();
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

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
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
      _searchController.clear();
      _query = '';
      _filter = ReportStatusFilter.all;
      _region = null;
      _state = MinistryReportsViewState.loaded;
    });
  }

  Future<void> _pickRegion() async {
    final selection = await pickRegion(context, current: _region);
    if (!mounted || selection == null) return;
    setState(() => _region = selection.region);
  }

  Widget _wrapWithRefresh(Widget child) {
    final onRefresh = widget.onRefresh;
    if (onRefresh == null) return child;
    return GhanaRefreshIndicator(
      onRefresh: () async {
        try {
          await onRefresh();
        } catch (_) {
          if (mounted) setState(() => _state = MinistryReportsViewState.error);
        }
      },
      // The header paints on top of this content (a later sibling in
      // MinistryScaffold's own Stack), so without this the pull indicator
      // would grow in from behind it.
      topOffset: MinistryScaffold.contentPadding(context).top,
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    // Empty/No Results keep the chrome fixed (not collapsible) rather than
    // wrapping it in CollapsibleListHeader like Loaded does: their content
    // is a short, centered state card with nothing to scroll, so there's no
    // scroll gesture to drive a collapse in the first place. Offline/Error/
    // Unauthorized go a step further and disable the chrome entirely, same
    // as before.
    final data = _data;
    final hasActiveFilters =
        _query.isNotEmpty ||
        _filter != ReportStatusFilter.all ||
        _region != null;
    final viewState =
        _state == MinistryReportsViewState.loaded &&
            (data == null || data.reports.isEmpty)
        ? hasActiveFilters
              ? MinistryReportsViewState.noResults
              : MinistryReportsViewState.empty
        : _state;
    final chromeEnabled =
        viewState == MinistryReportsViewState.empty ||
        viewState == MinistryReportsViewState.noResults;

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
      body: switch (viewState) {
        MinistryReportsViewState.loading => const _LoadingSkeleton(),
        MinistryReportsViewState.loaded => _wrapWithRefresh(
          Padding(
            padding: EdgeInsets.only(
              top: MinistryScaffold.contentPadding(context).top,
            ),
            child: SearchFilterList.builder(
              headerBuilder: (compact) => _FilterChrome(
                compact: compact,
                controller: _searchController,
                filter: _filter,
                region: _region,
                enabled: true,
                onQueryChanged: (q) => setState(() => _query = q),
                onFilterSelected: (f) => setState(() => _filter = f),
                onRegionTap: _pickRegion,
                results: (term) => [
                  for (final item in data.reports)
                    if (_filter.matches(item.status) &&
                        (_region == null || item.region == _region) &&
                        item.matchesSearch(term))
                      FocusedSearchResult(
                        title: item.title,
                        subtitle: item.municipality,
                      ),
                ],
              ),
              child: _ReportsContent(
                data: data!,
                query: _query,
                filter: _filter,
                region: _region,
                onClearFilters: _clearFilters,
                onViewReportInsights: widget.onViewReportInsights,
              ),
            ),
          ),
        ),
        _ => Column(
          children: [
            SizedBox(height: MinistryScaffold.contentPadding(context).top),
            _FilterChrome(
              controller: _searchController,
              filter: _filter,
              region: _region,
              enabled: chromeEnabled,
              onQueryChanged: chromeEnabled
                  ? (q) => setState(() => _query = q)
                  : null,
              onFilterSelected: chromeEnabled
                  ? (f) => setState(() => _filter = f)
                  : null,
              onRegionTap: chromeEnabled ? _pickRegion : null,
            ),
            Expanded(
              child: Padding(
                padding: EdgeInsets.only(
                  bottom: MinistryScaffold.contentPadding(context).bottom,
                ),
                child: LayoutBuilder(
                  builder: (context, constraints) => SingleChildScrollView(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        minHeight: constraints.maxHeight,
                      ),
                      child: switch (viewState) {
                        MinistryReportsViewState.loading ||
                        MinistryReportsViewState.loaded =>
                          const SizedBox.shrink(),
                        MinistryReportsViewState.empty => Padding(
                          padding: const EdgeInsets.all(AppSpacing.md),
                          child: AppStateMessage(
                            icon: AppIcons.noDataFile,
                            badgeColor: AppColors.primary,
                            title: 'No Reports',
                            message:
                                'Aggregated reports will appear here once ministry '
                                'report data is available.',
                            primaryActionLabel: 'Refresh',
                            onPrimaryAction: widget.onRefresh == null
                                ? null
                                : _retry,
                          ),
                        ),
                        MinistryReportsViewState.noResults => Padding(
                          padding: const EdgeInsets.all(AppSpacing.md),
                          child: AppStateMessage(
                            icon: AppIcons.noFilterMatch,
                            badgeColor: AppColors.primary,
                            title: 'No Results',
                            message:
                                'No aggregated reports match the current search '
                                'or filters.',
                            primaryActionLabel: 'Clear Filters',
                            onPrimaryAction: _clearFilters,
                          ),
                        ),
                        MinistryReportsViewState.offline => Padding(
                          padding: const EdgeInsets.all(AppSpacing.md),
                          child: AppStateMessage(
                            icon: AppIcons.offline,
                            badgeColor: AppColors.error,
                            title: 'You\'re offline',
                            message:
                                'Check your connection and retry loading reports.',
                            primaryActionLabel: 'Retry connection',
                            onPrimaryAction: widget.onRefresh == null
                                ? null
                                : _retry,
                            primaryActionColor: AppColors.error,
                          ),
                        ),
                        MinistryReportsViewState.error => Padding(
                          padding: const EdgeInsets.all(AppSpacing.md),
                          child: AppStateMessage(
                            icon: AppIcons.warning,
                            badgeColor: AppColors.error,
                            title: 'Unable to Load Reports',
                            message:
                                'The reports service could not return aggregated '
                                'data right now.',
                            primaryActionLabel: 'Try again',
                            onPrimaryAction: widget.onRefresh == null
                                ? null
                                : _retry,
                            primaryActionColor: AppColors.error,
                          ),
                        ),
                        MinistryReportsViewState.unauthorized => Padding(
                          padding: const EdgeInsets.all(AppSpacing.md),
                          child: const AppStateMessage(
                            icon: AppIcons.permissionDenied,
                            badgeColor: AppColors.error,
                            title: 'Unauthorized Access',
                            message:
                                'This read-only ministry reports overview requires '
                                'supervisor permissions.',
                          ),
                        ),
                      },
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      },
    );
  }
}

// ---------------------------------------------------------------------------
// Filter chrome — search field + status chips
// ---------------------------------------------------------------------------

class _FilterChrome extends StatelessWidget {
  const _FilterChrome({
    required this.controller,
    required this.filter,
    required this.region,
    required this.enabled,
    this.compact = false,
    this.results = emptySearchResults,
    this.onQueryChanged,
    this.onFilterSelected,
    this.onRegionTap,
  });

  final TextEditingController controller;
  final ReportStatusFilter filter;
  final Region? region;
  final bool enabled;
  final ValueChanged<String>? onQueryChanged;
  final ValueChanged<ReportStatusFilter>? onFilterSelected;
  final VoidCallback? onRegionTap;

  final bool compact;
  final FocusedSearchResultsBuilder results;
  @override
  Widget build(BuildContext context) => SearchFilterHeader(
    screenKey: 'ministry-reports',
    hintText: 'Search aggregated reports',
    query: controller.text,
    enabled: enabled,
    compact: compact,
    results: results,
    onQueryChanged: (value) {
      controller.text = value;
      onQueryChanged?.call(value);
    },

    filters: SizedBox(
      height: 48,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        // Region picker last — status is the primary chip row here
        // (matching the approved MIN-004 chip row), region is the
        // additional narrowing dimension appended after it.
        itemCount: ReportStatusFilter.values.length + 1,
        separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.xs),
        itemBuilder: (context, index) {
          if (index == ReportStatusFilter.values.length) {
            return RegionPickerChip(
              label: region?.label ?? 'All Regions',
              active: region != null,
              onTap: onRegionTap,
            );
          }
          final option = ReportStatusFilter.values[index];
          return CivicFilterChip(
            label: option.label,
            selected: option == filter,
            onTap: enabled ? () => onFilterSelected?.call(option) : null,
          );
        },
      ),
    ),
  );
}

// ---------------------------------------------------------------------------
// Loaded content
// ---------------------------------------------------------------------------

/// Width (inside the page padding) at which Reports shows the list beside
/// a review pane for the selected report, as on the web desktop.
const double ministryReportsSplitWidth = 880;

class _ReportsContent extends StatefulWidget {
  const _ReportsContent({
    required this.data,
    required this.query,
    required this.filter,
    required this.region,
    required this.onClearFilters,
    this.onViewReportInsights,
  });

  final MinistryReportsData data;
  final String query;
  final ReportStatusFilter filter;
  final Region? region;
  final VoidCallback onClearFilters;
  final VoidCallback? onViewReportInsights;

  @override
  State<_ReportsContent> createState() => _ReportsContentState();
}

class _ReportsContentState extends State<_ReportsContent> {
  ReportSummaryItem? _selected;

  MinistryReportsData get data => widget.data;
  String get query => widget.query;
  ReportStatusFilter get filter => widget.filter;
  Region? get region => widget.region;
  VoidCallback get onClearFilters => widget.onClearFilters;
  VoidCallback? get onViewReportInsights => widget.onViewReportInsights;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) => _build(
        context,
        constraints.maxWidth - AppSpacing.md * 2 >= ministryReportsSplitWidth,
      ),
    );
  }

  Widget _build(BuildContext context, bool wide) {
    final textTheme = Theme.of(context).textTheme;
    final chromeInset = MinistryScaffold.contentPadding(context);
    final filtered = data.reports
        .where(
          (r) =>
              filter.matches(r.status) &&
              r.matchesSearch(query) &&
              (region == null || r.region == region),
        )
        .toList();
    final paneReport = !wide || filtered.isEmpty
        ? null
        : (filtered.contains(_selected) ? _selected! : filtered.first);

    final list = ListView(
      // Stays draggable even when a short/filtered list fits the viewport
      // — otherwise pull-to-refresh silently wouldn't trigger.
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.fromLTRB(
        AppSpacing.md,
        0,
        AppSpacing.md,
        chromeInset.bottom + AppSpacing.xl,
      ),
      children: [
        GlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Aggregated Reports',
                style: textTheme.bodySmall,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                _formatThousands(data.stats.aggregatedReports),
                style: textTheme.headlineMedium?.copyWith(
                  color: AppSemanticColors.of(context).actionText,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'National report volume · current period',
                style: textTheme.bodySmall,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _StatCard(
                  label: 'Under Review',
                  value: _formatThousands(data.stats.underReview),
                  valueColor: AppColors.statusUnderReview,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: _StatCard(
                  label: 'Resolved',
                  value: _formatThousands(data.stats.resolved),
                  valueColor: AppColors.statusResolved,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        Row(
          children: [
            Expanded(
              child: Text(
                'Reports',
                style: textTheme.titleMedium,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            Text('${filtered.length} shown', style: textTheme.bodySmall),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        if (filtered.isEmpty)
          _InlineEmptyHint(onClear: onClearFilters)
        else
          for (final report in filtered)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: _ReportCard(
                item: report,
                selected: identical(report, paneReport),
                onTap: wide ? () => setState(() => _selected = report) : null,
              ),
            ),
        const SizedBox(height: AppSpacing.md),
        _ReportInsightsCallout(onTap: onViewReportInsights),
      ],
    );
    if (!wide) return list;
    return Row(
      key: const ValueKey('ministry-reports-split'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(flex: 2, child: list),
        Expanded(
          flex: 3,
          child: SingleChildScrollView(
            // The pane scrolls on its own, apart from the report list.
            key: const ValueKey('ministry-reports-pane-scroll'),
            padding: EdgeInsets.fromLTRB(
              0,
              0,
              AppSpacing.md,
              chromeInset.bottom + AppSpacing.xl,
            ),
            child: paneReport == null
                ? const SizedBox.shrink()
                : _ReportPane(
                    key: const ValueKey('ministry-reports-pane'),
                    item: paneReport,
                    onViewReportInsights: onViewReportInsights,
                  ),
          ),
        ),
      ],
    );
  }

  /// Comma thousands-separator (e.g. "24,812") — matches MIN-002 Analytics'
  /// own formatter convention for exact (not abbreviated) national figures.
  static String _formatThousands(int value) {
    final digits = value.toString();
    final buffer = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) buffer.write(',');
      buffer.write(digits[i]);
    }
    return buffer.toString();
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.label,
    required this.value,
    required this.valueColor,
  });

  final String label;
  final String value;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: textTheme.bodySmall,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            value,
            style: textTheme.headlineSmall?.copyWith(color: valueColor),
          ),
        ],
      ),
    );
  }
}

class _ReportCard extends StatelessWidget {
  const _ReportCard({required this.item, this.selected = false, this.onTap});

  static const _minInlineHeadingWidth = 240.0;

  final ReportSummaryItem item;

  /// Highlights the card whose details show in the wide review pane.
  final bool selected;

  /// Set only in the wide layout, where tapping picks the report to review.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final textTheme = theme.textTheme;
    final title = Text(item.title, style: textTheme.titleSmall);
    final badge = ReportStatusBadge(status: item.status, maxLines: 3);
    final textScale =
        MediaQuery.textScalerOf(context).scale(AppFontSize.bodySmall) /
        AppFontSize.bodySmall;
    final card = GlassCard(
      onTap: onTap,
      border: selected
          ? Border.all(color: theme.colorScheme.primary, width: 1.5)
          : null,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: AppDimensions.controlHeightStandard,
            height: AppDimensions.controlHeightStandard,
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainer,
              borderRadius: AppRadius.allSm,
            ),
            child: Icon(
              item.status.icon,
              size: AppIconSize.md,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final stacked =
                    constraints.maxWidth / textScale < _minInlineHeadingWidth;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (stacked) ...[
                      Align(
                        alignment: AlignmentDirectional.centerEnd,
                        child: badge,
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      title,
                    ] else
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(child: title),
                          const SizedBox(width: AppSpacing.sm),
                          ConstrainedBox(
                            constraints: BoxConstraints(
                              maxWidth: constraints.maxWidth / 2,
                            ),
                            child: badge,
                          ),
                        ],
                      ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      '${item.municipality} · ${item.category}',
                      style: textTheme.bodySmall,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(item.dateLabel, style: textTheme.bodySmall),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
    if (onTap == null) return card;
    return Semantics(selected: selected, button: true, child: card);
  }
}

/// Review pane beside the list on wide screens: the selected report's
/// details and who handles it, mirroring the web desktop Reports page.
class _ReportPane extends StatelessWidget {
  const _ReportPane({super.key, required this.item, this.onViewReportInsights});

  final ReportSummaryItem item;
  final VoidCallback? onViewReportInsights;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    Widget fact(String label, String value) => Padding(
      padding: const EdgeInsets.only(top: AppSpacing.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 120, child: Text(label, style: textTheme.bodySmall)),
          Expanded(child: Text(value, style: textTheme.bodyMedium)),
        ],
      ),
    );
    return Semantics(
      container: true,
      label: '${item.title} details',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          GlassCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text('Report details', style: textTheme.bodySmall),
                    ),
                    ReportStatusBadge(status: item.status, maxLines: 2),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(item.title, style: textTheme.titleLarge),
                fact('Category', item.category),
                fact('Reported', item.dateLabel),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          GlassCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Handled by', style: textTheme.bodySmall),
                const SizedBox(height: AppSpacing.xs),
                Text(item.municipality, style: textTheme.titleSmall),
                if (item.region != null) ...[
                  const SizedBox(height: 2),
                  Text(item.region!.label, style: textTheme.bodySmall),
                ],
              ],
            ),
          ),
          if (item.apiId != null)
            ReportHistoryCard(reportId: item.apiId!, reloadKey: item.status),
          if (onViewReportInsights != null) ...[
            const SizedBox(height: AppSpacing.md),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: FilledButton(
                onPressed: onViewReportInsights,
                child: const Text('Open Report Insights'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _InlineEmptyHint extends StatelessWidget {
  const _InlineEmptyHint({required this.onClear});

  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
      child: Column(
        children: [
          Icon(
            AppIcons.noFilterMatch,
            size: AppIconSize.lg,
            color: colorScheme.onSurfaceVariant,
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'No reports match your search or filter.',
            style: textTheme.bodyMedium,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.xs),
          TextButton(onPressed: onClear, child: const Text('Clear')),
        ],
      ),
    );
  }
}

class _ReportInsightsCallout extends StatelessWidget {
  const _ReportInsightsCallout({this.onTap});

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;
    return GlassCard(
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: AppIconSize.xl,
            height: AppIconSize.xl,
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(
              AppIcons.analytics,
              size: AppIconSize.md,
              color: AppSemanticColors.of(context).actionText,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Report Insights', style: textTheme.titleSmall),
                const SizedBox(height: 2),
                Text(
                  'Explore trend, category, and resolution analysis across '
                  'all aggregated reports.',
                  style: textTheme.bodySmall,
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          Icon(
            AppIcons.chevronRight,
            size: AppIconSize.sm,
            color: colorScheme.onSurfaceVariant,
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Loading skeleton
// ---------------------------------------------------------------------------

class _LoadingSkeleton extends StatefulWidget {
  const _LoadingSkeleton();

  @override
  State<_LoadingSkeleton> createState() => _LoadingSkeletonState();
}

class _LoadingSkeletonState extends State<_LoadingSkeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1000),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context).colorScheme.surfaceContainer;
    final highlight = Theme.of(context).colorScheme.surfaceContainerLow;
    final reduceMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    final chromeInset = MinistryScaffold.contentPadding(context);

    Widget block({double? width, double height = 16, double? radius}) {
      return AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          return Container(
            width: width,
            height: height,
            decoration: BoxDecoration(
              color: Color.lerp(
                base,
                highlight,
                reduceMotion ? 0.5 : _controller.value,
              ),
              borderRadius: BorderRadius.circular(radius ?? 4),
            ),
          );
        },
      );
    }

    return ListView(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.md,
        chromeInset.top + AppSpacing.md,
        AppSpacing.md,
        chromeInset.bottom + AppSpacing.xl,
      ),
      children: [
        block(height: 48, radius: 12),
        const SizedBox(height: AppSpacing.sm),
        Wrap(
          spacing: AppSpacing.xs,
          runSpacing: AppSpacing.xs,
          children: [
            block(width: 56, height: 32, radius: 20),
            block(width: 88, height: 32, radius: 20),
            block(width: 72, height: 32, radius: 20),
            block(width: 88, height: 32, radius: 20),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        block(height: 88, radius: 12),
        const SizedBox(height: AppSpacing.sm),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: block(height: 72, radius: 12)),
              const SizedBox(width: AppSpacing.sm),
              Expanded(child: block(height: 72, radius: 12)),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        for (var i = 0; i < 4; i++) ...[
          block(height: 72, radius: 12),
          const SizedBox(height: AppSpacing.sm),
        ],
        block(height: 88, radius: 12),
      ],
    );
  }
}
