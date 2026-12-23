import 'package:civic_voice/core/theme/app_theme.dart';
import 'package:civic_voice/features/admin/models/admin_user_management_data.dart';
import 'package:civic_voice/features/admin/screens/admin_user_details_screen.dart';
import 'package:civic_voice/features/admin/screens/admin_user_management_screen.dart';
import 'package:civic_voice/features/admin/services/admin_user_directory.dart';
import 'package:civic_voice/features/admin/models/admin_role_management_data.dart';
import 'package:civic_voice/models/app_role.dart';
import 'package:civic_voice/services/mock_auth_service.dart';
import 'package:civic_voice/widgets/app_dropdown_field.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_test/flutter_test.dart';

void _seedUsers() {
  final directory = AdminUserDirectory.instance;
  final users = directory.users.value;
  final state = directory.state.value;
  final loading = directory.loading.value;
  final error = directory.error.value;
  final snapshot = directory.hasLiveSnapshot;
  addTearDown(() {
    directory.users.value = users;
    directory.state.value = state;
    directory.loading.value = loading;
    directory.error.value = error;
    directory.hasLiveSnapshot = snapshot;
  });
  directory.users.value = mockAdminUsers();
  directory.state.value = AdminUserDirectoryState.loaded;
  directory.loading.value = false;
  directory.error.value = null;
  directory.hasLiveSnapshot = true;
}

void _setSize(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Future<List<String>> _pump(
  WidgetTester tester, {
  AdminUserItem? initialSelectedUser,
}) async {
  final pushed = <String>[];
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      home: AdminUserManagementScreen(
        initialSelectedUser: initialSelectedUser,
        onOpenUserDetails: (user) => pushed.add(user.userId),
        detailsPaneBuilder: (user, onClose) => AdminUserDetailsScreen(
          user: user,
          embedded: true,
          onNavigateToUsers: onClose,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return pushed;
}

void main() {
  testWidgets('wide screens open a picked user beside the list', (
    tester,
  ) async {
    _setSize(tester, const Size(1280, 900));
    _seedUsers();
    final pushed = await _pump(tester);

    expect(find.byKey(const ValueKey('admin-users-split')), findsOneWidget);
    // The first account is open from the start.
    final users = AdminUserDirectory.instance.users.value;
    expect(
      find.byKey(ValueKey('admin-user-pane-${users.first.apiRecordId}')),
      findsOneWidget,
    );

    final user = users[1];
    await tester.tap(find.text(user.name).first);
    await tester.pumpAndSettle();

    expect(pushed, isEmpty);
    expect(
      find.byKey(ValueKey('admin-user-pane-${user.userId}')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('a deep link on a wide screen preselects that user', (
    tester,
  ) async {
    _setSize(tester, const Size(1280, 900));
    _seedUsers();
    final user = AdminUserDirectory.instance.users.value[1];
    await _pump(tester, initialSelectedUser: user);

    expect(
      find.byKey(ValueKey('admin-user-pane-${user.userId}')),
      findsOneWidget,
    );
  });

  Future<void> pickStatus(WidgetTester tester, String label) async {
    await tester.tap(find.byType(AppDropdownField<AdminUserStatus>));
    await tester.pumpAndSettle();
    await tester.tap(find.text(label).last);
    await tester.pumpAndSettle();
  }

  testWidgets('opening another account asks before dropping changes', (
    tester,
  ) async {
    _setSize(tester, const Size(1440, 1200));
    _seedUsers();
    final users = AdminUserDirectory.instance.users.value;
    final open = users.firstWhere((u) => u.status == AdminUserStatus.active);
    final other = users.firstWhere((u) => u != open);
    await _pump(tester, initialSelectedUser: open);
    await pickStatus(tester, 'Inactive');

    await tester.tap(find.text(other.name).first);
    await tester.pumpAndSettle();
    expect(find.text('Discard changes?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(
      find.byKey(ValueKey('admin-user-pane-${open.apiRecordId}')),
      findsOneWidget,
    );

    await tester.tap(find.text(other.name).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Discard'));
    await tester.pumpAndSettle();
    expect(
      find.byKey(ValueKey('admin-user-pane-${other.apiRecordId}')),
      findsOneWidget,
    );
  });

  testWidgets('saving lists the changes and stays on the account', (
    tester,
  ) async {
    _setSize(tester, const Size(390, 1600));
    final directory = AdminUserDirectory.instance;
    directory.firebaseAvailableForTesting = true;
    directory.tokenProviderForTesting = () async => 'fixture';
    const record = <String, dynamic>{
      'id': 'fixture',
      'publicId': 'CIT-000001',
      'fullName': 'Fixture Citizen',
      'phone': '+233240000000',
      'role': 'CITIZEN',
      'active': true,
      'createdAt': '2026-11-01T10:00:00Z',
    };
    directory.updateUserForTesting = (_, _, _) async => {
      ...record,
      'active': false,
    };
    addTearDown(() {
      directory.invalidateAndClear();
      directory.firebaseAvailableForTesting = null;
      directory.tokenProviderForTesting = null;
      directory.updateUserForTesting = null;
    });
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: AdminUserDetailsScreen(user: AdminUserItem.fromApi(record)),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('1 Nov 2026'), findsOneWidget);
    await pickStatus(tester, 'Inactive');
    await tester.tap(find.text('Save changes'));
    await tester.pumpAndSettle();
    expect(find.text('Active to Inactive'), findsOneWidget);
    expect(
      find.text('Fixture Citizen loses access straight away.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Save changes').last);
    await tester.pumpAndSettle();
    expect(find.text('Access updated'), findsOneWidget);
    expect(find.byType(AdminUserDetailsScreen), findsOneWidget);
  });

  testWidgets('an account is deleted from its own page, after typing DELETE', (
    tester,
  ) async {
    _setSize(tester, const Size(390, 1600));
    _seedUsers();
    SharedPreferences.setMockInitialValues({});
    await MockAuthService().initialize();
    await MockAuthService().selectRole(
      AppRole.systemAdministrator,
      adminTier: AdminTier.superAdmin,
    );
    addTearDown(() => MockAuthService().clearUser());
    final user = AdminUserDirectory.instance.users.value[1];
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: AdminUserDetailsScreen(user: user),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Actions for ${user.name}'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete account permanently'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'DELETE');
    await tester.pump();
    await tester.tap(find.text('Delete account'));
    await tester.pumpAndSettle();
    // No server here, so nothing may look deleted.
    expect(find.text('Could not delete this account.'), findsOneWidget);
    expect(find.text(user.name), findsWidgets);
  });

  testWidgets('phones keep the full-page details', (tester) async {
    _setSize(tester, const Size(390, 844));
    _seedUsers();
    final pushed = await _pump(tester);

    expect(find.byKey(const ValueKey('admin-users-split')), findsNothing);
    final user = AdminUserDirectory.instance.users.value.first;
    await tester.tap(find.text(user.name).first);
    await tester.pumpAndSettle();
    expect(pushed, [user.userId]);
  });
}
