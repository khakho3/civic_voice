import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../utils/time_greeting.dart';
import '../models/dashboard_data.dart';
import '../models/incoming_report.dart';
import '../services/municipal_report_directory.dart';
import '../../../widgets/glass_card.dart';
import '../../../core/widgets/ghana_refresh_indicator.dart';
import '../widgets/municipal_scaffold.dart';
import '../../../widgets/app_state_message.dart';
import '../widgets/municipal_report_heading.dart';

/// MUN-001 — Municipal Dashboard.
///
/// Approved states (Figma "01 - Dashboard" section): Default, Loading,
/// Empty, Error, Offline, Permission — no Success/Disabled, since a
/// read-only overview screen has no completable action to confirm.
///
/// The module shell stays in place while the dashboard data loads.
enum MunicipalDashboardViewState {
  loading,
  loaded,
  empty,
  error,
  offline,
  permissionDenied,
}

class MunicipalDashboardScreen extends StatefulWidget {
  const MunicipalDashboardScreen({
    super.key,
    this.initialState = MunicipalDashboardViewState.loaded,
    this.data,
    this.onNavigateToInbox,
    this.onNavigateToActiveReports,
    this.onNavigateToResolvedReports,
    this.onProfileTap,
    this.onNotificationsTap,
    this.onReportTap,
  });

  /// Testing hook: defaults to the normal loaded view. Pass a different
  /// value to preview another approved state until this screen is wired to
  /// a live Cloud Firestore stream (Issue 03 dependency).
  final MunicipalDashboardViewState initialState;
  final MunicipalDashboardData? data;

  /// Wired by the app shell so the bottom nav can actually switch screens
  /// now that both MUN-001 and MUN-002 exist.
  final VoidCallback? onNavigateToInbox;

  /// Wired by the app shell so the bottom nav's "Active" tab can switch to
  /// MUN-006 Active Reports, now that it exists.
  final VoidCallback? onNavigateToActiveReports;

  /// Wired by the app shell so the bottom nav's "Resolved" tab can switch
  /// to MUN-008 Resolved Reports, now that it exists.
  final VoidCallback? onNavigateToResolvedReports;

  /// Opens MUN-009 Municipal Profile — wired to the header's profile
  /// avatar, now that it exists.
  final VoidCallback? onProfileTap;

  /// Opens Municipal Notifications — wired to the header's bell icon.
  final VoidCallback? onNotificationsTap;

  /// Opens MUN-004 Report Review for the tapped row — the same report
  /// shown here, since Recent Reports now reuses MUN-002 Incoming Reports'
  /// own [IncomingReportItem] list instead of a separate mock dataset.
  final ValueChanged<IncomingReportItem>? onReportTap;

  @override
  State<MunicipalDashboardScreen> createState() =>
      _MunicipalDashboardScreenState();
}

class _MunicipalDashboardScreenState extends State<MunicipalDashboardScreen> {
  late MunicipalDashboardViewState _state = widget.initialState;
  late MunicipalDashboardData _data =
      widget.data ?? MunicipalDashboardData.mock();

  @override
  void didUpdateWidget(covariant MunicipalDashboardScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.data != oldWidget.data ||
        widget.initialState != oldWidget.initialState) {
      _data = widget.data ?? _data;
      _state = widget.initialState;
    }
  }

  Future<void> _retry() async {
    // Keep the retry view in place; its action owns busy feedback.
    try {
      await MunicipalReportDirectory.instance.refresh();
      if (mounted) {
        setState(() {
          _data = widget.data ?? MunicipalDashboardData.current();
          _state = _data.recentReports.isEmpty
              ? MunicipalDashboardViewState.empty
              : MunicipalDashboardViewState.loaded;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _state = MunicipalDashboardViewState.error);
    }
  }

  Future<void> _pullRefresh() async {
    try {
      await MunicipalReportDirectory.instance.refresh();
      if (mounted) {
        setState(() {
          _data = MunicipalDashboardData.current();
          _state = _data.recentReports.isEmpty
              ? MunicipalDashboardViewState.empty
              : MunicipalDashboardViewState.loaded;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _state = MunicipalDashboardViewState.error);
    }
  }

  @override
  Widget build(BuildContext context) {
    return MunicipalScaffold(
      selectedTab: MunicipalTab.dashboard,
      onNotificationsTap: widget.onNotificationsTap,
      onProfileTap: widget.onProfileTap,
      onTabSelected: (tab) {
        if (tab == MunicipalTab.inbox) widget.onNavigateToInbox?.call();
        if (tab == MunicipalTab.active) {
          widget.onNavigateToActiveReports?.call();
        }
        if (tab == MunicipalTab.resolved) {
          widget.onNavigateToResolvedReports?.call();
        }
      },
      body: GhanaRefreshIndicator(
        onRefresh: _pullRefresh,
        topOffset: MunicipalScaffold.contentPadding(context).top,
        child: switch (_state) {
          MunicipalDashboardViewState.loading => Padding(
            padding: MunicipalScaffold.contentPadding(context),
            child: const GhanaLoadingIndicator(label: 'Loading dashboard…'),
          ),
          MunicipalDashboardViewState.loaded => _DashboardContent(
            data: _data,
            empty: false,
            onViewAllReports: widget.onNavigateToInbox,
            onReportTap: widget.onReportTap,
          ),
          MunicipalDashboardViewState.empty => _DashboardContent(
            data: _data,
            onViewAllReports: widget.onNavigateToInbox,
            empty: true,
            onReportTap: widget.onReportTap,
          ),
          MunicipalDashboardViewState.error => Padding(
            padding: MunicipalScaffold.contentPadding(context),
            child: AppStateMessage(
              icon: AppIcons.warning,
              badgeColor: AppColors.error,
              title: 'Unable to load dashboard',
              message: 'Refresh the dashboard or try again in a few minutes.',
              primaryActionLabel: 'Try again',
              onPrimaryAction: _retry,
              primaryActionColor: AppColors.error,
              bordered: true,
            ),
          ),
          MunicipalDashboardViewState.offline => Padding(
            padding: MunicipalScaffold.contentPadding(context),
            child: AppStateMessage(
              icon: AppIcons.offline,
              badgeColor: AppColors.error,
              title: 'You\'re offline',
              message:
                  'Showing saved dashboard content until your connection returns.',
              primaryActionLabel: 'Retry connection',
              onPrimaryAction: _retry,
              primaryActionColor: AppColors.error,
              bordered: true,
            ),
          ),
          MunicipalDashboardViewState.permissionDenied => Padding(
            padding: MunicipalScaffold.contentPadding(context),
            child: AppStateMessage(
              icon: AppIcons.permissionDenied,
              badgeColor: AppColors.primary,
              title: 'Access Restricted',
              message:
                  'You currently do not have permission to view the Municipal '
                  'Dashboard for this district. Please request access from the '
                  'regional administrator.',
              primaryActionLabel: 'Request Access',
              // No access-request workflow is specified in Issue 03 —
              // placeholder pending spec.
              onPrimaryAction: null,
              secondaryActionLabel: 'Return to Home',
              onSecondaryAction: null,
              bordered: true,
            ),
          ),
        },
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Shared content for Loaded / Empty
// ---------------------------------------------------------------------------

class _DashboardContent extends StatelessWidget {
  const _DashboardContent({
    required this.data,
    required this.empty,
    this.onViewAllReports,
    this.onReportTap,
  });

  final MunicipalDashboardData data;
  final VoidCallback? onViewAllReports;
  final ValueChanged<IncomingReportItem>? onReportTap;
  final bool empty;

  @override
  Widget build(BuildContext context) {
    final stats = empty ? MunicipalDashboardStats.zero : data.stats;
    final chromeInset = MunicipalScaffold.contentPadding(context);
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.fromLTRB(
        AppSpacing.md,
        chromeInset.top + AppSpacing.md,
        AppSpacing.md,
        chromeInset.bottom + AppSpacing.xl,
      ),
      children: [
        _DashboardGreeting(
          officerName: data.officerName,
          municipalityName: data.municipalityName,
        ),
        const SizedBox(height: AppSpacing.sm),
        _MetricsPanel(stats: stats),
        const SizedBox(height: AppSpacing.lg),
        if (MunicipalReportDirectory.instance.reports.value.any(
          (r) => r.status.name == 'pendingApproval',
        )) ...[
          GlassCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Awaiting Confirmation',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                for (final report
                    in MunicipalReportDirectory.instance.reports.value.where(
                      (r) => r.status.name == 'pendingApproval',
                    ))
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(report.title),
                    subtitle: Text(report.referenceId),
                    trailing: const Icon(AppIcons.chevronRight),
                    onTap: onReportTap == null
                        ? null
                        : () => onReportTap!(report),
                  ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
        ],
        LayoutBuilder(
          builder: (context, constraints) {
            final recent = _RecentReportsSection(
              reports: data.recentReports,
              isEmpty: empty,
              onViewAll: onViewAllReports,
              onReportTap: onReportTap,
            );
            if (empty) return recent;
            final summary = _AssignmentSummaryCard(
              items: data.assignmentSummary,
            );
            // Figma Municipal / Dashboard desktop: recent reports and the
            // team summary sit side by side (2:1) on wide screens.
            if (constraints.maxWidth >= municipalDashboardSplitWidth) {
              return Row(
                key: const ValueKey('municipal-dashboard-split'),
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 2, child: recent),
                  const SizedBox(width: AppSpacing.lg),
                  Expanded(child: summary),
                ],
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                recent,
                const SizedBox(height: AppSpacing.lg),
                summary,
              ],
            );
          },
        ),
      ],
    );
  }
}

/// Content width at which the dashboard puts recent reports and the team
/// summary side by side.
@visibleForTesting
const double municipalDashboardSplitWidth = 880;

class _DashboardGreeting extends StatelessWidget {
  const _DashboardGreeting({
    required this.officerName,
    required this.municipalityName,
  });

  final String officerName;
  final String municipalityName;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;
    final compact = MediaQuery.sizeOf(context).width < 360;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${timeBasedGreeting()}, $officerName',
          style: compact ? textTheme.headlineSmall : textTheme.headlineMedium,
        ),
        const SizedBox(height: AppSpacing.xs),
        // Plain text, no card/border: officers are scoped to a single
        // assembly by the System Administrator at account creation (Issue
        // 03 business rule) — there's no self-service switch workflow —
        // and assemblies can be District, Municipal, or Metropolitan, so a
        // fixed "MUNICIPALITY" label was often just wrong. The name alone
        // says what it needs to.
        Row(
          children: [
            Icon(
              AppIcons.municipality,
              size: AppIconSize.sm,
              color: colorScheme.onSurfaceVariant,
            ),
            const SizedBox(width: AppSpacing.xs),
            Expanded(
              child: Text(
                municipalityName,
                style: textTheme.bodyLarge?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _MetricsPanel extends StatelessWidget {
  const _MetricsPanel({required this.stats});

  final MunicipalDashboardStats stats;

  @override
  Widget build(BuildContext context) {
    final semantic = AppSemanticColors.of(context);
    final metrics = [
      _Metric(
        label: 'New Reports',
        value: stats.newReports,
        accent: Theme.of(context).colorScheme.primary,
        icon: AppIcons.report,
      ),
      _Metric(
        label: 'Under Review',
        value: stats.underReview,
        accent: semantic.statusUnderReview,
        icon: AppIcons.statusUnderReview,
      ),
      _Metric(
        label: 'Assigned',
        value: stats.assigned,
        accent: semantic.statusAssigned,
        icon: AppIcons.statusAssigned,
      ),
      _Metric(
        label: 'Resolved',
        value: stats.resolved,
        accent: semantic.success,
        icon: AppIcons.statusResolved,
      ),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final textScale =
            (MediaQuery.textScalerOf(context).scale(AppFontSize.bodySmall) /
                    AppFontSize.bodySmall)
                .clamp(1.0, double.infinity);
        final availableWidth = constraints.maxWidth / textScale;
        final columns = switch (availableWidth) {
          >= 720 => 4,
          >= 272 => 2,
          _ => 1,
        };
        final divider = BorderSide(
          color: semantic.glassBorder.withValues(
            alpha: semantic.glassBorder.a * 0.6,
          ),
          width: AppDimensions.borderWidthThin,
        );
        return GlassCard(
          padding: EdgeInsets.zero,
          child: Table(
            border: TableBorder(
              horizontalInside: divider,
              verticalInside: divider,
            ),
            children: [
              for (var index = 0; index < metrics.length; index += columns)
                TableRow(children: metrics.sublist(index, index + columns)),
            ],
          ),
        );
      },
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({
    required this.label,
    required this.value,
    required this.accent,
    required this.icon,
  });

  final String label;
  final int value;
  final Color accent;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tint = AppSemanticColors.of(context).foregroundFor(accent);
    return Semantics(
      container: true,
      excludeSemantics: true,
      label: '$label, $value',
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '$value',
                    style: theme.textTheme.headlineMedium?.copyWith(
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Container(
                  width: AppIconSize.lg,
                  height: AppIconSize.lg,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.12),
                    borderRadius: AppRadius.allSm,
                  ),
                  child: Icon(icon, size: AppIconSize.md, color: tint),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RecentReportsSection extends StatelessWidget {
  const _RecentReportsSection({
    required this.reports,
    required this.isEmpty,
    this.onViewAll,
    this.onReportTap,
  });

  final List<IncomingReportItem> reports;
  final bool isEmpty;
  final VoidCallback? onViewAll;
  final ValueChanged<IncomingReportItem>? onReportTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text('Recent Reports', style: textTheme.titleMedium),
            ),
            const SizedBox(width: AppSpacing.xs),
            TextButton(onPressed: onViewAll, child: const Text('View all')),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        GlassCard(
          padding: EdgeInsets.zero,
          child: isEmpty
              ? const _RecentReportsEmpty()
              : Column(
                  children: [
                    for (final report in reports)
                      _RecentReportRow(
                        report: report,
                        isFirst: report == reports.first,
                        onTap: onReportTap == null
                            ? null
                            : () => onReportTap!(report),
                      ),
                  ],
                ),
        ),
      ],
    );
  }
}

class _RecentReportRow extends StatelessWidget {
  const _RecentReportRow({
    required this.report,
    required this.isFirst,
    this.onTap,
  });

  final IncomingReportItem report;
  final bool isFirst;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final semantic = Theme.of(context).extension<AppSemanticColors>()!;
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.md,
        ),
        decoration: BoxDecoration(
          border: isFirst
              ? null
              : Border(top: BorderSide(color: semantic.glassBorder)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            MunicipalReportHeading(
              title: report.title,
              referenceId: report.referenceId,
              status: report.status,
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              '${report.category.label} · ${report.timeAgo}',
              style: textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}

class _RecentReportsEmpty extends StatelessWidget {
  const _RecentReportsEmpty();

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final semantic = Theme.of(context).extension<AppSemanticColors>()!;
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.xl,
      ),
      child: Column(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: semantic.iconBadgeSurface,
              shape: BoxShape.circle,
            ),
            child: Icon(
              AppIcons.empty,
              size: AppIconSize.md,
              color: AppSemanticColors.of(context).actionText,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            'No reports yet',
            style: textTheme.titleMedium,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'New municipal reports will appear here when residents submit them.',
            style: textTheme.bodySmall,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

class _AssignmentSummaryCard extends StatelessWidget {
  const _AssignmentSummaryCard({required this.items});

  final List<AssignmentProgress> items;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Assignment Summary', style: textTheme.titleMedium),
          const SizedBox(height: AppSpacing.md),
          for (final item in items) ...[
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    item.teamName,
                    style: textTheme.bodyMedium?.copyWith(
                      fontWeight: AppFontWeight.medium,
                    ),
                  ),
                ),
                Text(
                  '${(item.percent * 100).round()}%',
                  style: textTheme.bodyMedium,
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            ClipRRect(
              borderRadius: AppRadius.allXl,
              child: LinearProgressIndicator(
                value: item.percent,
                minHeight: 8,
                backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
                valueColor: const AlwaysStoppedAnimation(AppColors.primary),
              ),
            ),
            if (item != items.last) const SizedBox(height: AppSpacing.md),
          ],
        ],
      ),
    );
  }
}
