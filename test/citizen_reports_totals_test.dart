import 'package:civic_voice/core/theme/app_theme.dart';
import 'package:civic_voice/features/citizen/models/civic_report.dart';
import 'package:civic_voice/features/citizen/screens/citizen_reports_screen.dart';
import 'package:civic_voice/features/citizen/services/report_crud_service.dart';
import 'package:civic_voice/services/app_cache_service.dart';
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
}
