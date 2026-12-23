import 'package:civic_voice/core/theme/app_theme.dart';
import 'package:civic_voice/features/citizen/models/civic_report.dart';
import 'package:civic_voice/features/citizen/screens/citizen_reports_screen.dart';
import 'package:civic_voice/features/citizen/services/report_crud_service.dart';
import 'package:civic_voice/services/app_cache_service.dart';
import 'package:civic_voice/widgets/civic_filter_chip.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppCacheService.instance.initialize(accountId: 'reports-totals');
    final previous = ReportCrudService.instance.reports.value;
    addTearDown(() => ReportCrudService.instance.reports.value = previous);
    ReportCrudService.instance.reports.value = const [
      CivicReport(
        id: 'open',
        referenceNumber: 'CV-OPEN',
        title: 'Streetlight out',
        location: 'Oxford St',
        timeLabel: 'Today',
        status: ReportStatus.inProgress,
      ),
      CivicReport(
        id: 'closed',
        referenceNumber: 'CV-CLOSED',
        title: 'Blocked drain',
        location: 'Madina',
        timeLabel: 'Yesterday',
        status: ReportStatus.resolved,
      ),
    ];
  });

  Finder card(String id) => find.byKey(ValueKey('report-history-card-$id'));

  testWidgets('totals tiles filter My Reports and toggle back', (tester) async {
    tester.view.physicalSize = const Size(390, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(theme: AppTheme.light, home: const CitizenReportsScreen()),
    );
    await tester.pumpAndSettle();
    final totals = find.byKey(const ValueKey('citizen-reports-totals'));
    expect(totals, findsOne);
    expect(card('open'), findsOne);
    expect(card('closed'), findsOne);

    await tester.tap(
      find.descendant(of: totals, matching: find.text('Resolved')),
    );
    await tester.pumpAndSettle();
    expect(card('open'), findsNothing);
    expect(card('closed'), findsOne);

    await tester.tap(
      find.descendant(of: totals, matching: find.text('Active')),
    );
    await tester.pumpAndSettle();
    expect(card('open'), findsOne);
    expect(card('closed'), findsNothing);

    await tester.tap(
      find.descendant(of: totals, matching: find.text('Active')),
    );
    await tester.pumpAndSettle();
    expect(card('open'), findsOne);
    expect(card('closed'), findsOne);
    expect(tester.takeException(), isNull);
  });

  testWidgets('rows keep the progress bar and the reference', (tester) async {
    tester.view.physicalSize = const Size(1440, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(theme: AppTheme.light, home: const CitizenReportsScreen()),
    );
    await tester.pumpAndSettle();
    final bar = tester.widget<LinearProgressIndicator>(
      find.descendant(
        of: card('open'),
        matching: find.byType(LinearProgressIndicator),
      ),
    );
    expect(bar.value, 0.7);
    expect(
      find.descendant(of: card('open'), matching: find.text('CV-OPEN')),
      findsOne,
    );
    // Without a photo a row shows the icon of its stage.
    expect(
      find.descendant(
        of: card('open'),
        matching: find.byIcon(AppIcons.statusInProgress),
      ),
      findsOne,
    );
    // Every stage has a chip.
    for (final label in ['All', 'Assigned', 'Awaiting Confirmation']) {
      expect(find.widgetWithText(CivicFilterChip, label), findsOne);
    }
  });

  testWidgets('a list that never loaded does not read as empty', (
    tester,
  ) async {
    final service = ReportCrudService.instance;
    addTearDown(() => service.load.value = ReportsLoad.idle);
    service.reports.value = const [];
    service.load.value = ReportsLoad.failed;
    await tester.pumpWidget(
      MaterialApp(theme: AppTheme.light, home: const CitizenReportsScreen()),
    );
    await tester.pumpAndSettle();
    expect(find.text('Unable to load reports'), findsOne);
    expect(find.text('No reports yet'), findsNothing);

    service.load.value = ReportsLoad.idle;
    await tester.pumpAndSettle();
    expect(find.text('No reports yet'), findsOne);
  });
}
