import 'package:civic_voice/core/theme/app_theme.dart';
import 'package:civic_voice/features/admin/models/admin_maintenance_team_data.dart';
import 'package:civic_voice/features/admin/services/admin_maintenance_team_directory.dart';
import 'package:civic_voice/features/municipal/models/incoming_report.dart';
import 'package:civic_voice/features/municipal/models/resolved_report.dart';
import 'package:civic_voice/features/municipal/screens/municipal_assign_team_screen.dart';
import 'package:civic_voice/features/municipal/screens/municipal_report_progress_screen.dart';
import 'package:civic_voice/features/municipal/screens/municipal_report_review_screen.dart';
import 'package:civic_voice/features/municipal/screens/municipal_resolution_details_screen.dart';
import 'package:civic_voice/features/municipal/screens/municipal_verification_screen.dart';
import 'package:civic_voice/features/municipal/services/municipal_report_directory.dart';
import 'package:civic_voice/models/ghana_assemblies_data.dart';
import 'package:civic_voice/models/region.dart';
import 'package:civic_voice/models/report_status.dart';
import 'package:civic_voice/models/team_availability.dart';
import 'package:civic_voice/widgets/journey_history.dart';
import 'package:civic_voice/services/app_cache_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The officer's pages for one report, in the wording the web uses too.
void main() {
  final directory = MunicipalReportDirectory.instance;
  final teams = MaintenanceTeamDirectory.instance;
  late List<IncomingReportItem> oldReports;
  late List<MaintenanceTeam> oldTeams;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppCacheService.instance.initialize(accountId: 'officer-fixture');
    ReportHistoryCard.debugLoader = (_) async => const [];
    oldReports = directory.reports.value;
    oldTeams = teams.teams.value;
    directory.verificationDrafts.clear();
  });
  tearDown(() {
    ReportHistoryCard.debugLoader = null;
    directory.reports.value = oldReports;
    teams.teams.value = oldTeams;
    directory.verificationDrafts.clear();
  });

  Future<void> show(
    WidgetTester tester,
    Widget screen, {
    Size size = const Size(428, 2600),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(theme: AppTheme.light, home: screen));
    await tester.pumpAndSettle();
  }

  Map<String, dynamic> record(Map<String, dynamic> more) => {
    'id': 'record-1',
    'publicReference': 'CV-1',
    'title': 'Blocked drain',
    'description': 'Water is backing up on the road.',
    'location': 'Community Road',
    'category': 'Sanitation',
    'status': 'SUBMITTED',
    'createdAt': '2026-12-01T09:00:00.000Z',
    'citizen': {'fullName': 'Test Citizen', 'phone': '+233500000000'},
    ...more,
  };
  void seed(Map<String, dynamic> more) =>
      directory.reports.value = [IncomingReportItem.fromApi(record(more))];

  VoidCallback? pressOf(WidgetTester tester, String label) => tester
      .widget<ButtonStyleButton>(
        find
            .ancestor(
              of: find.text(label),
              matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
            )
            .first,
      )
      .onPressed;

  group('Review', () {
    testWidgets('a phone names the report first, then who sent it', (
      tester,
    ) async {
      await show(
        tester,
        const MunicipalReportReviewScreen(
          referenceId: 'CV-SAMPLE',
          status: ReportStatus.submitted,
        ),
      );
      expect(find.text('Report CV-SAMPLE'), findsOneWidget);
      for (final heading in [
        'Citizen information',
        'Confidence signals',
        'Evidence',
        'Location',
        'Progress',
      ]) {
        expect(find.text(heading), findsOneWidget, reason: heading);
      }
      expect(find.text('High confidence · 75/95'), findsOneWidget);
      expect(find.text('Phone to pin: 42 m'), findsOneWidget);
      expect(find.text('Photo to pin: 86 m'), findsOneWidget);
      expect(find.text('Confirmed by 2 people nearby'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('Severe Pothole on Main St.')).dy,
        lessThan(tester.getTopLeft(find.text('Citizen information')).dy),
      );
      // One way on: rejecting is chosen on the checklist, never here first.
      expect(find.text('Continue verification'), findsOneWidget);
      expect(find.textContaining('Reject'), findsNothing);
      expect(find.byIcon(AppIcons.statusUnderReview), findsWidgets);
    });

    testWidgets('a wide page puts the evidence beside the details', (
      tester,
    ) async {
      await show(
        tester,
        const MunicipalReportReviewScreen(),
        size: const Size(1280, 1600),
      );
      final details = tester.getTopLeft(find.text('Citizen information'));
      final evidence = tester.getTopLeft(find.text('Evidence'));
      expect(evidence.dx, greaterThan(details.dx + 300));
      expect((evidence.dy - details.dy).abs(), lessThan(4));
    });

    testWidgets('a report just combined offers the undo', (tester) async {
      // What the list sends right after a combine: no `combinedInto` yet.
      seed({
        'status': 'REJECTED',
        'duplicateOfId': 'record-2',
        'combinedAt': DateTime.now().toUtc().toIso8601String(),
      });
      await show(
        tester,
        const MunicipalReportReviewScreen(referenceId: 'CV-1'),
      );
      expect(find.textContaining('Combined with another report'), findsOne);
      expect(find.text('Undo combine'), findsOneWidget);
      expect(find.text('Start review'), findsNothing);
    });

    testWidgets('a guest has no buttons to call or message them', (
      tester,
    ) async {
      seed({
        'citizen': {'fullName': 'Guest', 'phone': null, 'isGuest': true},
      });
      await show(
        tester,
        const MunicipalReportReviewScreen(referenceId: 'CV-1'),
      );
      expect(find.text('Guest report, no phone number'), findsOneWidget);
      expect(find.byTooltip('Call Guest'), findsNothing);
      expect(find.byTooltip('Message Guest'), findsNothing);
    });

    for (final (score, tier) in [(39, 'Low'), (40, 'Moderate'), (70, 'High')]) {
      testWidgets('a score of $score reads $tier', (tester) async {
        directory.reports.value = [
          IncomingReportItem(
            apiId: 'internal-$score',
            referenceId: 'CV-1',
            title: 'Tier',
            description: '',
            locationLabel: 'Boundary Road',
            category: ReportCategory.infrastructure,
            status: ReportStatus.submitted,
            timeAgo: '',
            citizenName: 'Test Citizen',
            citizenPhone: '+233500000000',
            citizenLowTrust: score == 39,
            confidence: ReportConfidence(
              score: score,
              seconderContribution: 0,
              seconderCount: 0,
            ),
          ),
        ];
        await show(
          tester,
          const MunicipalReportReviewScreen(referenceId: 'CV-1'),
        );
        expect(find.text('$tier confidence · $score/95'), findsOneWidget);
        expect(
          find.textContaining('Low-trust account'),
          score == 39 ? findsOneWidget : findsNothing,
        );
      });
    }

    testWidgets('opening a report never claims it', (tester) async {
      seed({'reviewer': null, 'reviewedByCurrentUser': false});
      await show(
        tester,
        const MunicipalReportReviewScreen(referenceId: 'CV-1'),
      );
      expect(find.text('Start review'), findsOneWidget);
      expect(find.text('Continue verification'), findsNothing);
    });

    testWidgets("another officer's review is read only and says whose it is", (
      tester,
    ) async {
      seed({
        'status': 'UNDER_REVIEW',
        'reviewer': {
          'publicId': 'MUN-OTHER',
          'fullName': 'Ama Mensah',
          'phone': '+233500000001',
        },
        'reviewedByCurrentUser': false,
      });
      await show(
        tester,
        const MunicipalReportReviewScreen(referenceId: 'CV-1'),
      );
      expect(
        find.text('Ama Mensah is reviewing this report. You can view it.'),
        findsOneWidget,
      );
      for (final action in ['Start review', 'Continue verification']) {
        expect(find.text(action), findsNothing, reason: action);
      }
    });

    testWidgets('a report with no photos says so', (tester) async {
      await show(
        tester,
        const MunicipalReportReviewScreen(
          initialState: MunicipalReportReviewViewState.noEvidence,
        ),
      );
      expect(find.text('No photos attached.'), findsOneWidget);
    });
  });

  group('Verify', () {
    testWidgets('four checks open the way to assignment, the fifth does not '
        'matter', (tester) async {
      var assigning = 0;
      await show(
        tester,
        MunicipalVerificationScreen(onAssignTeam: () => assigning++),
      );
      expect(find.text('0 of 4 required checks done'), findsOneWidget);
      expect(find.text('Optional'), findsOneWidget);
      expect(pressOf(tester, 'Save checklist'), isNull);
      for (final label in [
        'Citizen contacted',
        'Issue confirmed',
        'Photos reviewed',
        'Location validated',
      ]) {
        await tester.tap(find.text(label));
        await tester.pump();
      }
      expect(
        find.text('3 of 4 required checks done · Not saved'),
        findsOneWidget,
      );
      expect(pressOf(tester, 'Continue to assignment'), isNull);
      expect(pressOf(tester, 'Save checklist'), isNotNull);

      await tester.tap(find.text('Not duplicate'));
      await tester.pump();
      await tester.tap(find.text('Continue to assignment'));
      await tester.pumpAndSettle();
      expect(assigning, 1);
    });

    testWidgets('rejecting needs a reason and a category', (tester) async {
      await show(tester, const MunicipalVerificationScreen());
      await tester.tap(find.text('Reject report'));
      await tester.pumpAndSettle();
      expect(find.text('Reject this report?'), findsOneWidget);
      final confirm = find.widgetWithText(FilledButton, 'Reject report');
      bool ready() => tester.widget<FilledButton>(confirm).onPressed != null;
      expect(ready(), isFalse);
      await tester.enterText(find.byType(TextField), 'Not a real pothole.');
      await tester.pump();
      expect(ready(), isFalse);
      await tester.tap(find.text('False report'));
      await tester.pump();
      expect(ready(), isTrue);
      await tester.tap(confirm);
      await tester.pumpAndSettle();
      expect(find.text('Report rejected'), findsOneWidget);
      expect(find.text('The reporter has been told why.'), findsOneWidget);
      expect(find.text('Back to incoming reports'), findsOneWidget);
    });

    testWidgets('Try again after a failed load opens the checklist', (
      tester,
    ) async {
      seed({
        'status': 'UNDER_REVIEW',
        'reviewer': {'publicId': 'MUN-1', 'fullName': 'Test Officer'},
        'reviewedByCurrentUser': true,
      });
      await show(
        tester,
        const MunicipalVerificationScreen(
          referenceId: 'CV-1',
          initialState: MunicipalVerificationViewState.error,
        ),
      );
      expect(find.text("Couldn't load the report"), findsOneWidget);
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(find.text("Couldn't load the report"), findsNothing);
      expect(find.text('Continue to assignment'), findsOneWidget);
    });

    testWidgets('only the officer reviewing it can use the checklist', (
      tester,
    ) async {
      seed({'status': 'UNDER_REVIEW', 'reviewedByCurrentUser': false});
      await show(
        tester,
        const MunicipalVerificationScreen(referenceId: 'CV-1'),
      );
      expect(find.text('Start the review first'), findsOneWidget);
      expect(find.text('Checklist'), findsNothing);
    });
  });

  group('Assign', () {
    MaintenanceTeam team(
      String name, {
      TeamAvailability availability = TeamAvailability.available,
      String? lead,
      int jobs = 0,
    }) => MaintenanceTeam(
      teamId: name,
      name: name,
      region: Region.ashanti,
      assembly: assemblyNamed(Region.ashanti, 'Kumasi'),
      memberUserIds: const [],
      createdAt: DateTime(2025),
      availability: availability,
      leadUserId: lead,
      leadName: lead,
      openJobs: jobs,
    );
    setUp(
      () => teams.teams.value = [
        team('Unit Alpha', lead: 'Kofi Boateng', jobs: 1),
        team('Unit Bravo'),
        team('Unit Charlie', availability: TeamAvailability.busy, jobs: 3),
        team('Unit Delta', availability: TeamAvailability.offDuty),
      ],
    );

    testWidgets('every team is listed and none is picked for the officer', (
      tester,
    ) async {
      await show(tester, const MunicipalAssignTeamScreen());
      expect(find.text('Lead: Kofi Boateng · Available'), findsOneWidget);
      expect(find.text('No lead set · Available'), findsOneWidget);
      expect(find.text('No lead set · Busy · 3 open jobs'), findsOneWidget);
      expect(find.text('Unit Delta'), findsOneWidget);
      expect(pressOf(tester, 'Assign team'), isNull);

      await tester.tap(find.text('Unit Delta'));
      await tester.pumpAndSettle();
      expect(find.text('Assign team'), findsOneWidget);
    });

    testWidgets('Available and search narrow the list', (tester) async {
      await show(tester, const MunicipalAssignTeamScreen());
      await tester.tap(find.text('Available'));
      await tester.pumpAndSettle();
      expect(find.text('Unit Bravo'), findsOneWidget);
      expect(find.text('Unit Charlie'), findsNothing);
      expect(find.text('Unit Delta'), findsNothing);
      await tester.tap(find.text('All'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Search maintenance teams'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Bravo');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
      expect(find.text('Unit Bravo'), findsOneWidget);
      expect(find.text('Unit Alpha'), findsNothing);
    });

    testWidgets('the team is confirmed before the report is handed over', (
      tester,
    ) async {
      await show(tester, const MunicipalAssignTeamScreen());
      await tester.tap(find.text('Unit Alpha'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Assign Unit Alpha'));
      await tester.pumpAndSettle();
      expect(find.text('Assign Unit Alpha?'), findsOneWidget);
      await tester.tap(find.text('Assign'));
      await tester.pumpAndSettle();
      expect(find.text('Team assigned'), findsOneWidget);
      expect(find.text('Unit Alpha has this report now.'), findsOneWidget);
      expect(find.text('Kofi Boateng'), findsOneWidget);
    });

    testWidgets('an unfinished checklist blocks it', (tester) async {
      seed({'status': 'UNDER_REVIEW', 'reviewedByCurrentUser': true});
      await show(tester, const MunicipalAssignTeamScreen(referenceId: 'CV-1'));
      expect(find.text('Finish the checklist first'), findsOneWidget);
      expect(find.text('Unit Alpha'), findsNothing);
    });

    testWidgets('with no teams the way out leads, and the review is kept', (
      tester,
    ) async {
      teams.teams.value = const [];
      seed({
        'status': 'UNDER_REVIEW',
        'reviewedByCurrentUser': true,
        'verifiedAt': '2026-12-02T09:00:00.000Z',
      });
      var left = 0;
      await show(
        tester,
        MunicipalAssignTeamScreen(
          referenceId: 'CV-1',
          initialState: MunicipalAssignTeamViewState.empty,
          onBackToList: () => left++,
        ),
      );
      expect(find.text('No teams yet'), findsOneWidget);
      expect(find.text('Try again'), findsOneWidget);
      await tester.tap(find.text('Back to incoming reports'));
      await tester.pumpAndSettle();
      expect(left, 1);
      final kept = directory.byReferenceId('CV-1')!;
      expect(kept.status, ReportStatus.underReview);
      expect(kept.verifiedAt, isNotNull);
    });

    testWidgets('a team list that failed to load is not called empty', (
      tester,
    ) async {
      teams.teams.value = const [];
      seed({
        'status': 'UNDER_REVIEW',
        'reviewedByCurrentUser': true,
        'verifiedAt': '2026-12-02T09:00:00.000Z',
      });
      // No Firebase here, so the read on opening fails.
      await show(
        tester,
        const MunicipalAssignTeamScreen(
          referenceId: 'CV-1',
          initialState: MunicipalAssignTeamViewState.loading,
        ),
      );
      expect(find.text("Couldn't load the teams"), findsOneWidget);
      expect(find.text('Try again'), findsOneWidget);
      expect(find.text('No teams yet'), findsNothing);
    });

    testWidgets('a job moves to another team, without the one that has it', (
      tester,
    ) async {
      seed({
        'status': 'IN_PROGRESS',
        'reviewedByCurrentUser': true,
        'assignedTeamId': 'old',
        'assignedTeamName': 'Unit Bravo',
        'overdue': false,
        'dueAt': '2026-12-30T17:00:00.000Z',
      });
      await show(tester, const MunicipalAssignTeamScreen(referenceId: 'CV-1'));
      expect(find.text('Change team'), findsWidgets);
      expect(find.text('Unit Bravo has it now.'), findsOneWidget);
      expect(find.text('Unit Bravo'), findsNothing);
      expect(find.text("Unit Bravo's deadline is removed."), findsOneWidget);
      await tester.tap(find.text('Unit Alpha'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Move to Unit Alpha'));
      await tester.pumpAndSettle();
      expect(
        find.text(
          'Unit Bravo is told to stop and its progress is cleared. '
          'Unit Alpha starts fresh.',
        ),
        findsOneWidget,
      );
      await tester.tap(find.text('Move'));
      await tester.pumpAndSettle();
      expect(find.text('Team changed'), findsOneWidget);
      expect(find.text('Back to active reports'), findsOneWidget);
    });
  });

  group('Progress', () {
    testWidgets('work under way can be watched, not changed', (tester) async {
      seed({
        'status': 'IN_PROGRESS',
        'startedAt': '2026-12-02T09:00:00.000Z',
        'progressPercent': 40,
        'maintenanceProgressNotes': 'Clearing the north side.',
        'assignedTeamName': 'Roads Crew A',
      });
      await show(
        tester,
        const MunicipalReportProgressScreen(referenceId: 'CV-1'),
      );
      expect(find.text('Roads Crew A'), findsOneWidget);
      expect(find.text('40%'), findsOneWidget);
      expect(find.text('Clearing the north side.'), findsOneWidget);
      expect(find.text('Approve & close'), findsNothing);
      expect(find.text('Send back'), findsNothing);
      // Another officer assigned it.
      expect(find.text('Take back'), findsNothing);
      expect(find.text('Change team'), findsNothing);
    });

    testWidgets('the officer who assigned it can take it back or move it', (
      tester,
    ) async {
      seed({
        'status': 'IN_PROGRESS',
        'reviewedByCurrentUser': true,
        'assignedTeamName': 'Unit Bravo',
      });
      final opened = <String>[];
      await show(
        tester,
        MunicipalReportProgressScreen(
          referenceId: 'CV-1',
          onChangeTeam: () => opened.add('teams'),
          onOpenReview: () => opened.add('review'),
        ),
      );
      await tester.tap(find.text('Change team'));
      expect(opened, ['teams']);
      await tester.tap(find.text('Take back'));
      await tester.pumpAndSettle();
      expect(find.text('Take this report back?'), findsOneWidget);
      await tester.tap(find.text('Take back').last);
      await tester.pumpAndSettle();
      expect(opened, ['teams', 'review']);
      expect(directory.reports.value.single.status, ReportStatus.underReview);
      // Anyone still on this page is sent to the review.
      expect(find.text('This report is back in review'), findsOneWidget);
    });

    testWidgets('finished work without a note or photos can only go back', (
      tester,
    ) async {
      seed({'status': 'PENDING_APPROVAL', 'resolutionNotes': 'Done.'});
      await show(
        tester,
        const MunicipalReportProgressScreen(referenceId: 'CV-1'),
      );
      expect(
        find.text(
          'The note or the photos are missing, so this can only be sent back.',
        ),
        findsOneWidget,
      );
      expect(pressOf(tester, 'Approve & close'), isNull);
      expect(pressOf(tester, 'Send back'), isNotNull);
    });

    testWidgets('offline shows the report and no way to change it', (
      tester,
    ) async {
      await show(
        tester,
        const MunicipalReportProgressScreen(
          status: ReportStatus.pendingApproval,
          initialState: MunicipalReportProgressViewState.offline,
        ),
      );
      expect(find.text('Progress'), findsOneWidget);
      expect(pressOf(tester, 'Send back'), isNull);
      expect(pressOf(tester, 'Approve & close'), isNull);
    });

    testWidgets('approval ends on a page that offers to share it', (
      tester,
    ) async {
      await show(
        tester,
        const MunicipalReportProgressScreen(
          initialState: MunicipalReportProgressViewState.approved,
        ),
      );
      expect(find.text('Report resolved'), findsOneWidget);
      expect(find.text('Share'), findsOneWidget);
      expect(find.text('Back to active reports'), findsOneWidget);
    });

    testWidgets('a report closed meanwhile leads to how it closed', (
      tester,
    ) async {
      seed({'status': 'RESOLVED', 'approvedAt': '2026-12-04T09:00:00.000Z'});
      var opened = 0, left = 0;
      await show(
        tester,
        MunicipalReportProgressScreen(
          referenceId: 'CV-1',
          onOpenClosed: () => opened++,
          onBackToActive: () => left++,
        ),
      );
      await tester.tap(find.text('See how it closed'));
      expect(opened, 1);
      await tester.tap(find.text('Back to active reports'));
      expect(left, 1);
    });
  });

  group('Closed', () {
    testWidgets('a resolved report leads with how it ended', (tester) async {
      seed({
        'status': 'RESOLVED',
        'approvedAt': '2026-12-03T21:00:00.000Z',
        'resolutionNotes': 'Cleared the drain.',
        'assignedTeamName': 'Roads Crew A',
      });
      await show(
        tester,
        MunicipalResolutionDetailsScreen(
          data: ResolvedReportItem.fromReport(directory.reports.value.single),
        ),
      );
      expect(find.text('Cleared the drain.'), findsOneWidget);
      expect(find.textContaining('took 2.5 days'), findsOneWidget);
      expect(find.text('Share'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('Resolution')).dy,
        lessThan(tester.getTopLeft(find.text('Progress')).dy),
      );
    });

    testWidgets('a rejected report says why, in the reporter\'s words for it', (
      tester,
    ) async {
      seed({
        'status': 'REJECTED',
        'rejectedAt': '2026-12-03T21:00:00.000Z',
        'rejectionReason': 'Outside our area.',
        'rejectionCategory': 'insufficient_evidence',
      });
      await show(
        tester,
        MunicipalResolutionDetailsScreen(
          data: ResolvedReportItem.fromReport(directory.reports.value.single),
        ),
      );
      expect(find.text('Why it was rejected'), findsOneWidget);
      expect(find.text('Outside our area.'), findsOneWidget);
      expect(
        find.textContaining('Insufficient evidence · Rejected'),
        findsOneWidget,
      );
      expect(find.text('Resolution'), findsNothing);
    });

    testWidgets('a combined report can be put back for 7 days', (tester) async {
      Future<void> open(int daysAgo) async {
        final at = DateTime.now().subtract(Duration(days: daysAgo));
        seed({
          'status': 'REJECTED',
          'rejectedAt': at.toUtc().toIso8601String(),
          'rejectionCategory': 'DUPLICATE_REPORT',
          'duplicateOfId': 'original',
          'combinedAt': at.toUtc().toIso8601String(),
        });
        await show(
          tester,
          MunicipalResolutionDetailsScreen(
            key: ValueKey(daysAgo),
            data: ResolvedReportItem.fromReport(directory.reports.value.single),
          ),
        );
      }

      await open(1);
      expect(find.textContaining('Combined with'), findsOneWidget);
      expect(find.text('Undo combine'), findsOneWidget);
      await open(8);
      expect(find.textContaining('Combined with'), findsOneWidget);
      expect(find.text('Undo combine'), findsNothing);
    });

    test('how long it took is plain', () {
      final from = DateTime.utc(2026, 12);
      String? took(Duration after) =>
          MunicipalResolutionDetailsScreen.duration(from, from.add(after));
      expect(took(const Duration(days: 1)), 'took 1 day');
      expect(took(const Duration(days: 3)), 'took 3 days');
      expect(took(const Duration(hours: 60)), 'took 2.5 days');
      expect(took(const Duration(days: -1)), isNull);
    });
  });
}
