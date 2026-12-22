import 'package:civic_voice/core/theme/app_theme.dart';
import 'package:civic_voice/features/authentication/screens/about_team_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Team and thanks: intro sits on a card under "Who built it"', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(theme: AppTheme.light, home: const AboutTeamScreen()),
    );
    await tester.pump();
    expect(find.text('Who built it'), findsOneWidget);
    expect(find.byKey(const ValueKey('about-team-intro')), findsOneWidget);
    expect(
      find.textContaining('Computer Engineering students'),
      findsOneWidget,
    );
    expect(find.text('The team'), findsOneWidget);
    expect(find.text('With thanks to'), findsOneWidget);
  });
}
