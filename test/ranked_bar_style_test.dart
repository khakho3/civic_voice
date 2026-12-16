import 'package:civic_voice/core/theme/app_theme.dart';
import 'package:civic_voice/widgets/ranked_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('below target uses the error colour and says so', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const Scaffold(
          body: RankedBar(
            label: 'Tema',
            value: 41,
            color: Colors.green,
            belowTarget: true,
          ),
        ),
      ),
    );
    final fill = tester.widget<Container>(
      find.byKey(const ValueKey('ranked-bar-fill')),
    );
    final scheme = AppTheme.light.colorScheme;
    expect((fill.decoration! as BoxDecoration).color, scheme.error);
    expect(find.bySemanticsLabel('Tema: 41%, below target'), findsOne);
  });
}
