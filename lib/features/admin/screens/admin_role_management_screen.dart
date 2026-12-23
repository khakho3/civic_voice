import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/ghana_refresh_indicator.dart';
import '../../../core/widgets/press_scale.dart';
import '../../../services/api_client.dart';
import '../../../widgets/app_state_message.dart';
import '../../../widgets/compact_records.dart';
import '../../../widgets/list_detail_layout.dart';
import '../../../widgets/record_page.dart';
import '../../../widgets/role_sidebar.dart';
import '../models/admin_role_management_data.dart';
import '../services/admin_read_failure.dart';
import '../services/admin_resource.dart';
import '../widgets/admin_scaffold.dart';
import '../widgets/assembly_admin_powers_card.dart';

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

/// ADM-004 Role Management (Figma 68:217): what each admin level may do, in
/// the server's own words, and the switches for every Assembly Admin. The
/// levels are fixed; one account's level is changed on its own page.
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

class _AdminRoleManagementScreenState extends State<AdminRoleManagementScreen> {
  late final AdminResource<AdminRoles> _source =
      widget.source ??
      AdminResource(
        fetch: (token) => ApiClient.instance.getAdminRoles(idToken: token),
        parse: parseAdminRoles,
      );

  /// The level open beside the list on wide screens.
  String _selected = 'superAdmin';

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
              AppStateMessage(
                icon: failure == AdminReadFailure.unreachable
                    ? AppIcons.offline
                    : AppIcons.warning,
                badgeColor: AppColors.error,
                title: failure == AdminReadFailure.unreachable
                    ? 'You\'re offline'
                    : 'Unable to load roles',
                message: 'Check your connection and try again.',
                primaryActionLabel: 'Retry',
                onPrimaryAction: _source.load,
              ),
            );
    }
    return LayoutBuilder(
      builder: (context, constraints) =>
          constraints.maxWidth >= ListDetailLayout.breakpoint
          ? _split(context, data)
          : _stacked(context, data),
    );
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

  Widget get _activity => PressScale(
    child: OutlinedButton(
      onPressed: widget.onNavigateToActivity,
      child: const Text('View activity'),
    ),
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

  RecordPage _record(
    AdminLevel level, {
    List<Widget> actions = const [],
    List<Widget> side = const [],
    bool stacked = false,
  }) => RecordPage(
    stacked: stacked,
    title: level.label,
    actions: actions,
    summary: level.description,
    facts: [
      for (final (label, value) in level.permissions) CompactFact(label, value),
    ],
    side: side,
  );

  Widget _stacked(BuildContext context, AdminRoles data) => _scroll(context, [
    _intro(context),
    const SizedBox(height: AppSpacing.sm),
    for (final level in data.levels) ...[
      _record(level, stacked: true),
      const SizedBox(height: AppSpacing.md),
    ],
    if (_powers(data) case final card?) ...[
      card,
      const SizedBox(height: AppSpacing.md),
    ],
    _activity,
    const SizedBox(height: AppSpacing.sm),
    PressScale(
      child: FilledButton(
        onPressed: widget.onNavigateToUsers,
        child: const Text('Manage user access'),
      ),
    ),
  ]);

  Widget _split(BuildContext context, AdminRoles data) {
    final open = data.levels.firstWhere((level) => level.id == _selected);
    final powers = _powers(data);
    return ListDetailLayout(
      key: const ValueKey('admin-roles-split'),
      topInset: AdminScaffold.contentPadding(context).top,
      list: _scroll(context, [
        _intro(context),
        const SizedBox(height: AppSpacing.sm),
        CompactGroup(
          children: [
            for (final level in data.levels)
              CompactRecordRow(
                title: level.label,
                meta: level.scope,
                selected: level.id == _selected,
                onTap: () => setState(() => _selected = level.id),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        _activity,
      ]),
      detail: _scroll(context, [
        _record(
          open,
          actions: [
            PressScale(
              child: OutlinedButton(
                onPressed: widget.onNavigateToUsers,
                child: const Text('Manage user access'),
              ),
            ),
          ],
          side: [if (open.id == 'admin') ?powers],
        ),
      ]),
    );
  }
}
