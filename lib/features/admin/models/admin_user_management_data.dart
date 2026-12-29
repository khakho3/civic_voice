import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../models/app_role.dart';
import '../../../models/assembly.dart';
import '../../../models/ghana_assemblies_data.dart';
import '../../../models/region.dart';
import 'admin_role_management_data.dart';

/// Quick-filter chips — [all]'s the default; [admins]/[staff] split by
/// [AppRole], [inactive] by [AdminUserStatus]. Matches the approved frame's
/// chip row exactly. Citizens fall under neither [admins] nor [staff] (they
/// aren't platform staff) — only [all] and, if flagged, [inactive] surface
/// them.
enum AdminUserFilter {
  all('All'),
  admins('Admins'),
  staff('Staff'),
  inactive('Inactive');

  const AdminUserFilter(this.label);

  final String label;

  static const _staffRoles = {
    AppRole.municipalOfficer,
    AppRole.maintenanceTeam,
    AppRole.ministrySupervisor,
  };

  bool matches(AdminUserItem user) => switch (this) {
    AdminUserFilter.all => true,
    AdminUserFilter.admins => user.role == AppRole.systemAdministrator,
    AdminUserFilter.staff => _staffRoles.contains(user.role),
    AdminUserFilter.inactive => user.status == AdminUserStatus.inactive,
  };
}

/// The Role choices in the user filters. Admins and Staff are the same groups
/// as the chips above the list.
enum AdminUserRoleFilter {
  admins('Admins', {AppRole.systemAdministrator}),
  staff('Staff', AdminUserFilter._staffRoles),
  municipal('Municipal Officers', {AppRole.municipalOfficer}),
  maintenance('Maintenance Teams', {AppRole.maintenanceTeam}),
  ministry('Ministry Supervisors', {AppRole.ministrySupervisor}),
  citizens('Citizens', {AppRole.citizen});

  const AdminUserRoleFilter(this.label, this.roles);

  final String label;
  final Set<AppRole> roles;
}

/// Everything the user list is filtered by. The chips above the list are
/// shortcuts into the same choices, so the two can never disagree.
@immutable
class AdminUserFilters {
  const AdminUserFilters({this.role, this.status, this.region, this.assembly});

  final AdminUserRoleFilter? role;
  final AdminUserStatus? status;
  final Region? region;
  final Assembly? assembly;

  /// The chip that says the same as [role] and [status], if one does.
  AdminUserFilter? get chip => switch ((role, status)) {
    (null, null) => AdminUserFilter.all,
    (AdminUserRoleFilter.admins, null) => AdminUserFilter.admins,
    (AdminUserRoleFilter.staff, null) => AdminUserFilter.staff,
    (null, AdminUserStatus.inactive) => AdminUserFilter.inactive,
    _ => null,
  };

  /// What the Filters button counts: everything no chip already shows.
  int get count => [
    if (chip == null) ...[role, status],
    region,
    assembly,
  ].nonNulls.length;

  bool get isEmpty => role == null && status == null && region == null;

  bool matches(AdminUserItem user) =>
      (role == null || role!.roles.contains(user.role)) &&
      (status == null || user.status == status) &&
      matchesPlace(user);

  bool matchesPlace(AdminUserItem user) =>
      (region == null || user.region == region) &&
      (assembly == null ||
          (user.assembly?.region == assembly!.region &&
              user.assembly?.name == assembly!.name));

  AdminUserFilters withChip(AdminUserFilter chip) => AdminUserFilters(
    role: switch (chip) {
      AdminUserFilter.admins => AdminUserRoleFilter.admins,
      AdminUserFilter.staff => AdminUserRoleFilter.staff,
      _ => null,
    },
    status: chip == AdminUserFilter.inactive ? AdminUserStatus.inactive : null,
    region: region,
    assembly: assembly,
  );

  AdminUserFilters withRole(AdminUserRoleFilter? role) => AdminUserFilters(
    role: role,
    status: status,
    region: region,
    assembly: assembly,
  );

  AdminUserFilters withStatus(AdminUserStatus? status) => AdminUserFilters(
    role: role,
    status: status,
    region: region,
    assembly: assembly,
  );

  AdminUserFilters withPlace(Region? region, Assembly? assembly) =>
      AdminUserFilters(
        role: role,
        status: status,
        region: region,
        assembly: assembly,
      );
}

/// [review] doubles as "new staff account awaiting approval" and "citizen
/// account flagged for review" (e.g. a pattern of false reports) — both are
/// just "an admin needs to look at this account," and inventing a fourth,
/// narrower status for the citizen case wasn't worth the extra complexity.
enum AdminUserStatus {
  active('Active', AppColors.statusResolved),
  review('Review', AppColors.warning),
  inactive('Inactive', AppColors.error);

  const AdminUserStatus(this.label, this.color);

  final String label;
  final Color color;
}

/// One row in the User Management list — also the record ADM-003 User
/// Details drills into, so it carries a few fields (`userId`, sign-in/
/// creation timestamps, `adminTier`) the list cards themselves never
/// display but the detail screen does.
class AdminUserItem {
  const AdminUserItem({
    this.apiId,
    required this.name,
    this.email,
    required this.phone,
    required this.role,
    required this.status,
    required this.userId,
    required this.lastSignIn,
    required this.accountCreated,
    this.adminTier,
    this.region,
    this.assembly,
  });

  final String? apiId;

  final String name;

  /// Not collected on account creation yet — there's no SMTP integration to
  /// send anything to it, so asking for it up front would just be data
  /// collected for its own sake. Existing accounts created before this
  /// still carry one; new ones simply have none until that changes.
  final String? email;
  final String phone;
  final AppRole role;
  final AdminUserStatus status;
  final String userId;
  final DateTime? lastSignIn;
  final DateTime accountCreated;

  /// Only meaningful when [role] is [AppRole.systemAdministrator] — every
  /// other role has no admin-team privilege tier to hold. See
  /// [AdminTier]'s own doc comment for why this exists.
  final AdminTier? adminTier;

  /// The jurisdiction this account is scoped to — required for
  /// [AppRole.municipalOfficer] and [AppRole.maintenanceTeam] accounts
  /// (they act on reports filed within one region), and for a
  /// [AppRole.systemAdministrator] account holding [AdminTier.admin] (one
  /// per assembly — see [roleRequiresAssembly]). Null for
  /// [AppRole.ministrySupervisor] (national-scope) and for
  /// [AppRole.citizen] (citizens aren't region-provisioned; their reports
  /// carry their own region instead).
  final Region? region;

  /// The specific Metropolitan/Municipal/District Assembly this account is
  /// scoped to, one level more specific than [region] — see
  /// [roleRequiresAssembly].
  final Assembly? assembly;

  String get apiRecordId => apiId ?? userId;

  factory AdminUserItem.fromApi(Map<String, dynamic> json) {
    final role = switch (json['role']) {
      'MUNICIPAL' => AppRole.municipalOfficer,
      'MAINTENANCE' => AppRole.maintenanceTeam,
      'MINISTRY' => AppRole.ministrySupervisor,
      'ADMIN' => AppRole.systemAdministrator,
      _ => AppRole.citizen,
    };
    final regionName = json['region'] as String?;
    final region = regionName == null
        ? null
        : Region.values.cast<Region?>().firstWhere(
            (item) => item?.name == regionName,
            orElse: () => null,
          );
    final assemblyName = json['assembly'] as String?;
    final assembly = region == null || assemblyName == null
        ? null
        : ghanaAssemblies[region]?.cast<Assembly?>().firstWhere(
            (item) => item?.name == assemblyName,
            orElse: () => null,
          );
    final tier = json['adminTier'] == 'admin'
        ? AdminTier.admin
        : role == AppRole.systemAdministrator
        ? AdminTier.superAdmin
        : null;
    return AdminUserItem(
      apiId: json['id'] as String,
      name: json['fullName'] as String? ?? 'Unnamed user',
      email: json['email'] as String?,
      phone: json['phone'] as String? ?? '',
      role: role,
      status: json['active'] == false
          ? AdminUserStatus.inactive
          : AdminUserStatus.active,
      userId: json['publicId'] as String? ?? json['id'] as String,
      lastSignIn: null,
      accountCreated:
          DateTime.tryParse(json['createdAt'] as String? ?? '') ??
          DateTime.now(),
      adminTier: tier,
      region: region,
      assembly: assembly,
    );
  }

  /// Whether [role] is one of the two region-scoped staff roles — the
  /// single source of truth [AdminUserItem.copyWith], the details form, and
  /// the create-user form all key off, so "which roles need a region"
  /// only has to be decided in one place.
  static bool roleRequiresRegion(AppRole role) =>
      role == AppRole.municipalOfficer || role == AppRole.maintenanceTeam;

  /// Whether an account of [role] (and, for System Administrator, [tier])
  /// needs an [assembly] — true for the two region-scoped staff roles, and
  /// for a System Administrator holding [AdminTier.admin] (one per
  /// assembly; [AdminTier.superAdmin] is national and needs neither region
  /// nor assembly).
  static bool roleRequiresAssembly(AppRole role, [AdminTier? tier]) =>
      roleRequiresRegion(role) ||
      (role == AppRole.systemAdministrator && tier == AdminTier.admin);

  String get initials {
    final parts = name.trim().split(RegExp(r'\s+'));
    return parts.map((p) => p.isEmpty ? '' : p[0]).take(2).join().toUpperCase();
  }

  /// "System Administrator · Super Admin", or just the role.
  String get roleLabel =>
      adminTier == null ? role.label : '${role.label} · ${adminTier!.label}';

  bool matchesSearch(String query) {
    if (query.isEmpty) return true;
    final q = query.toLowerCase();
    return name.toLowerCase().contains(q) ||
        phone.contains(q) ||
        (email?.toLowerCase().contains(q) ?? false);
  }

  AdminUserItem copyWith({
    AppRole? role,
    AdminUserStatus? status,
    AdminTier? adminTier,
    Region? region,
    Assembly? assembly,
  }) {
    final effectiveRole = role ?? this.role;
    final effectiveTier = effectiveRole == AppRole.systemAdministrator
        ? (adminTier ?? this.adminTier ?? AdminTier.admin)
        : null;
    final needsAssembly = roleRequiresAssembly(effectiveRole, effectiveTier);
    return AdminUserItem(
      apiId: apiId,
      name: name,
      email: email,
      phone: phone,
      role: effectiveRole,
      status: status ?? this.status,
      userId: userId,
      lastSignIn: lastSignIn,
      accountCreated: accountCreated,
      adminTier: effectiveTier,
      region: (roleRequiresRegion(effectiveRole) || needsAssembly)
          ? (region ?? this.region)
          : (role == null ? this.region : null),
      assembly: needsAssembly
          ? (assembly ?? this.assembly)
          : (role == null ? this.assembly : null),
    );
  }
}

/// Placeholder content matching the approved ADM-002 design, used until the
/// Cloud Firestore-backed user service (Issue 05 dependency) is wired up.
///
/// The approved frame's four users carried made-up roles ("Moderator",
/// "Support", "Auditor") that don't correspond to anything in CivicVoice's
/// actual five-role system — replaced with real [AppRole]s. Also adds a
/// Citizen entry: admins don't provision citizen accounts (citizens
/// self-register), but they can still moderate one — flagging or
/// deactivating an account with a pattern of false reports, for instance —
/// so citizens belong in this list even though "Admins"/"Staff" don't
/// claim them.
List<AdminUserItem> mockAdminUsers() {
  final now = DateTime.now();
  return [
    AdminUserItem(
      name: 'Ama Boateng',
      email: 'admin@civicvoice.gov',
      phone: '+233 24 111 2222',
      role: AppRole.systemAdministrator,
      status: AdminUserStatus.inactive,
      userId: 'ADM-000001',
      lastSignIn: DateTime(2025, 12, 2, 16, 5),
      accountCreated: DateTime(2025, 1, 12),
      adminTier: AdminTier.superAdmin,
    ),
    AdminUserItem(
      name: 'Kojo Mensah',
      email: 'kojo.mensah@civicvoice.gov',
      phone: '+233 24 333 4444',
      role: AppRole.municipalOfficer,
      status: AdminUserStatus.active,
      userId: 'MUN-000002',
      lastSignIn: now.subtract(const Duration(hours: 3)),
      accountCreated: DateTime(2025, 2, 3),
      region: Region.greaterAccra,
      assembly: assemblyNamed(Region.greaterAccra, 'Accra'),
    ),
    AdminUserItem(
      name: 'Esi Owusu',
      email: 'esi.owusu@civicvoice.gov',
      phone: '+233 20 555 6666',
      role: AppRole.ministrySupervisor,
      status: AdminUserStatus.review,
      userId: 'MIN-000003',
      lastSignIn: DateTime(2025, 11, 28, 9, 30),
      accountCreated: DateTime(2025, 3, 18),
    ),
    AdminUserItem(
      name: 'Yaw Asare',
      email: 'yaw.asare@civicvoice.gov',
      phone: '+233 27 777 8888',
      role: AppRole.maintenanceTeam,
      status: AdminUserStatus.active,
      userId: 'MNT-000004',
      lastSignIn: now.subtract(const Duration(hours: 8, minutes: 40)),
      accountCreated: DateTime(2025, 1, 12),
      region: Region.ashanti,
      assembly: assemblyNamed(Region.ashanti, 'Kumasi'),
    ),
    AdminUserItem(
      name: 'Kojo Mensah-Boateng',
      email: 'kojo.mensahboateng@civicvoice.gov',
      phone: '+233 27 444 5555',
      role: AppRole.maintenanceTeam,
      status: AdminUserStatus.active,
      userId: 'MNT-000010',
      lastSignIn: now.subtract(const Duration(hours: 3, minutes: 10)),
      accountCreated: DateTime(2025, 4, 22),
      region: Region.ashanti,
      assembly: assemblyNamed(Region.ashanti, 'Kumasi'),
    ),
    AdminUserItem(
      name: 'Kwame Nyarko',
      email: 'kwame.nyarko@example.com',
      phone: '+233 54 999 0000',
      role: AppRole.citizen,
      status: AdminUserStatus.review,
      userId: 'CIT-000005',
      lastSignIn: DateTime(2025, 11, 20, 14, 12),
      accountCreated: DateTime(2025, 6, 9),
    ),
    AdminUserItem(
      name: 'Genevieve Amadapah',
      email: 'genevieve.amadapah@civicvoice.gov',
      phone: '+233 26 222 3333',
      role: AppRole.citizen,
      status: AdminUserStatus.active,
      userId: 'CIT-000006',
      lastSignIn: now.subtract(const Duration(days: 1, hours: 2)),
      accountCreated: DateTime(2025, 7, 22),
    ),
    AdminUserItem(
      name: 'Efua Darko',
      email: 'efua.darko@civicvoice.gov',
      phone: '+233 24 444 5555',
      role: AppRole.systemAdministrator,
      status: AdminUserStatus.active,
      userId: 'ADM-000007',
      lastSignIn: now.subtract(const Duration(hours: 5)),
      accountCreated: DateTime(2025, 4, 14),
      adminTier: AdminTier.admin,
      region: Region.ashanti,
      assembly: assemblyNamed(Region.ashanti, 'Kumasi'),
    ),
  ];
}
