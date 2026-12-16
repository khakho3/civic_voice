import 'package:civic_voice/core/theme/app_theme.dart';
import 'package:civic_voice/features/admin/screens/admin_profile_screen.dart';
import 'package:civic_voice/features/admin/screens/admin_role_management_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _pump(WidgetTester tester, Size size, Widget screen) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(MaterialApp(theme: AppTheme.light, home: screen));
  await tester.pump();
}

void main() {
  testWidgets(
    'wide Role Management puts the permission comparison beside the tiers',
    (tester) async {
      await _pump(
        tester,
        const Size(1440, 900),
        const AdminRoleManagementScreen(),
      );
      expect(tester.takeException(), isNull);
      expect(find.byKey(const ValueKey('admin-roles-split')), findsOneWidget);
      final audit = tester.getTopLeft(find.text('Audit history unavailable'));
      final table = tester.getTopLeft(
        find.text('Reference permission comparison'),
      );
      expect(table.dx, greaterThan(audit.dx));
    },
  );

  testWidgets('phone Role Management keeps one column', (tester) async {
    await _pump(
      tester,
      const Size(390, 844),
      const AdminRoleManagementScreen(),
    );
    expect(tester.takeException(), isNull);
    expect(find.byKey(const ValueKey('admin-roles-split')), findsNothing);
  });

  testWidgets('wide Admin Profile puts preferences beside the admin details', (
    tester,
  ) async {
    await _pump(tester, const Size(1440, 900), const AdminProfileScreen());
    expect(tester.takeException(), isNull);
    expect(find.byKey(const ValueKey('admin-profile-split')), findsOneWidget);
    final info = tester.getTopLeft(find.text('Administrator Information'));
    final prefs = tester.getTopLeft(find.text('System Preferences'));
    expect(prefs.dx, greaterThan(info.dx));
    expect(prefs.dy, closeTo(info.dy, 24));
  });

  testWidgets('phone Admin Profile keeps one column', (tester) async {
    await _pump(tester, const Size(390, 844), const AdminProfileScreen());
    expect(tester.takeException(), isNull);
    expect(find.byKey(const ValueKey('admin-profile-split')), findsNothing);
  });
}
