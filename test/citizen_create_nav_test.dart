import 'package:civic_voice/core/theme/app_theme.dart';
import 'package:civic_voice/features/citizen/widgets/civic_app_chrome.dart';
import 'package:civic_voice/widgets/nav_selected_pill.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Create sits in the citizen bottom bar as a gold pill, like web, not as a
/// circle raised over it.
void main() {
  Future<int?> Function() pumpNav(
    WidgetTester tester, {
    ThemeData? theme,
    double width = 390,
    double textScale = 1,
  }) {
    int? tapped;
    return () async {
      tester.view.physicalSize = Size(width, 800);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = textScale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpWidget(
        MaterialApp(
          theme: theme ?? AppTheme.light,
          home: Scaffold(
            body: Align(
              alignment: Alignment.bottomCenter,
              child: CivicBottomNav(
                selectedIndex: 0,
                onDestinationSelected: (index) => tapped = index,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Create'));
      await tester.pumpAndSettle();
      return tapped;
    };
  }

  Finder pill() => find
      .ancestor(of: find.byIcon(AppIcons.add), matching: find.byType(Material))
      .first;

  for (final (name, theme) in [
    ('light', AppTheme.light),
    ('dark', AppTheme.dark),
  ]) {
    testWidgets('Create is a gold pill in the row ($name)', (tester) async {
      final tapped = await pumpNav(tester, theme: theme)();
      expect(tapped, 2);

      final material = tester.widget<Material>(pill());
      expect(material.shape, const StadiumBorder());
      expect(material.color, theme.extension<AppSemanticColors>()!.actionFill);
      expect(
        tester.getSize(pill()),
        const Size(NavPillIcon.pillWidth, NavPillIcon.pillHeight),
      );
      expect(
        tester.widget<Text>(find.text('Create')).style!.color,
        theme.colorScheme.onSurface,
      );

      // Level with the other tabs, and inside the bar.
      expect(
        tester.getCenter(find.byIcon(AppIcons.add)).dy,
        tester.getCenter(find.byIcon(AppIcons.home)).dy,
      );
      expect(
        tester.getCenter(find.text('Create')).dy,
        tester.getCenter(find.text('Home')).dy,
      );
      expect(
        tester.getTopLeft(pill()).dy,
        greaterThan(tester.getTopLeft(find.byType(CivicBottomNav)).dy),
      );
    });
  }

  for (final width in [320.0, 390.0]) {
    testWidgets('Create keeps a 48dp target and fits 2x text at $width', (
      tester,
    ) async {
      await pumpNav(tester, width: width, textScale: 2)();
      expect(tester.takeException(), isNull);
      final target = tester.getSize(find.byTooltip('Create report'));
      expect(target.width, greaterThanOrEqualTo(48));
      expect(target.height, greaterThanOrEqualTo(48));
    });
  }

  testWidgets('screen readers hear one "Create report" button', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpNav(tester)();
    expect(
      tester.getSemantics(find.byTooltip('Create report')),
      isSemantics(label: 'Create report', isButton: true, hasTapAction: true),
    );
    handle.dispose();
  });
}
