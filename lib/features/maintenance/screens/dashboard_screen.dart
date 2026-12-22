import 'package:flutter/material.dart';
import '../widgets/team_status_card.dart';
import 'package:civic_voice/core/theme/app_theme.dart';

import '../../../core/widgets/ghana_refresh_indicator.dart';
import '../../../utils/time_greeting.dart';
import '../../../widgets/glass_card.dart';
import '../../../widgets/dashboard_stat_card.dart';
import '../../../widgets/async_action_button.dart';
import '../../../widgets/status_badge.dart';
import '../models/maintenance_task.dart';
import '../services/maintenance_task_directory.dart';
import '../services/maintenance_session.dart';
import '../widgets/maintenance_scaffold.dart';
import '../widgets/maintenance_assignment_notice.dart';

/// MNT-001 — Maintenance Team Dashboard.
class DashboardScreen extends StatefulWidget {
  const DashboardScreen({
    super.key,
    this.refreshTasks,
    this.onNavigateToTasks,
    this.onNavigateToProfile,
    this.onNavigateToTeam,
    this.onNotificationsTap,
    this.onOpenTaskDetails,
  });

  final VoidCallback? onNavigateToTasks;
  final VoidCallback? onNavigateToProfile;
  final VoidCallback? onNavigateToTeam;

  /// Opens Maintenance Notifications — wired to the header's bell icon.
  final VoidCallback? onNotificationsTap;

  /// Opens Task Details for the tapped task, by [MaintenanceTask.id] — each
  /// row now opens the specific task it represents, rather than every row
  /// (and "View All") landing on the same static Task Details content
  /// regardless of which task was tapped.
  final ValueChanged<String>? onOpenTaskDetails;

  /// Optional data source override for hosted previews and deterministic checks.
  final Future<void> Function()? refreshTasks;

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  AppScreenState _state = AppScreenState.success;
  bool _manualRefresh = false;

  @override
  Widget build(BuildContext context) {
    return MaintenanceScaffold(
      selectedTab: MaintenanceTab.dashboard,
      onNotificationsTap: widget.onNotificationsTap,
      onTabSelected: (tab) {
        if (tab == MaintenanceTab.tasks) widget.onNavigateToTasks?.call();
        if (tab == MaintenanceTab.profile) widget.onNavigateToProfile?.call();
        if (tab == MaintenanceTab.team) widget.onNavigateToTeam?.call();
      },
      body: GhanaRefreshIndicator(
        onRefresh: _reload,
        // The header paints on top of this body (a later sibling in
        // MaintenanceScaffold's own Stack), so without this the pull
        // indicator would grow in from behind it.
        topOffset: MaintenanceScaffold.contentPadding(context).top,
        child: ListenableBuilder(
          listenable: Listenable.merge([
            MaintenanceTaskDirectory.instance.tasks,
            MaintenanceTaskDirectory.instance.loading,
            MaintenanceTaskDirectory.instance.error,
            MaintenanceTaskDirectory.instance.profile,
          ]),
          builder: (context, _) => _buildBody(
            context,
            MaintenanceTaskDirectory.instance.tasks.value,
          ),
        ),
      ),
    );
  }

  Future<void> _reload() async {
    if (_manualRefresh) return;
    setState(() {
      _manualRefresh = true;
      if (MaintenanceTaskDirectory.instance.error.value != null) {
        _state = AppScreenState.error;
      }
    });
    try {
      await (widget.refreshTasks ??
          MaintenanceTaskDirectory.instance.refresh)();
      if (mounted) setState(() => _state = AppScreenState.success);
    } catch (_) {
      if (mounted) setState(() => _state = AppScreenState.error);
    } finally {
      if (mounted) setState(() => _manualRefresh = false);
    }
  }

  Widget _buildBody(BuildContext context, List<MaintenanceTask> tasks) {
    final loading = Padding(
      padding: MaintenanceScaffold.contentPadding(context),
      child: const GhanaLoadingIndicator(label: 'Loading dashboard…'),
    );
    if (MaintenanceTaskDirectory.instance.loading.value && !_manualRefresh) {
      return loading;
    }
    if (MaintenanceTaskDirectory.instance.error.value != null) {
      return _ErrorView(onRetry: _reload);
    }
    switch (MaintenanceTaskDirectory.instance.unassigned
        ? AppScreenState.success
        : _state) {
      case AppScreenState.loading:
        return loading;
      case AppScreenState.empty:
        return _EmptyView(onRefresh: _reload);
      case AppScreenState.error:
        return _ErrorView(onRetry: _reload);
      case AppScreenState.offline:
        return _OfflineView(onRetry: _reload);
      case AppScreenState.permission:
        return const _PermissionView();
      case AppScreenState.disabled:
      case AppScreenState.success:
        final unassigned = MaintenanceTaskDirectory.instance.unassigned;
        final dashboardData = _MaintenanceDashboardData.fromTasks(
          unassigned ? [] : tasks,
        );
        return _DashboardContent(
          data: dashboardData,
          disabled: _state == AppScreenState.disabled,
          onViewAllTasks: widget.onNavigateToTasks,
          onOpenTaskDetails: widget.onOpenTaskDetails,
          unassigned: unassigned,
          onRetry: _reload,
        );
    }
  }
}

class _DashboardContent extends StatelessWidget {
  const _DashboardContent({
    required this.data,
    required this.disabled,
    required this.onViewAllTasks,
    required this.onOpenTaskDetails,
    required this.unassigned,
    required this.onRetry,
  });

  final _MaintenanceDashboardData data;
  final bool disabled;
  final VoidCallback? onViewAllTasks;
  final ValueChanged<String>? onOpenTaskDetails;
  final bool unassigned;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;
    final semantic = Theme.of(context).extension<AppSemanticColors>()!;
    final chromeInset = MaintenanceScaffold.contentPadding(context);

    return SingleChildScrollView(
      // Stays draggable even when the content fits the viewport — otherwise
      // pull-to-refresh silently wouldn't trigger on a short task list.
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.fromLTRB(
        AppSpacing.md,
        chromeInset.top + AppSpacing.md,
        AppSpacing.md,
        chromeInset.bottom + AppSpacing.xl,
      ),
      child: Opacity(
        opacity: disabled ? 0.5 : 1.0,
        child: IgnorePointer(
          ignoring: disabled,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final wide = constraints.maxWidth >= maintenanceHomeSplitWidth;
              final statCards = <Widget>[
                DashboardStatCard(
                  icon: AppIcons.task,
                  label: 'Assigned Tasks',
                  value: '${data.assignedCount}',
                  accentColor: colorScheme.primary,
                ),
                DashboardStatCard(
                  icon: AppIcons.statusInProgress,
                  label: 'Active Work',
                  value: '${data.activeCount}',
                  accentColor: semantic.statusInProgress,
                ),
                DashboardStatCard(
                  icon: AppIcons.statusResolved,
                  label: 'Completed',
                  value: '${data.completedCount}',
                  accentColor: semantic.success,
                ),
                DashboardStatCard(
                  icon: AppIcons.statusRejected,
                  label: 'Needs Rework',
                  value: '${data.failedCount}',
                  accentColor: semantic.error,
                ),
              ];
              final scheduled = Column(
                key: const ValueKey('maintenance-home-scheduled'),
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          'Scheduled Work',
                          style: textTheme.titleMedium,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      TextButton(
                        onPressed: onViewAllTasks,
                        child: const Text('View All'),
                      ),
                    ],
                  ),
                  if (unassigned)
                    Text(
                      'Assigned work will appear after you join a team.',
                      style: textTheme.bodyMedium,
                    ),
                  ...data.scheduledTasks.map(
                    (task) => Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                      child: _TaskListTile(
                        task: task,
                        onTap: onOpenTaskDetails == null
                            ? null
                            : () => onOpenTaskDetails!(task.id),
                      ),
                    ),
                  ),
                ],
              );
              final chart = _WeeklyCompletionCard(data: data);
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${timeBasedGreeting()}, '
                          '${MaintenanceSession.instance.profile.value.firstName}',
                          style: textTheme.headlineSmall,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      IconButton.filledTonal(
                        onPressed: onViewAllTasks,
                        icon: const Icon(AppIcons.calendar),
                        tooltip: 'Open task schedule',
                      ),
                    ],
                  ),
                  Text(
                    'Today\'s maintenance pulse is ready.',
                    style: textTheme.bodyMedium?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  if (unassigned) ...[
                    MaintenanceAssignmentNotice(onRetry: onRetry),
                    const SizedBox(height: AppSpacing.md),
                  ],
                  GridView(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: wide ? 4 : 2,
                      crossAxisSpacing: AppSpacing.sm,
                      mainAxisSpacing: AppSpacing.sm,
                      mainAxisExtent:
                          132 *
                          (MediaQuery.textScalerOf(
                                    context,
                                  ).scale(AppFontSize.bodySmall) /
                                  AppFontSize.bodySmall)
                              .clamp(1.0, double.infinity),
                    ),
                    children: statCards,
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  const MaintenanceTeamStatusCard(),
                  if (wide)
                    Row(
                      key: const ValueKey('maintenance-home-split'),
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(flex: 2, child: scheduled),
                        const SizedBox(width: AppSpacing.lg),
                        Expanded(child: chart),
                      ],
                    )
                  else ...[
                    chart,
                    const SizedBox(height: AppSpacing.xl),
                    scheduled,
                  ],
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Content width at which Home puts the four stats in one row and Scheduled
/// Work beside the weekly chart, matching the web desktop layout.
const double maintenanceHomeSplitWidth = 880;

class _WeeklyCompletionCard extends StatelessWidget {
  const _WeeklyCompletionCard({required this.data});

  final _MaintenanceDashboardData data;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final onPrimary = colorScheme.onPrimary;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        // Same-hue depth, not two clashing colors — AppColors.primary
        // fading to its own darker shade (primaryPressed), so this stays
        // in the design system's existing brand palette rather than
        // pulling in an unrelated accent.
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.primary, AppColors.primaryPressed],
        ),
        borderRadius: AppComponentRadius.card,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Weekly Completion',
                  style: textTheme.titleMedium?.copyWith(color: onPrimary),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Container(
                padding: const EdgeInsets.all(AppSpacing.xs),
                decoration: BoxDecoration(
                  color: onPrimary.withValues(alpha: 0.16),
                  borderRadius: AppRadius.allXs,
                ),
                child: Icon(
                  AppIcons.analytics,
                  size: AppIconSize.sm,
                  color: onPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            '${data.weeklyCompletedTotal} tasks completed this week',
            style: textTheme.bodySmall?.copyWith(
              color: onPrimary.withValues(alpha: 0.78),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          _DiscoveryBars(
            counts: data.weeklyCompletionCounts,
            height: MediaQuery.sizeOf(context).width < 360
                ? AppSpacing.xxxxl + AppSpacing.lg
                : AppSpacing.xxxxl + AppSpacing.xxl,
          ),
        ],
      ),
    );
  }
}

class _DiscoveryBars extends StatelessWidget {
  const _DiscoveryBars({required this.counts, required this.height});

  final List<int> counts;
  final double height;

  static const List<String> _labels = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    final maxBarHeight = height - AppSpacing.xxl;
    final maxCount = counts.fold<int>(
      1,
      (largest, count) => count > largest ? count : largest,
    );

    return SizedBox(
      height:
          height +
          (MediaQuery.textScalerOf(context).scale(AppFontSize.bodySmall) -
                      AppFontSize.bodySmall)
                  .clamp(0.0, double.infinity) *
              2,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: List.generate(_labels.length, (index) {
          final count = index < counts.length ? counts[index] : 0;
          final normalized = count / maxCount;
          // Single hue (onPrimary, readable against the card's own
          // gradient) — full strength on the peak day(s), muted
          // elsewhere, rather than a different color per bar.
          final isPeak = count == maxCount && maxCount > 0;
          return Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Container(
                  width: AppSpacing.sm,
                  height: AppSpacing.xs + (normalized * maxBarHeight),
                  decoration: BoxDecoration(
                    color: colorScheme.onPrimary.withValues(
                      alpha: isPeak ? 1 : 0.45,
                    ),
                    borderRadius: AppRadius.allXs,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  _labels[index],
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: colorScheme.onPrimary.withValues(alpha: 0.78),
                  ),
                ),
              ],
            ),
          );
        }),
      ),
    );
  }
}

class _TaskListTile extends StatelessWidget {
  const _TaskListTile({required this.task, required this.onTap});

  final MaintenanceTask task;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;
    final brightness = Theme.of(context).brightness;

    final badge = TintedBadge(
      label: task.status.label,
      color: task.status.color,
      textColor: task.status.badgeTextColor(brightness),
      maxLines: 2,
    );
    final taskInfo = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CircleAvatar(
          backgroundColor: colorScheme.primaryContainer,
          child: Icon(
            AppIcons.location,
            color: AppSemanticColors.of(context).actionText,
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                task.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textTheme.titleSmall,
              ),
              Text(
                task.locationLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ],
    );

    return GlassCard(
      onTap: onTap,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final bodySize = MediaQuery.textScalerOf(
            context,
          ).scale(AppFontSize.body);
          if (constraints.maxWidth < 20 * bodySize) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Align(alignment: AlignmentDirectional.topEnd, child: badge),
                const SizedBox(height: AppSpacing.xs),
                taskInfo,
              ],
            );
          }
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: taskInfo),
              const SizedBox(width: AppSpacing.sm),
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: constraints.maxWidth / 2),
                child: badge,
              ),
            ],
          );
        },
      ),
    );
  }
}

class _EmptyView extends StatelessWidget {
  const _EmptyView({required this.onRefresh});
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              AppIcons.empty,
              size: AppIconSize.xl,
              color: colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              'No assigned work yet',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Assigned tasks will appear here after dispatch updates your queue.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            AsyncActionButton(onPressed: onRefresh, label: 'Retry'),
          ],
        ),
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.onRetry});
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    final semantic = Theme.of(context).extension<AppSemanticColors>()!;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(AppIcons.error, size: AppIconSize.xl, color: semantic.error),
            const SizedBox(height: AppSpacing.md),
            Text(
              'Unable to load dashboard',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Try again without changing your maintenance assignments.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            AsyncActionButton(
              style: FilledButton.styleFrom(
                backgroundColor: semantic.error,
                foregroundColor: semantic.onError,
              ),
              onPressed: onRetry,
              label: 'Retry',
            ),
          ],
        ),
      ),
    );
  }
}

class _OfflineView extends StatelessWidget {
  const _OfflineView({required this.onRetry});
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              AppIcons.offline,
              size: AppIconSize.xl,
              color: colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: AppSpacing.md),
            Text('Offline', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Assigned tasks will sync once you reconnect.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            AsyncActionButton(onPressed: onRetry, label: 'Retry'),
          ],
        ),
      ),
    );
  }
}

class _PermissionView extends StatelessWidget {
  const _PermissionView();

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              AppIcons.permissionDenied,
              size: AppIconSize.xl,
              color: colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              'Permission required',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Sign in with your maintenance credentials to view assigned work.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MaintenanceDashboardData {
  const _MaintenanceDashboardData({
    required this.assignedCount,
    required this.activeCount,
    required this.completedCount,
    required this.failedCount,
    required this.weeklyCompletionCounts,
    required this.scheduledTasks,
  });

  final int assignedCount;
  final int activeCount;
  final int completedCount;
  final int failedCount;
  final List<int> weeklyCompletionCounts;
  final List<MaintenanceTask> scheduledTasks;

  int get weeklyCompletedTotal =>
      weeklyCompletionCounts.fold<int>(0, (total, count) => total + count);

  factory _MaintenanceDashboardData.fromTasks(List<MaintenanceTask> tasks) {
    final scheduledTasks = tasks
        .where(
          (task) =>
              task.status != MaintenanceTaskStatus.completed &&
              task.status != MaintenanceTaskStatus.failed,
        )
        .take(3)
        .toList(growable: false);

    return _MaintenanceDashboardData(
      assignedCount: tasks
          .where(
            (task) =>
                task.status != MaintenanceTaskStatus.completed &&
                task.status != MaintenanceTaskStatus.failed,
          )
          .length,
      activeCount: tasks
          .where((task) => task.status == MaintenanceTaskStatus.inProgress)
          .length,
      completedCount: tasks
          .where((task) => task.status == MaintenanceTaskStatus.completed)
          .length,
      failedCount: tasks
          .where(
            (task) =>
                task.status == MaintenanceTaskStatus.failed ||
                task.fieldIssueNotes != null,
          )
          .length,
      weeklyCompletionCounts: maintenanceWeeklyCompletionCounts(
        tasks,
        now: DateTime.now(),
      ),
      scheduledTasks: scheduledTasks,
    );
  }
}
