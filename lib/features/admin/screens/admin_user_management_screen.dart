import 'package:flutter/material.dart';

import '../../../widgets/civic_filter_chip.dart';
import '../../../widgets/search_filter_list.dart';
import '../../../widgets/focused_search.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/ghana_refresh_indicator.dart';
import '../../../widgets/app_state_message.dart';
import '../../../widgets/compact_records.dart';
import '../../../widgets/glass_fab.dart';
import '../../../widgets/list_detail_layout.dart';
import '../../../widgets/record_page.dart';
import '../models/admin_user_management_data.dart';
import '../services/admin_session.dart';
import '../services/admin_user_directory.dart';
import '../widgets/admin_scaffold.dart';
import '../widgets/filter_sheet.dart';
import 'admin_user_details_screen.dart';
import '../../../widgets/service_problem_view.dart';

/// ADM-002 Users (Figma 67:171): one compact row per account. Wide screens
/// keep the open account beside the list, phones open it as a page.
///
/// Citizens register themselves, but an admin can still switch one off, so
/// they show under All. Changing or deleting an account happens on the account
/// itself, never from the list.
enum AdminUserManagementViewState {
  loading,
  unavailable,
  loaded,
  empty,
  noResults,
  offline,
  error,
  unauthorized,
}

class AdminUserManagementScreen extends StatefulWidget {
  const AdminUserManagementScreen({
    super.key,
    this.initialState = AdminUserManagementViewState.loaded,
    this.onNavigateToDashboard,
    this.onNavigateToRoles,
    this.onNavigateToSettings,
    this.onOpenUserDetails,
    this.onNavigateToActivity,
    this.onNavigateToMaintenanceTeams,
    this.onOpenProfile,
    this.onNotificationsTap,
    this.onCreateUser,
    this.detailsPaneBuilder,
    this.initialSelectedUser,
  });

  final AdminUserManagementViewState initialState;

  /// Builds the details pane shown beside the list at
  /// [adminUsersSplitWidth] and wider. `onClose` clears the selection.
  /// Without it, wide layouts open details the same way phones do.
  final Widget Function(AdminUserItem user, VoidCallback onClose)?
  detailsPaneBuilder;

  /// Pre-selects a user in the wide split, used when a deep link to one
  /// user's details opens on a wide screen.
  final AdminUserItem? initialSelectedUser;

  /// Wired by the app shell so the bottom nav can switch tabs.
  final VoidCallback? onNavigateToDashboard;

  /// Opens ADM-004 Role Management via [AdminScaffold]'s drawer.
  final VoidCallback? onNavigateToRoles;
  final VoidCallback? onNavigateToSettings;

  /// Opens ADM-003 User Details for the tapped user — the spec's only exit
  /// point. Nullable: ADM-003 isn't built yet.
  final ValueChanged<AdminUserItem>? onOpenUserDetails;

  final VoidCallback? onNavigateToActivity;

  final VoidCallback? onNavigateToMaintenanceTeams;

  /// Forwarded to [AdminScaffold]'s drawer.
  final VoidCallback? onOpenProfile;

  final VoidCallback? onNotificationsTap;

  /// Opens the Create User screen — the list's only creation entry point.
  final VoidCallback? onCreateUser;

  @override
  State<AdminUserManagementScreen> createState() =>
      _AdminUserManagementScreenState();
}

/// Width at which the user list and one user's details sit side by side.
const double adminUsersSplitWidth = ListDetailLayout.breakpoint;

class _AdminUserManagementScreenState extends State<AdminUserManagementScreen> {
  late AdminUserManagementViewState _state = widget.initialState;
  late AdminUserItem? _selected = widget.initialSelectedUser;
  bool _split = false;

  /// What the open account has not saved yet.
  AccountEditState _editing = AccountEditState.none;

  /// On the wide split, picking a user fills the pane instead of pushing
  /// the details route; phones keep the full-page details.
  ValueChanged<AdminUserItem>? get _openDetails =>
      _split ? _select : widget.onOpenUserDetails;

  Future<void> _select(AdminUserItem user) async {
    if (user.apiRecordId == _shown?.apiRecordId ||
        _editing == AccountEditState.saving) {
      return;
    }
    if (_editing == AccountEditState.unsaved) {
      final discard = await confirmDiscardAccess(context, _shown!.name);
      if (!discard || !mounted) return;
    }
    setState(() {
      _selected = user;
      _editing = AccountEditState.none;
    });
  }

  /// The account beside the list: the one picked, else the first row. Matched
  /// on the record, because a new role gives the account a new User ID.
  AdminUserItem? _shown;

  AdminUserItem? _pick(List<AdminUserItem> users) {
    final id = _selected?.apiRecordId;
    for (final user in users) {
      if (user.apiRecordId == id) return user;
    }
    return _found(users).firstOrNull;
  }

  List<AdminUserItem> _matching(List<AdminUserItem> users) => [
    for (final user in users)
      if (user.matchesSearch(_query)) user,
  ];

  List<AdminUserItem> _found(List<AdminUserItem> users) => [
    for (final user in _matching(users))
      if (_filters.value.matches(user)) user,
  ];

  final TextEditingController _searchController = TextEditingController();
  final _filters = ValueNotifier(const AdminUserFilters());
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    _filters.dispose();
    super.dispose();
  }

  Future<void> _retry() async {
    if (!AdminUserDirectory.instance.canRefresh) return;
    setState(() => _state = AdminUserManagementViewState.loading);
    try {
      await AdminUserDirectory.instance.refresh();
      if (mounted) {
        setState(() => _state = AdminUserManagementViewState.loaded);
      }
    } catch (_) {
      if (mounted) setState(() => _state = AdminUserManagementViewState.error);
    }
  }

  /// Pull-to-refresh's silent counterpart to [_retry] — re-fetches without
  /// dropping into the full-screen loading state, since
  /// GhanaRefreshIndicator's own bar is already the loading affordance.
  Future<void> _pullToRefresh() => AdminUserDirectory.instance.refresh();

  AdminUserManagementViewState _directoryViewState(
    AdminUserDirectoryState directoryState,
  ) {
    if (widget.initialState != AdminUserManagementViewState.loaded) {
      return _state;
    }
    final directory = AdminUserDirectory.instance;
    if (!directory.hasLiveSnapshot) {
      return switch (directoryState) {
        AdminUserDirectoryState.loading => AdminUserManagementViewState.loading,
        AdminUserDirectoryState.failed => AdminUserManagementViewState.error,
        AdminUserDirectoryState.loaded =>
          AdminUserManagementViewState.unavailable,
        AdminUserDirectoryState.unavailable =>
          AdminUserManagementViewState.unavailable,
      };
    }
    return switch (directoryState) {
      AdminUserDirectoryState.loading || AdminUserDirectoryState.loaded =>
        directory.users.value.isEmpty
            ? AdminUserManagementViewState.empty
            : AdminUserManagementViewState.loaded,
      // Keep a previously confirmed list visible after a failed refresh.
      AdminUserDirectoryState.failed =>
        directory.users.value.isEmpty
            ? AdminUserManagementViewState.empty
            : AdminUserManagementViewState.loaded,
      AdminUserDirectoryState.unavailable =>
        AdminUserManagementViewState.unavailable,
    };
  }

  void _setFilters(AdminUserFilters filters) =>
      setState(() => _filters.value = filters);

  void _pickChip(AdminUserFilter chip) =>
      _setFilters(_filters.value.withChip(chip));

  Future<void> _openFilters() => showFilterSheet(
    context,
    (_) => _UserFilterSheet(
      filters: _filters,
      countOf: () => _found(
        AdminSession.instance.visibleUsers(
          AdminUserDirectory.instance.users.value,
        ),
      ).length,
      onChanged: _setFilters,
    ),
  );

  void _clearFilters() {
    setState(() {
      _searchController.clear();
      _query = '';
      _filters.value = const AdminUserFilters();
      _state = AdminUserManagementViewState.loaded;
    });
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AdminUserDirectoryState>(
      valueListenable: AdminUserDirectory.instance.state,
      builder: (context, directoryState, _) {
        final viewState = _directoryViewState(directoryState);
        final chromeEnabled =
            viewState == AdminUserManagementViewState.empty ||
            viewState == AdminUserManagementViewState.noResults;

        return AdminScaffold(
          selectedTab: AdminTab.users,
          onNotificationsTap: widget.onNotificationsTap,
          onTabSelected: (tab) {
            if (tab == AdminTab.dashboard) widget.onNavigateToDashboard?.call();
            if (tab == AdminTab.activity) widget.onNavigateToActivity?.call();
            if (tab == AdminTab.maintenance) {
              widget.onNavigateToMaintenanceTeams?.call();
            }
            if (tab == AdminTab.settings) widget.onNavigateToSettings?.call();
          },
          onOpenRoleManagement: widget.onNavigateToRoles,
          onOpenMaintenanceTeams: widget.onNavigateToMaintenanceTeams,
          onOpenProfile: widget.onOpenProfile,
          body: LayoutBuilder(
            builder: (context, constraints) {
              _split =
                  widget.detailsPaneBuilder != null &&
                  constraints.maxWidth >= adminUsersSplitWidth;
              return ValueListenableBuilder<List<AdminUserItem>>(
                valueListenable: AdminUserDirectory.instance.users,
                builder: (context, all, _) {
                  final users = AdminSession.instance.visibleUsers(all);
                  final shown = _split ? _pick(users) : null;
                  _shown = shown;
                  final list = _wrapWithRefresh(
                    context,
                    _buildBody(
                      context,
                      viewState,
                      chromeEnabled,
                      users,
                      showStale:
                          directoryState == AdminUserDirectoryState.failed &&
                          AdminUserDirectory.instance.hasLiveSnapshot,
                    ),
                  );
                  if (_split &&
                      viewState == AdminUserManagementViewState.loaded) {
                    return ListDetailLayout(
                      key: const ValueKey('admin-users-split'),
                      topInset: AdminScaffold.contentPadding(context).top,
                      list: list,
                      detail: shown == null
                          ? const SizedBox.shrink()
                          : NotificationListener<AccountEditNotification>(
                              onNotification: (notification) {
                                _editing = notification.state;
                                // An account being changed stays open while
                                // the list is searched.
                                _selected ??= shown;
                                return true;
                              },
                              child: KeyedSubtree(
                                key: ValueKey(
                                  'admin-user-pane-${shown.apiRecordId}',
                                ),
                                child: widget.detailsPaneBuilder!(
                                  shown,
                                  () => setState(() {
                                    _selected = null;
                                    _editing = AccountEditState.none;
                                  }),
                                ),
                              ),
                            ),
                    );
                  }
                  return Stack(
                    children: [
                      Positioned.fill(child: list),
                      if (widget.onCreateUser != null)
                        Positioned(
                          right: AppSpacing.md,
                          bottom:
                              AdminScaffold.contentPadding(context).bottom +
                              AppSpacing.md,
                          child: GlassFab(
                            tooltip: 'Add user',
                            onPressed: widget.onCreateUser,
                            icon: AppIcons.add,
                          ),
                        ),
                    ],
                  );
                },
              );
            },
          ),
        );
      },
    );
  }

  Widget _wrapWithRefresh(BuildContext context, Widget child) {
    if (!AdminUserDirectory.instance.canRefresh) return child;
    return GhanaRefreshIndicator(
      onRefresh: _pullToRefresh,
      // The header paints on top of this Positioned.fill (a later sibling in
      // AdminScaffold's own Stack), so without this the pull indicator would
      // grow in from behind it.
      topOffset: AdminScaffold.contentPadding(context).top,
      child: child,
    );
  }

  Widget _buildBody(
    BuildContext context,
    AdminUserManagementViewState viewState,
    bool chromeEnabled,
    List<AdminUserItem> users, {
    required bool showStale,
  }) {
    return switch (viewState) {
      AdminUserManagementViewState.loading => const _PageLoading(),
      AdminUserManagementViewState.loaded => Padding(
        padding: EdgeInsets.only(
          top: AdminScaffold.contentPadding(context).top,
        ),
        child: SearchFilterList.builder(
          headerBuilder: (compact) => _FilterChrome(
            compact: compact,
            controller: _searchController,
            filters: _filters.value,
            counts: [
              for (final user in _matching(users))
                if (_filters.value.matchesPlace(user)) user,
            ],
            enabled: true,
            onOpenFilters: _openFilters,
            onCreateUser: _split ? widget.onCreateUser : null,
            onQueryChanged: (q) => setState(() => _query = q),
            onFilterSelected: _pickChip,
            results: (term) => [
              for (final item in users)
                if (_filters.value.matches(item) && item.matchesSearch(term))
                  FocusedSearchResult(
                    title: item.name,
                    subtitle: '${item.phone} · ${item.role.label}',
                    onSelected: _openDetails == null
                        ? null
                        : () => _openDetails!(item),
                  ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (showStale)
                const Padding(
                  padding: EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    0,
                    AppSpacing.md,
                    AppSpacing.sm,
                  ),
                  child: RefreshFailedNote(
                    stale: 'This list may be out of date.',
                  ),
                ),
              Expanded(
                child: _UserList(
                  users: _found(users),
                  scopeIsEmpty: users.isEmpty,
                  onClearFilters: _clearFilters,
                  onOpenUserDetails: _openDetails,
                  selected: _shown?.apiRecordId,
                ),
              ),
            ],
          ),
        ),
      ),
      _ => Column(
        children: [
          SizedBox(height: AdminScaffold.contentPadding(context).top),
          _FilterChrome(
            controller: _searchController,
            filters: _filters.value,
            enabled: chromeEnabled,
            onOpenFilters: chromeEnabled ? _openFilters : null,
            onQueryChanged: chromeEnabled
                ? (q) => setState(() => _query = q)
                : null,
            onFilterSelected: chromeEnabled ? _pickChip : null,
          ),
          Expanded(
            child: switch (viewState) {
              AdminUserManagementViewState.loading ||
              AdminUserManagementViewState.loaded => const SizedBox.shrink(),
              AdminUserManagementViewState.empty => Padding(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: AppStateMessage(
                  icon: AppIcons.team,
                  badgeColor: AppColors.primary,
                  title: 'No users',
                  message: showStale
                      ? 'Could not refresh. This list may be out of date.'
                      : 'Accounts show here once they are created.',
                  primaryActionLabel: AdminUserDirectory.instance.canRefresh
                      ? 'Refresh'
                      : null,
                  onPrimaryAction: AdminUserDirectory.instance.canRefresh
                      ? _retry
                      : null,
                ),
              ),
              AdminUserManagementViewState.unavailable => const Padding(
                padding: EdgeInsets.all(AppSpacing.md),
                child: AppStateMessage(
                  icon: AppIcons.warning,
                  badgeColor: AppColors.warning,
                  title: 'User data unavailable',
                  message:
                      'User accounts will appear here when the authorized '
                      'user service is available.',
                ),
              ),
              AdminUserManagementViewState.noResults => Padding(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: AppStateMessage(
                  icon: AppIcons.noFilterMatch,
                  badgeColor: AppColors.primary,
                  title: 'No matching users',
                  primaryActionLabel: 'Clear filters',
                  onPrimaryAction: _clearFilters,
                ),
              ),
              AdminUserManagementViewState.offline => Padding(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: AppStateMessage(
                  icon: AppIcons.offline,
                  badgeColor: AppColors.error,
                  title: 'You\'re offline',
                  message: 'Check your connection and try again.',
                  primaryActionLabel: 'Retry',
                  onPrimaryAction: _retry,
                  primaryActionColor: AppColors.error,
                ),
              ),
              AdminUserManagementViewState.error => Padding(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: LoadFailedMessage(
                  title: 'Unable to load users',
                  message: 'Check your connection and try again.',
                  onRetry: _retry,
                ),
              ),
              AdminUserManagementViewState.unauthorized => Padding(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: const AppStateMessage(
                  icon: AppIcons.permissionDenied,
                  badgeColor: AppColors.error,
                  title: 'Administrator access required',
                  message:
                      'Your account needs administrator access to manage users.',
                ),
              ),
            },
          ),
        ],
      ),
    };
  }
}

class _FilterChrome extends StatelessWidget {
  const _FilterChrome({
    required this.controller,
    required this.filters,
    required this.enabled,
    this.onOpenFilters,
    this.counts,
    this.onCreateUser,
    this.compact = false,
    this.results = emptySearchResults,
    this.onQueryChanged,
    this.onFilterSelected,
  });

  final TextEditingController controller;
  final AdminUserFilters filters;
  final VoidCallback? onOpenFilters;

  /// Accounts matching the search, counted per filter.
  final List<AdminUserItem>? counts;
  final VoidCallback? onCreateUser;
  final bool enabled;
  final ValueChanged<String>? onQueryChanged;
  final ValueChanged<AdminUserFilter>? onFilterSelected;

  final bool compact;
  final FocusedSearchResultsBuilder results;
  @override
  Widget build(BuildContext context) => SearchFilterHeader(
    screenKey: 'admin-users',
    hintText: 'Search name, phone or email',
    query: controller.text,
    enabled: enabled,
    compact: compact,
    results: results,
    onQueryChanged: (value) {
      controller.text = value;
      onQueryChanged?.call(value);
    },
    trailing: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        FilterCountButton(
          count: filters.count,
          compact:
              compact ||
              onCreateUser != null ||
              MediaQuery.textScalerOf(context).scale(1) > 1.3,
          onPressed: onOpenFilters,
        ),
        if (onCreateUser != null) ...[
          const SizedBox(width: AppSpacing.sm),
          ListAddButton(tooltip: 'Add user', onPressed: onCreateUser),
        ],
      ],
    ),
    filters: SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final option in AdminUserFilter.values)
            Padding(
              padding: const EdgeInsets.only(right: AppSpacing.sm),
              child: CivicFilterChip(
                label: option.label,
                showCheckmark: false,
                selected: option == filters.chip,
                trailing: counts == null
                    ? null
                    : Text('${counts!.where(option.matches).length}'),
                onTap: enabled ? () => onFilterSelected?.call(option) : null,
              ),
            ),
        ],
      ),
    ),
  );
}

/// Role and status for every admin; where, for a Super Admin, who is the only
/// one with more than one assembly to look at.
class _UserFilterSheet extends StatelessWidget {
  const _UserFilterSheet({
    required this.filters,
    required this.countOf,
    required this.onChanged,
  });

  final ValueNotifier<AdminUserFilters> filters;
  final int Function() countOf;
  final ValueChanged<AdminUserFilters> onChanged;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: filters,
    builder: (context, value, _) {
      final superAdmin = AdminSession.instance.isSuperAdmin;
      final count = countOf();
      return FilterSheetBody(
        title: 'Filter users',
        onReset: value.isEmpty
            ? null
            : () => onChanged(const AdminUserFilters()),
        showLabel: count == 1 ? 'Show 1 user' : 'Show $count users',
        children: [
          FilterDropdown<AdminUserRoleFilter>(
            label: 'Role',
            any: 'Any role',
            value: value.role,
            options: {
              for (final role in AdminUserRoleFilter.values)
                // Ministry accounts belong to no assembly.
                if (superAdmin || role != AdminUserRoleFilter.ministry)
                  role: role.label,
            },
            onChanged: (role) => onChanged(value.withRole(role)),
          ),
          FilterDropdown<AdminUserStatus>(
            label: 'Status',
            any: 'Any status',
            value: value.status,
            options: {
              for (final status in [
                AdminUserStatus.active,
                AdminUserStatus.inactive,
              ])
                status: status.label,
            },
            onChanged: (status) => onChanged(value.withStatus(status)),
          ),
          if (superAdmin)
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

class _UserList extends StatelessWidget {
  const _UserList({
    required this.users,
    required this.scopeIsEmpty,
    required this.onClearFilters,
    this.onOpenUserDetails,
    this.selected,
  });

  final List<AdminUserItem> users;

  /// No account at all, as opposed to none matching the search.
  final bool scopeIsEmpty;

  /// The record open beside the list.
  final String? selected;
  final VoidCallback onClearFilters;
  final ValueChanged<AdminUserItem>? onOpenUserDetails;

  @override
  Widget build(BuildContext context) => ListView(
    // Stays draggable when a short list fits, so pull-to-refresh works.
    physics: const AlwaysScrollableScrollPhysics(),
    padding: EdgeInsets.fromLTRB(
      AppSpacing.md,
      AppSpacing.sm,
      AppSpacing.md,
      // Clears the floating "+" on phones.
      AdminScaffold.contentPadding(context).bottom +
          (selected == null
              ? AppSpacing.xl + AppDimensions.controlHeightStandard
              : AppSpacing.xl),
    ),
    children: [
      if (scopeIsEmpty)
        const _NoAccountsInScopeHint()
      else if (users.isEmpty)
        AppStateMessage(
          icon: AppIcons.noFilterMatch,
          title: 'No matching users',
          primaryActionLabel: 'Clear filters',
          onPrimaryAction: onClearFilters,
        )
      else
        CompactGroup(
          children: [
            for (final user in users)
              CompactRecordRow(
                key: ValueKey('user-${user.apiRecordId}'),
                eyebrow: user.role.label,
                time: user.status.label,
                title: user.name,
                meta: user.assembly?.shortName ?? user.phone,
                tags: [if (user.region != null) CompactTag(user.region!.label)],
                selected: user.apiRecordId == selected,
                onTap: onOpenUserDetails == null
                    ? null
                    : () => onOpenUserDetails!(user),
              ),
          ],
        ),
    ],
  );
}

/// Shown instead of [_InlineEmptyHint] when the session's own visible
/// scope (before search/filter chips are even applied) has zero accounts
/// — a brand-new assembly Admin's own team, for instance. Distinct copy
/// and icon so it reads as "nothing here yet," not "your search was too
/// narrow."
class _NoAccountsInScopeHint extends StatelessWidget {
  const _NoAccountsInScopeHint();

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;
    final session = AdminSession.instance;
    final scopeLabel = session.isSuperAdmin
        ? 'the system'
        : session.assembly?.fullName ?? 'your assembly';

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
      child: Column(
        children: [
          Icon(
            AppIcons.team,
            size: AppIconSize.lg,
            color: colorScheme.onSurfaceVariant,
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'No accounts in $scopeLabel yet.',
            style: textTheme.bodyMedium,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Use the + button to add the first one.',
            style: textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

class _PageLoading extends StatelessWidget {
  const _PageLoading();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: AdminScaffold.contentPadding(context),
      child: const GhanaLoadingIndicator(label: 'Loading users…'),
    );
  }
}
