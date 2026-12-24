import 'package:civic_voice/core/theme/app_theme.dart';
import 'package:civic_voice/widgets/choice_row.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('only the chosen row is filled, bold and ticked', (tester) async {
    String? tapped;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: Column(
            children: [
              for (final label in ['Safety', 'Other'])
                ChoiceRow(
                  label: label,
                  selected: label == 'Safety',
                  onTap: () => tapped = label,
                ),
            ],
          ),
        ),
      ),
    );
    Color? fill(String label) => tester
        .widget<Material>(
          find
              .ancestor(of: find.text(label), matching: find.byType(Material))
              .first,
        )
        .color;
    FontWeight? weight(String label) =>
        tester.widget<Text>(find.text(label)).style?.fontWeight;

    expect(fill('Safety'), AppMenuTheme.selectedFill);
    expect(fill('Other'), Colors.transparent);
    expect(weight('Safety'), AppFontWeight.semiBold);
    expect(weight('Other'), isNot(AppFontWeight.semiBold));
    expect(find.byIcon(AppIcons.check), findsOneWidget);
    expect(
      tester.getSemantics(find.text('Safety')),
      isSemantics(isSelected: true, isButton: true),
    );
    await tester.tap(find.text('Other'));
    expect(tapped, 'Other');
  });
}
