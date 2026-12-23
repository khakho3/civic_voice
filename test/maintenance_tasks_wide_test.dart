import 'package:civic_voice/core/theme/app_theme.dart';
import 'package:civic_voice/features/maintenance/screens/assigned_tasks_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Finder _keyStarting(String prefix) => find.byWidgetPredicate((widget) {
  final key = widget.key;
  return key is ValueKey<String> && key.value.startsWith(prefix);
});

void main() {
  Future<List<String>> pumpAt(WidgetTester tester, double width) async {
    final opened = <String>[];
    tester.view.physicalSize = Size(width, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: AssignedTasksScreen(
          onOpenTaskDetails: opened.add,
          onUpdateTask: opened.add,
        ),
      ),
    );
    await tester.pumpAndSettle();
    return opened;
  }

  testWidgets('wide tasks show the picked task beside the queue', (
    tester,
  ) async {
    final opened = await pumpAt(tester, 1440);
    expect(_keyStarting('maintenance-tasks-pane-'), findsOne);
    final cards = _keyStarting('maintenance-task-card-');
    expect(cards, findsAtLeast(2));
    final second = (tester.widget(cards.at(1)).key! as ValueKey<String>).value
        .replaceFirst('maintenance-task-card-', '');
    await tester.tap(cards.at(1));
    await tester.pumpAndSettle();
    final pane = find.byKey(ValueKey('maintenance-tasks-pane-$second'));
    expect(pane, findsOne);
    expect(opened, isEmpty);
    await tester.tap(
      find.descendant(of: pane, matching: find.byType(FilledButton)),
    );
    expect(opened.single, second);
    expect(tester.takeException(), isNull);
  });

  testWidgets('phone tasks open Task Details straight away', (tester) async {
    final opened = await pumpAt(tester, 428);
    expect(_keyStarting('maintenance-tasks-pane-'), findsNothing);
    await tester.tap(_keyStarting('maintenance-task-card-').first);
    expect(opened, hasLength(1));
  });
}
