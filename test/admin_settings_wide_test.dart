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
  testWidgets('wide windows put Security & Access beside the other sections', (
    tester,
  ) async {
    await _pump(tester, const Size(1440, 900));
    expect(tester.takeException(), isNull);
    expect(find.byKey(const ValueKey('admin-settings-split')), findsOneWidget);
    final general = tester.getTopLeft(find.text('General Configuration'));
    final security = tester.getTopLeft(find.text('Security & Access'));
    expect(security.dx, greaterThan(general.dx));
    expect(security.dy, closeTo(general.dy, 1));
  });

  testWidgets('phones keep the sections stacked', (tester) async {
    await _pump(tester, const Size(390, 844));
    expect(tester.takeException(), isNull);
    expect(find.byKey(const ValueKey('admin-settings-split')), findsNothing);
  });
}
