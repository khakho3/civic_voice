import 'package:civic_voice/core/theme/app_theme.dart';
import 'package:civic_voice/widgets/app_state_message.dart';
import 'package:civic_voice/widgets/confirm_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

// One rule for every button group (Franz, Dec 21): the main action comes
// last, on the right in a row and at the bottom when stacked.
void main() {
  testWidgets('a stacked state message puts the main action at the bottom', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: SingleChildScrollView(
            child: AppStateMessage(
              icon: Icons.info,
              title: 'Unable to load',
              message: 'Try again.',
              primaryActionLabel: 'Retry',
              onPrimaryAction: () {},
              secondaryActionLabel: 'Go back',
              onSecondaryAction: () {},
            ),
          ),
        ),
      ),
    );
    final main = tester.getCenter(find.text('Retry'));
    final lighter = tester.getCenter(find.text('Go back'));
    expect(main.dy, greaterThan(lighter.dy));
  });

  testWidgets('a confirm dialog puts the confirm action on the right', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => showConfirmDialog(
                context,
                title: 'Discard draft?',
                message: 'Your notes will be lost.',
                confirmLabel: 'Discard',
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    final confirm = tester.getCenter(find.text('Discard'));
    final cancel = tester.getCenter(find.text('Cancel'));
    expect(confirm.dx, greaterThan(cancel.dx));
  });
}
