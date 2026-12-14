import 'package:civic_voice/core/theme/app_theme.dart';
import 'package:civic_voice/features/municipal/widgets/municipal_scaffold.dart';
import 'package:civic_voice/widgets/role_sidebar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<MunicipalTab?> pumpAt(WidgetTester tester, double width) async {
    tester.view.physicalSize = Size(width, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    MunicipalTab? picked;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: MunicipalScaffold(
          body: const SizedBox(),
          selectedTab: MunicipalTab.dashboard,
          onTabSelected: (tab) => picked = tab,
        ),
      ),
    );
    await tester.tap(find.text('Inbox'));
    return picked;
  }

  testWidgets('phones keep the bottom nav', (tester) async {
    final picked = await pumpAt(tester, 390);
    expect(find.byType(RoleSidebar), findsNothing);
    expect(picked, MunicipalTab.inbox);
  });

  for (final entry in {
    834.0: RoleSidebar.railWidth,
    1280.0: RoleSidebar.extendedWidth,
  }.entries) {
    testWidgets('tablet and desktop use the sidebar at ${entry.key}', (
      tester,
    ) async {
      final picked = await pumpAt(tester, entry.key);
      expect(find.byType(RoleSidebar), findsOneWidget);
      expect(tester.getSize(find.byType(RoleSidebar)).width, entry.value);
      expect(find.text('Inbox'), findsOneWidget);
      expect(picked, MunicipalTab.inbox);
    });
  }
}
