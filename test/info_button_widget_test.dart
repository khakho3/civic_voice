import 'package:civic_voice/core/theme/app_theme.dart';
import 'package:civic_voice/widgets/breathing_dot.dart';
import 'package:civic_voice/widgets/info_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _host() => MaterialApp(
  theme: AppTheme.light,
  home: const Scaffold(
    body: Align(
      alignment: Alignment.topLeft,
      child: InfoButton(
        title: 'Saving the checklist',
        message: 'Save partial checks to continue later.',
        items: ['The first four checks are required.'],
      ),
    ),
  ),
);

void main() {
  testWidgets('unread help has a dot until it is opened once', (tester) async {
    SharedPreferences.setMockInitialValues({});
    InfoButton.showsNew = true;
    addTearDown(() => InfoButton.showsNew = false);
    Future<void> show() async {
      await tester.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          theme: AppTheme.light,
          home: const Scaffold(
            body: InfoButton(title: 'Good photos', message: 'x', newKey: 'p'),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
    }

    await show();
    expect(find.byType(BreathingDot), findsOneWidget);
    await tester.tap(find.byTooltip('About Good photos, new'));
    await tester.pumpAndSettle();
    expect(find.byType(BreathingDot), findsNothing);

    await show();
    expect(find.byType(BreathingDot), findsNothing);
    expect(find.byTooltip('About Good photos'), findsOneWidget);
  });

  testWidgets('phones open the help in a bottom sheet', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_host());
    expect(find.text('Save partial checks to continue later.'), findsNothing);

    await tester.tap(find.byTooltip('About Saving the checklist'));
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsOneWidget);
    expect(find.text('The first four checks are required.'), findsOneWidget);

    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsNothing);
  });

  testWidgets('wide screens open an anchored popover that Escape closes', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_host());

    await tester.tap(find.byTooltip('About Saving the checklist'));
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsNothing);
    expect(find.text('Save partial checks to continue later.'), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('Save partial checks to continue later.'), findsNothing);
  });

  testWidgets('a tap outside closes the popover', (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_host());

    await tester.tap(find.byTooltip('About Saving the checklist'));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(1000, 700));
    await tester.pumpAndSettle();
    expect(find.text('Save partial checks to continue later.'), findsNothing);
  });
}
