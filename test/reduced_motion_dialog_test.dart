import 'package:civic_voice/core/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final reduced in [false, true]) {
    testWidgets('dialogs honor reduced motion reduced=$reduced', (
      tester,
    ) async {
      late BuildContext host;
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: reduced),
            child: child!,
          ),
          home: Builder(
            builder: (context) {
              host = context;
              return const SizedBox.expand();
            },
          ),
        ),
      );
      final style = AppMotion.dialogAnimation(host);
      expect(
        style.duration,
        reduced ? Duration.zero : AppMotionDuration.standard,
      );
      showDialog<void>(
        context: host,
        animationStyle: style,
        builder: (_) => const AlertDialog(content: Text('Fixture dialog')),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 1));
      final fade = tester.widget<FadeTransition>(
        find
            .ancestor(
              of: find.text('Fixture dialog'),
              matching: find.byType(FadeTransition),
            )
            .first,
      );
      expect(fade.opacity.value, reduced ? 1.0 : lessThan(1.0));
    });
  }
}
