import 'package:civic_voice/core/widgets/press_scale.dart';
import 'dart:async';
import 'package:flutter/material.dart';

import '../../../widgets/quick_actions.dart';
import '../../../widgets/gideon.dart';
import '../../../widgets/recent_activity_card.dart';
import '../../../widgets/stat_cell.dart';

import '../../../core/theme/app_theme.dart';
import '../../../widgets/app_state_message.dart';
import '../services/admin_read_failure.dart';
import '../../../core/widgets/ghana_refresh_indicator.dart';
import '../models/admin_overview.dart';
import '../services/admin_overview_directory.dart';
import '../services/admin_resource.dart';
import '../services/admin_session.dart';
import '../services/admin_system_activity_directory.dart';
import '../widgets/admin_scaffold.dart';
import '../widgets/admin_api_status_badge.dart';
import '../widgets/admin_dashboard_greeting.dart';
import '../../../widgets/service_problem_view.dart';

/// Live Home uses server totals, never counts a bounded cached directory.
class AdminOverviewScreen extends StatefulWidget {
  const AdminOverviewScreen({
    super.key,
    this.directory,
    this.healthDirectory,
    this.session,
    required this.onUsers,
    required this.onTeams,
    required this.onActivity,
    required this.onAlerts,
    required this.onRoles,
    required this.onSettings,
    required this.onProfile,
    required this.onNotifications,
    this.onRouting,
    this.superAdmin,
  });
  final AdminResource<AdminOverview>? directory;
  final AdminSystemActivityDirectory? healthDirectory;
  final AdminSession? session;
  final VoidCallback onUsers,
      onTeams,
      onActivity,
      onAlerts,
      onRoles,
      onSettings,
      onProfile,
      onNotifications;

  /// Opens Report Routing, for reports without a district.
  final VoidCallback? onRouting;
  final bool? superAdmin;
  @override
  State<AdminOverviewScreen> createState() => _AdminOverviewScreenState();
}

class _AdminOverviewScreenState extends State<AdminOverviewScreen>
    with WidgetsBindingObserver {
  Timer? _healthTimer;
  bool _requested = false;
  AdminSystemActivityDirectory get _health =>
      widget.healthDirectory ?? AdminSystemActivityDirectory.instance;
  bool get _superAdmin => widget.superAdmin ?? verifiedSuperAdmin;
  bool get _canCheckHealth =>
      _superAdmin &&
      (widget.directory == null || widget.healthDirectory != null);
  AdminResource<AdminOverview> get _source =>
      widget.directory ?? AdminOverviewDirectory.instance;
  AdminSession get _session => widget.session ?? AdminSession.instance;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (_canCheckHealth) {
      unawaited(_health.refreshHealth());
      _healthTimer = Timer.periodic(const Duration(seconds: 30), (_) {
        if (_canCheckHealth) {
          unawaited(_health.refreshHealth());
        }
      });
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _requested = true;
        unawaited(_source.load());
      }
    });
  }

  @override
  void dispose() {
    _healthTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(_refresh());
  }

  Future<void> _refresh() async {
    await Future.wait([
      _source.load(),
      if (_canCheckHealth) _health.refreshHealth(),
    ]);
  }

  bool get _overviewUnreachable =>
      _source.failure == AdminReadFailure.unreachable &&
      _source.failureSequence > _health.healthReadSequence;

  Widget _heading(bool superAdmin) {
    if (!superAdmin) {
      final identity = _session.dashboardIdentity;
      return AdminDashboardGreeting(
        fullName: identity?.fullName,
        municipality: identity?.municipality,
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) => Row(
        children: [
          Expanded(
            child: Text(
              'Platform Overview',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: constraints.maxWidth / 2),
            child: AdminApiStatusBadge(
              stats: _health.hasLiveHealthSnapshot
                  ? _health.health.value
                  : null,
              offline:
                  adminServiceOffline(_health.healthFailure.value) ||
                  _overviewUnreachable,
              onTap: widget.onActivity,
            ),
          ),
        ],
      ),
    );
  }

  Widget _failureScreen(
    BuildContext context,
    bool superAdmin,
    EdgeInsets inset,
    AdminReadFailure failure,
  ) {
    return GhanaRefreshIndicator(
      topOffset: inset.top,
      onRefresh: _refresh,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverPadding(
            padding: EdgeInsets.fromLTRB(
              AppSpacing.md,
              inset.top + AppSpacing.lg,
              AppSpacing.md,
              0,
            ),
            sliver: SliverToBoxAdapter(child: _heading(superAdmin)),
          ),
          SliverFillRemaining(
            hasScrollBody: false,
            child: Padding(
              padding: EdgeInsets.only(bottom: inset.bottom),
              child: failure == AdminReadFailure.unauthorized
                  ? AppStateMessage(
                      icon: AppIcons.permissionDenied,
                      badgeColor: AppColors.error,
                      title: 'Administrative access required',
                      message:
                          'Your account needs administrative access and a configured jurisdiction.',
                      primaryActionLabel: 'Try again',
                      onPrimaryAction: _refresh,
                    )
                  : LoadFailedMessage(
                      title: 'Unable to load dashboard',
                      message:
                          'The dashboard data could not be verified. Please try again.',
                      problem: adminServiceProblem(failure),
                      known: true,
                      onRetry: _refresh,
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _management(
    IconData icon,
    String title,
    String subtitle,
    VoidCallback onTap,
  ) => ListTile(
    leading: Icon(icon, color: AppSemanticColors.of(context).actionText),
    title: Text(title, style: Theme.of(context).textTheme.titleSmall),
    subtitle: Text(subtitle, style: Theme.of(context).textTheme.bodySmall),
    trailing: const Icon(AppIcons.chevronRight),
    onTap: onTap,
  );

  @override
  Widget build(BuildContext context) => AdminScaffold(
    selectedTab: AdminTab.dashboard,
    onNotificationsTap: widget.onNotifications,
    onOpenRoleManagement: widget.onRoles,
    onOpenAlerts: widget.onAlerts,
    onOpenMaintenanceTeams: widget.onTeams,
    onOpenProfile: widget.onProfile,
    onTabSelected: (tab) {
      switch (tab) {
        case AdminTab.users:
          widget.onUsers();
        case AdminTab.activity:
          widget.onActivity();
        case AdminTab.settings:
          widget.onSettings();
        case AdminTab.maintenance:
          widget.onTeams();
        case AdminTab.dashboard:
          break;
      }
    },
    body: AnimatedBuilder(
      animation: Listenable.merge([
        _source,
        _session.dashboardIdentityChanges,
        _health.health,
        _health.healthFailure,
      ]),
      builder: (context, _) {
        final data = _source.data,
            superAdmin = widget.superAdmin ?? verifiedSuperAdmin;
        final inset = AdminScaffold.contentPadding(context);
        final verifiedHealth = _health.hasLiveHealthSnapshot
            ? _health.health.value
            : null;
        final healthFailed =
            adminServiceOffline(_health.healthFailure.value) ||
            verifiedHealth != null &&
                (!verifiedHealth.apiOnline || !verifiedHealth.databaseOnline);
        // A dashboard read before stays through an outage; the status badge
        // and the message bar say the service isn't answering.
        if (data == null &&
            (_source.error != null ||
                healthFailed ||
                _requested && !_source.loading)) {
          final failure = _source.failure == AdminReadFailure.unauthorized
              ? AdminReadFailure.unauthorized
              : healthFailed
              ? (_health.healthFailure.value ?? AdminReadFailure.service)
              : _source.failure == AdminReadFailure.unreachable &&
                    !_overviewUnreachable
              ? AdminReadFailure.unverified
              : _source.failure ?? AdminReadFailure.unverified;
          return _failureScreen(context, superAdmin, inset, failure);
        }
        return GhanaRefreshIndicator(
          onRefresh: _refresh,
          topOffset: inset.top,
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverPadding(
                padding: EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  inset.top + AppSpacing.lg,
                  AppSpacing.md,
                  AppSpacing.lg,
                ),
                sliver: SliverToBoxAdapter(child: _heading(superAdmin)),
              ),
              // Only a cold load needs page feedback. During pull-to-refresh
              // the shared indicator keeps feedback under the header.
              SliverPadding(
                padding: EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  0,
                  AppSpacing.md,
                  inset.bottom + AppSpacing.lg,
                ),
                sliver: data == null
                    ? const SliverFillRemaining(
                        hasScrollBody: false,
                        child: GhanaLoadingIndicator(
                          label: 'Loading dashboard…',
                        ),
                      )
                    : SliverList.list(
                        children: [
                          if (superAdmin &&
                              data.reportsWithoutDistrict > 0) ...[
                            _HomeWarning(
                              name: 'unrouted',
                              title: data.reportsWithoutDistrict == 1
                                  ? '1 report has no district'
                                  : '${data.reportsWithoutDistrict} reports have no district',
                              messages: [
                                'No officer can see ${data.reportsWithoutDistrict == 1 ? 'it' : 'them'} until you choose the assembly.',
                              ],
                              action: 'Open Report Routing',
                              onOpen: widget.onRouting,
                            ),
                            const SizedBox(height: AppSpacing.lg),
                          ],
                          if (superAdmin && data.jobWarnings.isNotEmpty) ...[
                            _HomeWarning(
                              name: 'job-warnings',
                              title: data.jobWarnings.length == 1
                                  ? 'A scheduled job needs a look'
                                  : '${data.jobWarnings.length} scheduled jobs need a look',
                              messages: data.jobWarnings,
                              // Same as web: straight to Alerts.
                              action: 'Open Alerts',
                              onOpen: widget.onAlerts,
                            ),
                            const SizedBox(height: AppSpacing.lg),
                          ],
                          _DashboardCard(
                            key: const ValueKey('admin-overview-stats'),
                            padding: const EdgeInsets.all(1),
                            child: Stack(
                              children: [
                                Column(
                                  children: [
                                    Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Expanded(
                                          child: _Metric(
                                            'Total users',
                                            data.totalUsers,
                                            widget.onUsers,
                                            icon: AppIcons.team,
                                            accent: (c) =>
                                                Theme.of(c).colorScheme.primary,
                                            detail:
                                                'Registered accounts in your scope',
                                          ),
                                        ),
                                        Expanded(
                                          child: _Metric(
                                            'Active roles',
                                            data.activeRoles,
                                            widget.onUsers,
                                            icon: AppIcons.roleManagement,
                                            accent: (c) => AppSemanticColors.of(
                                              c,
                                            ).statusAssigned,
                                            detail:
                                                'Among active registered accounts',
                                          ),
                                        ),
                                      ],
                                    ),
                                    const Divider(height: 1, thickness: 1),
                                    Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Expanded(
                                          child: _Metric(
                                            'Audit events',
                                            data.auditEvents24h,
                                            widget.onActivity,
                                            icon: AppIcons.activityLog,
                                            accent: (c) => AppSemanticColors.of(
                                              c,
                                            ).statusInProgress,
                                            detail: 'Last 24 hours',
                                          ),
                                        ),
                                        Expanded(
                                          child: _Metric(
                                            'Open alerts',
                                            data.openAlerts,
                                            widget.onAlerts,
                                            icon: AppIcons.warning,
                                            accent: (c) => AppSemanticColors.of(
                                              c,
                                            ).statusUnderReview,
                                            detail:
                                                'Includes acknowledged · excludes resolved',
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                                const Positioned.fill(
                                  child: Center(
                                    child: VerticalDivider(
                                      width: 1,
                                      thickness: 1,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: AppSpacing.xl),
                          // Super Admin: Users and Settings are on the bottom
                          // bar, so Home offers shortcuts to what isn't. Assembly
                          // Admins keep the Management list.
                          if (superAdmin)
                            QuickActions(
                              key: const ValueKey(
                                'admin-overview-quick-actions',
                              ),
                              items: [
                                QuickAction(
                                  id: 'roles',
                                  label: 'Role Management',
                                  icon: AppIcons.roleManagement,
                                  onTap: widget.onRoles,
                                ),
                                QuickAction(
                                  id: 'teams',
                                  label: 'Maintenance Teams',
                                  icon: AppIcons.maintenanceTeam,
                                  onTap: widget.onTeams,
                                ),
                                QuickAction(
                                  id: 'routing',
                                  label: 'Report Routing',
                                  icon: AppIcons.location,
                                  onTap: () => Navigator.of(
                                    context,
                                  ).pushNamed('/admin/report-routing'),
                                ),
                                QuickAction(
                                  id: 'help',
                                  label: 'Help Desk',
                                  icon: AppIcons.help,
                                  onTap: () => Navigator.of(
                                    context,
                                  ).pushNamed('/admin/help-desk'),
                                ),
                              ],
                            )
                          else ...[
                            Text(
                              'Management',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            _DashboardCard(
                              key: const ValueKey('admin-overview-management'),
                              padding: EdgeInsets.zero,
                              child: Column(
                                children: [
                                  _management(
                                    AppIcons.team,
                                    'User Management',
                                    'Manage administrator and staff accounts',
                                    widget.onUsers,
                                  ),
                                  const Divider(height: 1),
                                  _management(
                                    AppIcons.team,
                                    'Maintenance Teams',
                                    'Manage crews and membership',
                                    widget.onTeams,
                                  ),
                                ],
                              ),
                            ),
                          ],
                          if (superAdmin && data.gideon != null) ...[
                            const SizedBox(height: AppSpacing.xl),
                            Text(
                              'Gideon',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            _DashboardCard(
                              key: const ValueKey('admin-overview-gideon'),
                              padding: EdgeInsets.zero,
                              child: GideonUsageTile(
                                usage: data.gideon!,
                                onTap: widget.onSettings,
                              ),
                            ),
                          ],
                          const SizedBox(height: AppSpacing.xl),
                          _DashboardCard(
                            key: const ValueKey('admin-overview-activity'),
                            child: RecentActivityCard(
                              events: data.activityAllowed
                                  ? data.recent
                                  : const [],
                              note: !data.activityAllowed
                                  ? 'A Super Admin has turned off activity history for Assembly Admins.'
                                  : !data.collectionEnabled
                                  ? 'Audit collection is off'
                                  : null,
                              noteInfo:
                                  data.activityAllowed &&
                                      !data.collectionEnabled
                                  ? 'Existing history stays. Ordinary new events are not being recorded.'
                                  : null,
                              onSeeAll: data.activityAllowed
                                  ? widget.onActivity
                                  : null,
                            ),
                          ),
                        ],
                      ),
              ),
            ],
          ),
        );
      },
    ),
  );
}

class _Metric extends StatelessWidget {
  const _Metric(
    this.label,
    this.value,
    this.onTap, {
    required this.detail,
    required this.icon,
    required this.accent,
  });
  final String label, detail;
  final int value;
  final VoidCallback onTap;
  final IconData icon;
  final Color Function(BuildContext) accent;
  @override
  Widget build(BuildContext context) => StatCell(
    value: '$value',
    label: label,
    note: detail,
    icon: icon,
    accent: accent(context),
    onTap: onTap,
  );
}

class _DashboardCard extends StatelessWidget {
  const _DashboardCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppSpacing.md),
  });
  final Widget child;
  final EdgeInsets padding;
  @override
  Widget build(BuildContext context) => Material(
    color: Theme.of(context).colorScheme.surface,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: BorderSide(color: AppSemanticColors.of(context).glassBorder),
    ),
    clipBehavior: Clip.antiAlias,
    child: Padding(padding: padding, child: child),
  );
}

/// Something a Super Admin has to look at: reports without a district, or
/// scheduled jobs that have gone quiet or failed.
class _HomeWarning extends StatelessWidget {
  const _HomeWarning({
    required this.name,
    required this.title,
    required this.messages,
    required this.action,
    required this.onOpen,
  });

  final String name;
  final String title;
  final List<String> messages;
  final String action;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;
    final semantic = AppSemanticColors.of(context);
    return Semantics(
      liveRegion: true,
      child: Container(
        key: ValueKey('admin-overview-$name'),
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: semantic.warningText.withValues(alpha: 0.08),
          border: Border.all(
            color: semantic.warningText.withValues(alpha: 0.4),
          ),
          borderRadius: AppRadius.allMd,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(AppIcons.warning, color: semantic.warningText),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: textTheme.titleSmall),
                  for (final message in messages)
                    Padding(
                      padding: const EdgeInsets.only(top: AppSpacing.xs),
                      child: Text(
                        message,
                        style: textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  const SizedBox(height: AppSpacing.xs),
                  PressScale(
                    child: TextButton(
                      key: ValueKey('admin-overview-$name-open'),
                      onPressed: onOpen,
                      style: TextButton.styleFrom(
                        padding: EdgeInsets.zero,
                        foregroundColor: semantic.actionText,
                      ),
                      child: Text(action),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
