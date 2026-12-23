import 'package:flutter/foundation.dart';

import '../../../models/app_role.dart';
import '../../../models/assembly.dart';
import '../../../models/region.dart';
import '../../../services/mock_auth_service.dart';
import '../models/admin_maintenance_team_data.dart';
import '../models/admin_role_management_data.dart';
import '../models/admin_system_activity_data.dart';
import '../models/admin_user_management_data.dart';
import 'admin_resource.dart';

/// The single place every Admin screen checks "am I allowed to do this" —
/// reads the current mock identity from [MockAuthService] and turns
/// [AdminTier.admin]/[AdminTier.superAdmin] plus a jurisdiction into
/// concrete yes/no answers, so the tier's already-declared permission map
/// (`AdminTier.permissions` — see its own doc comment) actually gates the
/// UI instead of just describing it on the Role Management catalog.
///
/// A [AdminTier.superAdmin] session ("people like us" — national platform
/// controllers) is unrestricted. An [AdminTier.admin] session is scoped to
/// exactly one [Assembly]: it can provision and see only the Municipal
/// Officer and Maintenance Team accounts within that assembly, and can't
/// reassign roles or deactivate/delete accounts at all — matching
/// [AdminTier.admin]'s existing `editUserRoles: false`, `deleteRecords:
/// false` declarations.
///
/// Reads [MockAuthService] fresh on every property access rather than
/// caching — this mirrors real auth-claim reads and means switching test
/// roles/tiers via [TestRoleSelectorScreen] takes effect immediately
/// without this class needing its own invalidation.
class AdminSession {
  AdminSession._(this._owner);

  static final AdminSession instance = AdminSession._(adminRequestKey);

  @visibleForTesting
  factory AdminSession.forTesting(String? Function() owner) =>
      AdminSession._(owner);

  final String? Function() _owner;
  final _identity =
      ValueNotifier<({String owner, String? fullName, String? municipality})?>(
        null,
      );

  Listenable get dashboardIdentityChanges => _identity;

  ({String? fullName, String? municipality})? get dashboardIdentity {
    final identity = _identity.value;
    if (identity == null || identity.owner != _owner()) return null;
    return (fullName: identity.fullName, municipality: identity.municipality);
  }

  void setDashboardIdentity({
    required String fullName,
    required String? municipality,
  }) {
    final owner = _owner();
    if (owner == null) return;
    final name = fullName.trim();
    final label = municipality?.trim();
    _identity.value = (
      owner: owner,
      fullName: name.isEmpty ? null : name,
      municipality: label?.isEmpty == true ? null : label,
    );
  }

  /// The signed-in admin's name, both tiers, for the account initials.
  final accountName = ValueNotifier<String>('');

  void updateDashboardName(String fullName) {
    accountName.value = fullName;
    final identity = dashboardIdentity;
    if (identity != null) {
      setDashboardIdentity(
        fullName: fullName,
        municipality: identity.municipality,
      );
    }
  }

  void clearDashboardIdentity() => _identity.value = null;

  AppRole? get _role => MockAuthService().getCurrentRole();

  AdminTier? get _tier => MockAuthService().getCurrentAdminTier();

  /// True for a [AppRole.systemAdministrator] session holding
  /// [AdminTier.superAdmin] — unrestricted, national. Also true (fail-open,
  /// not fail-closed) when no mock identity is set yet, so screens behave
  /// normally before `MockAuthService.initialize()` has run rather than
  /// looking broken.
  bool get isSuperAdmin =>
      _role != AppRole.systemAdministrator || _tier != AdminTier.admin;

  /// The [Region]/[Assembly] an [AdminTier.admin] session is scoped to —
  /// null for Super Admin (national, no jurisdiction of its own).
  Region? get region =>
      isSuperAdmin ? null : MockAuthService().getCurrentRegion();

  Assembly? get assembly =>
      isSuperAdmin ? null : MockAuthService().getCurrentAssembly();

  /// Roles this session can provision from Create User. Super Admin gets
  /// every admin-provisioned role (citizens self-register, so they're never
  /// in this list either way); an assembly Admin can only staff their own
  /// assembly's day-to-day team.
  List<AppRole> get creatableRoles => isSuperAdmin
      ? const [
          AppRole.systemAdministrator,
          AppRole.ministrySupervisor,
          AppRole.municipalOfficer,
          AppRole.maintenanceTeam,
        ]
      : const [AppRole.municipalOfficer, AppRole.maintenanceTeam];

  bool canCreateRole(AppRole role) => creatableRoles.contains(role);

  /// [AdminTier.admin]'s `editUserRoles: false` — an assembly Admin can see
  /// and support their team, not promote/demote or reassign what module an
  /// account opens.
  bool get canEditUserRoles =>
      isSuperAdmin ||
      AdminTier.admin.permissions[PermissionType.editUserRoles]!;

  /// [AdminTier.admin]'s `deleteRecords: false` extended to account
  /// deactivation — the closest equivalent this app has to a destructive
  /// record change for a user account.
  bool get canDeactivateUsers =>
      isSuperAdmin ||
      AdminTier.admin.permissions[PermissionType.deleteRecords]!;

  bool get canManageTeams => _role == AppRole.systemAdministrator;

  /// The subset of [users] this session is allowed to see. Super Admin sees
  /// every account; an assembly Admin sees only accounts provisioned within
  /// their own [assembly] — including their own account.
  List<AdminUserItem> visibleUsers(List<AdminUserItem> users) {
    if (isSuperAdmin) return users;
    final ownAssembly = assembly;
    if (ownAssembly == null) return const [];
    return [
      for (final user in users)
        if (user.assembly?.name == ownAssembly.name &&
            user.assembly?.region == ownAssembly.region)
          user,
    ];
  }

  /// The subset of [items] this session is allowed to see on System
  /// Activity. Super Admin sees the full national feed, including
  /// platform-wide events with no [ActivityItem.assembly] of their own
  /// (a policy update, a scheduled backup). An assembly Admin sees only
  /// events tied to their own [assembly] — accounts provisioned there,
  /// citizens registering from there — never the platform-wide events,
  /// which aren't their jurisdiction to audit.
  List<ActivityItem> visibleActivity(List<ActivityItem> items) {
    if (isSuperAdmin) return items;
    final ownAssembly = assembly;
    if (ownAssembly == null) return const [];
    return [
      for (final item in items)
        if (item.assembly?.name == ownAssembly.name &&
            item.assembly?.region == ownAssembly.region)
          item,
    ];
  }

  List<MaintenanceTeam> visibleTeams(List<MaintenanceTeam> teams) {
    if (isSuperAdmin) return teams;
    final ownAssembly = assembly;
    if (ownAssembly == null) return const [];
    return [
      for (final team in teams)
        if (_sameAssembly(team.assembly, ownAssembly)) team,
    ];
  }

  bool canManageTeam(MaintenanceTeam team) {
    if (!canManageTeams) return false;
    if (isSuperAdmin) return true;
    final ownAssembly = assembly;
    return ownAssembly != null && _sameAssembly(team.assembly, ownAssembly);
  }

  List<AdminUserItem> eligibleMaintenanceMembers(
    List<AdminUserItem> users,
    Assembly teamAssembly,
  ) {
    return [
      for (final user in users)
        if (user.role == AppRole.maintenanceTeam &&
            user.status == AdminUserStatus.active &&
            user.assembly != null &&
            _sameAssembly(user.assembly!, teamAssembly))
          user,
    ];
  }

  bool _sameAssembly(Assembly a, Assembly b) =>
      a.name == b.name && a.region == b.region;
}
