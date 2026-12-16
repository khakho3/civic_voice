import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../widgets/ranked_bar.dart';
import '../../../widgets/civic_filter_chip.dart';
import '../../../core/theme/app_theme.dart';
import '../../../widgets/app_dropdown_field.dart';
import '../../../widgets/app_state_message.dart';
import '../../../widgets/collapsible_list_header.dart';
import '../../../widgets/glass_card.dart';
import '../../../widgets/simple_bar_chart.dart';
import '../models/ministry_analytics_data.dart';
import '../widgets/ministry_scaffold.dart';

/// MIN-002 — Analytics Dashboard.
///
/// Approved states (Figma "02/analytics" export): Default, Loading, Empty
/// ("No Analytics Available" — no data exists yet), "No Results" (data
/// exists but the current filter/date-range combination excludes all of
/// it), Offline, Error ("Unable to Load Analytics"), Unauthorized.
///
/// Unlike MIN-001 Dashboard (where every non-Default/Loading state fully
/// replaces the page), the date-range selector and dimension chips stay
/// visible and interactive across Default/Empty/No Results — confirmed
/// against the actual exported frames, all of which show that chrome above
/// the state card. They're disabled (not removed) for Offline/Error/
/// Unauthorized, where changing a filter can't do anything useful anyway.
enum MinistryAnalyticsViewState {
  loading,
  loaded,
  empty,
  noResults,
  offline,
  error,
  unauthorized,
}

class MinistryAnalyticsScreen extends StatefulWidget {
  const MinistryAnalyticsScreen({
    super.key,
    this.initialState = MinistryAnalyticsViewState.loaded,
    this.onNavigateToDashboard,
    this.onNavigateToMunicipalities,
    this.onNavigateToReports,
    this.onProfileTap,
    this.onNotificationsTap,
    this.onViewReportInsights,
    this.data,
    this.dataForRange,
    this.onRefresh,
  });

  final MinistryAnalyticsViewState initialState;

  /// Wired by the app shell so the bottom nav can switch tabs.
  final VoidCallback? onNavigateToDashboard;
  final VoidCallback? onNavigateToMunicipalities;
  final VoidCallback? onNavigateToReports;

  /// Opens MIN-006 Ministry Profile — wired to the header's profile avatar.
  final VoidCallback? onProfileTap;

  /// Opens Ministry Notifications — wired to the header's bell icon.
  final VoidCallback? onNotificationsTap;

  /// Opens MIN-005 Report Insights — wired to the "Trend Insights" callout,
  /// one of that screen's two spec'd entry points (the other is MIN-004
  /// Reports Overview's own "Report Insights" card).
  final VoidCallback? onViewReportInsights;
  final MinistryAnalyticsData? data;
  final MinistryAnalyticsData Function(AnalyticsDateRange range)? dataForRange;
  final Future<void> Function()? onRefresh;

  @override
  State<MinistryAnalyticsScreen> createState() =>
      _MinistryAnalyticsScreenState();
}

class _MinistryAnalyticsScreenState extends State<MinistryAnalyticsScreen> {
  late MinistryAnalyticsViewState _state = widget.initialState;
  MinistryAnalyticsData? get _data =>
      widget.dataForRange?.call(_dateRange) ?? widget.data;
  AnalyticsDimension _dimension = AnalyticsDimension.category;
  AnalyticsDateRange _dateRange = AnalyticsDateRange.allTime;

  @override
  void didUpdateWidget(covariant MinistryAnalyticsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialState != widget.initialState) {
      _state = widget.initialState;
    }
  }

  Future<void> _requestRefresh() async {
    // The data directory owns success/failure state. Do not turn a retry into
    // a local success merely because a timer elapsed.
    try {
      await widget.onRefresh?.call();
    } catch (_) {
      if (mounted) setState(() => _state = MinistryAnalyticsViewState.error);
    }
  }

  void _clearFilters() {
    setState(() {
      _dimension = AnalyticsDimension.category;
      _dateRange = AnalyticsDateRange.allTime;
      _state = MinistryAnalyticsViewState.loaded;
    });
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    final displayState = _state == MinistryAnalyticsViewState.loaded
        ? data == null
              ? MinistryAnalyticsViewState.empty
              : data.totalReports == 0
              ? MinistryAnalyticsViewState.noResults
              : MinistryAnalyticsViewState.loaded
        : _state;
    // Empty/No Results keep the chrome fixed (not collapsible) rather than
    // wrapping it in CollapsibleListHeader like Loaded does: their content
    // is a short, centered state card with nothing to scroll, so there's no
    // scroll gesture to drive a collapse in the first place. Offline/Error/
    // Unauthorized go a step further and disable the chrome entirely, same
    // as before.
    final chromeEnabled =
        displayState == MinistryAnalyticsViewState.empty ||
        displayState == MinistryAnalyticsViewState.noResults;

    return MinistryScaffold(
      selectedTab: MinistryTab.analytics,
      onNotificationsTap: widget.onNotificationsTap,
      onProfileTap: widget.onProfileTap,
      onTabSelected: (tab) {
        if (tab == MinistryTab.dashboard) widget.onNavigateToDashboard?.call();
        if (tab == MinistryTab.municipalities) {
          widget.onNavigateToMunicipalities?.call();
        }
        if (tab == MinistryTab.reports) widget.onNavigateToReports?.call();
      },
      body: (switch (displayState) {
        MinistryAnalyticsViewState.loading => const _LoadingSkeleton(),
        MinistryAnalyticsViewState.loaded => Padding(
          padding: EdgeInsets.only(
            top: MinistryScaffold.contentPadding(context).top,
          ),
          child: Column(
            children: [
              _DimensionFilterRow(
                dimension: _dimension,
                enabled: true,
                onDimensionSelected: (d) => setState(() => _dimension = d),
              ),
              Expanded(
                child: CollapsibleListHeader(
                  header: _DateRangeFilter(
                    dateRange: _dateRange,
                    enabled: true,
                    onDateRangeChanged: (r) => setState(() => _dateRange = r),
                  ),
                  child: _AnalyticsContent(
                    data: data!,
                    dimension: _dimension,
                    onViewReportInsights: widget.onViewReportInsights,
                  ),
                ),
              ),
            ],
          ),
        ),
        _ => Column(
          children: [
            SizedBox(height: MinistryScaffold.contentPadding(context).top),
            _FilterChrome(
              dateRange: _dateRange,
              dimension: _dimension,
              enabled: chromeEnabled,
              onDateRangeChanged: chromeEnabled
                  ? (r) => setState(() => _dateRange = r)
                  : null,
              onDimensionSelected: chromeEnabled
                  ? (d) => setState(() => _dimension = d)
                  : null,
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
                      child: (switch (displayState) {
                        MinistryAnalyticsViewState.loading =>
                          const SizedBox.shrink(),
                        MinistryAnalyticsViewState.loaded =>
                          const SizedBox.shrink(),
                        MinistryAnalyticsViewState.empty => Padding(
                          padding: const EdgeInsets.all(AppSpacing.md),
                          child: AppStateMessage(
                            icon: AppIcons.noDataFile,
                            badgeColor: AppColors.primary,
                            title: 'No Analytics Available',
                            message:
                                'Aggregated analytics will appear here once '
                                'reports are available.',
                            primaryActionLabel: 'Refresh',
                            onPrimaryAction: widget.onRefresh == null
                                ? null
                                : _requestRefresh,
                          ),
                        ),
                        MinistryAnalyticsViewState.noResults => Padding(
                          padding: const EdgeInsets.all(AppSpacing.md),
                          child: AppStateMessage(
                            icon: AppIcons.noFilterMatch,
                            badgeColor: AppColors.primary,
                            title: 'No Results',
                            message:
                                'No aggregated analytics match the selected '
                                'filters.',
                            primaryActionLabel: 'Clear Filters',
                            onPrimaryAction: _clearFilters,
                          ),
                        ),
                        MinistryAnalyticsViewState.offline => Padding(
                          padding: const EdgeInsets.all(AppSpacing.md),
                          child: AppStateMessage(
                            icon: AppIcons.offline,
                            badgeColor: AppColors.error,
                            title: 'You\'re offline',
                            message:
                                'Check your connection and retry loading '
                                'analytics.',
                            primaryActionLabel: 'Retry connection',
                            onPrimaryAction: widget.onRefresh == null
                                ? null
                                : _requestRefresh,
                            primaryActionColor: AppColors.error,
                          ),
                        ),
                        MinistryAnalyticsViewState.error => Padding(
                          padding: const EdgeInsets.all(AppSpacing.md),
                          child: AppStateMessage(
                            icon: AppIcons.warning,
                            badgeColor: AppColors.error,
                            title: 'Unable to Load Analytics',
                            message:
                                'The analytics service could not return '
                                'aggregated data right now.',
                            primaryActionLabel: 'Try again',
                            onPrimaryAction: widget.onRefresh == null
                                ? null
                                : _requestRefresh,
                            primaryActionColor: AppColors.error,
                          ),
                        ),
                        MinistryAnalyticsViewState.unauthorized => Padding(
                          padding: const EdgeInsets.all(AppSpacing.md),
                          child: const AppStateMessage(
                            icon: AppIcons.permissionDenied,
                            badgeColor: AppColors.error,
                            title: 'Unauthorized Access',
                            message:
                                'This read-only ministry analytics screen '
                                'requires supervisor permissions.',
                          ),
                        ),
                      }),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      }),
    );
  }
}

// ---------------------------------------------------------------------------
// Filter chrome — date range + dimension chips
// ---------------------------------------------------------------------------

class _FilterChrome extends StatelessWidget {
  const _FilterChrome({
    required this.dateRange,
    required this.dimension,
    required this.enabled,
    this.onDateRangeChanged,
    this.onDimensionSelected,
  });

  final AnalyticsDateRange dateRange;
  final AnalyticsDimension dimension;
  final bool enabled;
  final ValueChanged<AnalyticsDateRange>? onDateRangeChanged;
  final ValueChanged<AnalyticsDimension>? onDimensionSelected;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _DateRangeFilter(
          dateRange: dateRange,
          enabled: enabled,
          onDateRangeChanged: onDateRangeChanged,
        ),
        _DimensionFilterRow(
          dimension: dimension,
          enabled: enabled,
          onDimensionSelected: onDimensionSelected,
        ),
      ],
    );
  }
}

class _DateRangeFilter extends StatelessWidget {
  const _DateRangeFilter({
    required this.dateRange,
    required this.enabled,
    this.onDateRangeChanged,
  });

  final AnalyticsDateRange dateRange;
  final bool enabled;
  final ValueChanged<AnalyticsDateRange>? onDateRangeChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.sm,
      ),
      child: AppDropdownField<AnalyticsDateRange>(
        hint: '',
        value: dateRange,
        leadingIcon: AppIcons.calendar,
        glass: true,
        items: [
          for (final range in AnalyticsDateRange.values)
            AppDropdownItem(value: range, label: range.label),
        ],
        onChanged: enabled
            ? (selected) {
                if (selected != null) onDateRangeChanged?.call(selected);
              }
            : null,
      ),
    );
  }
}

class _DimensionFilterRow extends StatelessWidget {
  const _DimensionFilterRow({
    required this.dimension,
    required this.enabled,
    this.onDimensionSelected,
  });

  final AnalyticsDimension dimension;
  final bool enabled;
  final ValueChanged<AnalyticsDimension>? onDimensionSelected;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.sm,
      ),
      child: SizedBox(
        height: 48,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: AnalyticsDimension.values.length,
          separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.xs),
          itemBuilder: (context, index) {
            final option = AnalyticsDimension.values[index];
            return CivicFilterChip(
              label: option.label,
              selected: option == dimension,
              onTap: enabled ? () => onDimensionSelected?.call(option) : null,
            );
          },
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Loaded content
// ---------------------------------------------------------------------------

class _AnalyticsContent extends StatelessWidget {
  const _AnalyticsContent({
    required this.data,
    required this.dimension,
    this.onViewReportInsights,
  });

  final MinistryAnalyticsData data;
  final AnalyticsDimension dimension;
  final VoidCallback? onViewReportInsights;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final chromeInset = MinistryScaffold.contentPadding(context);
    final breakdown = data.breakdownsByDimension[dimension]!;
    final breakdownTitle = switch (dimension) {
      AnalyticsDimension.category => 'Category Resolution Rates',
      AnalyticsDimension.status => 'Status Distribution',
      AnalyticsDimension.municipality => 'Municipality Resolution Rates',
    };
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide =
            constraints.maxWidth - AppSpacing.md * 2 >=
            ministryAnalyticsSplitWidth;
        return ListView(
          padding: EdgeInsets.fromLTRB(
            AppSpacing.md,
            0,
            AppSpacing.md,
            chromeInset.bottom + AppSpacing.xl,
          ),
          children: [
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: _StatCard(
                      label: 'Total Reports',
                      value: _formatThousands(data.totalReports),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: _StatCard(
                      label: 'Resolution Rate',
                      value: '${data.resolutionRate}%',
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            if (wide)
              IntrinsicHeight(
                key: const ValueKey('ministry-analytics-split'),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: GlassCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(
                                    'Report Trends',
                                    style: textTheme.titleMedium,
                                  ),
                                ),
                                Icon(
                                  AppIcons.trendUp,
                                  size: AppIconSize.md,
                                  color: Theme.of(
                                    context,
                                  ).colorScheme.onSurfaceVariant,
                                ),
                              ],
                            ),
                            const SizedBox(height: AppSpacing.md),
                            SimpleBarChart(
                              values: data.trendValues,
                              labels: data.trendBucketLabels.isEmpty
                                  ? null
                                  : data.trendBucketLabels,
                            ),
                            if (data.trendBucketLabels.isEmpty) ...[
                              const SizedBox(height: AppSpacing.sm),
                              Wrap(
                                alignment: WrapAlignment.spaceBetween,
                                runSpacing: AppSpacing.xs,
                                children: [
                                  Text(
                                    data.trendStartLabel,
                                    style: textTheme.bodySmall,
                                  ),
                                  Text(
                                    data.trendMidLabel,
                                    style: textTheme.bodySmall,
                                  ),
                                  Text(
                                    data.trendEndLabel,
                                    style: textTheme.bodySmall,
                                  ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: GlassCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(breakdownTitle, style: textTheme.titleMedium),
                            const SizedBox(height: AppSpacing.md),
                            for (final item in breakdown) ...[
                              RankedBar(
                                label: item.label,
                                value: item.percent,
                                color: item.color,
                              ),
                              if (item != breakdown.last)
                                const SizedBox(height: AppSpacing.sm),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              )
            else ...[
              GlassCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            'Report Trends',
                            style: textTheme.titleMedium,
                          ),
                        ),
                        Icon(
                          AppIcons.trendUp,
                          size: AppIconSize.md,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),
                    SimpleBarChart(
                      values: data.trendValues,
                      labels: data.trendBucketLabels.isEmpty
                          ? null
                          : data.trendBucketLabels,
                    ),
                    if (data.trendBucketLabels.isEmpty) ...[
                      const SizedBox(height: AppSpacing.sm),
                      Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        runSpacing: AppSpacing.xs,
                        children: [
                          Text(
                            data.trendStartLabel,
                            style: textTheme.bodySmall,
                          ),
                          Text(data.trendMidLabel, style: textTheme.bodySmall),
                          Text(data.trendEndLabel, style: textTheme.bodySmall),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              GlassCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(breakdownTitle, style: textTheme.titleMedium),
                    const SizedBox(height: AppSpacing.md),
                    for (final item in breakdown) ...[
                      RankedBar(
                        label: item.label,
                        value: item.percent,
                        color: item.color,
                      ),
                      if (item != breakdown.last)
                        const SizedBox(height: AppSpacing.sm),
                    ],
                  ],
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.md),
            GlassCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          'Report Status',
                          style: textTheme.titleMedium,
                        ),
                      ),
                      Icon(
                        AppIcons.chartBreakdown,
                        size: AppIconSize.md,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Row(
                    children: [
                      SizedBox(
                        width: 96,
                        height: 96,
                        child: CustomPaint(
                          painter: _StatusDonutPainter(data.statusDistribution),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.lg),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            for (final slice in data.statusDistribution)
                              Padding(
                                padding: const EdgeInsets.only(
                                  bottom: AppSpacing.xs,
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 8,
                                      height: 8,
                                      decoration: BoxDecoration(
                                        color: slice.color,
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                    const SizedBox(width: AppSpacing.xs),
                                    Expanded(
                                      child: Text(
                                        slice.label,
                                        style: textTheme.bodyMedium,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            _TrendInsightsCallout(
              text: data.trendInsight,
              onViewReportInsights: onViewReportInsights,
            ),
          ],
        );
      },
    );
  }

  /// Comma thousands-separator (e.g. "12,482") — unlike MIN-001 Dashboard's
  /// stat cards, the approved MIN-002 frame shows the exact figure here
  /// rather than an abbreviated "12.5K", so this doesn't reuse Dashboard's
  /// abbreviating formatter.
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
  const _StatCard({required this.label, required this.value});

  final String label;
  final String value;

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
          Text(value, style: textTheme.headlineSmall),
        ],
      ),
    );
  }
}

/// Doubles as the entry point into MIN-005 Report Insights when
/// [onViewReportInsights] is set — one of that screen's two spec'd entry
/// points, alongside MIN-004 Reports Overview's own "Report Insights" card.
class _TrendInsightsCallout extends StatelessWidget {
  const _TrendInsightsCallout({required this.text, this.onViewReportInsights});

  final String text;
  final VoidCallback? onViewReportInsights;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Material(
      color: AppColors.primary.withValues(alpha: 0.08),
      borderRadius: AppComponentRadius.card,
      child: InkWell(
        borderRadius: AppComponentRadius.card,
        onTap: onViewReportInsights,
        child: Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            borderRadius: AppComponentRadius.card,
            border: Border.all(
              color: AppColors.primary.withValues(alpha: 0.16),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    AppIcons.trendUp,
                    size: AppIconSize.md,
                    color: AppSemanticColors.of(context).actionText,
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: Text(
                      'Trend Insights',
                      style: textTheme.titleSmall?.copyWith(
                        color: AppSemanticColors.of(context).actionText,
                      ),
                    ),
                  ),
                  if (onViewReportInsights != null)
                    Icon(
                      AppIcons.chevronRight,
                      size: AppIconSize.sm,
                      color: AppSemanticColors.of(context).actionText,
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(text, style: textTheme.bodyMedium),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Charts
// ---------------------------------------------------------------------------

/// A ring chart with one arc segment per slice — the fixed "Report Status"
/// breakdown derived from the selected reporting interval.
class _StatusDonutPainter extends CustomPainter {
  const _StatusDonutPainter(this.slices);

  final List<StatusSlice> slices;

  @override
  void paint(Canvas canvas, Size size) {
    final strokeWidth = size.shortestSide * 0.22;
    final radius = (size.shortestSide - strokeWidth) / 2;
    final center = Offset(size.width / 2, size.height / 2);
    final total = slices.fold<int>(0, (sum, slice) => sum + slice.percent);
    if (total <= 0) return;

    var startAngle = -math.pi / 2;
    for (final slice in slices) {
      final sweepAngle = (slice.percent / total) * 2 * math.pi;
      final paint = Paint()
        ..color = slice.color
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        startAngle,
        sweepAngle,
        false,
        paint,
      );
      startAngle += sweepAngle;
    }
  }

  @override
  bool shouldRepaint(covariant _StatusDonutPainter oldDelegate) =>
      oldDelegate.slices != slices;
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
        Row(
          children: [
            block(width: 72, height: 32, radius: 20),
            const SizedBox(width: AppSpacing.xs),
            block(width: 72, height: 32, radius: 20),
            const SizedBox(width: AppSpacing.xs),
            block(width: 88, height: 32, radius: 20),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: block(height: 88, radius: 12)),
              const SizedBox(width: AppSpacing.sm),
              Expanded(child: block(height: 88, radius: 12)),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        block(height: 200, radius: 12),
        const SizedBox(height: AppSpacing.md),
        block(height: 160, radius: 12),
        const SizedBox(height: AppSpacing.md),
        block(height: 160, radius: 12),
      ],
    );
  }
}

/// Content width at which Analytics puts Report Trends beside the
/// distribution card, matching web #50.
const double ministryAnalyticsSplitWidth = 880;
