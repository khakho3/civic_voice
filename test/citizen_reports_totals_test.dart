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

  testWidgets('chips carry the counts and filter My Reports', (tester) async {
    tester.view.physicalSize = const Size(390, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(theme: AppTheme.light, home: const CitizenReportsScreen()),
    );
    await tester.pumpAndSettle();
    expect(card('open'), findsOne);
    expect(card('closed'), findsOne);

    await tester.tap(find.text('Resolved 1'));
    await tester.pumpAndSettle();
    expect(card('open'), findsNothing);
    expect(card('closed'), findsOne);

    await tester.tap(find.text('Active 1'));
    await tester.pumpAndSettle();
    expect(card('open'), findsOne);
    expect(card('closed'), findsNothing);

    await tester.tap(find.text('All 2'));
    await tester.pumpAndSettle();
    expect(card('open'), findsOne);
    expect(card('closed'), findsOne);
    expect(tester.takeException(), isNull);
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
