import 'package:civic_voice/core/theme/app_theme.dart';
import 'package:civic_voice/features/citizen/models/report_draft.dart';
import 'package:civic_voice/features/citizen/screens/create_report_screen.dart';
import 'package:civic_voice/services/app_cache_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

// The API rejects a title outside 3 to 120 characters and a description over
// 2000 characters, so the form keeps the citizen inside those limits.
void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await AppCacheService.instance.initialize();
  });

  Future<void> pumpForm(WidgetTester tester) async {
    tester.view.physicalSize = const Size(428, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await AppCacheService.instance.saveReportDraft(
      ReportDraft.empty.copyWith(
        location: 'Pin',
        latitude: 5.8,
        longitude: -0.1,
        photoPaths: ['one.jpg', 'two.jpg'],
      ),
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const CreateReportScreen(resumeAt: ReportDraftStep.details),
      ),
    );
    await tester.pumpAndSettle();
  }

  TextEditingController controllerAt(WidgetTester tester, int index) => tester
      .widgetList<TextField>(find.byType(TextField))
      .elementAt(index)
      .controller!;

  testWidgets('title and description stop at the server limits', (
    tester,
  ) async {
    await pumpForm(tester);

    await tester.enterText(find.byType(TextField).at(0), 'T' * 150);
    await tester.enterText(find.byType(TextField).at(1), 'D' * 2100);
    await tester.pump();

    expect(controllerAt(tester, 0).text.length, 120);
    expect(controllerAt(tester, 1).text.length, 2000);
  });

  testWidgets('a two-character title is not accepted', (tester) async {
    await pumpForm(tester);

    await tester.enterText(find.byType(TextField).at(0), 'ab');
    await tester.pump();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    expect(find.text('Use at least 3 characters'), findsOneWidget);
  });
}
