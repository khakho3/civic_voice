import 'package:civic_voice/core/widgets/press_scale.dart';
import '../../../widgets/stat_cell.dart';
import '../../../widgets/validation_attention.dart';
import 'package:flutter/material.dart';

import '../../../widgets/busy_indicator.dart';

import '../../../widgets/search_filter_list.dart';
import '../../../widgets/focused_search.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/ghana_refresh_indicator.dart';
import '../../../models/assembly.dart';
import '../../../models/ghana_assemblies_data.dart';
import '../../../models/region.dart';
import '../../../widgets/app_dropdown_field.dart';
import '../../../widgets/app_state_message.dart';
import '../../../services/api_client.dart';
import '../../../utils/civic_date.dart';
import '../../../widgets/civic_filter_chip.dart';
import '../../../widgets/compact_records.dart';
import '../../../widgets/confirm_dialog.dart';
import '../../../widgets/glass_fab.dart';
import '../../../widgets/kebab_menu_button.dart';
import '../../../widgets/list_detail_layout.dart';
import '../../../widgets/record_page.dart';
import '../../../widgets/role_sidebar.dart';
import '../models/admin_maintenance_team_data.dart';
import '../models/admin_user_management_data.dart';
import '../services/admin_maintenance_team_directory.dart';
import '../services/admin_session.dart';
import '../services/admin_user_directory.dart';
import '../widgets/admin_scaffold.dart';
import '../widgets/filter_sheet.dart';
import '../../../widgets/app_message.dart';
import '../../../widgets/service_problem_view.dart';

enum AdminMaintenanceTeamsViewState {
  loading,
  loaded,
  empty,
  noResults,
  offline,
  error,
  unauthorized,
}

class AdminMaintenanceTeamsScreen extends StatefulWidget {
  const AdminMaintenanceTeamsScreen({
    super.key,
    this.initialState = AdminMaintenanceTeamsViewState.loaded,
    this.onNavigateToDashboard,
    this.onNavigateToUsers,
    this.onNavigateToRoles,
    this.onNavigateToSettings,
    this.onNavigateToActivity,
    this.onOpenProfile,
    this.onNotificationsTap,
    this.onCreateTeam,
    this.onOpenTeamDetails,
    this.detailsPaneBuilder,
    this.initialSelectedTeam,
  });

  final AdminMaintenanceTeamsViewState initialState;
  final VoidCallback? onNavigateToDashboard;
  final VoidCallback? onNavigateToUsers;
  final VoidCallback? onNavigateToRoles;
  final VoidCallback? onNavigateToSettings;
  final VoidCallback? onNavigateToActivity;
  final VoidCallback? onOpenProfile;

  /// Opens Admin Notifications (System Activity) — wired to the header's
  /// bell icon.
  final VoidCallback? onNotificationsTap;
  final VoidCallback? onCreateTeam;
  final ValueChanged<MaintenanceTeam>? onOpenTeamDetails;

  /// The open team beside the list on wide screens (Figma 68:434). Without
  /// it a team always opens as its own page.
  final Widget Function(MaintenanceTeam team)? detailsPaneBuilder;

  /// Open from the start in the wide split, for a link to one team.
  final MaintenanceTeam? initialSelectedTeam;

  @override
  State<AdminMaintenanceTeamsScreen> createState() =>
      _AdminMaintenanceTeamsScreenState();
}

/// Width at which the team list and one team sit side by side.
const double adminTeamsSplitWidth = ListDetailLayout.breakpoint;

class _AdminMaintenanceTeamsScreenState
    extends State<AdminMaintenanceTeamsScreen> {
  late AdminMaintenanceTeamsViewState _state = widget.initialState;
  late String? _selectedId = widget.initialSelectedTeam?.teamId;
  final _searchController = TextEditingController();
  final _filters = ValueNotifier(const TeamFilters());
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    _filters.dispose();
    super.dispose();
  }

  Future<void> _retry() async {
    setState(() => _state = AdminMaintenanceTeamsViewState.loaded);
    try {
      await MaintenanceTeamDirectory.instance.refreshForAdmin();
    } catch (_) {
      // The directory keeps its previous confirmed data and exposes the
      // failed/unavailable state to the loaded view below.
    }
  }

  List<MaintenanceTeam> _found(List<MaintenanceTeam> teams) => [
    for (final team in teams)
      if (team.matchesSearch(_query) && _filters.value.matches(team)) team,
  ];

  void _setFilters(TeamFilters filters) =>
      setState(() => _filters.value = filters);

  Future<void> _openFilters() => showFilterSheet(
    context,
    (_) => _TeamFilterSheet(
      filters: _filters,
      countOf: () => _found(
        AdminSession.instance.visibleTeams(
          MaintenanceTeamDirectory.instance.teams.value,
        ),
      ).length,
      onChanged: _setFilters,
    ),
  );

  void _clearSearch() {
    setState(() {
      _searchController.clear();
      _query = '';
      _filters.value = const TeamFilters();
      _state = AdminMaintenanceTeamsViewState.loaded;
    });
  }

  @override
  Widget build(BuildContext context) {
    return AdminScaffold(
      selectedTab: AdminTab.maintenance,
      activeDrawerDestination: AdminDrawerDestination.maintenanceTeams,
      headerTitle: 'Maintenance Teams',
      onTabSelected: _handleTab,
      onOpenRoleManagement: widget.onNavigateToRoles,
      onOpenMaintenanceTeams: () {},
      onOpenProfile: widget.onOpenProfile,
      onNotificationsTap: widget.onNotificationsTap,
      body: LayoutBuilder(
        builder: (context, constraints) => _buildBody(
          context,
          widget.detailsPaneBuilder != null &&
              constraints.maxWidth >= adminTeamsSplitWidth,
        ),
      ),
    );
  }

  void _handleTab(AdminTab tab) {
    if (tab == AdminTab.dashboard) widget.onNavigateToDashboard?.call();
    if (tab == AdminTab.users) widget.onNavigateToUsers?.call();
    if (tab == AdminTab.activity) widget.onNavigateToActivity?.call();
    if (tab == AdminTab.maintenance) return;
    if (tab == AdminTab.settings) widget.onNavigateToSettings?.call();
  }

  /// [child] with the floating "+", for every view without one by the search.
  Widget _withCreate(BuildContext context, Widget child) => Stack(
    children: [
      Positioned.fill(child: child),
      if (widget.onCreateTeam != null &&
          _state != AdminMaintenanceTeamsViewState.unauthorized)
        Positioned(
          right: AppSpacing.md,
          bottom: AdminScaffold.contentPadding(context).bottom + AppSpacing.md,
          child: GlassFab(
            tooltip: 'Create maintenance team',
            onPressed: widget.onCreateTeam,
            icon: AppIcons.add,
          ),
        ),
    ],
  );

  Widget _buildBody(BuildContext context, bool wide) {
    final top = AdminScaffold.contentPadding(context).top;
    if (_state == AdminMaintenanceTeamsViewState.loading) {
      return const _PageLoading();
    }
    if (_state != AdminMaintenanceTeamsViewState.loaded) {
      return _withCreate(
        context,
        Column(
          children: [
            SizedBox(height: top),
            _TeamsChrome(
              controller: _searchController,
              enabled: false,
              query: _query,
            ),
            Expanded(
              child: _StateMessage(
                state: _state,
                onRetry: _retry,
                onClear: _clearSearch,
              ),
            ),
          ],
        ),
      );
    }
    final directory = MaintenanceTeamDirectory.instance;
    return ListenableBuilder(
      listenable: Listenable.merge([directory.state, directory.teams]),
      builder: (context, _) {
        final directoryState = directory.state.value;
        if (directory.teams.value.isEmpty) {
          if (directoryState == MaintenanceTeamDirectoryState.unavailable) {
            return _DirectoryUnavailableMessage(
              onRetry: directory.canRefreshForAdmin ? _retry : null,
            );
          }
          if (directoryState == MaintenanceTeamDirectoryState.loading) {
            return const _PageLoading();
          }
        }
        final teams = AdminSession.instance.visibleTeams(directory.teams.value);
        final found = _found(teams);
        final split = wide && teams.isNotEmpty;
        final shown = !split
            ? null
            : teams.where((team) => team.teamId == _selectedId).firstOrNull ??
                  found.firstOrNull;
        final list = GhanaRefreshIndicator(
          onRefresh: directory.refreshForAdmin,
          // The header paints on top of this content.
          topOffset: top,
          child: _TeamListView(
            teams: teams,
            found: found,
            query: _query,
            searchController: _searchController,
            stale: directoryState == MaintenanceTeamDirectoryState.failed,
            selectedId: shown?.teamId,
            onCreateTeam: split ? widget.onCreateTeam : null,
            filters: _filters.value,
            onFiltersChanged: _setFilters,
            // An assembly Admin has one place, so nothing is behind it.
            onOpenFilters: AdminSession.instance.isSuperAdmin
                ? _openFilters
                : null,
            onQueryChanged: (value) => setState(() => _query = value),
            onClearSearch: _clearSearch,
            onOpenTeam: split
                ? (team) => setState(() => _selectedId = team.teamId)
                : widget.onOpenTeamDetails,
          ),
        );
        if (!split) return _withCreate(context, list);
        return ListDetailLayout(
          key: const ValueKey('admin-teams-split'),
          topInset: top,
          list: list,
          detail: shown == null
              ? const SizedBox.shrink()
              : KeyedSubtree(
                  key: ValueKey('admin-team-pane-${shown.teamId}'),
                  child: widget.detailsPaneBuilder!(shown),
                ),
        );
      },
    );
  }
}

class AdminMaintenanceTeamFormScreen extends StatefulWidget {
  const AdminMaintenanceTeamFormScreen({
    super.key,
    this.team,
    this.onNavigateToDashboard,
    this.onNavigateToUsers,
    this.onNavigateToRoles,
    this.onNavigateToSettings,
    this.onNavigateToActivity,
    this.onOpenProfile,
    this.onNotificationsTap,
    this.onClose,
  });

  final MaintenanceTeam? team;
  final VoidCallback? onNavigateToDashboard;
  final VoidCallback? onNavigateToUsers;
  final VoidCallback? onNavigateToRoles;
  final VoidCallback? onNavigateToSettings;
  final VoidCallback? onNavigateToActivity;
  final VoidCallback? onOpenProfile;

  /// Opens Admin Notifications (System Activity) — wired to the header's
  /// bell icon.
  final VoidCallback? onNotificationsTap;
  final VoidCallback? onClose;

  @override
  State<AdminMaintenanceTeamFormScreen> createState() =>
      _AdminMaintenanceTeamFormScreenState();
}

class _AdminMaintenanceTeamFormScreenState
    extends State<AdminMaintenanceTeamFormScreen> {
  final _nameController = TextEditingController();
  final _memberSearchController = TextEditingController();
  late Region? _region = widget.team?.region ?? AdminSession.instance.region;
  late Assembly? _assembly =
      widget.team?.assembly ?? AdminSession.instance.assembly;
  late Set<String> _selectedMemberIds = {...?widget.team?.memberUserIds};
  late String? _leadUserId = widget.team?.leadUserId;
  String _memberQuery = '';
  String? _nameError;
  String? _regionError;
  String? _assemblyError;
  bool _saving = false;
  bool _discardDialogOpen = false;
  bool _closing = false;

  bool get _editing => widget.team != null;

  @override
  void initState() {
    super.initState();
    _nameController.text = widget.team?.name ?? '';
  }

  @override
  void dispose() {
    _nameController.dispose();
    _memberSearchController.dispose();
    super.dispose();
  }

  bool get _dirty {
    final original = widget.team;
    if (original == null) {
      return _nameController.text.trim().isNotEmpty ||
          _assembly != null ||
          _selectedMemberIds.isNotEmpty ||
          _leadUserId != null;
    }
    return _nameController.text.trim() != original.name ||
        _assembly?.name != original.assembly.name ||
        _assembly?.region != original.assembly.region ||
        !_sameIds(_selectedMemberIds, original.memberUserIds) ||
        _leadUserId != original.leadUserId;
  }

  Future<void> _cancel() async {
    if (_saving || _discardDialogOpen || _closing) return;
    if (_dirty) {
      setState(() => _discardDialogOpen = true);
      final confirmed = await showConfirmDialog(
        context,
        title: 'Discard team changes?',
        message: 'The team details you entered will be lost.',
        confirmLabel: 'Discard',
        cancelLabel: 'Keep Editing',
        destructive: true,
      );
      if (!mounted) return;
      setState(() => _discardDialogOpen = false);
      if (!confirmed) return;
    }
    await _closeRoute();
  }

  /// Lets the route owner's existing `onClose` callback perform its one
  /// deliberate pop after the dirty-form guard has accepted it.  Without this
  /// short-lived state, a `maybePop` callback would be re-intercepted by the
  /// [PopScope] below and could reopen the discard dialog.
  Future<void> _closeRoute() async {
    if (!mounted || _closing) return;
    setState(() => _closing = true);
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;
    final close = widget.onClose;
    if (close != null) {
      close();
    } else {
      Navigator.of(context).pop();
    }
  }

  Future<void> _save() async {
    final name = _nameController.text.trim();
    final errors = <String, String>{};
    if (name.isEmpty) errors['name'] = 'Team name is required';
    if (_assembly == null) {
      errors[_region == null ? 'region' : 'assembly'] = _region == null
          ? 'Select a region first'
          : 'Select an assembly';
    }
    setState(() {
      _nameError = errors['name'];
      _assemblyError = errors['assembly'];
      _regionError = errors['region'];
    });
    if (errors.isNotEmpty || _assembly == null) {
      ValidationAttention.firstError(context);
      return;
    }

    final confirmed = await showConfirmDialog(
      context,
      title: _editing ? 'Save changes?' : 'Create team?',
      message: _editing
          ? 'This will update ${widget.team!.name} and its member list.'
          : '$name will be created for ${_assembly!.fullName}.',
      confirmLabel: _editing ? 'Save Changes' : 'Create Team',
    );
    if (!confirmed || !mounted) return;

    setState(() => _saving = true);
    try {
      if (_editing) {
        await MaintenanceTeamDirectory.instance.updateTeamOnServer(
          widget.team!.copyWith(
            name: name,
            assembly: _assembly,
            memberUserIds: _selectedMemberIds.toList(),
            leadUserId: _leadUserId,
          ),
        );
      } else {
        await MaintenanceTeamDirectory.instance.createTeamOnServer(
          name: name,
          assembly: _assembly!,
          memberUserIds: _selectedMemberIds.toList(),
          leadUserId: _leadUserId,
        );
      }
    } catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      _showTeamError(context, error);
      return;
    }
    await _closeRoute();
  }

  @override
  Widget build(BuildContext context) {
    final session = AdminSession.instance;
    final locked = !session.isSuperAdmin;
    return PopScope(
      // System Back is routed through the same guard as Cancel and the header
      // Back affordance. [_closeRoute] enables the one intentional route pop
      // only after the user accepts discarding changes.
      canPop: _closing,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _cancel();
      },
      child: AdminScaffold(
        selectedTab: AdminTab.maintenance,
        activeDrawerDestination: AdminDrawerDestination.maintenanceTeams,
        headerTitle: _editing ? 'Edit Team' : 'Create Team',
        onTabSelected: _handleTab,
        onOpenRoleManagement: widget.onNavigateToRoles,
        onOpenMaintenanceTeams: _cancel,
        onOpenProfile: widget.onOpenProfile,
        onNotificationsTap: widget.onNotificationsTap,
        onBack: _cancel,
        hideBottomNav: true,
        body: ValueListenableBuilder<List<MaintenanceTeam>>(
          valueListenable: MaintenanceTeamDirectory.instance.teams,
          builder: (context, teams, _) {
            final assignedElsewhere = <String>{
              for (final team in teams)
                if (team.teamId != widget.team?.teamId) ...team.memberUserIds,
            };
            return ValueListenableBuilder<List<AdminUserItem>>(
              valueListenable: AdminUserDirectory.instance.users,
              builder: (context, users, _) {
                final eligible = _assembly == null
                    ? const <AdminUserItem>[]
                    : session
                          .eligibleMaintenanceMembers(users, _assembly!)
                          .where(
                            (user) => !assignedElsewhere.contains(user.userId),
                          )
                          .where((user) => user.matchesSearch(_memberQuery))
                          .toList();
                return ListView(
                  padding: EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    AdminScaffold.contentPadding(context).top + AppSpacing.md,
                    AppSpacing.md,
                    MediaQuery.paddingOf(context).bottom + AppSpacing.xl,
                  ),
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _Section(
                          icon: AppIcons.maintenanceTeam,
                          title: 'Team Details',
                          child: Column(
                            children: [
                              _TextField(
                                label: 'Team Name',
                                controller: _nameController,
                                errorText: _nameError,
                                onChanged: (_) =>
                                    setState(() => _nameError = null),
                              ),
                              const SizedBox(height: AppSpacing.sm),
                              if (locked)
                                _ReadOnlyField(
                                  label: 'Assembly',
                                  value:
                                      session.assembly?.fullName ??
                                      'Not assigned',
                                )
                              else
                                _MaintenanceTeamsJurisdictionPicker(
                                  region: _region,
                                  assembly: _assembly,
                                  regionErrorText: _regionError,
                                  assemblyErrorText: _assemblyError,
                                  onRegionChanged: (region) => setState(() {
                                    _region = region;
                                    _assembly = null;
                                    _selectedMemberIds = {};
                                    _leadUserId = null;
                                    _assemblyError = null;
                                    _regionError = null;
                                  }),
                                  onAssemblyChanged: (assembly) => setState(() {
                                    _assembly = assembly;
                                    _selectedMemberIds = {};
                                    _leadUserId = null;
                                    _assemblyError = null;
                                    _regionError = null;
                                  }),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        _Section(
                          icon: AppIcons.team,
                          title: 'Members',
                          child: _MemberPicker(
                            controller: _memberSearchController,
                            users: eligible,
                            selectedIds: _selectedMemberIds,
                            leadUserId: _leadUserId,
                            queryEnabled: _assembly != null,
                            onQueryChanged: (value) =>
                                setState(() => _memberQuery = value),
                            onToggle: (user) => setState(() {
                              if (_selectedMemberIds.contains(user.userId)) {
                                _selectedMemberIds.remove(user.userId);
                                if (_leadUserId == user.userId) {
                                  // First remaining member (Set is insertion-
                                  // ordered) inherits the lead — a team a lead
                                  // just left shouldn't silently have none.
                                  _leadUserId = _selectedMemberIds.isEmpty
                                      ? null
                                      : _selectedMemberIds.first;
                                }
                              } else {
                                _selectedMemberIds.add(user.userId);
                                // First person ticked becomes lead by default;
                                // reassign explicitly via the crown button.
                                _leadUserId ??= user.userId;
                              }
                            }),
                            onSetLead: (user) =>
                                setState(() => _leadUserId = user.userId),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        Row(
                          children: [
                            Expanded(
                              child: PressScale(
                                child: OutlinedButton(
                                  onPressed: _saving ? null : _cancel,
                                  child: const Text('Cancel'),
                                ),
                              ),
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            Expanded(
                              child: PressScale(
                                child: FilledButton(
                                  onPressed: _saving || (_editing && !_dirty)
                                      ? null
                                      : _save,
                                  child: BusyLabel(
                                    busy: _saving,
                                    busyLabel: 'Saving team',
                                    child: Text(
                                      _editing ? 'Save Changes' : 'Create Team',
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ],
                );
              },
            );
          },
        ),
      ),
    );
  }

  void _handleTab(AdminTab tab) {
    if (tab == AdminTab.dashboard) widget.onNavigateToDashboard?.call();
    if (tab == AdminTab.users) widget.onNavigateToUsers?.call();
    if (tab == AdminTab.activity) widget.onNavigateToActivity?.call();
    if (tab == AdminTab.maintenance) widget.onClose?.call();
    if (tab == AdminTab.settings) widget.onNavigateToSettings?.call();
  }
}

/// One crew: where it works, who leads it and who is in it (Figma 68:434). A
/// page on phones, the pane beside the team list on wide screens.
class AdminMaintenanceTeamDetailsScreen extends StatefulWidget {
  const AdminMaintenanceTeamDetailsScreen({
    super.key,
    required this.team,
    this.embedded = false,
    this.onNavigateToDashboard,
    this.onNavigateToUsers,
    this.onNavigateToRoles,
    this.onNavigateToSettings,
    this.onNavigateToActivity,
    this.onOpenProfile,
    this.onNotificationsTap,
    this.onBackToTeams,
    this.onEditTeam,
    this.onOpenUserDetails,
  });

  final MaintenanceTeam team;

  /// Only the team, with no [AdminScaffold], to sit beside the list.
  final bool embedded;
  final VoidCallback? onNavigateToDashboard;
  final VoidCallback? onNavigateToUsers;
  final VoidCallback? onNavigateToRoles;
  final VoidCallback? onNavigateToSettings;
  final VoidCallback? onNavigateToActivity;
  final VoidCallback? onOpenProfile;

  /// Opens Admin Notifications (System Activity) — wired to the header's
  /// bell icon.
  final VoidCallback? onNotificationsTap;
  final VoidCallback? onBackToTeams;
  final ValueChanged<MaintenanceTeam>? onEditTeam;
  final ValueChanged<AdminUserItem>? onOpenUserDetails;

  @override
  State<AdminMaintenanceTeamDetailsScreen> createState() =>
      _AdminMaintenanceTeamDetailsScreenState();
}

class _AdminMaintenanceTeamDetailsScreenState
    extends State<AdminMaintenanceTeamDetailsScreen> {
  bool _busy = false;

  Future<void> _delete(MaintenanceTeam team) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Delete this team?',
      message: '${team.name} will be deleted. Its members keep their accounts.',
      confirmLabel: 'Delete',
      destructive: true,
      confirmWord: 'DELETE',
    );
    if (!confirmed || !mounted || _busy) return;
    setState(() => _busy = true);
    try {
      await MaintenanceTeamDirectory.instance.deleteTeamOnServer(team);
    } catch (error) {
      if (!mounted) return;
      setState(() => _busy = false);
      _showTeamError(context, error);
      return;
    }
    // Beside the list the pane goes with the row.
    if (mounted && !widget.embedded) widget.onBackToTeams?.call();
  }

  Future<void> _remove(MaintenanceTeam team, AdminUserItem member) async {
    final lead = member.userId == team.leadUserId;
    final confirmed = await showConfirmDialog(
      context,
      title: 'Remove this member?',
      message:
          '${member.name} will leave ${team.name}.'
          '${lead ? ' The team will have no lead.' : ''}',
      confirmLabel: 'Remove',
      destructive: true,
    );
    if (!confirmed || !mounted || _busy) return;
    setState(() => _busy = true);
    try {
      await MaintenanceTeamDirectory.instance.updateTeamOnServer(
        team.copyWith(
          memberUserIds: [
            for (final id in team.memberUserIds)
              if (id != member.userId) id,
          ],
          leadUserId: lead ? null : team.leadUserId,
        ),
      );
    } catch (error) {
      if (mounted) _showTeamError(context, error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _menu(MaintenanceTeam team, {required bool withEdit}) =>
      KebabMenuButton<void>(
        tooltip: 'Team actions',
        enabled: !_busy,
        iconColor: Theme.of(context).colorScheme.onSurface,
        itemBuilder: (context) => [
          if (withEdit)
            PopupMenuItem(
              onTap: () => widget.onEditTeam?.call(team),
              child: const Text('Edit team'),
            ),
          PopupMenuItem(
            onTap: () => _delete(team),
            child: Text(
              'Delete team',
              style: TextStyle(color: AppSemanticColors.of(context).errorText),
            ),
          ),
        ],
      );

  @override
  Widget build(BuildContext context) {
    final users = AdminUserDirectory.instance;
    return ListenableBuilder(
      listenable: Listenable.merge([
        MaintenanceTeamDirectory.instance.teams,
        users.users,
        users.state,
        users.loading,
      ]),
      builder: (context, _) {
        final team = MaintenanceTeamDirectory.instance.teamById(
          widget.team.teamId,
        );
        final body = team == null
            ? Padding(
                padding: AdminScaffold.contentPadding(context),
                child: const AppStateMessage(
                  icon: AppIcons.warning,
                  badgeColor: AppColors.error,
                  title: 'Team not found',
                  message: 'It may have been deleted.',
                ),
              )
            : _record(context, team);
        if (widget.embedded) return body;
        return AdminScaffold(
          selectedTab: AdminTab.maintenance,
          activeDrawerDestination: AdminDrawerDestination.maintenanceTeams,
          headerTitle: 'Team Details',
          headerAction: team == null
              ? const SizedBox.shrink()
              : _menu(team, withEdit: true),
          onTabSelected: (tab) => switch (tab) {
            AdminTab.dashboard => widget.onNavigateToDashboard?.call(),
            AdminTab.users => widget.onNavigateToUsers?.call(),
            AdminTab.activity => widget.onNavigateToActivity?.call(),
            AdminTab.maintenance => widget.onBackToTeams?.call(),
            AdminTab.settings => widget.onNavigateToSettings?.call(),
          },
          onOpenRoleManagement: widget.onNavigateToRoles,
          onOpenMaintenanceTeams: widget.onBackToTeams,
          onOpenProfile: widget.onOpenProfile,
          onNotificationsTap: widget.onNotificationsTap,
          onBack: widget.onBackToTeams,
          body: body,
        );
      },
    );
  }

  Widget _record(BuildContext context, MaintenanceTeam team) {
    final inset = AdminScaffold.contentPadding(context);
    final users = AdminUserDirectory.instance;
    final wide = RoleSidebar.showsFor(context);
    return ListView(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.md,
        inset.top + (wide ? WideContent.topOf(context) : AppSpacing.md),
        AppSpacing.md,
        inset.bottom + AppSpacing.xl,
      ),
      children: [
        RecordPage(
          title: team.name,
          tags: _gaps(team),
          actions: [
            if (wide) ...[
              PressScale(
                child: OutlinedButton(
                  onPressed: _busy || widget.onEditTeam == null
                      ? null
                      : () => widget.onEditTeam!(team),
                  child: const Text('Edit team'),
                ),
              ),
              _menu(team, withEdit: false),
            ],
          ],
          facts: [
            CompactFact('Region', team.region.label),
            CompactFact('Assembly', team.assembly.fullName),
            CompactFact('Lead', _leadName(team, users.users.value)),
            CompactFact('Members', '${team.memberUserIds.length}'),
            CompactFact('Created', formatCivicFullDay(team.createdAt)),
            CompactFact('Team ID', team.teamId, copyable: true),
          ],
          side: [
            RecordCard(
              title: 'Members',
              children: [
                _TeamMemberDetails(
                  team: team,
                  users: users.users.value,
                  state: users.state.value,
                  loading: users.loading.value,
                  hasLiveSnapshot: users.hasLiveSnapshot,
                  onOpenUserDetails: widget.onOpenUserDetails,
                  onRemoveMember: _busy
                      ? null
                      : (member) => _remove(team, member),
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }

  /// The API sends the lead's name with the team; the user list covers a lead
  /// changed since.
  static String? _leadName(MaintenanceTeam team, List<AdminUserItem> users) =>
      team.leadUserId == null
      ? null
      : team.leadName ??
            users
                .where((user) => user.userId == team.leadUserId)
                .firstOrNull
                ?.name;
}

class _TeamListView extends StatelessWidget {
  const _TeamListView({
    required this.teams,
    required this.found,
    required this.query,
    required this.searchController,
    required this.stale,
    required this.filters,
    required this.onFiltersChanged,
    required this.onOpenFilters,
    required this.onQueryChanged,
    required this.onClearSearch,
    this.selectedId,
    this.onCreateTeam,
    this.onOpenTeam,
  });

  final List<MaintenanceTeam> teams;

  /// The ones that match the search and the filters.
  final List<MaintenanceTeam> found;
  final String query;
  final TextEditingController searchController;

  /// The last refresh failed.
  final bool stale;

  final TeamFilters filters;
  final ValueChanged<TeamFilters> onFiltersChanged;

  /// Null where there is nothing more to filter by than the chips.
  final VoidCallback? onOpenFilters;

  /// The team open beside the list.
  final String? selectedId;

  /// Null keeps the floating button.
  final VoidCallback? onCreateTeam;
  final ValueChanged<String> onQueryChanged;
  final VoidCallback onClearSearch;
  final ValueChanged<MaintenanceTeam>? onOpenTeam;

  static String _count(int count, String one) =>
      '$count $one${count == 1 ? '' : 's'}';

  @override
  Widget build(BuildContext context) {
    final inset = AdminScaffold.contentPadding(context);
    return Padding(
      padding: EdgeInsets.only(top: inset.top),
      child: SearchFilterList.builder(
        headerBuilder: (compact) => _TeamsChrome(
          compact: compact,
          controller: searchController,
          enabled: true,
          query: query,
          onQueryChanged: onQueryChanged,
          onCreateTeam: onCreateTeam,
          filters: filters,
          onFiltersChanged: onFiltersChanged,
          onOpenFilters: onOpenFilters,
          totals: teams.isEmpty ? null : _TeamTotals(teams: teams),
          results: (term) => [
            for (final team in teams)
              if (filters.matches(team) && team.matchesSearch(term))
                FocusedSearchResult(
                  title: team.name,
                  subtitle: team.assembly.fullName,
                  onSelected: onOpenTeam == null
                      ? null
                      : () => onOpenTeam!(team),
                ),
          ],
        ),
        child: ListView(
          // Stays draggable when a short list fits, so pull-to-refresh works.
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.sm,
            AppSpacing.md,
            // Clears the floating "+" on phones.
            inset.bottom +
                AppSpacing.xl +
                (onCreateTeam == null
                    ? AppDimensions.controlHeightStandard
                    : 0),
          ),
          children: [
            if (stale) ...[
              const RefreshFailedNote(stale: 'This list may be out of date.'),
              const SizedBox(height: AppSpacing.sm),
            ],
            if (teams.isEmpty)
              const AppStateMessage(
                icon: AppIcons.maintenanceTeam,
                title: 'No teams yet',
                message: 'Use the + button to create the first one.',
              )
            else if (found.isEmpty)
              AppStateMessage(
                icon: AppIcons.noFilterMatch,
                title: 'No matching teams',
                primaryActionLabel: filters.isEmpty
                    ? 'Clear search'
                    : 'Clear filters',
                onPrimaryAction: onClearSearch,
              )
            else
              CompactGroup(
                children: [
                  for (final team in found)
                    CompactRecordRow(
                      key: ValueKey('team-${team.teamId}'),
                      title: team.name,
                      time: _count(team.memberUserIds.length, 'member'),
                      metaIcon: AppIcons.location,
                      meta: team.assembly.shortName,
                      tags: [CompactTag(team.region.label), ..._gaps(team)],
                      selected: team.teamId == selectedId,
                      onTap: onOpenTeam == null
                          ? null
                          : () => onOpenTeam!(team),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

/// How many teams there are, and how many can't take work yet.
class _TeamTotals extends StatelessWidget {
  const _TeamTotals({required this.teams});

  final List<MaintenanceTeam> teams;

  @override
  Widget build(BuildContext context) {
    final semantic = AppSemanticColors.of(context);
    int count(bool Function(MaintenanceTeam) test) => teams.where(test).length;
    return StatCellGrid(
      key: const ValueKey('admin-team-totals'),
      cells: [
        StatCell(
          value: '${teams.length}',
          label: 'Teams',
          icon: AppIcons.maintenanceTeam,
          accent: Theme.of(context).colorScheme.primary,
        ),
        StatCell(
          value:
              '${teams.fold(0, (sum, team) => sum + team.memberUserIds.length)}',
          label: 'Crew members',
          icon: AppIcons.team,
          accent: semantic.statusInProgress,
        ),
        StatCell(
          value: '${count((team) => team.leadUserId == null)}',
          label: 'Without a lead',
          icon: AppIcons.teamLead,
          accent: semantic.statusUnderReview,
        ),
        StatCell(
          value: '${count((team) => team.memberUserIds.isEmpty)}',
          label: 'No members yet',
          icon: AppIcons.warning,
          accent: semantic.error,
        ),
      ],
    );
  }
}

/// What the team still needs before it can take work.
List<CompactTag> _gaps(MaintenanceTeam team) => [
  if (team.memberUserIds.isEmpty)
    const CompactTag('No members', tone: CompactTone.warning)
  else if (team.leadUserId == null)
    const CompactTag('No lead', tone: CompactTone.warning),
];

/// The API says why a change was refused ("A team with this name already
/// exists in the assembly"); anything else may or may not have gone through.
String _teamError(Object error) =>
    error is ApiException && error.statusCode >= 400 && error.statusCode < 500
    ? error.message
    : 'The change could not be confirmed. Refresh before trying again.';

void _showTeamError(BuildContext context, Object error) =>
    showAppMessage(context, _teamError(error), tone: AppMessageTone.error);

class _TeamsChrome extends StatelessWidget {
  const _TeamsChrome({
    required this.controller,
    required this.enabled,
    required this.query,
    this.onQueryChanged,
    this.onCreateTeam,
    this.compact = false,
    this.results = emptySearchResults,
    this.totals,
    this.filters = const TeamFilters(),
    this.onFiltersChanged,
    this.onOpenFilters,
  });
  final TextEditingController controller;
  final bool enabled;
  final String query;
  final ValueChanged<String>? onQueryChanged;
  final VoidCallback? onCreateTeam;
  final bool compact;
  final FocusedSearchResultsBuilder results;
  final Widget? totals;
  final TeamFilters filters;
  final ValueChanged<TeamFilters>? onFiltersChanged;
  final VoidCallback? onOpenFilters;
  @override
  Widget build(BuildContext context) => SearchFilterHeader(
    screenKey: 'admin-teams',
    hintText: 'Search team or place',
    query: query,
    enabled: enabled,
    compact: compact,
    results: results,
    intro: totals,
    onQueryChanged: (value) {
      controller.text = value;
      onQueryChanged?.call(value);
    },
    trailing: onOpenFilters == null && onCreateTeam == null
        ? null
        : Row(
            mainAxisSize: MainAxisSize.min,
            spacing: AppSpacing.sm,
            children: [
              if (onOpenFilters != null)
                FilterCountButton(
                  count: filters.placeCount,
                  compact:
                      compact ||
                      onCreateTeam != null ||
                      MediaQuery.textScalerOf(context).scale(1) > 1.3,
                  onPressed: onOpenFilters,
                ),
              if (onCreateTeam != null)
                ListAddButton(
                  tooltip: 'Create maintenance team',
                  onPressed: onCreateTeam,
                ),
            ],
          ),
    filters: onFiltersChanged == null
        ? null
        : SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              spacing: AppSpacing.sm,
              children: [
                for (final option in TeamCrewFilter.values)
                  CivicFilterChip(
                    label: option.label,
                    showCheckmark: false,
                    selected: option == filters.crew,
                    onTap: () => onFiltersChanged!(filters.withCrew(option)),
                  ),
              ],
            ),
          ),
  );
}

/// Where the teams work, for a Super Admin, who is the only one with more than
/// one assembly to look at.
class _TeamFilterSheet extends StatelessWidget {
  const _TeamFilterSheet({
    required this.filters,
    required this.countOf,
    required this.onChanged,
  });

  final ValueNotifier<TeamFilters> filters;
  final int Function() countOf;
  final ValueChanged<TeamFilters> onChanged;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: filters,
    builder: (context, value, _) {
      final count = countOf();
      return FilterSheetBody(
        title: 'Filter teams',
        onReset: value.placeCount == 0
            ? null
            : () => onChanged(value.withPlace(null, null)),
        showLabel: count == 1 ? 'Show 1 team' : 'Show $count teams',
        children: [
          PlaceFilterFields(
            region: value.region,
            assembly: value.assembly,
            onChanged: (region, assembly) =>
                onChanged(value.withPlace(region, assembly)),
          ),
        ],
      );
    },
  );
}

/// This screen keeps the required Teams wording local so shared Create User
/// and User Details picker behavior remains unchanged.
class _MaintenanceTeamsJurisdictionPicker extends StatelessWidget {
  const _MaintenanceTeamsJurisdictionPicker({
    required this.region,
    required this.assembly,
    required this.onRegionChanged,
    required this.onAssemblyChanged,
    this.assemblyErrorText,
    this.regionErrorText,
  });

  final Region? region;
  final Assembly? assembly;
  final ValueChanged<Region?> onRegionChanged;
  final ValueChanged<Assembly?> onAssemblyChanged;
  final String? regionErrorText;
  final String? assemblyErrorText;

  @override
  Widget build(BuildContext context) {
    final assemblyOptions = region == null
        ? const <Assembly>[]
        : ghanaAssemblies[region] ?? const <Assembly>[];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppDropdownField<Region>(
          label: 'Region',
          hint: 'Select region',
          value: region,
          items: [
            for (final option in Region.values)
              AppDropdownItem(value: option, label: option.label),
          ],
          errorText: regionErrorText,
          onChanged: (selected) {
            onRegionChanged(selected);
            if (assembly != null && assembly!.region != selected) {
              onAssemblyChanged(null);
            }
          },
        ),
        const SizedBox(height: AppSpacing.sm),
        AppDropdownField<Assembly>(
          label: 'Assembly',
          hint: region == null ? 'Select Region first' : 'Select assembly',
          value: assemblyOptions.contains(assembly) ? assembly : null,
          items: [
            for (final option in assemblyOptions)
              AppDropdownItem(value: option, label: option.fullName),
          ],
          errorText: assemblyErrorText,
          onChanged: assemblyOptions.isEmpty ? null : onAssemblyChanged,
        ),
      ],
    );
  }
}

class _TeamMemberDetails extends StatelessWidget {
  const _TeamMemberDetails({
    required this.team,
    required this.users,
    required this.state,
    required this.loading,
    required this.hasLiveSnapshot,
    this.onOpenUserDetails,
    required this.onRemoveMember,
  });

  final MaintenanceTeam team;
  final List<AdminUserItem> users;
  final AdminUserDirectoryState state;
  final bool loading;
  final bool hasLiveSnapshot;
  final ValueChanged<AdminUserItem>? onOpenUserDetails;

  /// Null while a change is being saved.
  final ValueChanged<AdminUserItem>? onRemoveMember;

  @override
  Widget build(BuildContext context) {
    if (team.memberUserIds.isEmpty) {
      return Text(
        'No members yet',
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      );
    }

    final usersById = {for (final user in users) user.userId: user};
    final members = [
      for (final memberId in team.memberUserIds)
        if (usersById.containsKey(memberId)) usersById[memberId]!,
    ];
    final unresolvedIds = [
      for (final memberId in team.memberUserIds)
        if (!usersById.containsKey(memberId)) memberId,
    ];
    final confirmedSnapshot =
        hasLiveSnapshot && state == AdminUserDirectoryState.loaded;
    final staleSnapshot =
        hasLiveSnapshot && state == AdminUserDirectoryState.failed;

    if (!confirmedSnapshot && !staleSnapshot) {
      final message = loading || state == AdminUserDirectoryState.loading
          ? 'Loading members'
          : state == AdminUserDirectoryState.failed
          ? 'The member list could not be loaded.'
          : 'The member list is not available yet.';
      return Semantics(liveRegion: true, child: Text(message));
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (staleSnapshot) ...[
          const RefreshFailedNote(stale: 'These details may be out of date.'),
          const SizedBox(height: AppSpacing.sm),
        ],
        if (unresolvedIds.isNotEmpty) ...[
          Semantics(
            liveRegion: true,
            child: Text(
              '${unresolvedIds.length} '
              'member${unresolvedIds.length == 1 ? '' : 's'} '
              'could not be shown.',
            ),
          ),
          if (members.isNotEmpty) const SizedBox(height: AppSpacing.sm),
        ],
        for (final member in members) ...[
          _MemberRow(
            user: member,
            isLead: member.userId == team.leadUserId,
            onTap: onOpenUserDetails == null
                ? null
                : () => onOpenUserDetails!(member),
            onRemove: onRemoveMember == null
                ? null
                : () => onRemoveMember!(member),
          ),
          if (member != members.last) const Divider(height: AppSpacing.md),
        ],
      ],
    );
  }
}

class _MemberPicker extends StatelessWidget {
  const _MemberPicker({
    required this.controller,
    required this.users,
    required this.selectedIds,
    required this.leadUserId,
    required this.queryEnabled,
    required this.onQueryChanged,
    required this.onToggle,
    required this.onSetLead,
  });

  final TextEditingController controller;
  final List<AdminUserItem> users;
  final Set<String> selectedIds;

  /// The current team lead, if any — only meaningful for a row that's also
  /// in [selectedIds]; the crown affordance is hidden for anyone not yet a
  /// member.
  final String? leadUserId;
  final bool queryEnabled;
  final ValueChanged<String> onQueryChanged;
  final ValueChanged<AdminUserItem> onToggle;

  /// Explicitly reassigns the lead to this member — the escape hatch for
  /// when the default (first person ticked) isn't who should lead.
  final ValueChanged<AdminUserItem> onSetLead;

  @override
  Widget build(BuildContext context) {
    final semantic = Theme.of(context).extension<AppSemanticColors>()!;
    return Column(
      children: [
        TextField(
          controller: controller,
          enabled: queryEnabled,
          onChanged: onQueryChanged,
          // Glass, like the other search fields.
          decoration: InputDecoration(
            filled: true,
            fillColor: semantic.glassSurface,
            hintText: 'Search maintenance staff',
            prefixIcon: const Icon(AppIcons.search),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        if (!queryEnabled)
          Text(
            'Select an assembly before adding members.',
            style: Theme.of(context).textTheme.bodyMedium,
          )
        else if (users.isEmpty)
          Row(
            children: [
              Flexible(
                child: Text(
                  'No available staff match',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ),
              const CompactInfo(
                title: 'Available staff',
                message:
                    'Someone already on another team has to be removed from it '
                    'first.',
              ),
            ],
          )
        else
          // CheckboxListTile paints its own background/ink on the nearest
          // Material ancestor — without this, that lands on _Section's own
          // colored Container instead and gets silently clipped/hidden.
          Material(
            type: MaterialType.transparency,
            child: Column(
              children: [
                for (final user in users)
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    value: selectedIds.contains(user.userId),
                    onChanged: (_) => onToggle(user),
                    title: Text(user.name),
                    subtitle: Text(user.phone),
                    controlAffinity: ListTileControlAffinity.leading,
                    secondary: selectedIds.contains(user.userId)
                        ? _LeadButton(
                            isLead: user.userId == leadUserId,
                            onTap: () => onSetLead(user),
                          )
                        : null,
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Crown toggle marking (or reassigning) a selected member as team lead —
/// only ever shown next to a member already on the team.
class _LeadButton extends StatelessWidget {
  const _LeadButton({required this.isLead, required this.onTap});

  final bool isLead;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return IconButton(
      tooltip: isLead ? 'Team lead' : 'Make team lead',
      icon: Icon(
        AppIcons.teamLead,
        color: isLead ? AppColors.warning : colorScheme.onSurfaceVariant,
      ),
      onPressed: onTap,
    );
  }
}

class _MemberRow extends StatelessWidget {
  const _MemberRow({
    required this.user,
    this.onTap,
    required this.onRemove,
    this.isLead = false,
  });

  final AdminUserItem user;
  final VoidCallback? onTap;
  final VoidCallback? onRemove;
  final bool isLead;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Expanded(
          child: InkWell(
            onTap: onTap,
            borderRadius: AppRadius.allMd,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    user.name,
                    style: theme.textTheme.labelLarge,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (user.phone.isNotEmpty)
                    Text(
                      user.phone,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        if (isLead) ...[
          const SizedBox(width: AppSpacing.sm),
          const CompactTag('Lead'),
        ],
        KebabMenuButton<void>(
          tooltip: 'Actions for ${user.name}',
          enabled: onRemove != null,
          iconColor: theme.colorScheme.onSurfaceVariant,
          itemBuilder: (context) => [
            PopupMenuItem(
              onTap: onRemove,
              child: Text(
                'Remove from team',
                style: TextStyle(
                  color: AppSemanticColors.of(context).errorText,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _StateMessage extends StatelessWidget {
  const _StateMessage({
    required this.state,
    required this.onRetry,
    required this.onClear,
  });

  final AdminMaintenanceTeamsViewState state;
  final VoidCallback onRetry;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: switch (state) {
        AdminMaintenanceTeamsViewState.empty => AppStateMessage(
          icon: AppIcons.maintenanceTeam,
          badgeColor: AppColors.primary,
          title: 'No teams yet',
          primaryActionLabel: 'Refresh',
          onPrimaryAction: onRetry,
        ),
        AdminMaintenanceTeamsViewState.noResults => AppStateMessage(
          icon: AppIcons.noFilterMatch,
          badgeColor: AppColors.primary,
          title: 'No matching teams',
          primaryActionLabel: 'Clear search',
          onPrimaryAction: onClear,
        ),
        AdminMaintenanceTeamsViewState.offline => AppStateMessage(
          icon: AppIcons.offline,
          badgeColor: AppColors.error,
          title: 'You\'re offline',
          message: 'Check your connection and try again.',
          primaryActionLabel: 'Retry',
          onPrimaryAction: onRetry,
          primaryActionColor: AppColors.error,
        ),
        AdminMaintenanceTeamsViewState.error => LoadFailedMessage(
          title: 'Unable to load teams',
          message: 'Check your connection and try again.',
          onRetry: onRetry,
        ),
        AdminMaintenanceTeamsViewState.unauthorized => const AppStateMessage(
          icon: AppIcons.permissionDenied,
          badgeColor: AppColors.error,
          title: 'Administrator access required',
          message: 'Your account needs administrator access to manage teams.',
        ),
        _ => const SizedBox.shrink(),
      },
    );
  }
}

class _DirectoryUnavailableMessage extends StatelessWidget {
  const _DirectoryUnavailableMessage({this.onRetry});

  final Future<void> Function()? onRetry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: AdminScaffold.contentPadding(context),
      child: AppStateMessage(
        icon: AppIcons.warning,
        badgeColor: AppColors.error,
        title: 'Team data unavailable',
        message: onRetry == null
            ? 'Maintenance team records are unavailable until an authorized '
                  'server connection is available.'
            : 'Maintenance team records have not been loaded yet.',
        primaryActionLabel: onRetry == null ? null : 'Refresh',
        onPrimaryAction: onRetry,
        primaryActionColor: AppColors.error,
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({
    required this.icon,
    required this.title,
    required this.child,
  });

  final IconData icon;
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(
              icon,
              size: AppIconSize.sm,
              color: AppSemanticColors.of(context).actionText,
            ),
            const SizedBox(width: AppSpacing.xs),
            Expanded(
              child: Text(
                title,
                style: Theme.of(context).textTheme.titleMedium,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: colorScheme.surface,
            borderRadius: AppComponentRadius.card,
            border: Border.all(color: colorScheme.outlineVariant),
          ),
          child: child,
        ),
      ],
    );
  }
}

class _TextField extends StatelessWidget {
  const _TextField({
    required this.label,
    required this.controller,
    this.errorText,
    this.onChanged,
  });

  final String label;
  final TextEditingController controller;
  final String? errorText;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) {
    return TextField(
      scrollPadding: EdgeInsets.only(
        top: AdminScaffold.contentPadding(context).top + AppSpacing.md,
        bottom: AppSpacing.md,
      ),
      controller: controller,
      onChanged: onChanged,
      decoration: InputDecoration(labelText: label, errorText: errorText),
    );
  }
}

class _ReadOnlyField extends StatelessWidget {
  const _ReadOnlyField({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: AppSpacing.xs),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm,
          ),
          decoration: BoxDecoration(
            color: colorScheme.surfaceContainer,
            borderRadius: AppComponentRadius.inputField,
          ),
          child: Text(
            value,
            style: Theme.of(context).textTheme.bodyLarge,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}

bool _sameIds(Set<String> left, List<String> right) {
  final rightSet = right.toSet();
  return left.length == rightSet.length && left.containsAll(rightSet);
}

class _PageLoading extends StatelessWidget {
  const _PageLoading();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: AdminScaffold.contentPadding(context),
      child: const GhanaLoadingIndicator(label: 'Loading teams…'),
    );
  }
}
