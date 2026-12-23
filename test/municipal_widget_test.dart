import 'package:civic_voice/widgets/search_filter_list.dart';
import 'package:civic_voice/widgets/focused_search.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:civic_voice/services/app_cache_service.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:civic_voice/main.dart' as app;
import 'package:civic_voice/core/theme/app_theme.dart';
import 'package:civic_voice/features/admin/models/admin_maintenance_team_data.dart';
import 'package:civic_voice/features/admin/services/admin_maintenance_team_directory.dart';
import 'package:civic_voice/features/municipal/models/incoming_report.dart';
import 'package:civic_voice/features/municipal/models/resolved_report.dart';
import 'package:civic_voice/features/municipal/services/municipal_report_directory.dart';
import 'package:civic_voice/features/municipal/screens/municipal_active_reports_screen.dart';
import 'package:civic_voice/features/municipal/screens/municipal_assign_team_screen.dart';
import 'package:civic_voice/features/municipal/screens/municipal_dashboard_screen.dart';
import 'package:civic_voice/features/municipal/screens/municipal_inbox_screen.dart';
import 'package:civic_voice/features/municipal/screens/municipal_notifications_screen.dart';
import 'package:civic_voice/features/municipal/screens/municipal_profile_screen.dart';
import 'package:civic_voice/features/municipal/screens/municipal_report_progress_screen.dart';
import 'package:civic_voice/features/municipal/screens/municipal_report_review_screen.dart';
import 'package:civic_voice/features/municipal/screens/municipal_resolution_details_screen.dart';
import 'package:civic_voice/features/municipal/screens/municipal_resolved_reports_screen.dart';
import 'package:civic_voice/features/municipal/screens/municipal_verification_screen.dart';
import 'package:civic_voice/models/ghana_assemblies_data.dart';
import 'package:civic_voice/models/region.dart';
import 'package:civic_voice/models/report_status.dart';
import 'package:civic_voice/models/team_availability.dart';
import 'package:civic_voice/utils/time_greeting.dart';
import 'package:civic_voice/services/notification_directory.dart';
import 'package:civic_voice/widgets/collapsible_list_header.dart';
import 'package:civic_voice/widgets/glass_card.dart';
import 'package:civic_voice/widgets/profile_edit_button.dart';

Finder _sectionCard(String label) =>
    find.ancestor(of: find.text(label), matching: find.byType(GlassCard));

/// Replaces the live `MaintenanceTeamDirectory` with 4 predictable teams for
/// the Assign Team tests below, restoring the original directory state
/// afterwards — these tests exercise Assign Team against the same real,
/// shared directory Admin's own Maintenance Teams screen manages, not a
/// separate Municipal-only mock, so they must clean up after themselves.
List<MaintenanceTeam> _seedAssignTeamTestTeams() {
  final original = MaintenanceTeamDirectory.instance.teams.value;
  addTearDown(() => MaintenanceTeamDirectory.instance.teams.value = original);

  final assembly = assemblyNamed(Region.ashanti, 'Kumasi');
  final teams = [
    MaintenanceTeam(
      teamId: 'TEST-TEAM-ALPHA',
      name: 'Unit Alpha',
      region: Region.ashanti,
      assembly: assembly,
      memberUserIds: const [],
      createdAt: DateTime(2025, 1, 1),
    ),
    MaintenanceTeam(
      teamId: 'TEST-TEAM-BRAVO',
      name: 'Unit Bravo',
      region: Region.ashanti,
      assembly: assembly,
      memberUserIds: const [],
      createdAt: DateTime(2025, 1, 1),
    ),
    MaintenanceTeam(
      teamId: 'TEST-TEAM-CHARLIE',
      name: 'Unit Charlie',
      region: Region.ashanti,
      assembly: assembly,
      memberUserIds: const [],
      createdAt: DateTime(2025, 1, 1),
      availability: TeamAvailability.busy,
    ),
    MaintenanceTeam(
      teamId: 'TEST-TEAM-DELTA',
      name: 'Unit Delta',
      region: Region.ashanti,
      assembly: assembly,
      memberUserIds: const [],
      createdAt: DateTime(2025, 1, 1),
      availability: TeamAvailability.offDuty,
    ),
  ];
  MaintenanceTeamDirectory.instance.teams.value = teams;
  return teams;
}

/// Snapshots the live `MunicipalReportDirectory` and restores it after the
/// test — for tests that trigger a real verify/reject/assign-team action,
/// which mutate this shared singleton the same way a Firestore write would.
void _preserveMunicipalReportDirectory() {
  final original = MunicipalReportDirectory.instance.reports.value;
  addTearDown(() => MunicipalReportDirectory.instance.reports.value = original);
}

/// Snapshots the live `NotificationDirectory` read ledger and restores it
/// after the test — for tests that open a real notifications screen, which
/// marks ids read for real against this same shared singleton.
void _preserveNotificationReadIds() {
  final original = NotificationDirectory.instance.readIds.value;
  addTearDown(() => NotificationDirectory.instance.readIds.value = original);
}

Future<void> _applyFocusedQuery(
  WidgetTester tester,
  String hint,
  String query,
) async {
  await tester.tap(find.text(hint));
  await tester.pumpAndSettle();
  await tester.enterText(find.byType(TextField), query);
  await tester.testTextInput.receiveAction(TextInputAction.search);
  await tester.pumpAndSettle();
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppCacheService.instance.initialize(accountId: 'municipal-test');
  });
  testWidgets('Municipal Dashboard renders its loaded state', (
    WidgetTester tester,
  ) async {
    // Tall surface so the Dashboard's scrollable content renders in full —
    // ListView only builds what's within the viewport.
    tester.view.physicalSize = const Size(428, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    // Explicit loaded state — independent of whatever initialState main.dart
    // happens to be set to for manual preview of other states.
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const MunicipalDashboardScreen(
          initialState: MunicipalDashboardViewState.loaded,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('CivicVoice'), findsOneWidget);
    expect(find.text('Recent Reports'), findsOneWidget);
    expect(find.text('Assignment Summary'), findsOneWidget);
  });

  testWidgets(
    'Municipal Dashboard municipality card reads as assigned, not a picker '
    'the officer can open',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(428, 2600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: const MunicipalDashboardScreen(
            initialState: MunicipalDashboardViewState.loaded,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.text('${timeBasedGreeting()}, Alex Johnston'),
        findsOneWidget,
      );
      expect(find.text('Springfield District'), findsOneWidget);
      // A chevron-down is the "tap to open a picker" affordance — it must
      // not be present now that officers can't self-select a municipality.
      expect(find.byIcon(AppIcons.chevronDown), findsNothing);
    },
  );

  testWidgets(
    'Municipal routes connect dashboard, inbox, review, verification, active, '
    'resolved, details, and profile',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(428, 2600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      Future<void> advanceRoute() async {
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 600));
      }

      await tester.pumpWidget(
        const app.CivicVoiceApp(initialRoute: app.AppRoutes.municipalDashboard),
      );
      await advanceRoute();

      expect(find.text('Recent Reports'), findsOneWidget);

      await tester.tap(find.text('Inbox'));
      await advanceRoute();

      expect(find.text('Incoming Reports'), findsOneWidget);

      await tester.tap(find.text('Traffic Light Malfunction'));
      await advanceRoute();

      expect(find.text('Report Review'), findsOneWidget);

      await tester.tap(find.text('Verify Report'));
      await advanceRoute();

      expect(find.text('Verify Report'), findsWidgets);

      await tester.tap(find.byIcon(AppIcons.back));
      await advanceRoute();

      expect(find.text('Report Review'), findsOneWidget);

      await tester.tap(find.byIcon(AppIcons.back));
      await advanceRoute();

      expect(find.text('Incoming Reports'), findsOneWidget);

      await tester.tap(find.text('Active'));
      await advanceRoute();

      expect(find.text('Active Reports'), findsOneWidget);

      await tester.tap(find.text('Severe Pothole on Main St.'));
      await advanceRoute();

      expect(find.text('Report Progress'), findsOneWidget);

      await tester.tap(find.byIcon(AppIcons.back));
      await advanceRoute();

      expect(find.text('Active Reports'), findsOneWidget);

      await tester.tap(find.byIcon(AppIcons.statusResolved).last);
      await advanceRoute();

      expect(find.text('Closed Reports'), findsOneWidget);

      final resolvedReport = find.textContaining('Streetlight Outage');
      await tester.ensureVisible(resolvedReport);
      await tester.tap(resolvedReport);
      await advanceRoute();

      expect(find.text('Resolution Details'), findsOneWidget);

      await tester.tap(find.byIcon(AppIcons.back));
      await advanceRoute();

      expect(find.text('Closed Reports'), findsOneWidget);

      await tester.tap(find.byTooltip('Account options'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(PopupMenuItem<String>, 'Profile'));
      await advanceRoute();

      expect(find.text('Municipal Profile'), findsOneWidget);
    },
  );

  for (final state in MunicipalInboxViewState.values) {
    testWidgets('Municipal Inbox renders ${state.name} without error', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(428, 2600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: MunicipalInboxScreen(initialState: state),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Municipal Inbox search filters the list down to No-Results', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(428, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const MunicipalInboxScreen(
          initialState: MunicipalInboxViewState.loaded,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Traffic Light Malfunction'), findsOneWidget);

    await _applyFocusedQuery(
      tester,
      'Search incoming reports...',
      'Pothole on Main St',
    );
    await tester.pumpAndSettle();

    expect(find.text('Traffic Light Malfunction'), findsNothing);
    expect(find.text('No reports match your filters'), findsOneWidget);

    await tester.tap(find.text('Clear all filters'));
    await tester.pumpAndSettle();

    expect(find.text('Traffic Light Malfunction'), findsOneWidget);
  });

  testWidgets(
    'Municipal Inbox No-Results does not overflow with the keyboard open, '
    'and hides the bottom nav while it is',
    (WidgetTester tester) async {
      // A realistic phone height (not the artificially tall surface the
      // other tests use) so a keyboard inset actually squeezes the layout —
      // this is what caught the real-device overflow.
      tester.view.physicalSize = const Size(428, 926);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetViewInsets);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: const MunicipalInboxScreen(
            initialState: MunicipalInboxViewState.noResults,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Simulate the on-screen keyboard opening (a realistic height, roughly
      // matching what actually happened on-device).
      tester.view.viewInsets = const FakeViewPadding(bottom: 340);
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Home'), findsNothing);
      expect(find.text('No reports match your filters'), findsOneWidget);
    },
  );

  testWidgets('Municipal Inbox survives typing character-by-character with the '
      'keyboard open, crossing into and back out of No-Results', (
    WidgetTester tester,
  ) async {
    // Reproduces the real-device crash report exactly: realistic phone
    // size, keyboard already open, typing one character at a time (not
    // setting the whole string in one enterText call) as the filtered
    // list transitions from results -> no-results -> results again.
    tester.view.physicalSize = const Size(428, 926);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewInsets);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const MunicipalInboxScreen(
          initialState: MunicipalInboxViewState.loaded,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Search incoming reports...'));
    await tester.pumpAndSettle();
    tester.view.viewInsets = const FakeViewPadding(bottom: 340);
    await tester.pumpAndSettle();

    // "trafi" is deliberately not a substring of "Traffic Light
    // Malfunction" (double f) — matches results until the last keystroke,
    // then crosses into No-Results, exactly like the bug report.
    var typed = '';
    for (final char in 'trafi'.split('')) {
      typed += char;
      await tester.enterText(find.byType(TextField), typed);
      await tester.pump();
      expect(tester.takeException(), isNull, reason: 'after typing "$typed"');
    }

    expect(find.text('No results for "trafi".'), findsOneWidget);

    // And back out, character by character, returning to real results.
    while (typed.isNotEmpty) {
      typed = typed.substring(0, typed.length - 1);
      await tester.enterText(find.byType(TextField), typed);
      await tester.pump();
      expect(
        tester.takeException(),
        isNull,
        reason: 'after deleting back to "$typed"',
      );
    }

    await tester.tap(find.byTooltip('Close search'));
    await tester.pumpAndSettle();
    expect(find.text('Traffic Light Malfunction'), findsOneWidget);
  });

  for (final state in MunicipalReportReviewViewState.values) {
    testWidgets('Municipal Report Review renders ${state.name} without error', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(428, 2600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: MunicipalReportReviewScreen(initialState: state),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'Municipal Report Review puts evidence beside the details on wide screens',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1280, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: const MunicipalReportReviewScreen(
            initialState: MunicipalReportReviewViewState.loaded,
          ),
        ),
      );
      await tester.pumpAndSettle();

      final details = tester.getTopLeft(find.text('Citizen Information'));
      final evidence = tester.getTopLeft(find.text('Evidence (2)'));
      expect(evidence.dx, greaterThan(details.dx + 300));
      expect((evidence.dy - details.dy).abs(), lessThan(4));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Municipal Report Review shows the full report in its loaded state',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(428, 2600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: const MunicipalReportReviewScreen(
            initialState: MunicipalReportReviewViewState.loaded,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Report Review'), findsOneWidget);
      expect(find.text('#REQ-8421'), findsOneWidget);
      expect(find.text('John Smith'), findsNWidgets(2));
      expect(find.text('Contact Citizen'), findsOneWidget);
      expect(find.text('Pothole on Main St.'), findsOneWidget);
      expect(find.text('Confidence Signals'), findsOneWidget);
      expect(find.text('High confidence · 75/95'), findsOneWidget);
      expect(find.text('Live GPS vs pin: 42m'), findsOneWidget);
      expect(find.text('Photo EXIF vs pin: 86m'), findsOneWidget);
      expect(
        find.text('Community confirmations: 2 of 5 cap — contributed 8/20 pts'),
        findsOneWidget,
      );
      expect(find.text('Evidence (2)'), findsOneWidget);
      expect(find.text('Reject'), findsOneWidget);
      expect(find.text('Verify Report'), findsOneWidget);
      expect(
        tester.getTopLeft(_sectionCard('Contact Citizen')).dy -
            tester.getBottomLeft(_sectionCard('Citizen Information')).dy,
        closeTo(AppSpacing.lg, 0.1),
      );
    },
  );

  testWidgets(
    'Municipal Report Review explains guest contact privacy and disables actions',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(428, 2600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      _preserveMunicipalReportDirectory();

      final guestReport = IncomingReportItem.fromApi({
        'id': 'guest-report-internal',
        'publicReference': 'CV-GUEST-001',
        'title': 'Guest-submitted issue',
        'description': 'Submitted without a registered account.',
        'location': 'Community Road',
        'category': 'Safety',
        'status': 'SUBMITTED',
        'createdAt': DateTime.now().toIso8601String(),
        'citizen': {'fullName': 'Guest', 'phone': null, 'isGuest': true},
        'reviewer': {
          'publicId': 'MUN-TEST',
          'fullName': 'Test Officer',
          'phone': '+233500000000',
        },
        'reviewedByCurrentUser': true,
      });
      MunicipalReportDirectory.instance.reports.value = [guestReport];

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: const MunicipalReportReviewScreen(referenceId: 'CV-GUEST-001'),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.text('Guest report — no contact number provided.'),
        findsOneWidget,
      );
      expect(find.text('Phone unavailable'), findsNothing);

      final iconButtons = tester.widgetList<IconButton>(
        find.byType(IconButton),
      );
      final messageButton = iconButtons.firstWhere(
        (button) => button.tooltip == 'Message Guest',
      );
      final callButton = iconButtons.firstWhere(
        (button) => button.tooltip == 'Call Guest',
      );
      expect(messageButton.onPressed, isNull);
      expect(callButton.onPressed, isNull);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Municipal Report Review renders all confidence badge tiers', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(428, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    _preserveMunicipalReportDirectory();

    for (final (score, tier) in [(39, 'Low'), (40, 'Moderate'), (70, 'High')]) {
      final reference = 'CV-TIER-$score';
      MunicipalReportDirectory.instance.reports.value = [
        IncomingReportItem(
          apiId: 'internal-$score',
          referenceId: reference,
          title: 'Confidence tier report',
          description: 'Tier boundary verification',
          locationLabel: 'Boundary Road',
          category: ReportCategory.infrastructure,
          status: ReportStatus.submitted,
          timeAgo: 'Just now',
          reviewerPublicId: 'MUN-TEST',
          reviewedByCurrentUser: true,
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

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: MunicipalReportReviewScreen(
            key: ValueKey(reference),
            referenceId: reference,
          ),
        ),
      );
      await tester.pump();

      expect(find.text('$tier confidence · $score/95'), findsOneWidget);
      if (score == 39) {
        expect(find.text('Low-trust account'), findsOneWidget);
      }
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets(
    'Municipal Report Review waits for Start review before claiming, like Web',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(428, 2600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      _preserveMunicipalReportDirectory();

      Map<String, dynamic> record(String reference, Object? reviewer) => {
        'id': 'record-$reference',
        'publicReference': reference,
        'title': 'Blocked drain',
        'description': 'Water is backing up on the road.',
        'location': 'Community Road',
        'category': 'Sanitation',
        'status': reviewer == null ? 'SUBMITTED' : 'UNDER_REVIEW',
        'createdAt': DateTime.now().toIso8601String(),
        'citizen': {'fullName': 'Test Citizen', 'phone': '+233500000000'},
        'reviewer': reviewer,
        'reviewedByCurrentUser': false,
      };
      MunicipalReportDirectory.instance.reports.value = [
        IncomingReportItem.fromApi(record('CV-OPEN-001', null)),
        IncomingReportItem.fromApi(
          record('CV-TAKEN-001', {
            'publicId': 'MUN-OTHER',
            'fullName': 'Ama Mensah',
            'phone': '+233500000001',
          }),
        ),
      ];

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: const MunicipalReportReviewScreen(referenceId: 'CV-OPEN-001'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Start review'), findsOneWidget);
      expect(find.text('Verify Report'), findsNothing);
      expect(find.textContaining('could not be started'), findsNothing);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: const MunicipalReportReviewScreen(
            key: ValueKey('taken'),
            referenceId: 'CV-TAKEN-001',
            status: ReportStatus.underReview,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Start review'), findsNothing);
      expect(
        find.text(
          'This review belongs to Ama Mensah. You can view its details.',
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Municipal Report Review No-Evidence shows the inline empty state',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(428, 2600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: const MunicipalReportReviewScreen(
            initialState: MunicipalReportReviewViewState.noEvidence,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Evidence (0)'), findsOneWidget);
      expect(find.text('No photos attached'), findsOneWidget);
    },
  );

  testWidgets('Tapping an Incoming Report navigates to Report Review', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(428, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    IncomingReportItem? tapped;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: MunicipalInboxScreen(
          initialState: MunicipalInboxViewState.loaded,
          onReportTap: (report) => tapped = report,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Traffic Light Malfunction'));
    await tester.pumpAndSettle();

    expect(tapped, isNotNull);
    expect(tapped!.title, 'Traffic Light Malfunction');
  });

  for (final state in MunicipalVerificationViewState.values) {
    testWidgets('Municipal Verification renders ${state.name} without error', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(428, 2600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: MunicipalVerificationScreen(initialState: state),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Municipal Verification enables Verify Report once the four '
      'required checks are confirmed', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(428, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const MunicipalVerificationScreen(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('High'), findsOneWidget);
    expect(
      find.text('75/95 confidence signal · 2 community confirmations'),
      findsOneWidget,
    );
    final checklistHeading = find.text('Verification Checklist');
    final checklist = find
        .ancestor(of: checklistHeading, matching: find.byType(Container))
        .last;
    final summary = _sectionCard('Severe Pothole on Main St.');
    expect(
      tester.getTopLeft(checklist).dy - tester.getBottomLeft(summary).dy,
      closeTo(AppSpacing.lg, 0.1),
    );
    expect(
      tester.getTopLeft(find.text('Rejection category')).dy -
          tester.getBottomLeft(checklist).dy,
      closeTo(AppSpacing.lg, 0.1),
    );

    Widget verifyButton() => tester.widget<FilledButton>(
      find.ancestor(
        of: find.text('Verify Report'),
        matching: find.byType(FilledButton),
      ),
    );

    expect((verifyButton() as FilledButton).onPressed, isNull);

    for (final label in [
      'Issue confirmed',
      'Photos reviewed',
      'Location validated',
    ]) {
      await tester.tap(find.text(label));
      await tester.pump();
    }
    expect((verifyButton() as FilledButton).onPressed, isNull);

    // "Citizen contacted" is optional, matching the API's checklist rule.
    await tester.tap(find.text('Not duplicate'));
    await tester.pump();
    expect((verifyButton() as FilledButton).onPressed, isNotNull);
  });

  testWidgets(
    'Municipal Verification category selection preserves the free-text explanation '
    'field',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(428, 2600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: const MunicipalVerificationScreen(),
        ),
      );
      await tester.pumpAndSettle();

      Color? chipColor() => tester
          .widget<Material>(
            find
                .ancestor(
                  of: find.text('Duplicate Report'),
                  matching: find.byType(Material),
                )
                .first,
          )
          .color;
      expect(chipColor(), Colors.transparent);

      await tester.tap(find.text('Duplicate Report'));
      await tester.pumpAndSettle();

      final field = tester.widget<TextField>(find.byType(TextField));
      expect(field.controller!.text, isEmpty);
      expect(chipColor(), isNot(Colors.transparent));
      expect(find.text('Rejection category'), findsOneWidget);
    },
  );

  testWidgets('Municipal Verification requires a reason before rejection', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(428, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    _preserveMunicipalReportDirectory();

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const MunicipalVerificationScreen(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Reject Report'));
    await tester.pumpAndSettle();

    expect(
      find.text(
        'Choose a rejection category and add a reason before rejecting this report.',
      ),
      findsOneWidget,
    );
    expect(find.text('Reject this report?'), findsNothing);
  });

  testWidgets(
    'Municipal Verification Rejected message confirms the reason when one '
    'was actually provided',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(428, 2600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      _preserveMunicipalReportDirectory();

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: const MunicipalVerificationScreen(),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('False Report'));
      await tester.pump();
      await tester.enterText(find.byType(TextField), 'Not a real pothole.');
      await tester.tap(find.text('Reject Report'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Reject'));
      await tester.pumpAndSettle(const Duration(milliseconds: 600));

      expect(
        find.text('The citizen has been notified with the provided reason.'),
        findsOneWidget,
      );
      // Regression check: the header status badge is a fixed widget.status
      // prop, not derived from _state — without tracking it explicitly it
      // would keep showing "Submitted" even after the report's rejected.
      expect(find.text('Submitted'), findsNothing);
      expect(find.text('Rejected'), findsOneWidget);
    },
  );

  for (final state in MunicipalAssignTeamViewState.values) {
    testWidgets('Municipal Assign Team renders ${state.name} without error', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(428, 2600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: MunicipalAssignTeamScreen(initialState: state),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'Municipal Assign Team shows the report and every team in its loaded state',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(428, 2600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      _seedAssignTeamTestTeams();

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: const MunicipalAssignTeamScreen(
            initialState: MunicipalAssignTeamViewState.loaded,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('#REQ-8421'), findsOneWidget);
      expect(find.text('Severe Pothole on Main St.'), findsOneWidget);
      expect(find.text('Unit Alpha'), findsOneWidget);
      expect(find.text('Unit Bravo'), findsOneWidget);
      expect(find.text('Unit Charlie'), findsOneWidget);
      expect(find.text('Unit Delta'), findsOneWidget);
      final summary = _sectionCard('Severe Pothole on Main St.');
      expect(
        tester.getTopLeft(summary).dy -
            tester
                .getBottomLeft(find.byKey(const ValueKey('expanded_header')))
                .dy,
        closeTo(AppSpacing.sm, 1),
      );
      expect(
        tester.getTopLeft(_sectionCard('Unit Alpha')).dy -
            tester.getBottomLeft(summary).dy,
        closeTo(AppSpacing.lg, 0.1),
      );
      expect(
        tester.getTopLeft(_sectionCard('Unit Bravo')).dy -
            tester.getBottomLeft(_sectionCard('Unit Alpha')).dy,
        closeTo(AppSpacing.sm, 0.1),
      );
      // Unit Alpha is pre-selected, matching every approved reference frame.
      expect(
        find.text(
          'Selected team: Unit Alpha. Confirm below to assign this report.',
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'Municipal Assign Team "Available" filter hides busy and off-duty teams',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(428, 2600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      _seedAssignTeamTestTeams();

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: const MunicipalAssignTeamScreen(),
        ),
      );
      await tester.pumpAndSettle();

      // 'Available' also appears as the availability badge on Alpha/Bravo's
      // team cards too. Scope the tap to the search/filter header.
      await tester.tap(
        find.descendant(
          of: find.byType(SearchFilterHeader),
          matching: find.text('Available'),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Unit Alpha'), findsOneWidget);
      expect(find.text('Unit Bravo'), findsOneWidget);
      expect(find.text('Unit Charlie'), findsNothing);
      expect(find.text('Unit Delta'), findsNothing);
    },
  );

  testWidgets('Municipal Assign Team search narrows the team list', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(428, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    _seedAssignTeamTestTeams();

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const MunicipalAssignTeamScreen(),
      ),
    );
    await tester.pumpAndSettle();

    await _applyFocusedQuery(tester, 'Search teams...', 'Bravo');
    await tester.pumpAndSettle();

    expect(find.text('Unit Alpha'), findsNothing);
    expect(find.text('Unit Bravo'), findsOneWidget);
    expect(find.text('Unit Charlie'), findsNothing);
    expect(find.text('Unit Delta'), findsNothing);
  });

  testWidgets('Municipal Assign Team Try again reopens the assignment', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(428, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    _seedAssignTeamTestTeams();

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const MunicipalAssignTeamScreen(
          initialState: MunicipalAssignTeamViewState.error,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Assignment Failed'), findsOneWidget);

    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();

    // Before the fix the guard rejected the retry and nothing happened.
    expect(find.text('Assign this report?'), findsOneWidget);
  });

  testWidgets('Municipal Verification Try again returns to the checklist', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(428, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const MunicipalVerificationScreen(
          initialState: MunicipalVerificationViewState.failed,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Verification Failed'), findsOneWidget);

    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();

    expect(find.text('Verification Checklist'), findsOneWidget);
  });

  testWidgets(
    'Municipal Assign Team tapping a team selects it, and off-duty teams cannot be selected',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(428, 2600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      _seedAssignTeamTestTeams();

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: const MunicipalAssignTeamScreen(),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Unit Bravo'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Selected team: Unit Bravo.'), findsOneWidget);

      // Unit Delta is off-duty — tapping it must not change the selection.
      await tester.tap(find.text('Unit Delta'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Selected team: Unit Bravo.'), findsOneWidget);
      expect(find.textContaining('Selected team: Unit Delta.'), findsNothing);
    },
  );

  testWidgets(
    'Municipal Assign Team submitting reaches the Team Assigned confirmation',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(428, 2600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      _seedAssignTeamTestTeams();
      _preserveMunicipalReportDirectory();

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: const MunicipalAssignTeamScreen(),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(
        find.ancestor(
          of: find.text('Assign Team'),
          matching: find.byType(FilledButton),
        ),
      );
      await tester.pumpAndSettle(const Duration(milliseconds: 600));

      expect(find.text('Assign this report?'), findsOneWidget);
      await tester.tap(find.text('Assign Team').last);
      await tester.pumpAndSettle();
      expect(find.text('Team Assigned'), findsOneWidget);
      expect(
        find.text('Unit Alpha is now assigned to this report.'),
        findsOneWidget,
      );
      // Regression check: the header status badge is a fixed widget.status
      // prop, not derived from _state — without tracking it explicitly it
      // would keep showing "Under Review" even after a team's been assigned.
      expect(find.text('Under Review'), findsNothing);
      expect(find.text('Assigned'), findsOneWidget);
    },
  );

  testWidgets(
    'Verifying then assigning a team moves a report out of Inbox and into '
    'Active Reports — the real Inbox/Active split',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(428, 2600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      _preserveMunicipalReportDirectory();

      // Starts out submitted — shows in Inbox, not Active.
      await tester.pumpWidget(
        MaterialApp(theme: AppTheme.light, home: const MunicipalInboxScreen()),
      );
      await tester.pumpAndSettle();
      expect(find.text('Traffic Light Malfunction'), findsOneWidget);

      // Verify it — moves submitted -> underReview. Still Inbox-visible:
      // reviewed but no team assigned yet stays in Inbox per Francis's rule.
      MunicipalReportDirectory.instance.verify('CV-1042');
      await tester.pumpWidget(
        MaterialApp(theme: AppTheme.light, home: const MunicipalInboxScreen()),
      );
      await tester.pumpAndSettle();
      expect(find.text('Traffic Light Malfunction'), findsOneWidget);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: const MunicipalActiveReportsScreen(),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Traffic Light Malfunction'), findsNothing);

      // Assign a team — the real "moves from Inbox to Active" transition.
      MunicipalReportDirectory.instance.assignTeam('CV-1042', 'Unit Alpha');

      await tester.pumpWidget(
        MaterialApp(theme: AppTheme.light, home: const MunicipalInboxScreen()),
      );
      await tester.pumpAndSettle();
      expect(find.text('Traffic Light Malfunction'), findsNothing);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: const MunicipalActiveReportsScreen(),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Traffic Light Malfunction'), findsOneWidget);
    },
  );

  for (final state in MunicipalActiveReportsViewState.values) {
    testWidgets(
      'Municipal Active Reports renders ${state.name} without error',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(428, 2600);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            home: MunicipalActiveReportsScreen(initialState: state),
          ),
        );
        await tester.pump();
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'Municipal Active Reports shows every report in its loaded state',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(428, 2600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: const MunicipalActiveReportsScreen(
            initialState: MunicipalActiveReportsViewState.loaded,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Active Reports'), findsOneWidget);
      expect(find.text('Severe Pothole on Main St.'), findsOneWidget);
      expect(find.text('Broken Streetlight'), findsOneWidget);
      expect(find.text('Overflowing Trash Bin'), findsOneWidget);
      expect(find.text('Water Leak Near Curb'), findsOneWidget);
      expect(find.text('Sidewalk Crack'), findsOneWidget);
      expect(find.text('5 reports'), findsOneWidget);
    },
  );

  testWidgets(
    'Municipal Active Reports "In Progress" filter hides assigned and resolved reports',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(428, 2600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: const MunicipalActiveReportsScreen(),
        ),
      );
      await tester.pumpAndSettle();

      // 'In Progress' also appears as the status badge on matching report
      // cards too. Scope the tap to the search/filter header.
      await tester.tap(
        find.descendant(
          of: find.byType(SearchFilterHeader),
          matching: find.text('In Progress'),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Severe Pothole on Main St.'), findsOneWidget);
      expect(find.text('Overflowing Trash Bin'), findsOneWidget);
      expect(find.text('Broken Streetlight'), findsNothing);
      expect(find.text('Water Leak Near Curb'), findsNothing);
      expect(find.text('Sidewalk Crack'), findsNothing);
    },
  );

  testWidgets('Municipal Active Reports search narrows the report list', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(428, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const MunicipalActiveReportsScreen(),
      ),
    );
    await tester.pumpAndSettle();

    await _applyFocusedQuery(tester, 'Search report ID or street...', 'Cedar');
    await tester.pumpAndSettle();

    expect(find.text('Water Leak Near Curb'), findsOneWidget);
    expect(find.text('Severe Pothole on Main St.'), findsNothing);
    expect(find.text('Broken Streetlight'), findsNothing);
    expect(find.text('Overflowing Trash Bin'), findsNothing);
    expect(find.text('Sidewalk Crack'), findsNothing);
  });

  testWidgets('Tapping an Active Report fires onReportTap with that report', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(428, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    IncomingReportItem? tapped;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: MunicipalActiveReportsScreen(
          initialState: MunicipalActiveReportsViewState.loaded,
          onReportTap: (report) => tapped = report,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Severe Pothole on Main St.'));
    await tester.pumpAndSettle();

    expect(tapped, isNotNull);
    expect(tapped!.referenceId, 'REQ-8421');
  });

  testWidgets(
    'Municipal Active Reports sort menu reorders the list by lowest progress',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(428, 2600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: const MunicipalActiveReportsScreen(),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(TextButton, 'Sort'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Lowest Progress'));
      await tester.pumpAndSettle();

      // Water Leak Near Curb (10%) should now sort above Sidewalk Crack
      // (100%) — confirms the sort actually reordered the list rather than
      // being a decorative no-op menu.
      final waterLeakY = tester
          .getTopLeft(find.text('Water Leak Near Curb'))
          .dy;
      final sidewalkY = tester.getTopLeft(find.text('Sidewalk Crack')).dy;
      expect(waterLeakY, lessThan(sidewalkY));
    },
  );

  testWidgets(
    'Municipal Active Reports is a tab-shell screen: bottom nav stays visible '
    'and switches to Dashboard/Inbox',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(428, 2600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      var dashboardTapped = false;
      var inboxTapped = false;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: MunicipalActiveReportsScreen(
            onNavigateToDashboard: () => dashboardTapped = true,
            onNavigateToInbox: () => inboxTapped = true,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // The bottom nav — not a back arrow — is how this screen is reached
      // and left, matching every other list screen in the module.
      expect(find.text('Home'), findsOneWidget);
      expect(find.text('Inbox'), findsOneWidget);
      expect(find.text('Active'), findsOneWidget);
      expect(find.byType(BackButton), findsNothing);
      expect(find.byIcon(AppIcons.back), findsNothing);

      await tester.tap(find.text('Inbox'));
      await tester.pumpAndSettle();
      expect(inboxTapped, isTrue);
      expect(dashboardTapped, isFalse);

      await tester.tap(find.text('Home'));
      await tester.pumpAndSettle();
      expect(dashboardTapped, isTrue);
    },
  );

  for (final state in MunicipalReportProgressViewState.values) {
    testWidgets(
      'Municipal Report Progress renders ${state.name} without error',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(428, 2600);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            home: MunicipalReportProgressScreen(initialState: state),
          ),
        );
        await tester.pump();
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'Municipal Report Progress shows the full report in its loaded state',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(428, 2600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: const MunicipalReportProgressScreen(
            initialState: MunicipalReportProgressViewState.loaded,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('#REQ-8421'), findsOneWidget);
      expect(find.text('Main St. Pothole Repair'), findsOneWidget);
      expect(find.text('North District, Zone 4'), findsOneWidget);
      expect(find.text('Alex Johnston'), findsOneWidget);
      expect(find.text('65%'), findsOneWidget);
      expect(find.text('Unit Alpha'), findsOneWidget);

      expect(find.text('Mark Resolved'), findsNothing);
      expect(find.text('No photos attached'), findsOneWidget);
      final evidence = _sectionCard('Report Evidence');
      final guidance = find.textContaining('Officers review it here');
      final update = find.textContaining('Applying cold-mix asphalt').first;
      expect(
        tester.getTopLeft(evidence).dy -
            tester.getBottomLeft(_sectionCard('Main St. Pothole Repair')).dy,
        closeTo(AppSpacing.lg, 0.1),
      );
      expect(
        tester.getTopLeft(guidance).dy - tester.getBottomLeft(evidence).dy,
        closeTo(AppSpacing.lg, 0.1),
      );
      expect(
        tester.getTopLeft(update).dy - tester.getBottomLeft(guidance).dy,
        closeTo(AppSpacing.sm, 0.1),
      );
    },
  );

  testWidgets(
    'Municipal monitoring cannot upload crew evidence or close in-progress work',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: const MunicipalReportProgressScreen(
            initialState: MunicipalReportProgressViewState.missingEvidence,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Upload Evidence'), findsNothing);
      expect(find.text('Add Photo'), findsNothing);
      expect(find.text('Mark Resolved'), findsNothing);
      expect(find.text('Approve & Close'), findsNothing);
    },
  );

  testWidgets('Municipal Report Progress approved outcome renders the resolved '
      'confirmation with the correct case summary', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(428, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const MunicipalReportProgressScreen(
          initialState: MunicipalReportProgressViewState.success,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Report Resolved Successfully'), findsOneWidget);
    // Regression check: the approved frame's case-recap card showed an
    // unrelated case (a different reference ID and title) rather than
    // the report that was actually just resolved.
    expect(find.text('CASE REQ-8421'), findsOneWidget);
    expect(find.text('Main St. Pothole Repair'), findsOneWidget);
    expect(find.text('Street Light Outage — Main St & 4th'), findsNothing);
    // Regression check: the header status badge is a fixed widget.status
    // prop, not derived from _state — without tracking it explicitly it
    // would keep showing "In Progress" even after the report's resolved.
    expect(find.text('In Progress'), findsNothing);
    expect(find.text('Resolved'), findsWidgets);
  });

  testWidgets(
    'Municipal Report Progress Offline stays fully interactive (non-blocking, '
    'unlike other screens\' offline states)',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(428, 2600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: const MunicipalReportProgressScreen(
            initialState: MunicipalReportProgressViewState.offline,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('Offline Mode'), findsOneWidget);
      expect(find.text('Sync Pending'), findsOneWidget);
      expect(find.text('Recent Activity'), findsOneWidget);

      expect(find.text('Mark Resolved'), findsNothing);
      expect(find.text('Approve & Close'), findsNothing);
    },
  );

  testWidgets('Municipal Report Progress kebab menu offers Share Summary', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(428, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const MunicipalReportProgressScreen(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(AppIcons.more));
    await tester.pumpAndSettle();

    expect(find.text('Share Summary'), findsOneWidget);
  });

  for (final state in MunicipalResolvedReportsViewState.values) {
    testWidgets(
      'Municipal Resolved Reports renders ${state.name} without error',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(428, 2600);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            home: MunicipalResolvedReportsScreen(initialState: state),
          ),
        );
        await tester.pump();
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'Municipal Resolved Reports shows stats and every report in its loaded state',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(428, 2600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: const MunicipalResolvedReportsScreen(
            initialState: MunicipalResolvedReportsViewState.loaded,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Closed Reports'), findsOneWidget);
      expect(find.text('Resolved'), findsWidgets);
      expect(find.text('Streetlight Outage — 4th Ave'), findsOneWidget);
      expect(find.text('Pothole Cluster — Elm Rd'), findsOneWidget);
      expect(find.text('Graffiti Removal — Bridge'), findsOneWidget);
    },
  );

  testWidgets('Municipal Resolved Reports search narrows the report list', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(428, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const MunicipalResolvedReportsScreen(),
      ),
    );
    await tester.pumpAndSettle();

    await _applyFocusedQuery(tester, 'Search closed reports...', 'Elm');
    await tester.pumpAndSettle();

    expect(find.text('Pothole Cluster — Elm Rd'), findsOneWidget);
    expect(find.text('Streetlight Outage — 4th Ave'), findsNothing);
    expect(find.text('Graffiti Removal — Bridge'), findsNothing);
  });

  testWidgets('Tapping a Resolved Report fires onReportTap with that report', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(428, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    ResolvedReportItem? tapped;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: MunicipalResolvedReportsScreen(
          initialState: MunicipalResolvedReportsViewState.loaded,
          onReportTap: (report) => tapped = report,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Streetlight Outage — 4th Ave'));
    await tester.pumpAndSettle();

    expect(tapped, isNotNull);
    expect(tapped!.referenceId, 'REQ-8355');
  });

  testWidgets(
    'Municipal Resolved Reports is a tab-shell screen: bottom nav stays visible '
    'and switches to Dashboard/Inbox',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(428, 2600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      var dashboardTapped = false;
      var inboxTapped = false;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: MunicipalResolvedReportsScreen(
            onNavigateToDashboard: () => dashboardTapped = true,
            onNavigateToInbox: () => inboxTapped = true,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Home'), findsOneWidget);
      expect(find.text('Inbox'), findsOneWidget);
      expect(find.text('Closed'), findsOneWidget);
      expect(find.byType(BackButton), findsNothing);
      expect(find.byIcon(AppIcons.back), findsNothing);

      await tester.tap(find.text('Inbox'));
      await tester.pumpAndSettle();
      expect(inboxTapped, isTrue);
      expect(dashboardTapped, isFalse);

      await tester.tap(find.text('Home'));
      await tester.pumpAndSettle();
      expect(dashboardTapped, isTrue);
    },
  );

  for (final state in MunicipalResolutionDetailsViewState.values) {
    testWidgets(
      'Municipal Resolution Details renders ${state.name} without error',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(428, 2600);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            home: MunicipalResolutionDetailsScreen(initialState: state),
          ),
        );
        await tester.pump();
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'Municipal Resolution Details shows the full record in its loaded state',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(428, 2600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: const MunicipalResolutionDetailsScreen(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Resolution Details'), findsOneWidget);
      expect(find.text('#REQ-8355'), findsOneWidget);
      expect(find.text('Streetlight Outage — 4th Ave'), findsOneWidget);
      expect(find.text('Verified Evidence'), findsOneWidget);
      expect(find.text('Resolution Timeline'), findsOneWidget);
      expect(find.text('Share Summary'), findsOneWidget);
      expect(find.text('Archive Report'), findsOneWidget);
      expect(
        tester.getTopLeft(_sectionCard('Resolution Timeline')).dy -
            tester.getBottomLeft(_sectionCard('Verified Evidence')).dy,
        closeTo(AppSpacing.lg, 0.1),
      );
    },
  );

  testWidgets(
    'Municipal Inbox keeps search reachable through short-list scrolling',
    (WidgetTester tester) async {
      // A realistic phone height (not the extra-tall size used elsewhere to
      // avoid clipping) so the list actually overflows and can be scrolled.
      tester.view.physicalSize = const Size(428, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(theme: AppTheme.light, home: const MunicipalInboxScreen()),
      );
      await tester.pumpAndSettle();
      // Search always stays reachable; short lists retain the full header.
      final headerFinder = find.byKey(const ValueKey('collapsible_header'));
      final expandedHeight = tester.getSize(headerFinder).height;
      expect(expandedHeight, greaterThan(0));

      // Drag on the report list itself (not a specific card's text, which
      // can scroll off-screen and fail the drag's hit test) to scroll down.
      final listFinder = find.byType(ListView).last;
      await tester.drag(listFinder, const Offset(0, -400));
      await tester.pumpAndSettle();

      // Short fixtures may deliberately remain expanded. Search must always
      // remain reachable; overflowing fixtures use the compact rail.
      expect(tester.getSize(headerFinder).height, greaterThan(0));
      expect(find.byType(SearchTriggerField), findsOneWidget);

      await tester.drag(listFinder, const Offset(0, 400));
      await tester.pumpAndSettle();

      expect(
        tester.getSize(headerFinder).height,
        greaterThan(expandedHeight / 2),
      );
    },
  );

  testWidgets(
    'Municipal Active Reports keeps search reachable through short-list scrolling',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(428, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: const MunicipalActiveReportsScreen(),
        ),
      );
      await tester.pumpAndSettle();

      final headerFinder = find.byKey(const ValueKey('collapsible_header'));
      final expandedHeight = tester.getSize(headerFinder).height;

      final listFinder = find.byType(ListView).last;
      await tester.drag(listFinder, const Offset(0, -400));
      await tester.pumpAndSettle();

      // Short fixtures may deliberately remain expanded. Search must always
      // remain reachable; overflowing fixtures use the compact rail.
      expect(tester.getSize(headerFinder).height, greaterThan(0));
      expect(find.byType(SearchTriggerField), findsOneWidget);

      await tester.drag(listFinder, const Offset(0, 400));
      await tester.pumpAndSettle();

      expect(
        tester.getSize(headerFinder).height,
        greaterThan(expandedHeight / 2),
      );
    },
  );

  testWidgets('Municipal Resolved Reports keeps search reachable while '
      'the stats row scrolls as ordinary '
      'content', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(428, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const MunicipalResolvedReportsScreen(),
      ),
    );
    await tester.pumpAndSettle();

    final headerFinder = find.byKey(const ValueKey('collapsible_header'));
    final searchExpandedHeight = tester.getSize(headerFinder).height;
    expect(searchExpandedHeight, greaterThan(0));
    // The stats row is regular scrolling content now, not collapsible
    // chrome — it's always in the tree regardless of header state.
    // ("Resolved" also labels each card's own status badge, hence
    // findsWidgets rather than findsOneWidget.)
    expect(find.text('Resolved'), findsWidgets);

    final listFinder = find.byType(ListView).last;
    await tester.drag(listFinder, const Offset(0, -400));
    await tester.pumpAndSettle();

    // Short fixtures may deliberately remain expanded. Search must always
    // remain reachable; overflowing fixtures use the compact rail.
    expect(tester.getSize(headerFinder).height, greaterThan(0));
    expect(find.byType(SearchTriggerField), findsOneWidget);
    expect(find.text('Resolved'), findsWidgets);

    await tester.drag(listFinder, const Offset(0, 400));
    await tester.pumpAndSettle();

    expect(
      tester.getSize(headerFinder).height,
      greaterThan(searchExpandedHeight / 2),
    );
  });

  testWidgets('CollapsibleListHeader: header reveals immediately on any upward '
      'scroll, not just once the list is back at the top', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: CollapsibleListHeader(
            header: const SizedBox(height: 60, child: Text('header')),
            child: ListView.builder(
              itemCount: 30,
              itemBuilder: (context, index) =>
                  SizedBox(height: 60, child: Text('Item $index')),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final headerFinder = find.byKey(const ValueKey('collapsible_header'));
    final listFinder = find.byType(ListView);
    final expandedHeight = tester.getSize(headerFinder).height;
    expect(expandedHeight, greaterThan(0));

    // Scroll down well past the very top: header hides.
    await tester.drag(listFinder, const Offset(0, -300));
    await tester.pumpAndSettle();
    expect(tester.getSize(headerFinder).height, lessThan(1));

    // A small upward scroll, nowhere near the top, still brings it back
    // — no 50%-of-header or "reached the top" threshold to clear first.
    await tester.drag(listFinder, const Offset(0, 40));
    await tester.pumpAndSettle();
    expect(
      tester.getSize(headerFinder).height,
      greaterThan(expandedHeight / 2),
    );
  });

  testWidgets(
    'CollapsibleListHeader: chrome can still be pulled back when collapsing '
    'it left the list with nothing to scroll',
    (WidgetTester tester) async {
      // Regression: on Resolved Reports (3 cards), hiding the search bar
      // freed enough room that the whole list fit its viewport —
      // maxScrollExtent hit 0, pixels got clamped to 0, and with default
      // clamping physics the list stopped accepting drags entirely, so no
      // gesture could ever bring the chrome back. Content here is sized to
      // reproduce exactly that: it overflows while the chrome is expanded,
      // but fits once the chrome is hidden.
      tester.view.physicalSize = const Size(428, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: CollapsibleListHeader(
              header: const SizedBox(height: 60, child: Text('header')),
              child: ListView.builder(
                // Mirrors the screens' lists — without this, the list
                // rejects drags outright once its content fits.
                physics: const AlwaysScrollableScrollPhysics(),
                itemCount: 8,
                itemBuilder: (context, index) =>
                    SizedBox(height: 105, child: Text('Item $index')),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final headerFinder = find.byKey(const ValueKey('collapsible_header'));
      final listFinder = find.byType(ListView);
      final headerExpandedHeight = tester.getSize(headerFinder).height;

      // Collapse the chrome; the freed space lets the list fit entirely.
      await tester.drag(listFinder, const Offset(0, -300));
      await tester.pumpAndSettle();

      expect(tester.getSize(headerFinder).height, lessThan(1));

      // Pull back down: even with nothing left to scroll, the drag must
      // still bring the header back.
      await tester.drag(listFinder, const Offset(0, 300));
      await tester.pumpAndSettle();

      expect(
        tester.getSize(headerFinder).height,
        greaterThan(headerExpandedHeight / 2),
      );
    },
  );

  testWidgets(
    'Municipal Dashboard header account menu opens Municipal Profile',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(428, 2600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      var profileTapped = false;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: MunicipalDashboardScreen(
            onProfileTap: () => profileTapped = true,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Account options'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(PopupMenuItem<String>, 'Profile'));
      await tester.pumpAndSettle();

      expect(profileTapped, isTrue);
    },
  );

  for (final state in MunicipalProfileViewState.values) {
    testWidgets('Municipal Profile renders ${state.name} without error', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(428, 2600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: MunicipalProfileScreen(initialState: state),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Municipal Profile shows the full account in its loaded state', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(428, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(theme: AppTheme.light, home: const MunicipalProfileScreen()),
    );
    await tester.pumpAndSettle();

    expect(find.text('Municipal Profile'), findsOneWidget);
    expect(find.text('ID MUN-000002'), findsOneWidget);
    expect(find.text('Alex Johnston'), findsOneWidget);
    expect(find.text('Senior Municipal Coordinator'), findsOneWidget);
    expect(find.text('Verified Official'), findsOneWidget);
    expect(find.text('alex.johnston@city.gov'), findsNothing);
    expect(find.text('+233 24 555 0142'), findsOneWidget);
    // Officer ID, Assembly and Region scope live in the Account group.
    expect(find.text('Account'), findsOneWidget);
    expect(find.text('Officer ID'), findsOneWidget);
    expect(find.text('MUN-000002'), findsOneWidget);
    expect(find.text('Springfield District'), findsOneWidget);
    expect(find.text('Greater Accra'), findsOneWidget);
    expect(find.text('Change password'), findsOneWidget);
    // One standalone Log out row; no Session/Security/About headings.
    expect(find.text('Log out'), findsOneWidget);
    expect(find.text('Session'), findsNothing);
    expect(find.text('Security'), findsNothing);
    expect(find.text('About'), findsNothing);
    expect(find.text('Two-Factor Authentication'), findsNothing);
    expect(find.text('Login Sessions'), findsNothing);

    // Preferences: theme menu, haptics, and an inert Language row that
    // implies no localization value.
    expect(find.text('Preferences'), findsOneWidget);
    expect(find.text('Theme'), findsOneWidget);
    expect(find.text('Haptic feedback'), findsOneWidget);
    expect(find.text('Language'), findsOneWidget);
    expect(find.text('English'), findsNothing);
    expect(find.text('Coming Soon'), findsOneWidget);
  });

  testWidgets('Municipal Profile Change Password fires onChangePassword', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(428, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    var tapped = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: MunicipalProfileScreen(onChangePassword: () => tapped = true),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Change password'));
    await tester.pumpAndSettle();

    expect(tapped, isTrue);
  });

  testWidgets(
    'Municipal Profile Error state previews a blank Full Name validation '
    'failure',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(428, 2600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: const MunicipalProfileScreen(
            initialState: MunicipalProfileViewState.error,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Phone, Assembly and Region are administrator-set, so Full Name is
      // the only field that can fail validation — previewed in the sheet.
      expect(find.text('Edit profile'), findsOneWidget);
      expect(find.text('Full name is required.'), findsOneWidget);
    },
  );

  testWidgets(
    'Municipal Profile avatar pencil opens the name-only editor with the '
    'current name',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(428, 2600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: const MunicipalProfileScreen(),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Edit profile'));
      await tester.pumpAndSettle();

      expect(find.text('Edit profile'), findsOneWidget);
      final sheet = find.byType(BottomSheet);
      expect(
        find.descendant(of: sheet, matching: find.byType(TextField)),
        findsOneWidget,
      );
      expect(find.widgetWithText(TextField, 'Alex Johnston'), findsOneWidget);
      // Administrator-controlled fields never appear in the editor.
      expect(
        find.descendant(of: sheet, matching: find.text('+233 24 555 0142')),
        findsNothing,
      );
      expect(
        find.descendant(of: sheet, matching: find.text('Springfield District')),
        findsNothing,
      );
    },
  );

  testWidgets(
    'Municipal Profile has a single edit entry and no duplicate menu',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(428, 2600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: const MunicipalProfileScreen(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(ProfileEditButton), findsOneWidget);
      expect(find.byIcon(AppIcons.more), findsNothing);
      expect(find.text('Settings'), findsNothing);
      // Log out remains a single, dedicated action.
      expect(find.text('Log out'), findsOneWidget);
    },
  );

  testWidgets(
    'Municipal Profile Log Out asks for confirmation before firing the '
    'callback',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(428, 2600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      var loggedOut = false;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: MunicipalProfileScreen(onLogOut: () => loggedOut = true),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Log out'));
      await tester.pumpAndSettle();

      expect(find.text('Log out?'), findsOneWidget);
      expect(loggedOut, isFalse);

      // Dismissing via Cancel doesn't log out.
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(loggedOut, isFalse);
      expect(find.text('Log out?'), findsNothing);

      // Confirming via the dialog's destructive button does log out.
      await tester.tap(find.text('Log out'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Log Out'));
      await tester.pumpAndSettle();

      expect(loggedOut, isTrue);
    },
  );

  testWidgets('Municipal Profile Save fails validation on an empty Full Name, '
      'without leaving the editor', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(428, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const MunicipalProfileScreen(
          initialState: MunicipalProfileViewState.editing,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).first, '');
    await tester.pumpAndSettle();

    await tester.tap(find.text('Save changes'));
    await tester.pumpAndSettle();

    expect(find.text('Full name is required.'), findsOneWidget);
    // Still editing — a failed save must not silently close the editor.
    expect(find.text('Edit profile'), findsOneWidget);
  });

  testWidgets(
    'Municipal Profile Save succeeds with valid data and shows the updated '
    'name back in the read-only view',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(428, 2600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      String? savedName;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: MunicipalProfileScreen(
            initialState: MunicipalProfileViewState.editing,
            onSaveProfile: (name) async {
              savedName = name;
              return true;
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField).first, 'Jordan Reyes');
      await tester.pumpAndSettle();

      await tester.tap(find.text('Save changes'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();

      expect(savedName, 'Jordan Reyes');
      expect(find.text('Edit profile'), findsNothing);
      expect(find.text('Profile saved successfully'), findsOneWidget);
      expect(find.text('Municipal Profile'), findsOneWidget);
      expect(find.text('Jordan Reyes'), findsOneWidget);

      // Let the success banner's auto-dismiss timer run to completion —
      // otherwise it's still pending when the widget tree gets torn down
      // at the end of the test.
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      expect(find.text('Profile saved successfully'), findsNothing);
    },
  );

  testWidgets(
    'Municipal Profile save failure keeps the editor open with the entered '
    'name and no success banner',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(428, 2600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: MunicipalProfileScreen(
            initialState: MunicipalProfileViewState.editing,
            onSaveProfile: (_) async => false,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField).first, 'Jordan Reyes');
      await tester.pump();
      await tester.tap(find.text('Save changes'));
      await tester.pumpAndSettle();

      expect(find.textContaining('could not confirm'), findsOneWidget);
      expect(find.text('Edit profile'), findsOneWidget);
      expect(find.widgetWithText(TextField, 'Jordan Reyes'), findsOneWidget);
      expect(find.text('Profile saved successfully'), findsNothing);

      // Cancel afterwards leaves the saved record untouched.
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.text('Alex Johnston'), findsOneWidget);
      expect(find.text('Jordan Reyes'), findsNothing);
    },
  );

  testWidgets(
    'Municipal Profile Cancel discards edits and returns to the read-only '
    'view',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(428, 2600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: const MunicipalProfileScreen(
            initialState: MunicipalProfileViewState.editing,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField).first, 'Someone Else');
      await tester.pumpAndSettle();

      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      expect(find.text('Edit profile'), findsNothing);
      expect(find.text('Municipal Profile'), findsOneWidget);
      expect(find.text('Alex Johnston'), findsOneWidget);
      expect(find.text('Someone Else'), findsNothing);
    },
  );

  testWidgets(
    'Municipal Notifications shows new incoming reports and marks them '
    'read on open',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(428, 2600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      _preserveMunicipalReportDirectory();
      _preserveNotificationReadIds();

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: const MunicipalNotificationsScreen(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('New incoming report'), findsOneWidget);
      expect(
        find.text('Traffic Light Malfunction was just submitted.'),
        findsOneWidget,
      );
      expect(find.text('Maintenance work started'), findsNWidgets(2));
      expect(find.text('Report resolved'), findsOneWidget);
      expect(find.text('Unit Alpha completed REQ-8189.'), findsOneWidget);
      // Opening the screen marks every visible notification read — the
      // same signal that clears both the bell and the Inbox tab dot.
      expect(
        NotificationDirectory.instance.hasUnread(
          NotificationDirectory.instance.forMunicipal(),
        ),
        isFalse,
      );
    },
  );
}
