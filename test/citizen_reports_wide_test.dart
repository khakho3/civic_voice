import 'package:civic_voice/core/theme/app_theme.dart';
import 'package:civic_voice/features/citizen/models/civic_report.dart';
import 'package:civic_voice/features/citizen/screens/citizen_reports_screen.dart';
import 'package:civic_voice/features/citizen/screens/report_tracking_screen.dart';
import 'package:civic_voice/features/citizen/services/report_crud_service.dart';
import 'package:civic_voice/services/app_cache_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppCacheService.instance.initialize(accountId: 'reports-wide');
    final previous = ReportCrudService.instance.reports.value;
    addTearDown(() => ReportCrudService.instance.reports.value = previous);
    ReportCrudService.instance.reports.value = const [
      CivicReport(
        id: 'wide-a',
        referenceNumber: 'CV-A',
        title: 'Streetlight out',
        location: 'Oxford St',
        timeLabel: 'Today',
        status: ReportStatus.inProgress,
      ),
      CivicReport(
        id: 'wide-b',
        referenceNumber: 'CV-B',
        title: 'Blocked drain',
        location: 'Madina',
        timeLabel: 'Yesterday',
        status: ReportStatus.submitted,
      ),
    ];
  });

  Future<void> pumpAt(WidgetTester tester, double width) async {
    tester.view.physicalSize = Size(width, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(theme: AppTheme.light, home: const CitizenReportsScreen()),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('wide My Reports shows tracking beside the list', (tester) async {
    await pumpAt(tester, citizenReportsSplitWidth + 300);
    expect(
      find.byKey(const ValueKey('reports-tracking-pane-wide-a')),
      findsOne,
    );
    await tester.tap(find.byKey(const ValueKey('report-history-card-wide-b')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('reports-tracking-pane-wide-b')),
      findsOne,
    );
    expect(find.byType(ReportTrackingScreen), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('phone My Reports opens the Track Report screen', (tester) async {
    await pumpAt(tester, 390);
    expect(find.byType(ReportTrackingDetails), findsNothing);
    await tester.tap(find.byKey(const ValueKey('report-history-card-wide-a')));
    await tester.pumpAndSettle();
    expect(find.byType(ReportTrackingScreen), findsOne);
    expect(tester.takeException(), isNull);
  });
}
