import 'package:civic_voice/core/theme/app_theme.dart';
import 'package:civic_voice/widgets/simple_bar_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _host(Widget child) => MaterialApp(
  theme: AppTheme.light,
  home: Scaffold(
    body: Padding(padding: const EdgeInsets.all(16), child: child),
  ),
);

void main() {
  testWidgets('one highlighted column, value only when asked', (tester) async {
    await tester.pumpWidget(
      _host(
        const SimpleBarChart(
          values: [3, 5, 8],
          labels: ['Mon', 'Tue', 'Wed'],
          showValue: true,
        ),
      ),
    );
    expect(find.byKey(const ValueKey('chart-bar-highlight')), findsOne);
    expect(find.text('8'), findsOne);
    expect(find.text('3'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('empty chart says there is no data', (tester) async {
    await tester.pumpWidget(_host(const SimpleBarChart(values: [])));
    expect(find.text('No data for this period'), findsOne);
  });
}
