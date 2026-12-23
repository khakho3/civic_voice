/// What an [AdminTier] may do that the app itself has to know before it shows
/// a control. The server decides; Role Management shows the server's own list.
enum PermissionType { deleteRecords, editUserRoles }

/// The two levels a System Administrator account can hold. [AppRole] decides
/// which module an account opens; this decides what an administrator can do
/// inside Admin.
enum AdminTier {
  admin(
    label: 'Admin',
    permissions: {
      PermissionType.deleteRecords: false,
      PermissionType.editUserRoles: false,
    },
  ),
  superAdmin(
    label: 'Super Admin',
    permissions: {
      PermissionType.deleteRecords: true,
      PermissionType.editUserRoles: true,
    },
  );

  const AdminTier({required this.label, required this.permissions});

  final String label;
  final Map<PermissionType, bool> permissions;
}

/// One admin level as GET /api/admin/roles describes it.
class AdminLevel {
  const AdminLevel({
    required this.id,
    required this.label,
    required this.scope,
    required this.description,
    required this.permissions,
  });

  /// `superAdmin` or `admin`.
  final String id;
  final String label, scope, description;

  /// "Delete accounts": "Not allowed", in the server's order.
  final List<(String, String)> permissions;

  /// Refuses anything but the two known levels, so a changed answer never
  /// shows half a permission list.
  static List<AdminLevel> listFrom(Map<String, dynamic> data) {
    final tiers = data['tiers'], permissions = data['permissions'];
    if (data['editable'] != false ||
        tiers is! List ||
        tiers.length != 2 ||
        permissions is! List ||
        permissions.isEmpty ||
        permissions.length > 30) {
      throw const FormatException('Unexpected roles');
    }
    String text(Object? item, String key) {
      final value = item is Map ? item[key] : null;
      if (value is! String) throw const FormatException('Unexpected roles');
      return value;
    }

    return [
      for (final (index, id) in const ['superAdmin', 'admin'].indexed)
        AdminLevel(
          id: text(tiers[index], 'id') == id
              ? id
              : throw const FormatException('Unexpected roles'),
          label: text(tiers[index], 'label'),
          scope: text(tiers[index], 'scope'),
          description: text(tiers[index], 'description'),
          permissions: [
            for (final item in permissions)
              (text(item, 'label'), text(item, id)),
          ],
        ),
    ];
  }
}
