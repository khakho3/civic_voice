import 'package:civic_voice/core/theme/app_theme.dart';
import 'package:civic_voice/features/admin/screens/admin_system_settings_screen.dart';
import 'package:civic_voice/features/admin/services/admin_system_settings_directory.dart';
import 'package:civic_voice/features/admin/models/admin_system_settings_data.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void _seedSettings() {
  final directory = AdminSystemSettingsDirectory.instance;
  final original = directory.settings.value;
  final state = directory.state.value;
  final error = directory.error.value;
  final hasLiveSnapshot = directory.hasLiveSnapshot;
  addTearDown(() {
    directory.settings.value = original;
    directory.state.value = state;
    directory.error.value = error;
    directory.hasLiveSnapshot = hasLiveSnapshot;
  });
  directory.settings.value = mockSystemSettings();
  directory.hasLiveSnapshot = true;
  directory.state.value = AdminSystemSettingsDirectoryState.loaded;
  directory.error.value = null;
}

Future<void> _pump(WidgetTester tester, Size size) async {
  _seedSettings();
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(theme: AppTheme.light, home: const AdminSystemSettingsScreen()),
  );
  await tester.pump();
}

void main() {
  testWidgets('wide windows show the section list beside one open section', (
    tester,
  ) async {
    await _pump(tester, const Size(1440, 900));
    expect(tester.takeException(), isNull);
    expect(find.byKey(const ValueKey('admin-settings-split')), findsOneWidget);
    final list = tester.getTopLeft(
      find.byKey(const ValueKey('settings-section-list')),
    );
    final open = tester.getTopLeft(
      find.byKey(const ValueKey('settings-open-availability')),
    );
    expect(open.dx, greaterThan(list.dx));
    expect(find.text('Audit logging'), findsNothing);

    await tester.tap(find.byKey(const ValueKey('settings-section-access')));
    await tester.pump();
    expect(find.text('Audit logging'), findsOneWidget);
    // Account creation is the first switch in Security & access.
    await tester.tap(find.byType(Switch).first);
    await tester.pump();
    expect(
      find.byKey(const ValueKey('settings-unsaved-access')),
      findsOneWidget,
    );
    expect(find.text('Unsaved'), findsNWidgets(2));
    expect(find.text('Save Changes'), findsOneWidget);

    await tester.tap(
      find.byKey(const ValueKey('settings-section-availability')),
    );
    await tester.pump();
    expect(find.text('Audit logging'), findsNothing);
    expect(
      find.byKey(const ValueKey('settings-unsaved-access')),
      findsOneWidget,
    );
  });

  testWidgets('phones open one section at a time and Back returns', (
    tester,
  ) async {
    await _pump(tester, const Size(390, 844));
    expect(tester.takeException(), isNull);
    expect(find.byKey(const ValueKey('admin-settings-split')), findsNothing);
    expect(find.text('System Settings'), findsOneWidget);
    expect(find.text('Audit logging'), findsNothing);

    await tester.tap(find.byKey(const ValueKey('settings-section-access')));
    await tester.pump();
    expect(find.text('System Settings'), findsNothing);
    expect(find.text('Audit logging'), findsOneWidget);
    expect(find.text('Availability'), findsNothing);
    await tester.tap(find.byType(Switch).first);
    await tester.pump();

    // The change waits with its section, and can be saved from the list.
    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(find.text('System Settings'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('settings-unsaved-access')),
      findsOneWidget,
    );
    expect(find.text('Save Changes'), findsOneWidget);
  });
}
