import 'package:flutter/material.dart';

import '../../../widgets/civic_filter_chip.dart';

import '../../../widgets/search_filter_list.dart';
import '../../../widgets/dashboard_stat_card.dart';
import '../../../widgets/focused_search.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/ghana_refresh_indicator.dart';
import '../widgets/civic_glass_card.dart';
import '../models/civic_report.dart';
import '../services/report_crud_service.dart';
import '../widgets/civic_app_chrome.dart';
import 'citizen_tab_routes.dart';
import 'create_report_screen.dart';
import 'report_tracking_screen.dart';
import 'package:civic_voice/core/widgets/press_scale.dart';

enum _ReportFilter {
  all('All'),
  underReview('Under Review'),
  inProgress('In Progress'),
  resolved('Resolved'),
  rejected('Rejected'),

  /// Set by the Active total, not a chip: open reports (not resolved or
  /// rejected).
  active('Active');

  const _ReportFilter(this.label);

  final String label;
}

/// Content width at which My Reports shows tracking beside the list, the
/// same threshold as the other Flutter split screens.
@visibleForTesting
const double citizenReportsSplitWidth = 880;

class CitizenReportsScreen extends StatefulWidget {
  const CitizenReportsScreen({super.key});

  static const String routeName = '/citizen/reports';

  @override
  State<CitizenReportsScreen> createState() => _CitizenReportsScreenState();
}

class _CitizenReportsScreenState extends State<CitizenReportsScreen> {
  String? _selectedId;

  final TextEditingController _searchController = TextEditingController();
  _ReportFilter _filter = _ReportFilter.all;

  @override
  void initState() {
    super.initState();
    _searchController.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<CivicReport> _applyFilters(
    List<CivicReport> reports, {
    String? queryOverride,
  }) {
    final query = (queryOverride ?? _searchController.text)
        .trim()
        .toLowerCase();

    return reports.where((report) {
      final matchesFilter = switch (_filter) {
        _ReportFilter.all => true,
        // Waiting on the municipality's decision: not yet opened, or open.
        _ReportFilter.underReview =>
          report.status == ReportStatus.submitted ||
              report.status == ReportStatus.underReview,
        // Accepted for work: assigned, being worked on, or finished and
        // waiting for the officer to confirm the repair.
        _ReportFilter.inProgress =>
          report.status == ReportStatus.assigned ||
              report.status == ReportStatus.inProgress ||
              report.status == ReportStatus.pendingApproval,
        _ReportFilter.resolved => report.status == ReportStatus.resolved,
        _ReportFilter.rejected => report.status == ReportStatus.rejected,
        _ReportFilter.active =>
          report.status != ReportStatus.resolved &&
              report.status != ReportStatus.rejected,
      };

      if (!matchesFilter) return false;
      if (query.isEmpty) return true;

      return report.title.toLowerCase().contains(query) ||
          report.location.toLowerCase().contains(query) ||
          report.category.toLowerCase().contains(query) ||
          report.referenceNumber.toLowerCase().contains(query);
    }).toList();
  }

  void _openDashboard() {
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  void _openCreateReport() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        settings: const RouteSettings(name: CreateReportScreen.routeName),
        builder: (_) => const CreateReportScreen(returnToReports: true),
      ),
    );
  }

  void _openAlerts() {
    Navigator.of(context).pushAndRemoveUntil(
      citizenAlertsTabRoute(context),
      (route) => route.isFirst,
    );
  }

  void _openProfile() {
    Navigator.of(context).pushAndRemoveUntil(
      citizenProfileTabRoute(context),
      (route) => route.isFirst,
    );
  }

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).width < 360;
    final horizontalPadding = compact ? AppSpacing.sm : AppSpacing.md;
    final keyboardVisible = MediaQuery.viewInsetsOf(context).bottom > 0;

    final nav = CivicBottomNav(
      selectedIndex: 1,
      onDestinationSelected: (index) {
        if (index == 0) {
          _openDashboard();
        } else if (index == 2) {
          _openCreateReport();
        } else if (index == 3) {
          _openAlerts();
        } else if (index == 4) {
          _openProfile();
        }
      },
    );
    return Scaffold(
      // See create_report_screen.dart's build() for why this is false and
      // paired with the keyboardVisible-guarded nav below.
      resizeToAvoidBottomInset: false,
      body: CivicNavFrame(
        nav: nav,
        child: Stack(
          children: [
            Positioned.fill(
              child: GhanaRefreshIndicator(
                onRefresh: ReportCrudService.instance.refresh,
                // CivicTopBar paints on top of this Positioned.fill (a later
                // sibling in the outer Stack), so without this the pull
                // indicator would grow in from behind it, invisible until it
                // grew past the header's own height.
                topOffset: civicContentPadding(context).top,
                child: ValueListenableBuilder<List<CivicReport>>(
                  valueListenable: ReportCrudService.instance.reports,
                  builder: (context, reports, _) {
                    final visibleReports = _applyFilters(reports);
                    final chromeInset = civicContentPadding(context);

                    return LayoutBuilder(
                      builder: (context, constraints) {
                        // Wide: list on the left, the picked report's tracking on
                        // the right (2:3), as in Figma My Reports desktop and web.
                        final wide =
                            constraints.maxWidth >= citizenReportsSplitWidth &&
                            visibleReports.isNotEmpty;
                        final pane = !wide
                            ? null
                            : visibleReports.firstWhere(
                                (item) => item.id == _selectedId,
                                orElse: () => visibleReports.first,
                              );
                        final list = SearchFilterList(
                          header: SearchFilterHeader(
                            screenKey: 'citizen-reports',
                            hintText: 'Search your reports',
                            query: _searchController.text,
                            onQueryChanged: (value) =>
                                _searchController.text = value,
                            results: (term) => [
                              for (final item in _applyFilters(
                                reports,
                                queryOverride: term,
                              ))
                                FocusedSearchResult(
                                  title: item.title,
                                  subtitle: item.referenceNumber,
                                  onSelected: () => pane != null
                                      ? setState(() => _selectedId = item.id)
                                      : Navigator.of(context).push(
                                          MaterialPageRoute<void>(
                                            settings: const RouteSettings(
                                              name: ReportTrackingScreen
                                                  .routeName,
                                            ),
                                            builder: (_) =>
                                                ReportTrackingScreen(
                                                  reportId: item.id,
                                                ),
                                          ),
                                        ),
                                ),
                            ],
                            intro: _ReportsStatsRow(
                              reports: reports,
                              filter: _filter,
                              onFilter: (filter) =>
                                  setState(() => _filter = filter),
                            ),
                            filters: _ReportFilterBar(
                              selected: _filter,
                              onSelected: (filter) =>
                                  setState(() => _filter = filter),
                            ),
                          ),
                          child: ListView(
                            // Stays draggable even when a short list fits the
                            // viewport — otherwise pull-to-refresh silently
                            // wouldn't trigger whenever there are few reports.
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: EdgeInsets.fromLTRB(
                              horizontalPadding,
                              AppSpacing.md,
                              horizontalPadding,
                              chromeInset.bottom + AppSpacing.xl,
                            ),
                            children: [
                              if (reports.isEmpty)
                                _ReportsEmptyState(
                                  onCreateReport: _openCreateReport,
                                )
                              else if (visibleReports.isEmpty)
                                const _NoFilteredReports()
                              else
                                for (final report in visibleReports) ...[
                                  _ReportHistoryCard(
                                    report: report,
                                    selected: pane?.id == report.id,
                                    onOpen: pane == null
                                        ? null
                                        : () => setState(
                                            () => _selectedId = report.id,
                                          ),
                                  ),
                                  const SizedBox(height: AppSpacing.md),
                                ],
                            ],
                          ),
                        );
                        final listArea = Padding(
                          padding: EdgeInsets.only(top: chromeInset.top),
                          child: list,
                        );
                        if (pane == null) return listArea;
                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(flex: 2, child: listArea),
                            Expanded(
                              flex: 3,
                              child: ReportTrackingDetails(
                                key: ValueKey(
                                  'reports-tracking-pane-${pane.id}',
                                ),
                                report: pane,
                                padding: EdgeInsets.fromLTRB(
                                  AppSpacing.md,
                                  chromeInset.top + AppSpacing.md,
                                  horizontalPadding,
                                  chromeInset.bottom + AppSpacing.xl,
                                ),
                              ),
                            ),
                          ],
                        );
                      },
                    );
                  },
                ),
              ),
            ),
            const Align(
              alignment: Alignment.topCenter,
              child: CivicTopBar(title: 'My Reports', showNotifications: false),
            ),
            if (!keyboardVisible)
              Align(alignment: Alignment.bottomCenter, child: nav),
          ],
        ),
      ),
    );
  }
}

class _ReportFilterBar extends StatelessWidget {
  const _ReportFilterBar({required this.selected, required this.onSelected});

  final _ReportFilter selected;
  final ValueChanged<_ReportFilter> onSelected;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 48,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (final filter in _ReportFilter.values.where(
              (filter) => filter != _ReportFilter.active,
            )) ...[
              CivicFilterChip(
                selected: selected == filter,
                onTap: () => onSelected(filter),
                label: filter.label,
              ),
              const SizedBox(width: AppSpacing.sm),
            ],
          ],
        ),
      ),
    );
  }
}

class _ReportHistoryCard extends StatelessWidget {
  const _ReportHistoryCard({
    required this.report,
    this.selected = false,
    this.onOpen,
  });

  final CivicReport report;
  final bool selected;

  /// Replaces opening the Track Report screen (wide layout shows the report
  /// in the pane beside the list instead).
  final VoidCallback? onOpen;

  void _openTracking(BuildContext context) {
    if (onOpen != null) {
      onOpen!();
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        settings: const RouteSettings(name: ReportTrackingScreen.routeName),
        builder: (_) => ReportTrackingScreen(reportId: report.id),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // A combined report is closed as a duplicate, not rejected: neutral tone.
    final statusColor = report.isCombined
        ? Theme.of(context).colorScheme.onSurfaceVariant
        : report.status.color;
    final reference = report.referenceNumber.isEmpty
        ? 'Reference pending'
        : report.referenceNumber;
    final semanticLabel =
        'Open report ${report.title}. Location: ${report.location}. '
        'Status: ${report.statusLabel}. '
        'Progress: ${report.status.progressPercent}%. Reference: $reference.';

    return Semantics(
      key: ValueKey('report-history-card-${report.id}'),
      container: true,
      button: true,
      label: semanticLabel,
      // Only the wide list has a selection to announce.
      selected: onOpen == null ? null : selected,
      hint: 'Opens report tracking',
      onTap: () => _openTracking(context),
      excludeSemantics: true,
      child: Material(
        color: Colors.transparent,
        borderRadius: AppRadius.allLg,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          borderRadius: AppRadius.allLg,
          onTap: () => _openTracking(context),
          child: Ink(
            decoration: BoxDecoration(
              color: selected
                  ? Color.alphaBlend(
                      theme.colorScheme.primary.withValues(alpha: 0.08),
                      theme.colorScheme.surface,
                    )
                  : theme.colorScheme.surface,
              borderRadius: AppRadius.allLg,
              border: Border.all(
                color: selected
                    ? theme.colorScheme.primary
                    : theme.colorScheme.outlineVariant,
              ),
            ),
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            report.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: AppFontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          _ReportInfoLine(
                            icon: AppIcons.location,
                            label: report.location,
                          ),
                        ],
                      ),
                    ),
                    _StatusPill(label: report.statusLabel, color: statusColor),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                _ReportProgress(status: report.status),
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        reference,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.secondary,
                          fontWeight: AppFontWeight.semiBold,
                        ),
                      ),
                    ),
                    Icon(
                      AppIcons.chevronRight,
                      size: AppIconSize.md,
                      color: theme.colorScheme.secondary,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// My Reports totals in the Maintenance home arrangement (icon, number,
/// label). Each tile also filters the list: Submitted shows everything,
/// Active and Resolved narrow it, and tapping them again clears it.
class _ReportsStatsRow extends StatelessWidget {
  const _ReportsStatsRow({
    required this.reports,
    required this.filter,
    required this.onFilter,
  });

  final List<CivicReport> reports;
  final _ReportFilter filter;
  final ValueChanged<_ReportFilter> onFilter;

  @override
  Widget build(BuildContext context) {
    final semantic = AppSemanticColors.of(context);
    final resolvedCount = reports
        .where((report) => report.status == ReportStatus.resolved)
        .length;
    final activeCount = reports
        .where(
          (report) =>
              report.status != ReportStatus.resolved &&
              report.status != ReportStatus.rejected,
        )
        .length;
    void toggle(_ReportFilter value) =>
        onFilter(filter == value ? _ReportFilter.all : value);

    Widget tile(Widget child) => Expanded(child: child);

    return IntrinsicHeight(
      child: Row(
        key: const ValueKey('citizen-reports-totals'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          tile(
            DashboardStatCard(
              icon: AppIcons.report,
              label: 'Submitted',
              value: '${reports.length}',
              accentColor: Theme.of(context).colorScheme.primary,
              selected: filter == _ReportFilter.all,
              onTap: () => onFilter(_ReportFilter.all),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          tile(
            DashboardStatCard(
              icon: AppIcons.statusInProgress,
              label: 'Active',
              value: '$activeCount',
              accentColor: semantic.statusInProgress,
              selected: filter == _ReportFilter.active,
              onTap: () => toggle(_ReportFilter.active),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          tile(
            DashboardStatCard(
              icon: AppIcons.statusResolved,
              label: 'Resolved',
              value: '$resolvedCount',
              accentColor: semantic.success,
              selected: filter == _ReportFilter.resolved,
              onTap: () => toggle(_ReportFilter.resolved),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: AppRadius.allXl,
        border: Border.all(color: color.withValues(alpha: 0.24)),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: color,
          fontWeight: AppFontWeight.bold,
        ),
      ),
    );
  }
}

class _ReportProgress extends StatelessWidget {
  const _ReportProgress({required this.status});

  final ReportStatus status;

  double get _progress {
    return status.progressPercent / 100;
  }

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: AppRadius.allXl,
      child: LinearProgressIndicator(
        value: _progress,
        minHeight: 5,
        backgroundColor: Theme.of(
          context,
        ).colorScheme.outlineVariant.withValues(alpha: 0.32),
        valueColor: const AlwaysStoppedAnimation<Color>(AppColors.primary),
      ),
    );
  }
}

class _ReportInfoLine extends StatelessWidget {
  const _ReportInfoLine({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Row(
      children: [
        Icon(icon, size: AppIconSize.sm, color: theme.colorScheme.secondary),
        const SizedBox(width: AppSpacing.xs),
        Expanded(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall,
          ),
        ),
      ],
    );
  }
}

class _ReportsEmptyState extends StatelessWidget {
  const _ReportsEmptyState({required this.onCreateReport});

  final VoidCallback onCreateReport;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return CivicGlassCard(
      borderRadius: AppRadius.allXl,
      child: Column(
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(
              AppIcons.empty,
              color: AppSemanticColors.of(context).actionText,
              size: AppIconSize.lg,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Text('No reports yet', style: theme.textTheme.titleLarge),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Reports you submit will appear here for tracking.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: AppSpacing.lg),
          SizedBox(
            width: double.infinity,
            child: PressScale(
              child: FilledButton(
                onPressed: onCreateReport,
                child: const Text('Create Report'),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NoFilteredReports extends StatelessWidget {
  const _NoFilteredReports();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return CivicGlassCard(
      child: Row(
        children: [
          Icon(
            AppIcons.search,
            color: AppSemanticColors.of(context).actionText,
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Text(
              'No reports match this search or filter.',
              style: theme.textTheme.bodyMedium,
            ),
          ),
        ],
      ),
    );
  }
}
