import 'package:civic_voice/core/theme/app_theme.dart';
import 'package:civic_voice/features/admin/models/admin_user_management_data.dart';
import 'package:civic_voice/features/admin/screens/admin_user_details_screen.dart';
import 'package:civic_voice/features/admin/screens/admin_user_management_screen.dart';
import 'package:civic_voice/features/admin/services/admin_user_directory.dart';
import 'package:flutter/material.dart';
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
    expect(find.text('Pick a user'), findsOneWidget);

    final user = AdminUserDirectory.instance.users.value.first;
    await tester.tap(find.text(user.name).first);
    await tester.pumpAndSettle();

    expect(pushed, isEmpty);
    expect(find.text('Pick a user'), findsNothing);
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
    expect(find.text('Pick a user'), findsNothing);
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
