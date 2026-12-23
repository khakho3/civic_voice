import 'package:civic_voice/core/theme/app_theme.dart';
import 'package:civic_voice/features/citizen/models/civic_report.dart';
import 'package:civic_voice/features/citizen/models/report_draft.dart';
import 'package:civic_voice/features/citizen/screens/citizen_alerts_screen.dart';
import 'package:civic_voice/features/citizen/screens/citizen_profile_screen.dart';
import 'package:civic_voice/features/citizen/screens/citizen_reports_screen.dart';
import 'package:civic_voice/features/citizen/screens/create_report_screen.dart';
import 'package:civic_voice/features/citizen/screens/report_tracking_screen.dart';
import 'package:civic_voice/features/citizen/services/report_crud_service.dart';
import 'package:civic_voice/services/app_cache_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppCacheService.instance.initialize(accountId: 'back-fixture');
    ReportCrudService.instance.reports.value = const [
      CivicReport(
        id: 'r1',
        referenceNumber: 'CV-TEST-1',
        title: 'Blocked gutter',
        location: 'Test street',
        timeLabel: 'Today',
        status: ReportStatus.submitted,
      ),
    ];
  });
  tearDown(() => ReportCrudService.instance.reports.value = const []);

  Future<void> open(WidgetTester tester, Widget origin, Size size) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const Scaffold(body: Text('Home screen')),
      ),
    );
    tester
        .state<NavigatorState>(find.byType(Navigator))
        .push(MaterialPageRoute<void>(builder: (_) => origin));
    await tester.pumpAndSettle();
  }

  Future<void> openCreate(WidgetTester tester, {required bool phone}) async {
    await tester.tap(
      phone ? find.byIcon(AppIcons.add).last : find.text('Create report'),
    );
    await tester.pumpAndSettle();
    expect(find.byType(CreateReportScreen), findsOneWidget);
  }

  final origins = <String, (Widget, Type)>{
    'My Reports': (const CitizenReportsScreen(), CitizenReportsScreen),
    'Notifications': (const CitizenAlertsScreen(), CitizenAlertsScreen),
    'Profile': (const CitizenProfileScreen(), CitizenProfileScreen),
    'Report tracking': (
      const ReportTrackingScreen(reportId: 'r1'),
      ReportTrackingScreen,
    ),
  };

  for (final MapEntry(key: name, value: (screen, type)) in origins.entries) {
    for (final phone in [true, false]) {
      final size = phone ? const Size(412, 915) : const Size(1100, 800);
      testWidgets('Create goes back to $name (${phone ? 'phone' : 'tablet'})', (
        tester,
      ) async {
        await open(tester, screen, size);

        await openCreate(tester, phone: phone);
        await tester.tap(find.byTooltip(phone ? 'Close' : 'Back'));
        await tester.pumpAndSettle();
        expect(find.byType(CreateReportScreen), findsNothing);
        expect(find.byType(type), findsOneWidget);

        // Android's system back takes the same way out.
        await openCreate(tester, phone: phone);
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(find.byType(CreateReportScreen), findsNothing);
        expect(find.byType(type), findsOneWidget);
      });
    }
  }

  testWidgets('going back to Notifications keeps the draft', (tester) async {
    await open(tester, const CitizenAlertsScreen(), const Size(412, 915));
    await AppCacheService.instance.saveReportDraft(
      ReportDraft.empty.copyWith(photoPaths: ['one.jpg', 'two.jpg']),
    );
    await openCreate(tester, phone: true);
    expect(find.text('2 of 5 added.'), findsOneWidget);
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();

    await openCreate(tester, phone: true);
    expect(find.text('2 of 5 added.'), findsOneWidget);
  });

  testWidgets('the citizen Notifications tab has no back button', (
    tester,
  ) async {
    await open(tester, const CitizenAlertsScreen(), const Size(412, 915));
    expect(find.text('Notifications'), findsOneWidget);
    expect(find.byTooltip('Back'), findsNothing);
    expect(find.byIcon(AppIcons.back), findsNothing);
  });
}
