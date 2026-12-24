import 'package:civic_voice/core/theme/app_theme.dart';
import 'package:civic_voice/features/citizen/widgets/nearby_seconding_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<(Rect, Rect)> pair(
    WidgetTester tester, {
    double width = 326,
    double scale = 1,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: MediaQuery(
          data: MediaQueryData(textScaler: TextScaler.linear(scale)),
          child: Scaffold(
            body: Center(
              child: SizedBox(
                width: width,
                child: NearbyAnswerButtons(
                  onNotSure: () {},
                  onStillThere: () {},
                ),
              ),
            ),
          ),
        ),
      ),
    );
    return (
      tester.getRect(find.byType(OutlinedButton)),
      tester.getRect(find.byType(FilledButton)),
    );
  }

  testWidgets('are equal and side by side, also on a narrow phone', (
    tester,
  ) async {
    for (final width in [326.0, 256.0]) {
      final (notSure, stillThere) = await pair(tester, width: width);
      expect(notSure.size, stillThere.size);
      expect(notSure.top, stillThere.top);
      expect(notSure.right, lessThan(stillThere.left));
    }
  });

  testWidgets('stack with the main action last when the text is large', (
    tester,
  ) async {
    final (notSure, stillThere) = await pair(tester, scale: 2);
    expect(notSure.bottom, lessThan(stillThere.top));
    expect(notSure.width, 326);
    expect(tester.takeException(), isNull);
  });
}
