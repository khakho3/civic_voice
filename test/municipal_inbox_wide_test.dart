import 'package:civic_voice/core/theme/app_theme.dart';
import 'package:civic_voice/features/municipal/models/incoming_report.dart';
import 'package:civic_voice/features/municipal/screens/municipal_inbox_screen.dart';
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
        home: MunicipalInboxScreen(onReportTap: opened.add),
      ),
    );
    await tester.pumpAndSettle();
    return opened;
  }

  testWidgets('wide inbox shows the picked report beside the list', (
    tester,
  ) async {
    final opened = await pumpAt(tester, 1440);
    expect(_keyStarting('municipal-inbox-pane-'), findsOne);
    final cards = _keyStarting('municipal-inbox-card-');
    expect(cards, findsAtLeast(2));
    final second = (tester.widget(cards.at(1)).key! as ValueKey<String>).value
        .replaceFirst('municipal-inbox-card-', '');
    await tester.tap(cards.at(1));
    await tester.pumpAndSettle();
    expect(find.byKey(ValueKey('municipal-inbox-pane-$second')), findsOne);
    expect(opened, isEmpty);
    await tester.tap(find.widgetWithText(FilledButton, 'Review in full'));
    expect(opened.single.referenceId, second);
    expect(tester.takeException(), isNull);
  });

  testWidgets('phone inbox opens Report Review straight away', (tester) async {
    final opened = await pumpAt(tester, 428);
    expect(_keyStarting('municipal-inbox-pane-'), findsNothing);
    await tester.tap(_keyStarting('municipal-inbox-card-').first);
    expect(opened, hasLength(1));
  });
}
