import 'package:civic_voice/core/theme/app_theme.dart';
import 'package:civic_voice/features/admin/screens/admin_role_management_screen.dart';
import 'package:civic_voice/features/admin/services/admin_resource.dart';
import 'package:civic_voice/widgets/list_detail_layout.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// What GET /api/admin/roles answers.
Map<String, dynamic> rolesFixture({bool deactivate = false}) => {
  'editable': false,
  'assemblyAdminPowers': [
    {
      'id': 'deactivateStaff',
      'title': 'Switch staff on or off',
      'label': 'Switch local staff accounts on or off',
      'on': deactivate,
    },
  ],
  'tiers': [
    {
      'id': 'superAdmin',
      'label': 'Super Admin',
      'scope': 'National administration',
      'description': 'Manages staff accounts.',
    },
    {
      'id': 'admin',
      'label': 'Assembly Admin',
      'scope': 'Assigned region and assembly',
      'description': 'Manages day-to-day work.',
    },
  ],
  'permissions': [
    {
      'id': 'delete',
      'label': 'Delete accounts',
      'superAdmin': 'Allowed with safeguards; cannot delete yourself',
      'admin': 'Not allowed',
    },
    {
      'id': 'export',
      'label': 'Export reports',
      'superAdmin': 'Not available yet',
      'admin': 'Not available yet',
    },
  ],
};

AdminResource<AdminRoles> source(
  Future<Map<String, dynamic>> Function() answer,
) => AdminResource(
  owner: () => 'owner',
  credential: () async => 'token',
  fetch: (_) => answer(),
  parse: parseAdminRoles,
);

void main() {
  Future<void> pump(
    WidgetTester tester,
    Size size, {
    Future<Map<String, dynamic>> Function()? answer,
    Future<Map<String, dynamic>> Function(Map<String, bool>)? save,
    bool allowed = true,
    double text = 1,
    VoidCallback? onUsers,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(text)),
          child: child!,
        ),
        home: AdminRoleManagementScreen(
          allowed: allowed,
          source: source(answer ?? () async => rolesFixture()),
          savePowers: save,
          onNavigateToUsers: onUsers,
          onNavigateToActivity: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('a phone shows both levels with the server\'s own words', (
    tester,
  ) async {
    var users = 0;
    await pump(tester, const Size(390, 2400), onUsers: () => users++);
    expect(find.text('Super Admin'), findsOneWidget);
    expect(find.text('Assembly Admin'), findsOneWidget);
    expect(find.text('Delete accounts'), findsNWidgets(2));
    expect(find.text('Not allowed'), findsOneWidget);
    // Nobody can export yet, and the page says so.
    expect(find.text('Not available yet'), findsNWidgets(2));
    expect(find.textContaining('These permissions are fixed'), findsNothing);
    await tester.tap(find.text('Manage user access'));
    expect(users, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('wide screens open one level beside the list', (tester) async {
    await pump(tester, const Size(1440, 900));
    expect(find.byType(ListDetailLayout), findsOneWidget);
    expect(find.text('Assembly Admin powers'), findsNothing);
    await tester.tap(find.text('Assembly Admin'));
    await tester.pumpAndSettle();
    expect(find.text('Not allowed'), findsOneWidget);
    expect(find.text('Assembly Admin powers'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a changed switch is still changed after looking elsewhere', (
    tester,
  ) async {
    await pump(
      tester,
      const Size(1440, 900),
      save: (_) async => rolesFixture(deactivate: true),
    );
    await tester.tap(find.text('Assembly Admin'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'ALLOW');
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Allow'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Super Admin').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Assembly Admin'));
    await tester.pumpAndSettle();
    expect(tester.widget<Switch>(find.byType(Switch)).value, isTrue);
  });

  testWidgets('a failed or strange answer shows no permissions', (
    tester,
  ) async {
    var calls = 0;
    await pump(
      tester,
      const Size(390, 844),
      answer: () async =>
          calls++ == 0 ? {...rolesFixture(), 'tiers': []} : rolesFixture(),
    );
    expect(find.text('Unable to load roles'), findsOneWidget);
    expect(find.text('Delete accounts'), findsNothing);
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('Super Admin'), findsOneWidget);
  });

  testWidgets('an Assembly Admin is refused before anything is read', (
    tester,
  ) async {
    var calls = 0;
    await pump(
      tester,
      const Size(390, 844),
      allowed: false,
      answer: () async {
        calls++;
        return rolesFixture();
      },
    );
    expect(find.text('Super Admin access required'), findsOneWidget);
    expect(calls, 0);
  });

  testWidgets('stays readable on a small phone at large text', (tester) async {
    await pump(tester, const Size(320, 700), text: 1.6);
    expect(tester.takeException(), isNull);
  });
}
