import 'package:civic_voice/core/widgets/press_scale.dart';
import 'package:flutter/material.dart';

import '../../../utils/civic_date.dart';

import '../../../widgets/busy_indicator.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/ghana_refresh_indicator.dart';
import '../../../models/app_role.dart';
import '../../../models/assembly.dart';
import '../../../models/region.dart';
import '../../../services/api_client.dart';
import '../../../widgets/app_dropdown_field.dart';
import '../../../widgets/app_state_message.dart';
import '../../../widgets/compact_records.dart';
import '../../../widgets/confirm_dialog.dart';
import '../../../widgets/kebab_menu_button.dart';
import '../../../widgets/record_page.dart';
import '../../../widgets/role_sidebar.dart';
import '../models/admin_role_management_data.dart';
import '../models/admin_user_management_data.dart';
import '../services/admin_session.dart';
import '../services/admin_user_directory.dart';
import '../widgets/admin_scaffold.dart';
import '../widgets/region_assembly_picker.dart';
import '../../../services/screen_privacy_service.dart';
import '../../../widgets/app_message.dart';

/// ADM-003 User Details (Figma 67:171): who the account belongs to, what it
/// may open, and its set-password link. A page on phones, the pane beside the
/// user list on wide screens.
///
/// "Role" decides which module the account opens. A System Administrator also
/// has an [AdminTier], so Admin and Super Admin stay separate choices.
enum AdminUserDetailsViewState { loading, loaded, offline, error, unauthorized }

enum AccountEditState { none, unsaved, saving }

/// Tells the user list what would be lost by opening another account.
class AccountEditNotification extends Notification {
  const AccountEditNotification(this.state);

  final AccountEditState state;
}

Future<bool> confirmDiscardAccess(BuildContext context, String name) =>
    showConfirmDialog(
      context,
      title: 'Discard changes?',
      message: "Unsaved changes to $name's account will be lost.",
      confirmLabel: 'Discard',
      destructive: true,
    );

class AdminUserDetailsScreen extends StatefulWidget {
  const AdminUserDetailsScreen({
    super.key,
    required this.user,
    this.initialState = AdminUserDetailsViewState.loaded,
    this.onNavigateToDashboard,
    this.onNavigateToUsers,
    this.onBack,
    this.onNavigateToRoles,
    this.onNavigateToSettings,
    this.onNavigateToActivity,
    this.onNavigateToMaintenanceTeams,
    this.onOpenProfile,
    this.onNotificationsTap,
    this.onSaveChanges,
    this.embedded = false,
  });

  final AdminUserItem user;

  /// Renders only the details body, with no [AdminScaffold], so the screen
  /// can sit beside the user list on wide layouts.
  final bool embedded;
  final AdminUserDetailsViewState initialState;

  final VoidCallback? onNavigateToDashboard;

  final VoidCallback? onNavigateToUsers;

  /// Back to where the account was opened from. [onNavigateToUsers] without it.
  final VoidCallback? onBack;

  /// Opens ADM-004 Role Management via [AdminScaffold]'s drawer.
  final VoidCallback? onNavigateToRoles;
  final VoidCallback? onNavigateToSettings;

  final VoidCallback? onNavigateToActivity;
  final VoidCallback? onNavigateToMaintenanceTeams;
  final VoidCallback? onOpenProfile;
  final VoidCallback? onNotificationsTap;

  /// Receives the confirmed server record after a successful save.
  final ValueChanged<AdminUserItem>? onSaveChanges;

  @override
  State<AdminUserDetailsScreen> createState() => _AdminUserDetailsScreenState();
}

class _AdminUserDetailsScreenState extends State<AdminUserDetailsScreen>
    with SecureScreenMixin {
  late AdminUserDetailsViewState _state = widget.initialState;
  late AdminUserItem _user = widget.user;
  late AppRole _role = widget.user.role;
  late AdminUserStatus _status = widget.user.status;
  late AdminTier? _tier = widget.user.adminTier;
  late Region? _region = widget.user.region;
  late Assembly? _assembly = widget.user.assembly;
  bool _showSuccess = false;
  bool _saving = false;
  bool _reloading = false;
  bool _needsReload = false;
  bool _missingUser = false;
  bool _sendingLink = false;
  bool _deleting = false;
  bool _leaving = false;
  String? _feedback;

  @override
  void didUpdateWidget(AdminUserDetailsScreen old) {
    super.didUpdateWidget(old);
    // The list was read again. Someone else's change shows here too.
    if (!identical(old.user, widget.user) && !_saving && !_reloading) {
      _useRecord(widget.user, keepDraft: _dirty);
    }
  }

  /// Applies [change] and tells the list what is unsaved.
  void _update(VoidCallback change) {
    setState(change);
    AccountEditNotification(
      _saving || _deleting
          ? AccountEditState.saving
          : _dirty
          ? AccountEditState.unsaved
          : AccountEditState.none,
    ).dispatch(context);
  }

  /// Resend link (Franz, Dec 22): staff accounts that are on, never your own,
  /// and only against the live API (a preview record has nothing to send to).
  bool _canSendLink(bool ownAccount) =>
      !ownAccount &&
      _canReload &&
      _user.role != AppRole.citizen &&
      _user.status == AdminUserStatus.active &&
      _user.phone.startsWith('+');

  Future<void> _sendLink() async {
    final directory = AdminUserDirectory.instance;
    if (_sendingLink || _saving || directory.isOwnAccount(_user)) return;
    final user = _user;
    final confirmed = await showConfirmDialog(
      context,
      title: 'Send a new set-password link?',
      message:
          '${user.name} gets a new link by SMS at ${user.phone}. Any earlier '
          'link stops working.',
      confirmLabel: 'Send link',
    );
    if (!confirmed || !mounted) return;
    final generation = directory.sessionGeneration;
    setState(() => _sendingLink = true);
    var sent = false;
    String message;
    try {
      await directory.sendPasswordLink(user);
      sent = true;
      message =
          'New link sent to ${user.name}. Any earlier link no longer works.';
    } catch (error) {
      message = error is ApiException && error.statusCode == 502
          ? 'The SMS could not be sent. Try again.'
          : 'The link could not be sent. Check your connection and try again.';
    }
    if (!mounted || !directory.isSessionGenerationCurrent(generation)) return;
    setState(() => _sendingLink = false);
    showAppMessage(
      context,
      message,
      tone: sent ? AppMessageTone.success : AppMessageTone.error,
    );
  }

  bool get _dirty =>
      (_role, _status, _tier, _region, _assembly) != _access(_user);

  /// "Role": "Municipal Officer to Ministry Supervisor", for the confirmation.
  Map<String, String> get _changes {
    final (role, status, tier, region, assembly) = _access(_user);
    final changes = <String, String>{};
    void add(String label, String? from, String? to) {
      if (from == to) return;
      changes[label] = to == null
          ? 'None'
          : from == null
          ? to
          : '$from to $to';
    }

    add('Role', role.label, _role.label);
    add('Admin level', tier?.label, _tier?.label);
    add('Region', region?.label, _region?.label);
    add('Assembly', assembly?.fullName, _assembly?.fullName);
    add('Status', status.label, _status.label);
    return changes;
  }

  void _touched() {
    _showSuccess = false;
    if (!_needsReload) _feedback = null;
  }

  /// Drops the assembly when the chosen access has none, and brings the saved
  /// one back when the choice returns to the saved role and tier. Without
  /// that, undoing a role change would still count as an edit.
  void _syncScope() {
    if (!AdminUserItem.roleRequiresAssembly(_role, _tier)) {
      _region = null;
      _assembly = null;
    } else if (_region == null &&
        _role == _user.role &&
        _tier == _user.adminTier) {
      _region = _user.region;
      _assembly = _user.assembly;
    }
  }

  bool get _canReload =>
      _user.apiId != null && AdminUserDirectory.instance.canRefresh;

  (AppRole, AdminUserStatus, AdminTier?, Region?, Assembly?) _access(
    AdminUserItem user,
  ) => (user.role, user.status, user.adminTier, user.region, user.assembly);

  void _useRecord(AdminUserItem user, {bool keepDraft = false}) {
    if (!keepDraft || _access(_user) != _access(user)) {
      _role = user.role;
      _status = user.status;
      _tier = user.adminTier;
      _region = user.region;
      _assembly = user.assembly;
    }
    _user = user;
  }

  Future<void> _reload() async {
    if (!_canReload || _saving || _reloading) return;
    final directory = AdminUserDirectory.instance;
    final generation = directory.sessionGeneration;
    setState(() => _reloading = true);
    try {
      final user = await directory.reloadUser(_user.apiRecordId);
      if (!mounted || !directory.isSessionGenerationCurrent(generation)) return;
      setState(() {
        _missingUser = user == null;
        _state = user == null
            ? AdminUserDetailsViewState.error
            : AdminUserDetailsViewState.loaded;
        if (user != null) _useRecord(user, keepDraft: _dirty);
        _showSuccess = false;
        _feedback = null;
        _needsReload = false;
      });
    } catch (error) {
      if (!mounted || !directory.isSessionGenerationCurrent(generation)) return;
      final status = error is ApiException ? error.statusCode : null;
      setState(() {
        if (status == 401 || status == 403) {
          _state = AdminUserDetailsViewState.unauthorized;
        } else if (_state == AdminUserDetailsViewState.loaded) {
          _feedback = 'Could not reload the account. Try again.';
          _needsReload = true;
        } else {
          _state = status == 0
              ? AdminUserDetailsViewState.offline
              : AdminUserDetailsViewState.error;
        }
      });
    } finally {
      if (mounted && directory.isSessionGenerationCurrent(generation)) {
        setState(() => _reloading = false);
      }
    }
  }

  /// Leaves through [go], asking first when something would be lost.
  Future<void> _leave(VoidCallback? go) async {
    if (go == null || _saving || _deleting) return;
    if (_dirty) {
      final discard = await confirmDiscardAccess(context, _user.name);
      if (!discard || !mounted) return;
    }
    setState(() => _leaving = true);
    // Lets PopScope see that leaving is fine now.
    await WidgetsBinding.instance.endOfFrame;
    if (mounted) go();
  }

  VoidCallback? _tab(VoidCallback? go) => go == null ? null : () => _leave(go);

  VoidCallback? get _back =>
      widget.onBack ??
      widget.onNavigateToUsers ??
      (Navigator.of(context).canPop()
          ? () => Navigator.of(context).pop()
          : null);

  Future<void> _delete() async {
    final directory = AdminUserDirectory.instance;
    if (_saving || _deleting || !_canDelete) return;
    final user = _user;
    final confirmed = await showConfirmDialog(
      context,
      title: 'Delete this account permanently?',
      message:
          "${user.name}'s account and the reports they own will be deleted. "
          "This can't be undone.",
      confirmLabel: 'Delete account',
      destructive: true,
      confirmWord: 'DELETE',
    );
    if (!confirmed || !mounted) return;
    final generation = directory.sessionGeneration;
    // Beside the list this pane leaves with the row, before the message.
    final app = Navigator.of(context, rootNavigator: true).context;
    _update(() {
      _deleting = true;
      _feedback = null;
    });
    try {
      await directory.deleteOnServer(user);
    } catch (_) {
      if (!mounted || !directory.isSessionGenerationCurrent(generation)) return;
      _update(() => _deleting = false);
      showAppMessage(
        context,
        'Could not delete this account.',
        tone: AppMessageTone.error,
      );
      return;
    }
    if (!directory.isSessionGenerationCurrent(generation)) return;
    if (app.mounted) {
      showAppMessage(
        app,
        "${user.name}'s account was deleted.",
        tone: AppMessageTone.success,
      );
    }
    // Beside the list the pane is already gone with the row.
    if (!mounted || widget.embedded) return;
    setState(() => _leaving = true);
    await WidgetsBinding.instance.endOfFrame;
    if (mounted) _back?.call();
  }

  bool get _canDelete =>
      AdminSession.instance.isSuperAdmin &&
      !AdminUserDirectory.instance.isOwnAccount(_user);

  Future<void> _save() async {
    final directory = AdminUserDirectory.instance;
    if (_saving ||
        _reloading ||
        _needsReload ||
        _deleting ||
        !_dirty ||
        directory.isOwnAccount(_user)) {
      return;
    }
    if (AdminUserItem.roleRequiresAssembly(_role, _tier) &&
        (_region == null || _assembly == null)) {
      setState(() => _feedback = 'Select a region and assembly before saving.');
      return;
    }
    final generation = directory.sessionGeneration;
    final session = AdminSession.instance;
    // A session that can't edit roles/deactivate accounts never changed
    // _role/_status in the first place (their dropdowns render read-only —
    // see _DetailsForm), so these effectively no-op for that session but
    // stay here as a second guarantee against a stale/replayed save.
    final effectiveRole = session.canEditUserRoles ? _role : _user.role;
    final effectiveStatus = session.canDeactivateUsers ? _status : _user.status;
    final switchedOff =
        effectiveStatus == AdminUserStatus.inactive &&
        _user.status != AdminUserStatus.inactive;
    final confirmed = await showConfirmDialog(
      context,
      title: 'Save access changes?',
      changes: _changes,
      message: switchedOff
          ? '${_user.name} loses access straight away.'
          : _user.name,
      confirmLabel: 'Save changes',
      destructive: effectiveRole != _user.role || switchedOff,
    );
    if (!confirmed ||
        !mounted ||
        _reloading ||
        _needsReload ||
        !directory.isSessionGenerationCurrent(generation)) {
      return;
    }

    final updated = _user.copyWith(
      role: effectiveRole,
      status: effectiveStatus,
      adminTier: effectiveRole == AppRole.systemAdministrator
          ? (_tier ?? AdminTier.admin)
          : null,
      region: AdminUserItem.roleRequiresAssembly(effectiveRole, _tier)
          ? _region
          : null,
      assembly: AdminUserItem.roleRequiresAssembly(effectiveRole, _tier)
          ? _assembly
          : null,
    );
    _update(() {
      _saving = true;
      _feedback = null;
      _showSuccess = false;
    });
    final AdminUserItem saved;
    try {
      saved = await directory.saveOnServer(updated);
    } catch (error) {
      if (!mounted || !directory.isSessionGenerationCurrent(generation)) return;
      final status = error is ApiException ? error.statusCode : null;
      final leadConflict =
          error is ApiException &&
          status == 409 &&
          error.message.startsWith('Reassign the lead for ');
      final rejected =
          status == 400 ||
          status == 401 ||
          status == 403 ||
          status == 422 ||
          leadConflict;
      _update(() {
        _saving = false;
        _needsReload = _canReload && !rejected;
        _feedback = switch (status) {
          409 when leadConflict => error.message,
          401 ||
          403 => 'Your account does not have access to save these changes.',
          400 || 422 =>
            'The account changes were rejected. Check the access settings and try again.',
          409 =>
            'The account update conflicts with another change. Reload its details before trying again.',
          404 => 'This account is no longer available. Reload its details.',
          _ when _needsReload =>
            'The account change could not be confirmed. Reload its details before trying again.',
          _ => 'Could not save changes right now.',
        };
      });
      return;
    }
    if (!mounted || !directory.isSessionGenerationCurrent(generation)) return;
    _update(() {
      _useRecord(saved);
      _saving = false;
      _showSuccess = true;
    });
    widget.onSaveChanges?.call(saved);
  }

  @override
  Widget build(BuildContext context) {
    final ownAccount = AdminUserDirectory.instance.isOwnAccount(_user);
    if (widget.embedded) return _buildBody(context, ownAccount);
    final back = _back;
    return PopScope(
      canPop: _leaving || !(_dirty || _saving || _deleting),
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _leave(back);
      },
      child: AdminScaffold(
        selectedTab: AdminTab.users,
        headerTitle: 'User Details',
        headerAction: _state == AdminUserDetailsViewState.loaded
            ? _menu(context) ?? const SizedBox.shrink()
            : null,
        onBack: _tab(back),
        onNotificationsTap: widget.onNotificationsTap,
        onTabSelected: (tab) => _leave(switch (tab) {
          AdminTab.dashboard => widget.onNavigateToDashboard,
          AdminTab.users => widget.onNavigateToUsers,
          AdminTab.activity => widget.onNavigateToActivity,
          AdminTab.maintenance => widget.onNavigateToMaintenanceTeams,
          AdminTab.settings => widget.onNavigateToSettings,
        }),
        onOpenRoleManagement: widget.onNavigateToRoles,
        onOpenMaintenanceTeams: widget.onNavigateToMaintenanceTeams,
        onOpenProfile: widget.onOpenProfile,
        body: _buildBody(context, ownAccount),
      ),
    );
  }

  Widget? _menu(BuildContext context) => !_canDelete
      ? null
      : KebabMenuButton<void>(
          tooltip: 'Actions for ${_user.name}',
          enabled: !_saving && !_deleting,
          iconColor: Theme.of(context).colorScheme.onSurface,
          itemBuilder: (context) => [
            PopupMenuItem(
              onTap: _delete,
              child: Text(
                'Delete account permanently',
                style: TextStyle(
                  color: AppSemanticColors.of(context).errorText,
                ),
              ),
            ),
          ],
        );

  Widget _buildBody(BuildContext context, bool ownAccount) {
    final body = switch (_state) {
      AdminUserDetailsViewState.loading => const _PageLoading(),
      AdminUserDetailsViewState.loaded => _DetailsForm(
        user: _user,
        role: _role,
        status: _status,
        tier: _tier,
        region: _region,
        assembly: _assembly,
        showSuccess: _showSuccess,
        canEdit:
            !ownAccount &&
            AdminSession.instance.canEditUserRoles &&
            AdminSession.instance.canDeactivateUsers,
        onRoleChanged: (role) => _update(() {
          _role = role;
          _touched();
          if (role == AppRole.systemAdministrator) {
            _tier ??=
                (role == _user.role ? _user.adminTier : null) ??
                AdminTier.admin;
          } else {
            _tier = null;
          }
          _syncScope();
        }),
        onStatusChanged: (status) => _update(() {
          _status = status;
          _touched();
        }),
        onTierChanged: (tier) => _update(() {
          _tier = tier;
          _touched();
          _syncScope();
        }),
        onRegionChanged: (region) => _update(() {
          _region = region;
          _touched();
        }),
        onAssemblyChanged: (assembly) => _update(() {
          _assembly = assembly;
          _touched();
        }),
        onSave: _dirty && !_needsReload ? _save : null,
        menu: RoleSidebar.showsFor(context) ? _menu(context) : null,
        locked: _saving || _deleting || _reloading,
        saving: _saving,
        reloading: _reloading,
        feedback: _feedback,
        onReload: _needsReload ? _reload : null,
        ownAccount: ownAccount,
        onSendLink: _canSendLink(ownAccount) ? _sendLink : null,
        sendingLink: _sendingLink,
      ),
      _ => CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverPadding(
            padding: AdminScaffold.contentPadding(context),
            sliver: SliverFillRemaining(
              hasScrollBody: false,
              child: switch (_state) {
                AdminUserDetailsViewState.offline => AppStateMessage(
                  icon: AppIcons.offline,
                  badgeColor: AppColors.error,
                  title: 'You\'re offline',
                  message: _canReload
                      ? 'Check your connection and try again.'
                      : 'User details cannot be reloaded from this screen while offline.',
                  primaryActionLabel: _canReload ? 'Retry' : null,
                  onPrimaryAction: _reloading ? null : _reload,
                  bordered: true,
                ),
                AdminUserDetailsViewState.error => AppStateMessage(
                  icon: AppIcons.warning,
                  badgeColor: AppColors.error,
                  title: _missingUser
                      ? 'User not found'
                      : 'Unable to load this user',
                  message: _missingUser
                      ? 'This account is no longer available to you.'
                      : _canReload
                      ? 'Check your connection and try again.'
                      : 'Unable to load user details right now. Reloading details is not available from this screen.',
                  primaryActionLabel: _canReload ? 'Retry' : null,
                  onPrimaryAction: _reloading ? null : _reload,
                  bordered: true,
                ),
                AdminUserDetailsViewState.unauthorized => const AppStateMessage(
                  icon: AppIcons.permissionDenied,
                  badgeColor: AppColors.error,
                  title: 'Administrator access required',
                  message:
                      'Your account needs administrator access to view this user.',
                  bordered: true,
                ),
                _ => const SizedBox.shrink(),
              },
            ),
          ),
        ],
      ),
    };
    if (!_canReload ||
        _state == AdminUserDetailsViewState.unauthorized ||
        _state == AdminUserDetailsViewState.loading) {
      return body;
    }
    return GhanaRefreshIndicator(
      onRefresh: _reload,
      topOffset: AdminScaffold.contentPadding(context).top,
      child: body,
    );
  }
}

class _DetailsForm extends StatelessWidget {
  const _DetailsForm({
    required this.user,
    required this.role,
    required this.status,
    required this.tier,
    required this.region,
    required this.assembly,
    required this.showSuccess,
    required this.canEdit,
    required this.onRoleChanged,
    required this.onStatusChanged,
    required this.onTierChanged,
    required this.onRegionChanged,
    required this.onAssemblyChanged,
    required this.onSave,
    required this.saving,
    required this.locked,
    required this.reloading,
    required this.ownAccount,
    required this.sendingLink,
    this.menu,
    this.feedback,
    this.onReload,
    this.onSendLink,
  });

  /// The saved record. The rest is what the form shows.
  final AdminUserItem user;
  final AppRole role;
  final AdminUserStatus status;
  final AdminTier? tier;
  final Region? region;
  final Assembly? assembly;
  final bool showSuccess;

  /// Only a Super Admin changes access, and never their own.
  final bool canEdit;
  final ValueChanged<AppRole> onRoleChanged;
  final ValueChanged<AdminUserStatus> onStatusChanged;
  final ValueChanged<AdminTier> onTierChanged;
  final ValueChanged<Region?> onRegionChanged;
  final ValueChanged<Assembly?> onAssemblyChanged;

  /// Null while nothing differs from the saved record.
  final VoidCallback? onSave;
  final bool saving, locked, reloading, ownAccount;

  /// Beside the name on wide screens.
  final Widget? menu;
  final String? feedback;
  final Future<void> Function()? onReload;

  /// Null hides the Set-password link card.
  final VoidCallback? onSendLink;
  final bool sendingLink;

  @override
  Widget build(BuildContext context) {
    final inset = AdminScaffold.contentPadding(context);
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.fromLTRB(
        AppSpacing.md,
        inset.top +
            (RoleSidebar.showsFor(context)
                ? WideContent.topOf(context)
                : AppSpacing.md),
        AppSpacing.md,
        inset.bottom + AppSpacing.xl,
      ),
      children: [
        RecordPage(
          title: user.name,
          tags: [
            CompactTag(user.roleLabel),
            CompactTag(
              user.status.label,
              tone: user.status == AdminUserStatus.active
                  ? CompactTone.info
                  : CompactTone.warning,
            ),
          ],
          actions: [?menu],
          facts: [
            CompactFact('Phone', user.phone, copyable: true),
            CompactFact('Email', user.email, copyable: true),
            CompactFact('User ID', user.userId, copyable: true),
            CompactFact('Region', user.region?.label),
            CompactFact('Assembly', user.assembly?.fullName),
            CompactFact(
              'Last sign-in',
              user.lastSignIn == null
                  ? null
                  : formatCivicMoment(user.lastSignIn!),
            ),
            CompactFact('Created', formatCivicFullDay(user.accountCreated)),
          ],
          side: [
            if (showSuccess)
              const CompactAlertCard(
                tone: CompactTone.success,
                icon: AppIcons.success,
                title: 'Access updated',
              ),
            _access(context),
          ],
          after: [if (onSendLink != null) _link(context)],
        ),
      ],
    );
  }

  Widget _access(BuildContext context) {
    final muted = Theme.of(context).textTheme.bodySmall?.copyWith(
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    );
    const gap = SizedBox(height: AppSpacing.md);
    final message = feedback;
    return RecordCard(
      title: 'Account access',
      info:
          "A deactivated account can't sign in. Its reports and history stay.",
      infoItems: const [
        'A new role also gives the account a new User ID.',
        'Someone who leads a team has to be replaced as lead before their '
            'role or assembly changes.',
      ],
      children: [
        if (!canEdit)
          Text(
            ownAccount
                ? 'This is your account. Change your details in Profile.'
                : 'Only a Super Admin can change access.',
            style: muted,
          )
        else ...[
          _dropdown<AppRole>(
            'Role',
            role,
            AppRole.values,
            (r) => r.label,
            onRoleChanged,
          ),
          if (role == AppRole.systemAdministrator) ...[
            gap,
            _dropdown<AdminTier>(
              'Admin level',
              tier ?? AdminTier.admin,
              AdminTier.values,
              (t) => t.label,
              onTierChanged,
            ),
          ],
          if (AdminUserItem.roleRequiresAssembly(role, tier)) ...[
            gap,
            IgnorePointer(
              ignoring: locked,
              child: RegionAssemblyPicker(
                region: region,
                assembly: assembly,
                onRegionChanged: onRegionChanged,
                onAssemblyChanged: onAssemblyChanged,
              ),
            ),
          ],
          gap,
          _dropdown<AdminUserStatus>(
            'Status',
            status,
            [
              for (final option in AdminUserStatus.values)
                if (option != AdminUserStatus.review ||
                    user.status == AdminUserStatus.review)
                  option,
            ],
            (s) => s.label,
            onStatusChanged,
          ),
          if (message != null) ...[
            gap,
            Semantics(
              liveRegion: true,
              child: Text(
                message,
                style: TextStyle(
                  color: AppSemanticColors.of(context).errorText,
                ),
              ),
            ),
            if (onReload != null)
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: PressScale(
                  child: TextButton(
                    onPressed: reloading ? null : onReload,
                    child: BusyLabel(
                      busy: reloading,
                      busyLabel: 'Reloading details',
                      child: const Text('Reload details'),
                    ),
                  ),
                ),
              ),
          ],
          gap,
          PressScale(
            child: FilledButton(
              onPressed: locked ? null : onSave,
              child: BusyLabel(
                busy: saving,
                busyLabel: 'Saving changes',
                child: const Text('Save changes'),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _link(BuildContext context) => RecordCard(
    title: 'Set-password link',
    children: [
      Text(
        'Sends a new link by SMS. Any earlier link stops working.',
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      ),
      const SizedBox(height: AppSpacing.md),
      PressScale(
        child: OutlinedButton(
          onPressed: sendingLink || locked ? null : onSendLink,
          child: BusyLabel(
            busy: sendingLink,
            busyLabel: 'Sending link',
            child: const Text('Resend link'),
          ),
        ),
      ),
    ],
  );

  Widget _dropdown<T>(
    String label,
    T value,
    List<T> items,
    String Function(T) itemLabel,
    ValueChanged<T> onChanged,
  ) => AppDropdownField<T>(
    label: label,
    hint: '',
    value: value,
    items: [
      for (final item in items)
        AppDropdownItem(value: item, label: itemLabel(item)),
    ],
    onChanged: locked
        ? null
        : (selected) {
            if (selected != null) onChanged(selected);
          },
  );
}

class _PageLoading extends StatelessWidget {
  const _PageLoading();

  @override
  Widget build(BuildContext context) => Padding(
    padding: AdminScaffold.contentPadding(context),
    child: const GhanaLoadingIndicator(label: 'Loading user…'),
  );
}
