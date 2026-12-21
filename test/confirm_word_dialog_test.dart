import 'package:civic_voice/core/theme/app_theme.dart';
import 'package:civic_voice/widgets/confirm_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<Future<bool>> open(WidgetTester tester, {String? word}) async {
    late Future<bool> result;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => result = showConfirmDialog(
              context,
              title: 'Delete team?',
              message: 'Gone for good.',
              confirmLabel: 'Delete',
              destructive: true,
              confirmWord: word,
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    return result;
  }

  FilledButton confirm(WidgetTester tester) =>
      tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Delete'));

  testWidgets('confirm stays off until the word is typed, any case', (
    tester,
  ) async {
    final result = await open(tester, word: 'DELETE');
    expect(find.text('Type DELETE to confirm'), findsOneWidget);
    expect(confirm(tester).onPressed, isNull);
    await tester.enterText(find.byType(TextField), 'delet');
    await tester.pump();
    expect(confirm(tester).onPressed, isNull);
    await tester.enterText(find.byType(TextField), ' delete ');
    await tester.pump();
    expect(confirm(tester).onPressed, isNotNull);
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(await result, isTrue);
  });

  testWidgets('without a word there is no field', (tester) async {
    await open(tester);
    expect(find.byType(TextField), findsNothing);
    expect(confirm(tester).onPressed, isNotNull);
  });
}
