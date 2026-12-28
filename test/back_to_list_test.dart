import 'package:civic_voice/features/admin/models/admin_maintenance_team_data.dart';
import 'package:civic_voice/features/admin/services/admin_maintenance_team_directory.dart';
import 'package:civic_voice/features/municipal/models/incoming_report.dart';
import 'package:civic_voice/features/municipal/screens/municipal_active_reports_screen.dart';
import 'package:civic_voice/features/municipal/screens/municipal_inbox_screen.dart';
import 'package:civic_voice/features/municipal/screens/municipal_notifications_screen.dart';
import 'package:civic_voice/features/municipal/screens/municipal_report_progress_screen.dart';
import 'package:civic_voice/features/municipal/screens/municipal_resolution_details_screen.dart';
import 'package:civic_voice/features/municipal/screens/municipal_resolved_reports_screen.dart';
import 'package:civic_voice/features/municipal/services/municipal_report_directory.dart';
import 'package:civic_voice/main.dart';
import 'package:civic_voice/models/ghana_assemblies_data.dart';
import 'package:civic_voice/models/region.dart';
import 'package:civic_voice/models/team_availability.dart';
import 'package:civic_voice/services/app_cache_service.dart';
import 'package:civic_voice/services/mock_auth_service.dart';
import 'package:civic_voice/services/notification_directory.dart';
import 'package:civic_voice/widgets/journey_history.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A report opened from a notification card, a phone notification or a tab:
/// the button that names a list goes to that list, and Back goes to where the
/// officer came from.
void main() {
  final reports = MunicipalReportDirectory.instance.reports;
  final teams = MaintenanceTeamDirectory.instance.teams;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppCacheService.instance.initialize();
    await MockAuthService().initialize();
    await MockAuthService().clearUser();
    ReportHistoryCard.debugLoader = (_) async => const [];
    final before = (reports.value, teams.value);
    addTearDown(() {
      ReportHistoryCard.debugLoader = null;
      reports.value = before.$1;
      teams.value = before.$2;
    });
  });

  void seed(Map<String, dynamic> more) => reports.value = [
    IncomingReportItem.fromApi({
      'id': 'record-1',
      'publicReference': 'CV-1',
      'title': 'Blocked drain',
      'description': 'Water is backing up on the road.',
      'location': 'Community Road',
      'category': 'Sanitation',
      'createdAt': '2026-12-01T09:00:00.000Z',
      'reviewedByCurrentUser': true,
      'citizen': {'fullName': 'Genny Amadapah', 'phone': '0241234567'},
      ...more,
    }),
  ];

  /// Opens the report over [over], as each kind of tap does.
  Future<void> open(
    WidgetTester tester,
    List<String> over,
    String route,
  ) async {
    tester.view.physicalSize = const Size(428, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      const CivicVoiceApp(initialRoute: AppRoutes.municipalInbox),
    );
    await tester.pumpAndSettle();
    // The preview's page marks its samples read while it is first built.
    NotificationDirectory.instance.markAllRead(
      NotificationDirectory.instance.forMunicipal().map((item) => item.id),
    );
    final navigator = tester.state<NavigatorState>(
      find.byType(Navigator).first,
    );
    for (final page in [...over, '$route?reportId=CV-1']) {
      navigator.pushNamed(page);
      await tester.pumpAndSettle();
    }
  }

  Future<void> sendBack(WidgetTester tester) async {
    await tester.tap(find.text('Send back'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'The drain is still full.');
    await tester.pump();
    await tester.tap(find.text('Send back').last);
    await tester.pumpAndSettle();
    expect(find.text('Back to active reports'), findsOneWidget);
  }

  const evidence = {
    'status': 'PENDING_APPROVAL',
    'resolutionNotes': 'Cleared the drain.',
    'assignedTeamName': 'Unit Alpha',
  };

  for (final (name, over) in [
    ('a notification card', [AppRoutes.municipalNotifications]),
    ('a phone notification or another tab', <String>[]),
    ('Active Reports', [AppRoutes.municipalActiveReports]),
  ]) {
    testWidgets('from $name, a sent back report leads to Active Reports', (
      tester,
    ) async {
      seed(evidence);
      await open(tester, over, AppRoutes.municipalReportProgress);
      await sendBack(tester);
      await tester.tap(find.text('Back to active reports'));
      await tester.pumpAndSettle();
      expect(find.byType(MunicipalActiveReportsScreen), findsOneWidget);
      expect(find.byType(MunicipalNotificationsScreen), findsNothing);
      expect(find.byType(MunicipalReportProgressScreen), findsNothing);
    });
  }

  testWidgets('the header arrow still returns to Notifications', (
    tester,
  ) async {
    seed(evidence);
    await open(tester, [
      AppRoutes.municipalNotifications,
    ], AppRoutes.municipalReportProgress);
    await sendBack(tester);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(MunicipalNotificationsScreen), findsOneWidget);
  });

  group('a first team assigned from a notification', () {
    Future<void> assign(WidgetTester tester) async {
      seed({
        'status': 'UNDER_REVIEW',
        'verifiedAt': '2026-12-02T09:00:00.000Z',
      });
      teams.value = [
        MaintenanceTeam(
          teamId: 'alpha',
          name: 'Unit Alpha',
          leadName: 'Kofi Boateng',
          region: Region.western,
          assembly: ghanaAssemblies[Region.western]!.first,
          memberUserIds: const [],
          createdAt: DateTime(2026),
          availability: TeamAvailability.available,
        ),
      ];
      await open(tester, [
        AppRoutes.municipalNotifications,
        '${AppRoutes.municipalReportReview}?reportId=CV-1',
        '${AppRoutes.municipalVerification}?reportId=CV-1',
      ], AppRoutes.municipalAssignTeam);
      await tester.tap(find.text('Unit Alpha'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Assign Unit Alpha'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Assign'));
      await tester.pumpAndSettle();
      expect(find.text('Team assigned'), findsOneWidget);
    }

    testWidgets('leads to Incoming Reports', (tester) async {
      await assign(tester);
      await tester.tap(find.text('Back to incoming reports'));
      await tester.pumpAndSettle();
      expect(find.byType(MunicipalInboxScreen), findsOneWidget);
    });

    testWidgets('and Back shows the report, not the finished checklist', (
      tester,
    ) async {
      await assign(tester);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Start the review first'), findsNothing);
      expect(find.byType(MunicipalReportProgressScreen), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(MunicipalNotificationsScreen), findsOneWidget);
    });
  });

  group('a report that is closed already', () {
    Future<void> openClosed(WidgetTester tester) async {
      seed({'status': 'RESOLVED', 'approvedAt': '2026-12-04T09:00:00.000Z'});
      await open(tester, [
        AppRoutes.municipalNotifications,
      ], AppRoutes.municipalReportProgress);
      expect(find.text('This report is closed'), findsOneWidget);
    }

    testWidgets('leads to Active Reports', (tester) async {
      await openClosed(tester);
      await tester.tap(find.text('Back to active reports'));
      await tester.pumpAndSettle();
      expect(find.byType(MunicipalActiveReportsScreen), findsOneWidget);
    });

    testWidgets('shows how it closed, one Back away from Notifications', (
      tester,
    ) async {
      await openClosed(tester);
      await tester.tap(find.text('See how it closed'));
      await tester.pumpAndSettle();
      expect(find.byType(MunicipalResolutionDetailsScreen), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(MunicipalNotificationsScreen), findsOneWidget);
    });

    testWidgets('leads from how it closed to Closed Reports', (tester) async {
      await openClosed(tester);
      await tester.tap(find.text('See how it closed'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Back to closed reports'));
      await tester.pumpAndSettle();
      expect(find.byType(MunicipalResolvedReportsScreen), findsOneWidget);
    });
  });

  testWidgets('Back after rejecting shows how it closed, not the checklist', (
    tester,
  ) async {
    seed({'status': 'UNDER_REVIEW'});
    await open(tester, [
      AppRoutes.municipalNotifications,
      '${AppRoutes.municipalReportReview}?reportId=CV-1',
    ], AppRoutes.municipalVerification);
    await tester.tap(find.text('Reject report'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Duplicate report'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Sent in twice.');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Reject report').last);
    await tester.pumpAndSettle();
    expect(find.text('Report rejected'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Why it was rejected'), findsOneWidget);
    expect(find.text('Share'), findsNothing);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(MunicipalNotificationsScreen), findsOneWidget);
  });

  testWidgets('the Send back sheet stays above the keyboard', (tester) async {
    seed({...evidence, 'overdue': false, 'dueAt': '2027-01-05T17:00:00.000Z'});
    await open(tester, [], AppRoutes.municipalReportProgress);
    tester.view.physicalSize = const Size(320, 700);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Send back'));
    await tester.pumpAndSettle();
    await tester.showKeyboard(find.byType(TextField));
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pumpAndSettle();
    expect(tester.getRect(find.byType(TextField)).bottom, lessThan(400));
    await tester.enterText(find.byType(TextField), 'Still full.');
    await tester.pumpAndSettle();
    final send = find.text('Send back').last;
    await tester.ensureVisible(send);
    await tester.pumpAndSettle();
    expect(tester.getRect(send).bottom, lessThan(400));
    await tester.tap(send);
    await tester.pumpAndSettle();
    expect(find.text('What needs to change'), findsOneWidget);
    expect(find.text('Still full.'), findsOneWidget);
  });
}
