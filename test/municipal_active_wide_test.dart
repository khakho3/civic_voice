import 'package:civic_voice/core/theme/app_theme.dart';
import 'package:civic_voice/features/municipal/models/incoming_report.dart';
import 'package:civic_voice/features/municipal/screens/municipal_active_reports_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Finder _keyStarting(String prefix) => find.byWidgetPredicate((widget) {
  final key = widget.key;
  return key is ValueKey<String> && key.value.startsWith(prefix);
});

void main() {
  Future<List<IncomingReportItem>> pumpAt(
    WidgetTester tester,
    double width,
  ) async {
    final opened = <IncomingReportItem>[];
    tester.view.physicalSize = Size(width, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: MunicipalActiveReportsScreen(
          initialState: MunicipalActiveReportsViewState.loaded,
          onReportTap: opened.add,
        ),
      ),
    );
    await tester.pumpAndSettle();
    return opened;
  }

  testWidgets('wide active reports show the picked report beside the list', (
    tester,
  ) async {
    final opened = await pumpAt(tester, 1440);
    expect(_keyStarting('municipal-active-pane-'), findsOne);
    final cards = _keyStarting('municipal-active-card-');
    expect(cards, findsAtLeast(2));
    final second = (tester.widget(cards.at(1)).key! as ValueKey<String>).value
        .replaceFirst('municipal-active-card-', '');
    await tester.tap(cards.at(1));
    await tester.pumpAndSettle();
    expect(find.byKey(ValueKey('municipal-active-pane-$second')), findsOne);
    expect(opened, isEmpty);
    final paneButton = find.descendant(
      of: find.byKey(ValueKey('municipal-active-pane-$second')),
      matching: find.byType(FilledButton),
    );
    await tester.tap(paneButton);
    expect(opened.single.referenceId, second);
    expect(tester.takeException(), isNull);
  });

  testWidgets('phone active reports open Report Progress straight away', (
    tester,
  ) async {
    final opened = await pumpAt(tester, 428);
    expect(_keyStarting('municipal-active-pane-'), findsNothing);
    await tester.tap(_keyStarting('municipal-active-card-').first);
    expect(opened, hasLength(1));
  });
}
