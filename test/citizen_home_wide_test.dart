import 'package:civic_voice/core/theme/app_theme.dart';
import 'package:civic_voice/features/citizen/models/dashboard_view_state.dart';
import 'package:civic_voice/features/citizen/screens/citizen_dashboard_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<void> pumpAt(WidgetTester tester, double width) async {
    tester.view.physicalSize = Size(width, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const CitizenDashboardScreen(
          initialState: DashboardViewState.content,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('Home gets a side column once the content is wide', (
    tester,
  ) async {
    await pumpAt(tester, citizenHomeSplitWidth + 300);
    expect(find.byKey(const ValueKey('citizen-home-side-column')), findsOne);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Home stays one column on phones', (tester) async {
    await pumpAt(tester, 390);
    expect(
      find.byKey(const ValueKey('citizen-home-side-column')),
      findsNothing,
    );
    expect(tester.takeException(), isNull);
  });
}
