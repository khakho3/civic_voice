import 'package:flutter/material.dart';

import '../../../widgets/civic_filter_chip.dart';
import '../../../widgets/search_filter_list.dart';
import '../../../widgets/focused_search.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/ghana_refresh_indicator.dart';
import '../../../widgets/app_state_message.dart';
import '../../../widgets/confirm_dialog.dart';
import '../../../widgets/glass_card.dart';
import '../../../widgets/glass_fab.dart';
import '../../../widgets/kebab_menu_button.dart';
import '../models/admin_user_management_data.dart';
import '../services/admin_session.dart';
import '../services/admin_user_directory.dart';
import '../widgets/admin_scaffold.dart';
import '../widgets/admin_card_grid.dart';

/// ADM-002 — User Management.
///
/// Approved states (Figma "02/User management" export): Default, Loading,
/// Empty ("No Users"), No Results, Offline, Error ("Unable to Load Users"),
/// Unauthorized — the same seven-state shape as every Ministry Supervisor
/// filter+list screen, including the search+chip chrome staying visible and
/// interactive across Default/Empty/No Results and disabled (not removed)
/// for Offline/Error/Unauthorized. Loaded content is wrapped in
/// [SearchFilterList] so the chrome doesn't permanently eat vertical
/// space above the list.
///
/// Two export quirks, resolved by content rather than folder/file name:
/// - The frame filed under `loading/light-1.png` is actually the Empty
///   state's light variant (the real loading skeleton is `light.png`),
///   filling what would otherwise be a missing light reference for Empty.
/// - "no reults"/"unauthoized" are typo'd dark-only folders paired with
///   correctly-spelled light-only folders — the same kind of split-across-
///   two-folders slip already seen throughout the Ministry module.
///
/// Every state's header shows "CivicAdmin" instead of "User Management" —
/// a copy/paste-from-Dashboard artifact (Dashboard's own confirmed brand
/// text is "CivicVoice", not "CivicAdmin", so this isn't even internally
/// consistent with itself). [AdminScaffold]'s existing rule already handles
/// this correctly: only [AdminTab.dashboard] shows the brand mark, every
/// other tab shows its own title in the header instead — which is also why
/// the body here doesn't repeat "User Management" as its own headline the
/// way MIN-001-style brand-mark headers need one: with the header already
/// carrying the real title, a second copy in the body would just be
/// redundant, the same conclusion already reached for every other non-
/// Dashboard screen in the Ministry module.
///
/// The approved frame's four users carry made-up roles ("Moderator",
/// "Support", "Auditor") that don't correspond to anything in CivicVoice's
/// actual five-role system — [AppRole] already exists as the single source
/// of truth for role iconography everywhere else in the app, so the mock
/// data and the "Admins"/"Staff" filter chips are built against that
/// instead. Citizens don't get accounts *provisioned* by an admin (they
/// self-register), but they're still moderatable — flagged or deactivated
/// for abuse, say — so a citizen appears in the mock list too, just outside
/// both the "Admins" and "Staff" chip buckets.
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
const double adminUsersSplitWidth = 880;

class _AdminUserManagementScreenState extends State<AdminUserManagementScreen> {
  late AdminUserManagementViewState _state = widget.initialState;
  late AdminUserItem? _selected = widget.initialSelectedUser;
  bool _split = false;

  /// On the wide split, picking a user fills the pane instead of pushing
  /// the details route; phones keep the full-page details.
  ValueChanged<AdminUserItem>? get _openDetails {
    if (_split && widget.detailsPaneBuilder != null) {
      return (user) => setState(() => _selected = user);
    }
    return widget.onOpenUserDetails;
  }

  final TextEditingController _searchController = TextEditingController();
  AdminUserFilter _filter = AdminUserFilter.all;
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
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

  void _clearFilters() {
    setState(() {
      _searchController.clear();
      _query = '';
      _filter = AdminUserFilter.all;
      _state = AdminUserManagementViewState.loaded;
    });
  }

  Future<void> _toggleActive(AdminUserItem user) async {
    if (!AdminSession.instance.canDeactivateUsers ||
        AdminUserDirectory.instance.isOwnAccount(user)) {
      return;
    }
    final deactivating = user.status != AdminUserStatus.inactive;
    if (deactivating) {
      final confirmed = await showConfirmDialog(
        context,
        title: 'Deactivate account?',
        message:
            '${user.name} will immediately lose access to CivicVoice '
            'until reactivated.',
        confirmLabel: 'Deactivate',
        destructive: true,
      );
      if (!confirmed || !mounted) return;
    }
    try {
      await AdminUserDirectory.instance.toggleActiveOnServer(user);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not update this account.')),
      );
      return;
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          deactivating
              ? '${user.name} was deactivated.'
              : '${user.name} was reactivated.',
        ),
      ),
    );
  }

  Future<void> _deleteUser(AdminUserItem user) async {
    if (!AdminSession.instance.isSuperAdmin ||
        AdminUserDirectory.instance.isOwnAccount(user)) {
      return;
    }
    final confirmed = await showConfirmDialog(
      context,
      title: 'Delete this account permanently?',
      message:
          '${user.name} will be removed from Firebase and CivicVoice. '
          'Their phone number can register again. Any reports owned by '
          'this account will also be permanently deleted.',
      confirmLabel: 'Delete Account',
      destructive: true,
      confirmWord: 'DELETE',
    );
    if (!confirmed || !mounted) return;
    try {
      await AdminUserDirectory.instance.deleteOnServer(user);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not delete this account.')),
      );
      return;
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('${user.name}\'s account was deleted.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AdminUserDirectoryState>(
      valueListenable: AdminUserDirectory.instance.state,
      builder: (context, directoryState, _) {
        final viewState = _directoryViewState(directoryState);
        // Empty/No Results keep the chrome fixed (not collapsible) rather than
        // wrapping it in CollapsibleListHeader like Loaded does: their content
        // is a short, centered state card with nothing to scroll, so there's no
        // scroll gesture to drive a collapse in the first place. Offline/Error/
        // Unauthorized go a step further and disable the chrome entirely.
        final chromeEnabled =
            viewState == AdminUserManagementViewState.empty ||
            viewState == AdminUserManagementViewState.noResults;

        // The approved Default frame's own subtitle ("Manage citizen access and
        // administrative permissions.") is wrong on its own terms: citizens
        // self-register and aren't managed here at all — every user this
        // screen actually lists (Admin/Moderator/Support/Auditor) is
        // admin-provisioned platform staff, the same population Dashboard's own
        // "User Management" row already describes accurately. Reused that
        // copy here instead, and dropped the frame's separate short-vs-long
        // subtitle split along with it — one accurate line beats two, one of
        // which was wrong.
        const subtitle = 'Manage administrator and staff accounts.';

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
              final listArea = Stack(
                children: [
                  Positioned.fill(
                    child: _wrapWithRefresh(
                      context,
                      _buildBody(
                        context,
                        viewState,
                        chromeEnabled,
                        subtitle,
                        showStale:
                            directoryState == AdminUserDirectoryState.failed &&
                            AdminUserDirectory.instance.hasLiveSnapshot,
                      ),
                    ),
                  ),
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
              if (!_split) return listArea;
              final selected = _selected;
              return Row(
                key: const ValueKey('admin-users-split'),
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(flex: 2, child: listArea),
                  Expanded(
                    flex: 3,
                    child: selected == null
                        ? const _PickUserPlaceholder()
                        : KeyedSubtree(
                            key: ValueKey('admin-user-pane-${selected.userId}'),
                            child: widget.detailsPaneBuilder!(
                              selected,
                              () => setState(() => _selected = null),
                            ),
                          ),
                  ),
                ],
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
    String subtitle, {
    required bool showStale,
  }) {
    return switch (viewState) {
      AdminUserManagementViewState.loading => const _LoadingSkeleton(),
      AdminUserManagementViewState.loaded => Padding(
        padding: EdgeInsets.only(
          top: AdminScaffold.contentPadding(context).top,
        ),
        child: SearchFilterList.builder(
          headerBuilder: (compact) => _FilterChrome(
            compact: compact,
            subtitle: subtitle,
            controller: _searchController,
            filter: _filter,
            enabled: true,
            onQueryChanged: (q) => setState(() => _query = q),
            onFilterSelected: (f) => setState(() => _filter = f),
            results: (term) => [
              for (final item in AdminSession.instance.visibleUsers(
                AdminUserDirectory.instance.users.value,
              ))
                if (_filter.matches(item) && item.matchesSearch(term))
                  FocusedSearchResult(
                    title: item.name,
                    subtitle: item.userId,
                    onSelected: _openDetails == null
                        ? null
                        : () => _openDetails!(item),
                  ),
            ],
          ),
          child: Column(
            children: [
              if (showStale)
                const Padding(
                  padding: EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    0,
                    AppSpacing.md,
                    AppSpacing.sm,
                  ),
                  child: Text(
                    'Showing previously confirmed user data. Refresh failed.',
                  ),
                ),
              Expanded(
                child: ValueListenableBuilder<List<AdminUserItem>>(
                  valueListenable: AdminUserDirectory.instance.users,
                  builder: (context, users, _) {
                    return _UserList(
                      users: AdminSession.instance.visibleUsers(users),
                      query: _query,
                      filter: _filter,
                      onClearFilters: _clearFilters,
                      onToggleActive: _toggleActive,
                      onDelete: _deleteUser,
                      canDeactivate: AdminSession.instance.canDeactivateUsers,
                      canDelete: AdminSession.instance.isSuperAdmin,
                      onOpenUserDetails: _openDetails,
                      selectedUserId: _split ? _selected?.userId : null,
                    );
                  },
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
            subtitle: subtitle,
            controller: _searchController,
            filter: _filter,
            enabled: chromeEnabled,
            onQueryChanged: chromeEnabled
                ? (q) => setState(() => _query = q)
                : null,
            onFilterSelected: chromeEnabled
                ? (f) => setState(() => _filter = f)
                : null,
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
                  title: 'No Users',
                  message: showStale
                      ? 'The last confirmed user list was empty. The latest '
                            'refresh failed.'
                      : 'Platform users will appear here once accounts '
                            'are available.',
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
                  title: 'No Results',
                  message: 'No users match the current search or filters.',
                  primaryActionLabel: 'Clear Filters',
                  onPrimaryAction: _clearFilters,
                ),
              ),
              AdminUserManagementViewState.offline => Padding(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: AppStateMessage(
                  icon: AppIcons.offline,
                  badgeColor: AppColors.error,
                  title: 'You\'re offline',
                  message: 'Check your connection and retry loading users.',
                  primaryActionLabel: 'Retry connection',
                  onPrimaryAction: _retry,
                  primaryActionColor: AppColors.error,
                ),
              ),
              AdminUserManagementViewState.error => Padding(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: AppStateMessage(
                  icon: AppIcons.warning,
                  badgeColor: AppColors.error,
                  title: 'Unable to Load Users',
                  message:
                      'The user management service could not return '
                      'account data right now.',
                  primaryActionLabel: 'Retry',
                  onPrimaryAction: _retry,
                  primaryActionColor: AppColors.error,
                ),
              ),
              AdminUserManagementViewState.unauthorized => Padding(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: const AppStateMessage(
                  icon: AppIcons.permissionDenied,
                  badgeColor: AppColors.error,
                  title: 'Unauthorized Access',
                  message:
                      'Administrative privileges are required to manage '
                      'users.',
                ),
              ),
            },
          ),
        ],
      ),
    };
  }
}

// ---------------------------------------------------------------------------
// Filter chrome — title/subtitle + search field + status chips
// ---------------------------------------------------------------------------

class _FilterChrome extends StatelessWidget {
  const _FilterChrome({
    required this.subtitle,
    required this.controller,
    required this.filter,
    required this.enabled,
    this.compact = false,
    this.results = emptySearchResults,
    this.onQueryChanged,
    this.onFilterSelected,
  });

  final String subtitle;
  final TextEditingController controller;
  final AdminUserFilter filter;
  final bool enabled;
  final ValueChanged<String>? onQueryChanged;
  final ValueChanged<AdminUserFilter>? onFilterSelected;

  final bool compact;
  final FocusedSearchResultsBuilder results;
  @override
  Widget build(BuildContext context) => SearchFilterHeader(
    screenKey: 'admin-users',
    hintText: 'Search users',
    query: controller.text,
    enabled: enabled,
    compact: compact,
    results: results,
    onQueryChanged: (value) {
      controller.text = value;
      onQueryChanged?.call(value);
    },
    intro: Text(subtitle, style: Theme.of(context).textTheme.bodyMedium),
    filters: SizedBox(
      height: 48,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: AdminUserFilter.values.length,
        separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.xs),
        itemBuilder: (context, index) {
          final option = AdminUserFilter.values[index];
          return CivicFilterChip(
            label: option.label,
            selected: option == filter,
            onTap: enabled ? () => onFilterSelected?.call(option) : null,
          );
        },
      ),
    ),
  );
}

// ---------------------------------------------------------------------------
// User list
// ---------------------------------------------------------------------------

class _UserList extends StatelessWidget {
  const _UserList({
    required this.users,
    required this.query,
    required this.filter,
    required this.onClearFilters,
    required this.onToggleActive,
    required this.onDelete,
    required this.canDeactivate,
    required this.canDelete,
    this.onOpenUserDetails,
    this.selectedUserId,
  });

  final List<AdminUserItem> users;

  /// The user open in the wide split's pane, highlighted in the list.
  final String? selectedUserId;
  final String query;
  final AdminUserFilter filter;
  final VoidCallback onClearFilters;
  final ValueChanged<AdminUserItem> onToggleActive;
  final ValueChanged<AdminUserItem> onDelete;
  final bool canDeactivate;
  final bool canDelete;
  final ValueChanged<AdminUserItem>? onOpenUserDetails;

  @override
  Widget build(BuildContext context) {
    // The full scaffold contentPadding, not just the raw safe-area inset —
    // this list sits behind the floating bottom nav (AdminScaffold stacks
    // it on top via Align, not a Column sibling that would push content
    // out of the way), so the bottom padding has to reserve the nav bar's
    // own height too or the last card ends up tucked behind it.
    final bottomInset = AdminScaffold.contentPadding(context).bottom;
    final filtered = users
        .where((u) => filter.matches(u) && u.matchesSearch(query))
        .toList();
    // Distinguish "nothing here at all" (an assembly Admin whose assembly
    // has no accounts provisioned yet) from "your search/filter excluded
    // everyone" — the generic filter-mismatch copy reads as broken when
    // the real reason is there was never anything to filter.
    final scopeIsEmpty = users.isEmpty;

    return ListView(
      // Stays draggable even when a short/filtered list fits the viewport
      // — otherwise pull-to-refresh silently wouldn't trigger.
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.fromLTRB(
        AppSpacing.md,
        0,
        AppSpacing.md,
        bottomInset + AppSpacing.xl,
      ),
      children: [
        if (scopeIsEmpty)
          const _NoAccountsInScopeHint()
        else if (filtered.isEmpty)
          _InlineEmptyHint(onClear: onClearFilters)
        else
          AdminCardGrid(
            children: [
              for (final user in filtered)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: _UserCard(
                    user: user,
                    selected: user.userId == selectedUserId,
                    onToggleActive: () => onToggleActive(user),
                    onDelete: () => onDelete(user),
                    canDeactivate:
                        canDeactivate &&
                        !AdminUserDirectory.instance.isOwnAccount(user),
                    canDelete:
                        canDelete &&
                        user.apiRecordId !=
                            AdminUserDirectory.instance.currentApiUserId,
                    onOpenDetails: onOpenUserDetails == null
                        ? null
                        : () => onOpenUserDetails!(user),
                  ),
                ),
            ],
          ),
      ],
    );
  }
}

/// Fills the wide split's details pane until a user is picked.
class _PickUserPlaceholder extends StatelessWidget {
  const _PickUserPlaceholder();

  @override
  Widget build(BuildContext context) {
    final inset = AdminScaffold.contentPadding(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.md,
        inset.top,
        AppSpacing.md,
        inset.bottom + AppSpacing.md,
      ),
      child: const AppStateMessage(
        icon: AppIcons.team,
        badgeColor: AppColors.primary,
        title: 'Pick a user',
        message: 'Their account details and access open here.',
        bordered: true,
      ),
    );
  }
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

class _InlineEmptyHint extends StatelessWidget {
  const _InlineEmptyHint({required this.onClear});

  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
      child: Column(
        children: [
          Icon(
            AppIcons.noFilterMatch,
            size: AppIconSize.lg,
            color: colorScheme.onSurfaceVariant,
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'No users match your search or filter.',
            style: textTheme.bodyMedium,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.xs),
          TextButton(onPressed: onClear, child: const Text('Clear')),
        ],
      ),
    );
  }
}

class _UserCard extends StatelessWidget {
  const _UserCard({
    required this.user,
    required this.onToggleActive,
    required this.onDelete,
    required this.canDeactivate,
    required this.canDelete,
    this.onOpenDetails,
    this.selected = false,
  });

  final AdminUserItem user;
  final bool selected;
  final VoidCallback onToggleActive;
  final VoidCallback onDelete;

  /// Whether the current session can deactivate/reactivate accounts at all
  /// — an assembly Admin can't ([AdminSession.canDeactivateUsers]), so the
  /// kebab menu is omitted entirely rather than shown with nothing to
  /// select, matching "every widget should serve a purpose."
  final bool canDeactivate;
  final bool canDelete;
  final VoidCallback? onOpenDetails;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;
    final deactivated = user.status == AdminUserStatus.inactive;

    return GlassCard(
      // The whole card opens User Details — replaces the approved frame's
      // separate "Administrative actions" footer row (divider and all),
      // which didn't actually say anything a plain chevron doesn't already
      // say, and just added a second, redundant "tap for more" affordance
      // alongside the kebab menu's own. One tap target for details, one for
      // the quick inline action — not two competing for the same job.
      onTap: onOpenDetails,
      border: selected
          ? Border.all(color: AppColors.primary, width: 1.5)
          : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                radius: AppIconSize.lg / 2,
                backgroundColor: AppColors.primary.withValues(alpha: 0.12),
                child: Text(
                  user.initials,
                  style: textTheme.titleSmall?.copyWith(
                    color: AppSemanticColors.of(context).actionText,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      user.name,
                      style: textTheme.titleSmall,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      user.phone,
                      style: textTheme.bodySmall,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              if (canDeactivate || canDelete)
                KebabMenuButton<void>(
                  iconColor: colorScheme.onSurfaceVariant,
                  itemBuilder: (context) => [
                    PopupMenuItem(
                      onTap: onToggleActive,
                      child: Text(
                        deactivated
                            ? 'Reactivate account'
                            : 'Deactivate account',
                      ),
                    ),
                    if (canDelete)
                      PopupMenuItem(
                        onTap: onDelete,
                        child: const Text('Delete account permanently'),
                      ),
                  ],
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              // Role is a stable identity attribute, not a status — shown
              // as plain icon+text rather than a second colored pill, so
              // the one pill that's left (Account Status) actually reads
              // as "this can change" instead of getting lost among
              // several same-looking badges.
              Icon(
                user.role.icon,
                size: AppIconSize.sm,
                color: colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  user.role.label,
                  style: textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              _Pill(label: user.status.label, color: user.status.color),
            ],
          ),
        ],
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: 2,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: AppRadius.allXl,
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(color: color),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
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
    final chromeInset = AdminScaffold.contentPadding(context);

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
        block(height: 24, width: 200),
        const SizedBox(height: AppSpacing.sm),
        block(height: 16, width: 260),
        const SizedBox(height: AppSpacing.md),
        block(height: 48, radius: 12),
        const SizedBox(height: AppSpacing.md),
        Row(
          children: [
            block(width: 56, height: 32, radius: 20),
            const SizedBox(width: AppSpacing.xs),
            block(width: 80, height: 32, radius: 20),
            const SizedBox(width: AppSpacing.xs),
            block(width: 64, height: 32, radius: 20),
            const SizedBox(width: AppSpacing.xs),
            block(width: 80, height: 32, radius: 20),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        for (var i = 0; i < 6; i++) ...[
          block(height: 64, radius: 12),
          const SizedBox(height: AppSpacing.sm),
        ],
      ],
    );
  }
}
