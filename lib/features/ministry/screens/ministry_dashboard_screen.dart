import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/ghana_refresh_indicator.dart';
import '../../../models/report_status.dart';
import '../../../widgets/app_state_message.dart';
import '../../../widgets/glass_card.dart';
import '../../../widgets/stat_tile.dart';
import '../models/ministry_dashboard_data.dart';
import '../models/municipal_performance_data.dart';
import '../widgets/ministry_scaffold.dart';

/// MIN-001 — Ministry Dashboard.
///
/// Approved states (Figma "01 Dashboard/Ministry" export): Default,
/// Loading, Empty ("No Analytics Available"), Offline, Error ("Unable to
/// Load Dashboard"), Unauthorized ("Unauthorized Access") — no Success/
/// Disabled, matching Municipal Dashboard's reasoning: a read-only overview
/// screen has no completable action to confirm.
///
/// Unlike Municipal Dashboard (where Loading/Empty keep the page shell and
/// only swap data-driven parts), every non-Default/Loading state here is a
/// full-page [AppStateMessage] replacement — confirmed against the actual
/// exported frames, which show Empty/Offline/Error/Unauthorized each as a
/// single centered card with nothing else on the page. Unauthorized shows
/// no action buttons at all in the approved frame (unlike Municipal's
/// "Access Restricted", which offers Request Access/Return Home) — that
/// asymmetry is honored rather than smoothed over, since inventing actions
/// the design doesn't show would be adding a workflow that isn't approved.
enum MinistryDashboardViewState {
  loading,
  loaded,
  empty,
  offline,
  error,
  unauthorized,
}

class MinistryDashboardScreen extends StatefulWidget {
  const MinistryDashboardScreen({
    super.key,
    this.initialState = MinistryDashboardViewState.loaded,
    this.onNavigateToAnalytics,
    this.onNavigateToMunicipalities,
    this.onNavigateToReports,
    this.onProfileTap,
    this.onNotificationsTap,
    this.onOpenMunicipality,
    this.data,
    this.onRefresh,
  });

  /// Testing hook: defaults to the normal loaded view. Pass a different
  /// value to preview another approved state until this screen is wired to
  /// a live Cloud Firestore stream (Issue 05 dependency).
  final MinistryDashboardViewState initialState;

  /// Wired by the app shell so the bottom nav can switch tabs. Also the
  /// destination for the "Municipality Performance" card's "View All"
  /// and every row within it — was mistakenly pointed at
  /// [onNavigateToReports] before, landing on Reports Overview instead of
  /// the actual Municipal Performance screen the card is previewing.
  final VoidCallback? onNavigateToAnalytics;
  final VoidCallback? onNavigateToMunicipalities;

  final VoidCallback? onNavigateToReports;

  /// Opens MIN-006 Ministry Profile — wired to the header's profile avatar.
  final VoidCallback? onProfileTap;

  /// Opens Ministry Notifications — wired to the header's bell icon.
  final VoidCallback? onNotificationsTap;

  /// Opens the Municipal Officer contact detail screen for the tapped
  /// "Municipality Performance" row — each row is its own destination now,
  /// distinct from the section's "View All" (still [onNavigateToMunicipalities]).
  final ValueChanged<RegionalLeaderItem>? onOpenMunicipality;
  final MinistryDashboardData? data;

  /// Pull-to-refresh — omitted (falls back to a plain, non-refreshable
  /// view) when there's no real backend session to refresh against, e.g.
  /// tests/previews.
  final Future<void> Function()? onRefresh;

  @override
  State<MinistryDashboardScreen> createState() =>
      _MinistryDashboardScreenState();
}

class _MinistryDashboardScreenState extends State<MinistryDashboardScreen> {
  late MinistryDashboardViewState _state = widget.initialState;

  @override
  void didUpdateWidget(covariant MinistryDashboardScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialState != widget.initialState) {
      _state = widget.initialState;
    }
  }

  Future<void> _requestRefresh() async {
    // The directory owns success/error state. Keep failed retries retryable.
    try {
      await widget.onRefresh?.call();
    } catch (_) {
      // A failed refresh is already represented by directory provenance.
    }
  }

  Widget _wrapWithRefresh(Widget child) {
    final onRefresh = widget.onRefresh;
    if (onRefresh == null) return child;
    return GhanaRefreshIndicator(
      onRefresh: _requestRefresh,
      // The header paints on top of this content (a later sibling in
      // MinistryScaffold's own Stack), so without this the pull indicator
      // would grow in from behind it.
      topOffset: MinistryScaffold.contentPadding(context).top,
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    return MinistryScaffold(
      selectedTab: MinistryTab.dashboard,
      onNotificationsTap: widget.onNotificationsTap,
      onProfileTap: widget.onProfileTap,
      onTabSelected: (tab) {
        if (tab == MinistryTab.analytics) widget.onNavigateToAnalytics?.call();
        if (tab == MinistryTab.municipalities) {
          widget.onNavigateToMunicipalities?.call();
        }
        if (tab == MinistryTab.reports) widget.onNavigateToReports?.call();
      },
      body: switch (_state == MinistryDashboardViewState.loaded &&
              widget.data == null
          ? MinistryDashboardViewState.error
          : _state) {
        MinistryDashboardViewState.loading => const _LoadingSkeleton(),
        MinistryDashboardViewState.loaded => _wrapWithRefresh(
          widget.data!.stats.totalReports == 0
              ? _ZeroDashboardContent(
                  onRefresh: widget.onRefresh == null ? null : _requestRefresh,
                )
              : _DashboardContent(
                  data: widget.data!,
                  onViewAllMunicipalities: widget.onNavigateToMunicipalities,
                  onOpenMunicipality: widget.onOpenMunicipality,
                ),
        ),
        MinistryDashboardViewState.empty => _wrapWithRefresh(
          _ZeroDashboardContent(onRefresh: widget.onRefresh),
        ),
        MinistryDashboardViewState.offline => Padding(
          padding: MinistryScaffold.contentPadding(context),
          child: AppStateMessage(
            icon: AppIcons.offline,
            badgeColor: AppColors.error,
            title: 'You\'re offline',
            message: 'Check your connection and retry loading the dashboard.',
            primaryActionLabel: 'Retry connection',
            onPrimaryAction: widget.onRefresh == null ? null : _requestRefresh,
            primaryActionColor: AppColors.error,
          ),
        ),
        MinistryDashboardViewState.error => LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child: Padding(
                padding: MinistryScaffold.contentPadding(context),
                child: AppStateMessage(
                  icon: AppIcons.warning,
                  badgeColor: AppColors.error,
                  title: 'Unable to Load Dashboard',
                  message:
                      'The ministry dashboard service could not return '
                      'aggregated performance data right now.',
                  primaryActionLabel: 'Try again',
                  onPrimaryAction: widget.onRefresh == null
                      ? null
                      : _requestRefresh,
                  primaryActionColor: AppColors.error,
                ),
              ),
            ),
          ),
        ),
        MinistryDashboardViewState.unauthorized => Padding(
          padding: MinistryScaffold.contentPadding(context),
          child: const AppStateMessage(
            icon: AppIcons.permissionDenied,
            badgeColor: AppColors.error,
            title: 'Unauthorized Access',
            message:
                'This read-only ministry dashboard requires supervisor '
                'permissions. No citizen personal information is available '
                'here.',
          ),
        ),
      },
    );
  }
}

// ---------------------------------------------------------------------------
// Loaded content
// ---------------------------------------------------------------------------

class _ZeroDashboardContent extends StatelessWidget {
  const _ZeroDashboardContent({this.onRefresh});

  final Future<void> Function()? onRefresh;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final chromeInset = MinistryScaffold.contentPadding(context);
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.fromLTRB(
        AppSpacing.md,
        chromeInset.top + AppSpacing.md,
        AppSpacing.md,
        chromeInset.bottom + AppSpacing.xl,
      ),
      children: [
        Text('Ministry Supervisor', style: textTheme.bodySmall),
        Text('National Dashboard', style: textTheme.headlineSmall),
        const SizedBox(height: AppSpacing.xl),
        _StatsGrid(stats: MinistryDashboardData.zero.stats),
        const SizedBox(height: AppSpacing.xl),
        GlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Welcome to the national dashboard',
                style: textTheme.titleMedium,
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                'Reports and municipality performance will appear here once '
                'scoped report data is available.',
                style: textTheme.bodyMedium,
              ),
              const SizedBox(height: AppSpacing.md),
              TextButton(
                onPressed: onRefresh == null ? null : () => onRefresh!(),
                child: const Text('Refresh'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _DashboardContent extends StatelessWidget {
  const _DashboardContent({
    required this.data,
    this.onViewAllMunicipalities,
    this.onOpenMunicipality,
  });

  final MinistryDashboardData data;
  final VoidCallback? onViewAllMunicipalities;
  final ValueChanged<RegionalLeaderItem>? onOpenMunicipality;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final chromeInset = MinistryScaffold.contentPadding(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide =
            constraints.maxWidth - AppSpacing.md * 2 >= ministryHomeSplitWidth;
        final overview = <Widget>[
          _ReportStatisticsCard(reportStatistics: data.reportStatistics),
          const SizedBox(height: AppSpacing.xl),
          Text('Quick Insights', style: textTheme.titleMedium),
          const SizedBox(height: AppSpacing.sm),
          _QuickInsightsGrid(insights: data.insights),
        ];
        final municipalities = <Widget>[
          Row(
            children: [
              Expanded(
                child: Text(
                  'Municipality Performance',
                  style: textTheme.titleMedium,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              TextButton(
                onPressed: onViewAllMunicipalities,
                child: const Text('View All'),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          for (final item in data.topMunicipalities)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: _MunicipalityRow(
                item: item,
                onTap: onOpenMunicipality == null
                    ? null
                    : () => onOpenMunicipality!(item),
              ),
            ),
        ];
        return ListView(
          // Stays draggable even when the content fits the viewport —
          // otherwise pull-to-refresh silently wouldn't trigger.
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.fromLTRB(
            AppSpacing.md,
            chromeInset.top + AppSpacing.md,
            AppSpacing.md,
            chromeInset.bottom + AppSpacing.xl,
          ),
          children: [
            Text('Ministry Supervisor', style: textTheme.bodySmall),
            Text('National Dashboard', style: textTheme.headlineSmall),
            const SizedBox(height: AppSpacing.xl),
            _StatsGrid(stats: data.stats, oneRow: wide),
            const SizedBox(height: AppSpacing.xl),
            if (wide)
              Row(
                key: const ValueKey('ministry-home-split'),
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 3,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: overview,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xl),
                  Expanded(
                    flex: 2,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: municipalities,
                    ),
                  ),
                ],
              )
            else ...[
              ...overview,
              const SizedBox(height: AppSpacing.xl),
              ...municipalities,
            ],
          ],
        );
      },
    );
  }
}

/// Content width at which Ministry Home puts the four stats in one row and
/// municipality performance beside the chart and insights, matching web #49.
const double ministryHomeSplitWidth = 880;

class _StatsGrid extends StatelessWidget {
  const _StatsGrid({required this.stats, this.oneRow = false});

  final MinistryDashboardStats stats;
  final bool oneRow;

  @override
  Widget build(BuildContext context) {
    // Row/Expanded rather than GridView.count(childAspectRatio: ...): an
    // aspect ratio scales cell *height* down together with width on
    // narrower phones, and this card's content needs a roughly fixed
    // absolute height regardless of width — an aspect ratio tuned to fit
    // at 428px overflowed by a few pixels at 375px. Letting each card size
    // to its own natural content height sidesteps that entirely.
    // Grounded in one light card — four differently-colored stat icons
    // floating loose on the canvas read as scattered, not clean.
    final tiles = [
      StatTile(
        icon: AppIcons.report,
        iconColor: AppSemanticColors.of(context).actionText,
        label: 'Total Reports',
        value: _formatCount(stats.totalReports),
      ),
      StatTile(
        icon: AppIcons.warning,
        iconColor: AppColors.statusUnderReview,
        label: 'Open Work',
        value: _formatCount(stats.openWork),
      ),
      StatTile(
        icon: AppIcons.statusResolved,
        iconColor: AppColors.statusResolved,
        label: 'Resolved',
        value: _formatCount(stats.resolved),
      ),
      StatTile(
        icon: AppIcons.municipality,
        iconColor: AppColors.statusAssigned,
        label: 'Municipalities',
        value: '${stats.activeMunicipalities}',
      ),
    ];
    Widget row(List<Widget> items) => IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) const StatTileDivider(),
            Expanded(child: items[i]),
          ],
        ],
      ),
    );
    return GlassCard(
      child: oneRow
          ? row(tiles)
          : Column(
              children: [
                row(tiles.sublist(0, 2)),
                const SizedBox(height: AppSpacing.sm),
                row(tiles.sublist(2)),
              ],
            ),
    );
  }

  static String _formatCount(int value) {
    if (value < 1000) return '$value';
    final thousands = value / 1000;
    final rounded = (thousands * 10).round() / 10;
    return '${rounded % 1 == 0 ? rounded.toInt() : rounded}K';
  }
}

class _ReportStatisticsCard extends StatelessWidget {
  const _ReportStatisticsCard({required this.reportStatistics});

  final ReportStatistics reportStatistics;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;
    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Report Statistics',
                  style: textTheme.titleMedium,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Icon(
                AppIcons.chartBreakdown,
                size: AppIconSize.md,
                color: colorScheme.onSurfaceVariant,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          _MonthlyReportChart(statistics: reportStatistics),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              Expanded(
                child: Text('Last 6 months', style: textTheme.bodySmall),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  '${MaterialLocalizations.of(context).formatDecimal(reportStatistics.total)} total',
                  style: textTheme.bodySmall,
                  textAlign: TextAlign.end,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MonthlyReportChart extends StatelessWidget {
  const _MonthlyReportChart({required this.statistics});

  final ReportStatistics statistics;

  @override
  Widget build(BuildContext context) {
    final months = statistics.months;
    final peak = months.fold(
      1,
      (peak, month) => month.count > peak ? month.count : peak,
    );
    final labelStyle = Theme.of(context).textTheme.labelSmall;
    final barColor = AppSemanticColors.of(context).actionFill;
    return LayoutBuilder(
      builder: (context, constraints) {
        final painter = TextPainter(
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
          maxLines: 1,
        );
        var widestLabel = 0.0;
        for (final month in months) {
          painter.text = TextSpan(text: month.label, style: labelStyle);
          painter.layout();
          if (painter.width > widestLabel) widestLabel = painter.width;
        }
        painter.dispose();
        final minimumWidth =
            widestLabel.ceil() * months.length +
            AppSpacing.xs * (months.length - 1);
        final chart = Row(
          spacing: AppSpacing.xs,
          children: [
            for (final month in months)
              Expanded(
                child: Semantics(
                  label:
                      '${month.label} ${month.year}: ${month.count} ${month.count == 1 ? 'report' : 'reports'}',
                  excludeSemantics: true,
                  child: Column(
                    children: [
                      SizedBox(
                        height: 120,
                        width: double.infinity,
                        child: FractionallySizedBox(
                          alignment: Alignment.bottomCenter,
                          heightFactor: month.count / peak,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: barColor,
                              borderRadius: const BorderRadius.vertical(
                                top: Radius.circular(AppRadius.xs / 2),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(month.label, style: labelStyle, maxLines: 1),
                    ],
                  ),
                ),
              ),
          ],
        );
        if (minimumWidth <= constraints.maxWidth) return chart;
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SizedBox(width: minimumWidth, child: chart),
        );
      },
    );
  }
}

class _QuickInsightsGrid extends StatelessWidget {
  const _QuickInsightsGrid({required this.insights});

  final QuickInsights insights;

  @override
  Widget build(BuildContext context) {
    const pairs = [
      (ReportStatus.submitted, ReportStatus.underReview),
      (ReportStatus.assigned, ReportStatus.inProgress),
    ];
    Widget tile(ReportStatus status) => _QuickInsightCard(
      dotColor: status.color,
      label: status.label,
      sublabel: '${insights.percent(status)}% of national reports',
    );
    return GlassCard(
      child: LayoutBuilder(
        builder: (context, constraints) {
          const normalWidth = AppBreakpoints.smallMobile - AppSpacing.md * 4;
          final scale =
              MediaQuery.textScalerOf(context).scale(AppFontSize.bodySmall) /
              AppFontSize.bodySmall;
          final singleColumn = constraints.maxWidth < normalWidth * scale;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.sm,
            children: [
              for (final (leading, trailing) in pairs)
                if (singleColumn) ...[
                  tile(leading),
                  tile(trailing),
                ] else
                  IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(child: tile(leading)),
                        const StatTileDivider(),
                        Expanded(child: tile(trailing)),
                      ],
                    ),
                  ),
              tile(ReportStatus.pendingApproval),
            ],
          );
        },
      ),
    );
  }
}

class _QuickInsightCard extends StatelessWidget {
  const _QuickInsightCard({
    required this.dotColor,
    required this.label,
    required this.sublabel,
  });

  final Color dotColor;
  final String label;
  final String sublabel;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    // Borderless, matching StatTile's spirit — a colored dot carries the
    // same "which status is this" signal a full card border used to,
    // without needing its own bordered box.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: AppSpacing.sm,
          height: AppSpacing.sm,
          decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(label, style: textTheme.titleSmall),
        Text(sublabel, style: textTheme.bodySmall),
      ],
    );
  }
}

class _MunicipalityRow extends StatelessWidget {
  const _MunicipalityRow({required this.item, this.onTap});

  final RegionalLeaderItem item;

  /// Opens the Municipal Officer contact detail screen for this specific
  /// municipality — each row is its own destination, distinct from the
  /// section's "View All" (the full Municipal Performance screen).
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;
    final semantic = Theme.of(context).extension<AppSemanticColors>()!;
    return GlassCard(
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: AppDimensions.controlHeightStandard,
            height: AppDimensions.controlHeightStandard,
            decoration: BoxDecoration(
              color: semantic.iconBadgeSurface,
              shape: BoxShape.circle,
            ),
            child: Icon(
              AppIcons.analytics,
              size: AppIconSize.md,
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.name,
                  style: textTheme.titleSmall,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  '${item.resolvedPercent}% resolved · '
                  '${item.responseTimeLabel} response',
                  style: textTheme.bodySmall,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          Icon(
            AppIcons.chevronRight,
            size: AppIconSize.md,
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
        block(width: 140, height: 14),
        const SizedBox(height: AppSpacing.sm),
        block(width: 220, height: 22),
        const SizedBox(height: AppSpacing.lg),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: AppSpacing.sm,
          crossAxisSpacing: AppSpacing.sm,
          childAspectRatio: 165 / 112,
          children: List.generate(4, (_) => block(radius: 12, height: 112)),
        ),
        const SizedBox(height: AppSpacing.xl),
        block(height: 260, radius: 12),
        const SizedBox(height: AppSpacing.xl),
        block(height: 260, radius: 12),
      ],
    );
  }
}
