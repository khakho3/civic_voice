import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/ghana_refresh_indicator.dart';
import '../../../core/widgets/press_scale.dart';
import '../../../services/api_client.dart';
import '../../../services/live_reads.dart';
import '../../../widgets/app_state_message.dart';
import '../../../widgets/compact_records.dart';
import '../../../widgets/record_page.dart';
import '../../../widgets/role_sidebar.dart';
import '../models/admin_role_management_data.dart';
import '../services/admin_read_failure.dart';
import '../services/admin_resource.dart';
import '../widgets/admin_scaffold.dart';
import '../widgets/assembly_admin_powers_card.dart';
import '../../../widgets/service_problem_view.dart';

/// What GET /api/admin/roles says: the two levels and the Assembly Admin
/// switches.
typedef AdminRoles = ({
  List<AdminLevel> levels,
  List<AssemblyAdminPower>? powers,
});

AdminRoles parseAdminRoles(Map<String, dynamic> data) => (
  levels: AdminLevel.listFrom(data),
  powers: AssemblyAdminPower.listFrom(data),
);

/// ADM-004 Role Management: the two admin levels, one comparison of what each
/// may do in the server's own words, and the switches for every Assembly
/// Admin. The levels are fixed; one account's level is changed on its own page.
class AdminRoleManagementScreen extends StatefulWidget {
  const AdminRoleManagementScreen({
    super.key,
    this.allowed = true,
    this.source,
    this.savePowers,
    this.onNavigateToDashboard,
    this.onNavigateToUsers,
    this.onNavigateToSettings,
    this.onNavigateToActivity,
    this.onNavigateToMaintenanceTeams,
    this.onOpenProfile,
    this.onNotificationsTap,
  });

  /// Only a Super Admin may read this.
  final bool allowed;

  /// Replaces the live API in tests.
  final AdminResource<AdminRoles>? source;
  final PowersSaver? savePowers;

  final VoidCallback? onNavigateToDashboard;
  final VoidCallback? onNavigateToUsers;
  final VoidCallback? onNavigateToSettings;
  final VoidCallback? onNavigateToActivity;
  final VoidCallback? onNavigateToMaintenanceTeams;
  final VoidCallback? onOpenProfile;
  final VoidCallback? onNotificationsTap;

  @override
  State<AdminRoleManagementScreen> createState() =>
      _AdminRoleManagementScreenState();
}

class _AdminRoleManagementScreenState extends State<AdminRoleManagementScreen>
    with LiveScreen {
  @override
  LiveRead get liveRead => LiveRead(
    topics: const {'settings'},
    busy: () => _source.loading,
    read: () async {
      final before = _source.data;
      await _source.check();
      if (mounted && _source.data != before) setState(() => _saved = null);
    },
  );

  late final AdminResource<AdminRoles> _source =
      widget.source ??
      AdminResource(
        fetch: (token) => ApiClient.instance.getAdminRoles(idToken: token),
        parse: parseAdminRoles,
      );

  /// The switches after a change here, until the page is read again.
  List<AssemblyAdminPower>? _saved;

  @override
  void initState() {
    super.initState();
    if (widget.allowed) unawaited(_source.load());
  }

  Future<void> _refresh() async {
    await _source.load();
    if (mounted) setState(() => _saved = null);
  }

  @override
  void dispose() {
    if (widget.source == null) _source.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AdminScaffold(
    selectedTab: null,
    activeDrawerDestination: AdminDrawerDestination.roleManagement,
    headerTitle: 'Role Management',
    onNotificationsTap: widget.onNotificationsTap,
    onTabSelected: (tab) => switch (tab) {
      AdminTab.dashboard => widget.onNavigateToDashboard?.call(),
      AdminTab.users => widget.onNavigateToUsers?.call(),
      AdminTab.activity => widget.onNavigateToActivity?.call(),
      AdminTab.maintenance => widget.onNavigateToMaintenanceTeams?.call(),
      AdminTab.settings => widget.onNavigateToSettings?.call(),
    },
    onOpenMaintenanceTeams: widget.onNavigateToMaintenanceTeams,
    onOpenProfile: widget.onOpenProfile,
    body: ListenableBuilder(
      listenable: _source,
      builder: (context, _) => _body(context),
    ),
  );

  Widget _body(BuildContext context) {
    final inset = AdminScaffold.contentPadding(context);
    final failure = _source.failure;
    if (!widget.allowed || failure == AdminReadFailure.unauthorized) {
      return _state(
        const AppStateMessage(
          icon: AppIcons.permissionDenied,
          badgeColor: AppColors.error,
          title: 'Super Admin access required',
          message: 'Only a Super Admin can see what each admin level may do.',
        ),
      );
    }
    final data = _source.data;
    if (data == null) {
      return failure == null
          ? Padding(
              padding: inset,
              child: const GhanaLoadingIndicator(label: 'Loading roles'),
            )
          : _state(
              LoadFailedMessage(
                title: 'Unable to load roles',
                message: 'Check your connection and try again.',
                problem: adminServiceProblem(failure),
                known: true,
                onRetry: _source.load,
              ),
            );
    }
    return _page(context, data);
  }

  Widget _state(Widget message) => Padding(
    padding:
        AdminScaffold.contentPadding(context) +
        const EdgeInsets.all(AppSpacing.md),
    child: message,
  );

  /// Pages under the header, with room for what floats over them.
  Widget _scroll(BuildContext context, List<Widget> children) {
    final inset = AdminScaffold.contentPadding(context);
    return GhanaRefreshIndicator(
      onRefresh: _refresh,
      topOffset: inset.top,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(
          AppSpacing.md,
          inset.top +
              (RoleSidebar.showsFor(context)
                  ? WideContent.topOf(context)
                  : AppSpacing.sm),
          AppSpacing.md,
          inset.bottom + AppSpacing.xl,
        ),
        children: children,
      ),
    );
  }

  Widget _intro(BuildContext context) => Row(
    children: [
      Flexible(
        child: Text(
          'Admin levels',
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ),
      const CompactInfo(
        title: 'Admin levels',
        message:
            "These permissions are fixed. To change someone's access, open "
            'them in Users.',
      ),
    ],
  );

  Widget? _powers(AdminRoles data) {
    final powers = _saved ?? data.powers;
    if (powers == null || powers.isEmpty) return null;
    return AssemblyAdminPowersCard(
      powers: powers,
      save: widget.savePowers,
      onSaved: (powers) => setState(() => _saved = powers),
    );
  }

  Widget _page(BuildContext context, AdminRoles data) => _scroll(context, [
    _intro(context),
    const SizedBox(height: AppSpacing.sm),
    LayoutBuilder(
      builder: (context, constraints) {
        final levels = [for (final level in data.levels) _LevelCard(level)];
        final comparison = _PermissionComparison(data.levels);
        final rest = [
          ?_powers(data),
          PressScale(
            child: OutlinedButton(
              onPressed: widget.onNavigateToActivity,
              child: const Text('View activity'),
            ),
          ),
          PressScale(
            child: FilledButton(
              onPressed: widget.onNavigateToUsers,
              child: const Text('Manage user access'),
            ),
          ),
        ];
        Widget column(List<Widget> children) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpacing.md,
          children: children,
        );
        if (constraints.maxWidth < _splitWidth) {
          return column([...levels, comparison, ...rest]);
        }
        return Row(
          key: const ValueKey('admin-roles-split'),
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: AppSpacing.lg,
          children: [
            Expanded(flex: 2, child: column([...levels, ...rest])),
            Expanded(flex: 3, child: comparison),
          ],
        );
      },
    ),
  ]);

  static const double _splitWidth = 880;
}

/// One level: who it is, where it reaches and what it is for.
class _LevelCard extends StatelessWidget {
  const _LevelCard(this.level);

  final AdminLevel level;

  @override
  Widget build(BuildContext context) {
    final quiet = Theme.of(context).textTheme.bodyMedium?.copyWith(
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    );
    return RecordCard(
      title: level.label,
      children: [
        Text(level.scope, style: quiet),
        const SizedBox(height: AppSpacing.xs),
        Text(level.description, style: quiet),
      ],
    );
  }
}

/// What each level may do, side by side. On a phone each permission is its own
/// block with both answers named, because narrow columns broke words.
class _PermissionComparison extends StatelessWidget {
  const _PermissionComparison(this.levels);

  final List<AdminLevel> levels;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final strong = theme.textTheme.bodyMedium?.copyWith(
      fontWeight: AppFontWeight.semiBold,
    );
    final quiet = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final names = [for (final (name, _) in levels.first.permissions) name];
    final line = BorderSide(color: AppSemanticColors.of(context).glassBorder);
    Widget cell(String text, TextStyle? style, {bool answer = true}) => Padding(
      padding: const EdgeInsets.all(AppSpacing.sm),
      child: Text(
        text,
        style: style,
        textAlign: answer ? TextAlign.center : TextAlign.start,
      ),
    );
    return RecordCard(
      title: 'Permission comparison',
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final room = MediaQuery.textScalerOf(context).scale(560);
            if (constraints.maxWidth >= room) {
              return Table(
                columnWidths: const {
                  0: FlexColumnWidth(2),
                  1: FlexColumnWidth(),
                  2: FlexColumnWidth(),
                },
                defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                children: [
                  TableRow(
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surfaceContainerHighest,
                    ),
                    children: [
                      cell('Capability', strong, answer: false),
                      for (final level in levels) cell(level.label, strong),
                    ],
                  ),
                  for (final (index, name) in names.indexed)
                    TableRow(
                      decoration: BoxDecoration(border: Border(top: line)),
                      children: [
                        cell(name, strong, answer: false),
                        for (final level in levels)
                          cell(level.permissions[index].$2, quiet),
                      ],
                    ),
                ],
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (index, name) in names.indexed)
                  DecoratedBox(
                    decoration: BoxDecoration(border: Border(top: line)),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: AppSpacing.sm,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: AppSpacing.xs,
                        children: [
                          Text(name, style: strong),
                          for (final level in levels)
                            Text.rich(
                              TextSpan(
                                text: '${level.label}: ',
                                style: quiet?.copyWith(
                                  color: theme.colorScheme.onSurface,
                                  fontWeight: AppFontWeight.medium,
                                ),
                                children: [
                                  TextSpan(
                                    text: level.permissions[index].$2,
                                    style: quiet,
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}
