import 'package:civic_voice/core/theme/app_theme.dart';
import 'package:civic_voice/features/citizen/models/civic_report.dart';
import 'package:civic_voice/features/citizen/screens/citizen_alerts_screen.dart';
import 'package:civic_voice/features/citizen/services/report_crud_service.dart';
import 'package:civic_voice/services/app_cache_service.dart';
import 'package:civic_voice/services/notification_directory.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppCacheService.instance.initialize(accountId: 'alerts-filters');
    final previous = ReportCrudService.instance.reports.value;
    addTearDown(() => ReportCrudService.instance.reports.value = previous);
    ReportCrudService.instance.reports.value = const [
      CivicReport(
        id: 'filter-a',
        referenceNumber: 'CV-A',
        title: 'Streetlight out',
        location: 'Oxford St',
        timeLabel: 'Today',
        status: ReportStatus.inProgress,
      ),
      CivicReport(
        id: 'filter-b',
        referenceNumber: 'CV-B',
        title: 'Blocked drain',
        location: 'Madina',
        timeLabel: 'Yesterday',
        status: ReportStatus.submitted,
      ),
    ];
  });

  Future<void> pump(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(theme: AppTheme.light, home: const CitizenAlertsScreen()),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('Alerts groups cards under Today and Earlier', (tester) async {
    await pump(tester);
    expect(find.text('Today'), findsWidgets);
    expect(find.text('Earlier'), findsOne);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Unread chip hides read alerts and shows caught up', (
    tester,
  ) async {
    await pump(tester);
    NotificationDirectory.instance.markRead(
      'citizen-report-filter-a-inProgress',
    );
    await tester.pumpAndSettle();
    expect(find.text('All 2'), findsOne);
    await tester.tap(find.text('Unread 1'));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('citizen-report-filter-a-inProgress')),
      findsNothing,
    );
    expect(
      find.byKey(const ValueKey('citizen-report-filter-b-submitted')),
      findsOne,
    );
    NotificationDirectory.instance.markRead(
      'citizen-report-filter-b-submitted',
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('notification-caught-up')), findsOne);
    expect(tester.takeException(), isNull);
  });
}
