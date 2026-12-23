import 'package:civic_voice/widgets/busy_indicator.dart';
import 'dart:async';

import 'package:civic_voice/core/theme/app_theme.dart';
import 'package:civic_voice/features/citizen/models/civic_report.dart';
import 'package:civic_voice/features/citizen/models/citizen_profile.dart';
import 'package:civic_voice/features/citizen/screens/citizen_dashboard_screen.dart';
import 'package:civic_voice/features/citizen/screens/create_report_screen.dart';
import 'package:civic_voice/features/citizen/screens/citizen_profile_screen.dart';
import 'package:civic_voice/features/citizen/screens/citizen_reports_screen.dart';
import 'package:civic_voice/features/citizen/screens/citizen_tab_routes.dart';
import 'package:civic_voice/features/citizen/screens/photo_upload_screen.dart';
import 'package:civic_voice/features/citizen/screens/report_submitted_screen.dart';
import 'package:civic_voice/features/citizen/screens/report_tracking_screen.dart';
import 'package:civic_voice/features/citizen/screens/review_report_screen.dart';
import 'package:civic_voice/features/citizen/services/location_service.dart';
import 'package:civic_voice/features/citizen/services/profile_crud_service.dart';
import 'package:civic_voice/features/citizen/services/report_crud_service.dart';
import 'package:civic_voice/features/citizen/widgets/nearby_seconding_card.dart';
import 'package:civic_voice/features/citizen/widgets/nearby_seconding_preference_row.dart';
import 'package:civic_voice/features/citizen/widgets/civic_app_chrome.dart';
import 'package:civic_voice/features/authentication/screens/registration_screen.dart';
import 'package:civic_voice/main.dart' as app;
import 'package:civic_voice/services/app_cache_service.dart';
import 'package:civic_voice/utils/time_greeting.dart';
import 'package:civic_voice/widgets/evidence_image_viewer.dart';
import 'package:civic_voice/widgets/glass_dialog_backdrop.dart';
import 'package:civic_voice/widgets/profile_edit_button.dart';
import 'package:civic_voice/widgets/profile_header_card.dart';
import 'package:civic_voice/widgets/role_sidebar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeLocationService extends LocationService {
  const _FakeLocationService(this.result);

  final LocationAccessResult result;

  @override
  Future<LocationAccessResult> requestCurrentPosition() async => result;

  @override
  Future<LocationAccessStatus> checkAccessStatus({
    required bool requestPermission,
  }) async => result.status;
}

class _DelayedPermissionService extends LocationService {
  final decision = Completer<LocationAccessStatus>();
  int calls = 0;
  @override
  Future<LocationAccessStatus> checkAccessStatus({
    required bool requestPermission,
  }) async {
    if (calls++ == 0) return LocationAccessStatus.permissionDenied;
    return decision.future;
  }
}

Position _position(double latitude, double longitude) => Position(
  longitude: longitude,
  latitude: latitude,
  timestamp: DateTime.utc(2026, 7, 22),
  accuracy: 5,
  altitude: 0,
  altitudeAccuracy: 0,
  heading: 0,
  headingAccuracy: 0,
  speed: 0,
  speedAccuracy: 0,
);

const _nearbyReports = [
  NearbySecondingReport(
    id: 'nearby-1',
    reference: 'CV-2026-000001',
    title: 'Broken streetlight',
    category: 'Street Lighting',
    distanceMeters: 84.4,
    seconderCount: 1,
  ),
  NearbySecondingReport(
    id: 'nearby-2',
    reference: 'CV-2026-000002',
    title: 'Blocked drain',
    category: 'Sanitation',
    distanceMeters: 110,
    seconderCount: 0,
  ),
];

ReviewReportScreen _reviewForSubmissionTest({
  required ReportSubmitter submitReport,
}) => ReviewReportScreen(
  reportTitle: 'Submission guard report',
  reportLocationLabel: 'Test location',
  locationService: _FakeLocationService(
    LocationAccessResult(
      status: LocationAccessStatus.ready,
      position: _position(5.6, -0.2),
    ),
  ),
  submitReport: submitReport,
);

CivicReport _submittedReport() => const CivicReport(
  id: 'submitted-report-id',
  referenceNumber: 'CV-2026-SUBMITTED',
  title: 'Submission guard report',
  location: 'Test location',
  timeLabel: 'Just now',
  status: ReportStatus.submitted,
);

Finder _filledButtonWithLabel(String label) => find.ancestor(
  of: find.text(label),
  // FilledButton.icon creates a FilledButton subtype, so an exact
  // find.byType(FilledButton) lookup does not match it.
  matching: find.byWidgetPredicate((widget) => widget is FilledButton),
);

Future<void> _revealReviewSubmit(WidgetTester tester) async {
  final scrollable = find.byType(Scrollable).first;
  await tester.scrollUntilVisible(
    find.text('Submit Report'),
    240,
    scrollable: scrollable,
  );

  // scrollUntilVisible stops as soon as the label is mounted, which can leave
  // the button at the lower edge of the 800x600 test viewport. Center the
  // actual tappable control in its real ListView before tapping it.
  final submit = _filledButtonWithLabel('Submit Report');
  await Scrollable.ensureVisible(
    tester.element(submit),
    alignment: 0.5,
    duration: Duration.zero,
  );
  await tester.pump();

  final buttonBounds = tester.getRect(submit);
  final viewportBounds = tester.getRect(scrollable);
  expect(buttonBounds.top, greaterThan(viewportBounds.top + 64));
  expect(buttonBounds.bottom, lessThan(viewportBounds.bottom));
}

/// Waits only for the route produced by a completed submission. This avoids
/// coupling a submission test to unrelated indefinite animations while still
/// allowing the real draft-cache cleanup to complete before navigation.
Future<void> _waitForSubmittedRoute(WidgetTester tester) async {
  final submittedRoute = find.byType(ReportSubmittedScreen);
  for (var frame = 0; frame < 20; frame++) {
    if (submittedRoute.evaluate().isNotEmpty) return;
    await tester.pump(const Duration(milliseconds: 50));
  }

  expect(submittedRoute, findsOneWidget);
}

void main() {
  testWidgets(
    'notification setup waits while an explicit location request opens blocked guidance',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      await AppCacheService.instance.initialize(
        accountId: 'permission-order-fixture',
      );
      final location = _DelayedPermissionService();
      var offered = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: CitizenDashboardScreen(
            locationService: location,
            nearbySecondingLoader: (_, _) async => [],
            onLocationSetupFinished: () async {
              offered++;
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Allow Location'), findsNWidgets(2));
      expect(offered, 0);
      await tester.tap(find.widgetWithText(FilledButton, 'Allow Location'));
      await tester.pumpAndSettle();
      location.decision.complete(LocationAccessStatus.permissionDeniedForever);
      await tester.pumpAndSettle();
      expect(find.text('Location Blocked'), findsOneWidget);
      expect(offered, 0);
      await tester.tap(find.text('Not Now'));
      await tester.pumpAndSettle();
      expect(offered, 1);
    },
  );

  testWidgets(
    'empty guest dashboard shows account notice and finishes location before notification offer',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      await AppCacheService.instance.initialize(
        accountId: 'guest-notice-fixture',
      );
      final profileService = ProfileCrudService.instance;
      final original = profileService.profile.value;
      addTearDown(() => profileService.createProfile(original));
      await profileService.createProfile(
        const CitizenProfile(
          id: 'guest-fixture',
          fullName: '',
          email: '',
          phone: '',
          primaryLocation: '',
          isGuest: true,
        ),
      );
      tester.view.physicalSize = const Size(412, 1800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      var offered = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark,
          routes: {'/registration': (_) => const RegistrationScreen()},
          home: CitizenDashboardScreen(
            locationService: const _FakeLocationService(
              LocationAccessResult(status: LocationAccessStatus.ready),
            ),
            nearbySecondingLoader: (_, _) async => [],
            onLocationSetupFinished: () async {
              offered++;
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(offered, 1);
      expect(find.text("You're browsing as a guest"), findsOneWidget);
      expect(
        find.textContaining('Reports are tied to this guest session'),
        findsOneWidget,
      );
      final action = find.widgetWithText(TextButton, 'Create Account');
      await tester.ensureVisible(action);
      await tester.tap(action);
      await tester.pumpAndSettle();
      expect(find.byType(RegistrationScreen), findsOneWidget);
    },
  );

  testWidgets('C03 Submit Report prevents concurrent submissions', (
    tester,
  ) async {
    // Review performs the real draft clear before it navigates after a
    // confirmed submission. Supply the same initialized cache fixture used by
    // the retry-success path below so this test exercises that success path
    // instead of a missing SharedPreferences test implementation.
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await AppCacheService.instance.initialize();
    addTearDown(AppCacheService.instance.clearReportDraft);

    final response = Completer<CivicReport>();
    var requests = 0;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: _reviewForSubmissionTest(
          submitReport: (draft, {submissionLatitude, submissionLongitude}) {
            requests++;
            return response.future;
          },
        ),
      ),
    );
    await tester.pump();

    await _revealReviewSubmit(tester);
    final submit = _filledButtonWithLabel('Submit Report');
    expect(submit, findsOneWidget);
    await tester.tap(submit);
    await tester.tap(submit);
    await tester.pump();

    expect(requests, 1);
    expect(find.byType(BusyIndicator), findsOneWidget);
    final pendingSubmit = find.ancestor(
      of: find.byType(BusyIndicator),
      matching: find.byType(FilledButton),
    );
    expect(tester.widget<FilledButton>(pendingSubmit).onPressed, isNull);

    final semantics = tester.ensureSemantics();
    try {
      // The disabled FilledButton remains a focusable live-region control.
      // Assert the announcement itself without rejecting Flutter's valid
      // button/focus semantics metadata.
      expect(
        tester.getSemantics(find.bySemanticsLabel('Submitting report')).label,
        'Submitting report',
      );
    } finally {
      semantics.dispose();
    }

    response.complete(_submittedReport());
    await _waitForSubmittedRoute(tester);

    expect(requests, 1);
    expect(find.byType(ReportSubmittedScreen), findsOneWidget);
  });

  testWidgets(
    'C03 failed submission preserves its draft and enables one retry',
    (tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      await AppCacheService.instance.initialize();
      const draft = ReportDraft(
        title: 'Submission guard report',
        description: 'A meaningful draft retained after a failed submission.',
        category: 'General',
        location: 'Test location',
        community: 'Test community',
      );
      await AppCacheService.instance.saveReportDraft(draft);
      addTearDown(AppCacheService.instance.clearReportDraft);

      final firstResponse = Completer<CivicReport>();
      final retryResponse = Completer<CivicReport>();
      var requests = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: _reviewForSubmissionTest(
            submitReport: (draft, {submissionLatitude, submissionLongitude}) =>
                requests++ == 0 ? firstResponse.future : retryResponse.future,
          ),
        ),
      );
      await tester.pump();

      await _revealReviewSubmit(tester);
      final submit = _filledButtonWithLabel('Submit Report');
      expect(submit, findsOneWidget);
      await tester.tap(submit);
      await tester.pump();
      firstResponse.completeError(StateError('network failed'));
      await tester.pump();
      await tester.pump();

      expect(AppCacheService.instance.reportDraft?.title, draft.title);
      expect(tester.widget<FilledButton>(submit).onPressed, isNotNull);

      await tester.tap(submit);
      await tester.tap(submit);
      await tester.pump();
      expect(requests, 2);

      retryResponse.complete(_submittedReport());
      await _waitForSubmittedRoute(tester);
      expect(find.byType(ReportSubmittedScreen), findsOneWidget);
    },
  );

  testWidgets('C03 ignores a completed submission after Review is disposed', (
    tester,
  ) async {
    final response = Completer<CivicReport>();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: _reviewForSubmissionTest(
          submitReport: (draft, {submissionLatitude, submissionLongitude}) =>
              response.future,
        ),
      ),
    );
    await tester.pump();
    await _revealReviewSubmit(tester);
    await tester.tap(_filledButtonWithLabel('Submit Report'));
    await tester.pump();

    await tester.pumpWidget(const SizedBox.shrink());
    response.complete(_submittedReport());
    await tester.pump();
    await tester.pump();

    expect(find.byType(ReportSubmittedScreen), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('C03 Submitted shows a supplied genuine reference', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const ReportSubmittedScreen(
          reportId: 'confirmed-report',
          referenceNumber: ' CV-2026-CONFIRMED ',
        ),
      ),
    );
    await tester.pump();

    expect(find.text('CV-2026-CONFIRMED'), findsOneWidget);
    expect(find.text('Report Submitted\nSuccessfully'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Track My Report'),
      240,
      // The content's scrollable, not the tablet sidebar's list.
      scrollable: find
          .byElementPredicate(
            (e) =>
                e.widget is Scrollable &&
                e.findAncestorWidgetOfExactType<RoleSidebar>() == null,
          )
          .first,
    );
    expect(find.text('Track My Report'), findsOneWidget);
    expect(find.text('Reference number unavailable'), findsNothing);
  });

  testWidgets('C03 Submitted is honest when its reference is incomplete', (
    tester,
  ) async {
    for (final reference in <String?>[null, '', '   ']) {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: ReportSubmittedScreen(
            reportId: 'incomplete-report',
            referenceNumber: reference,
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Submission confirmation unavailable'), findsOneWidget);
      expect(find.text('Reference number unavailable'), findsOneWidget);
      expect(find.text('Report Submitted\nSuccessfully'), findsNothing);
      expect(find.text('Track My Report'), findsNothing);
      expect(find.text('CV-2026-004582'), findsNothing);
    }

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const ReportSubmittedScreen(
          referenceNumber: 'CV-2026-WITHOUT-ID',
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Submission confirmation unavailable'), findsOneWidget);
    expect(find.text('CV-2026-WITHOUT-ID'), findsOneWidget);
    expect(find.text('Track My Report'), findsNothing);
  });

  testWidgets('C03 authoring screens use focused chrome and plain Back', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Builder(
          builder: (context) => FilledButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const CreateReportScreen(),
              ),
            ),
            child: const Text('Open authoring'),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open authoring'));
    await tester.pumpAndSettle();

    expect(find.byType(CreateReportScreen), findsOneWidget);
    expect(find.byTooltip('Back'), findsOneWidget);
    expect(find.byType(CivicBottomNav), findsNothing);

    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.text('Open authoring'), findsOneWidget);

    await tester.pumpWidget(
      MaterialApp(theme: AppTheme.light, home: const PhotoUploadScreen()),
    );
    await tester.pumpAndSettle();
    expect(find.byTooltip('Back'), findsOneWidget);
    expect(find.byType(CivicBottomNav), findsNothing);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: ReviewReportScreen(
          locationService: _FakeLocationService(
            LocationAccessResult(
              status: LocationAccessStatus.ready,
              position: _position(5.6, -0.2),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byTooltip('Back'), findsOneWidget);
    expect(find.byType(CivicBottomNav), findsNothing);
  });

  testWidgets(
    'C03 submitted actions preserve My Reports or start a fresh flow',
    (tester) async {
      tester.view.physicalSize = const Size(428, 1800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Builder(
            builder: (context) => FilledButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  settings: const RouteSettings(
                    name: CitizenReportsScreen.routeName,
                  ),
                  builder: (context) => Scaffold(
                    body: Center(
                      child: FilledButton(
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            settings: const RouteSettings(
                              name: ReportSubmittedScreen.routeName,
                            ),
                            builder: (_) => const ReportSubmittedScreen(
                              returnToReports: true,
                            ),
                          ),
                        ),
                        child: const Text('Open submitted'),
                      ),
                    ),
                  ),
                ),
              ),
              child: const Text('Dashboard origin'),
            ),
          ),
        ),
      );

      Future<void> openSubmitted() async {
        await tester.tap(find.text('Dashboard origin'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Open submitted'));
        await tester.pumpAndSettle();
        expect(find.byType(ReportSubmittedScreen), findsOneWidget);
      }

      await openSubmitted();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Open submitted'), findsOneWidget);

      await tester.tap(find.text('Open submitted'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Reports'));
      await tester.pumpAndSettle();
      expect(find.text('Open submitted'), findsOneWidget);

      await tester.tap(find.text('Open submitted'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Submit Another Report'));
      await tester.pumpAndSettle();
      expect(find.byType(CreateReportScreen), findsOneWidget);
      expect(find.byType(ReportSubmittedScreen), findsNothing);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Open submitted'), findsOneWidget);

      await tester.tap(find.text('Open submitted'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Return to Dashboard'));
      await tester.pumpAndSettle();
      expect(find.byType(CitizenDashboardScreen), findsOneWidget);
      expect(find.byType(ReportSubmittedScreen), findsNothing);
    },
  );

  testWidgets('C03 cancelling Create retains My Reports search and filter', (
    tester,
  ) async {
    // Searching saves the term. Set up storage here, so this test doesn't
    // depend on an earlier one in this file having done it.
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await AppCacheService.instance.initialize();
    final reports = ReportCrudService.instance;
    final previousReports = reports.reports.value;
    addTearDown(() => reports.reports.value = previousReports);
    reports.reports.value = const [
      CivicReport(
        id: 'c03-origin-report',
        referenceNumber: 'CV-2026-C03',
        title: 'Broken streetlight',
        location: 'High Street',
        timeLabel: 'Today',
        status: ReportStatus.submitted,
      ),
    ];
    tester.view.physicalSize = const Size(428, 1800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(theme: AppTheme.light, home: const CitizenReportsScreen()),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Search your reports'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'streetlight');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceChip, 'In Progress'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Create report'));
    await tester.pumpAndSettle();
    expect(find.byType(CreateReportScreen), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(find.text('streetlight'), findsOneWidget);
    expect(
      tester
          .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'In Progress'))
          .selected,
      isTrue,
    );
  });

  testWidgets('My Reports filters put every open status in a group', (
    tester,
  ) async {
    final reports = ReportCrudService.instance;
    final previousReports = reports.reports.value;
    addTearDown(() => reports.reports.value = previousReports);
    reports.reports.value = const [
      CivicReport(
        id: 'filter-submitted',
        referenceNumber: 'CV-2026-F01',
        title: 'Waiting pothole',
        location: 'High Street',
        timeLabel: 'Today',
        status: ReportStatus.submitted,
      ),
      CivicReport(
        id: 'filter-pending',
        referenceNumber: 'CV-2026-F02',
        title: 'Finished drain',
        location: 'High Street',
        timeLabel: 'Today',
        status: ReportStatus.pendingApproval,
      ),
    ];
    tester.view.physicalSize = const Size(428, 1800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(theme: AppTheme.light, home: const CitizenReportsScreen()),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(ChoiceChip, 'Under Review'));
    await tester.pumpAndSettle();
    expect(find.text('Waiting pothole'), findsOneWidget);
    expect(find.text('Finished drain'), findsNothing);

    await tester.tap(find.widgetWithText(ChoiceChip, 'In Progress'));
    await tester.pumpAndSettle();
    expect(find.text('Finished drain'), findsOneWidget);
    expect(find.text('Waiting pothole'), findsNothing);
  });

  testWidgets('Nearby Issues opens as an accessible native bottom sheet', (
    tester,
  ) async {
    final reports = ReportCrudService.instance;
    final previousReports = reports.reports.value;
    addTearDown(() => reports.reports.value = previousReports);
    reports.reports.value = const [
      CivicReport(
        id: 'nearby-sheet-report',
        referenceNumber: 'CV-2026-NEARBY',
        title: 'Damaged pavement',
        location: 'High Street',
        timeLabel: 'Today',
        status: ReportStatus.submitted,
      ),
    ];

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: CitizenDashboardScreen(
          locationService: _FakeLocationService(
            const LocationAccessResult(
              status: LocationAccessStatus.unavailable,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final dashboardScrollable = find.byWidgetPredicate(
      (widget) =>
          widget is Scrollable &&
          widget.physics is AlwaysScrollableScrollPhysics,
    );
    expect(dashboardScrollable, findsOneWidget);
    // Near you sits above the quick actions for citizens with reports.
    await tester.scrollUntilVisible(
      find.text('Nearby Issues'),
      200,
      scrollable: find
          .descendant(
            of: dashboardScrollable,
            matching: find.byType(Scrollable),
            matchRoot: true,
          )
          .first,
    );
    await tester.drag(dashboardScrollable, const Offset(0, -200));
    await tester.pumpAndSettle();
    final nearbyIssues = find.text('Nearby Issues').first;
    final nearbyIssuesAction = find.ancestor(
      of: nearbyIssues,
      matching: find.byType(GestureDetector),
    );
    expect(nearbyIssuesAction, findsOneWidget);
    await tester.tap(nearbyIssuesAction);
    await tester.pumpAndSettle();

    final sheet = find.byType(BottomSheet);
    expect(sheet, findsOneWidget);
    expect(
      find.descendant(of: sheet, matching: find.text('Nearby Issues')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: sheet, matching: find.text('Damaged pavement')),
      findsNothing,
    );

    final semantics = tester.ensureSemantics();
    try {
      expect(
        find.descendant(
          of: sheet,
          matching: find.bySemanticsLabel(RegExp('Nearby Issues')),
        ),
        findsWidgets,
      );
    } finally {
      semantics.dispose();
    }
  });

  testWidgets('Nearby Issues keeps native back dismissal', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: CitizenDashboardScreen(
          locationService: _FakeLocationService(
            const LocationAccessResult(
              status: LocationAccessStatus.unavailable,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final nearbyIssues = find.text('Nearby Issues').first;
    final dashboardScrollable = find.byWidgetPredicate(
      (widget) =>
          widget is Scrollable &&
          widget.physics is AlwaysScrollableScrollPhysics,
    );
    expect(dashboardScrollable, findsOneWidget);
    final nearbyIssuesAction = find.ancestor(
      of: nearbyIssues,
      matching: find.byType(GestureDetector),
    );
    expect(nearbyIssuesAction, findsOneWidget);
    await tester.drag(dashboardScrollable, const Offset(0, -400));
    await tester.pumpAndSettle();
    await tester.tap(nearbyIssuesAction);
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(find.byType(BottomSheet), findsNothing);
    expect(find.byType(CitizenDashboardScreen), findsOneWidget);
  });

  testWidgets('Report Issue quick action opens Create Report', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: CitizenDashboardScreen(
          locationService: _FakeLocationService(
            const LocationAccessResult(
              status: LocationAccessStatus.unavailable,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final reportIssue = find.text('Report Issue').first;
    final dashboardScrollable = find.byWidgetPredicate(
      (widget) =>
          widget is Scrollable &&
          widget.physics is AlwaysScrollableScrollPhysics,
    );
    expect(dashboardScrollable, findsOneWidget);
    final reportIssueAction = find.ancestor(
      of: reportIssue,
      matching: find.byType(GestureDetector),
    );
    expect(reportIssueAction, findsOneWidget);
    await tester.drag(dashboardScrollable, const Offset(0, -400));
    await tester.pumpAndSettle();
    await tester.tap(reportIssueAction);
    await tester.pumpAndSettle();

    expect(find.byType(CreateReportScreen), findsOneWidget);
  });

  testWidgets(
    'report history card opens tracking through one accessible card action',
    (tester) async {
      final reports = ReportCrudService.instance;
      final previousReports = reports.reports.value;
      addTearDown(() => reports.reports.value = previousReports);
      reports.reports.value = const [
        CivicReport(
          id: 'card-tracking-report',
          referenceNumber: 'CV-2026-CARD',
          title: 'Broken streetlight',
          location: 'Independence Avenue',
          timeLabel: 'Just now',
          status: ReportStatus.submitted,
        ),
      ];

      await tester.pumpWidget(
        MaterialApp(theme: AppTheme.light, home: const CitizenReportsScreen()),
      );
      await tester.pumpAndSettle();

      final card = find.byKey(
        const ValueKey('report-history-card-card-tracking-report'),
      );
      final cardSurface = find.descendant(
        of: card,
        matching: find.byType(InkWell),
      );
      await tester.ensureVisible(cardSurface);
      expect(card, findsOneWidget);
      expect(cardSurface, findsOneWidget);
      expect(find.text('View Report'), findsNothing);
      expect(
        find.descendant(of: card, matching: find.byIcon(AppIcons.chevronRight)),
        findsOneWidget,
      );

      final semantics = tester.ensureSemantics();
      try {
        expect(
          tester.getSemantics(card),
          matchesSemantics(
            label:
                'Open report Broken streetlight. Location: Independence Avenue. '
                'Status: Submitted. Progress: 15%. Reference: CV-2026-CARD.',
            hint: 'Opens report tracking',
            isButton: true,
            hasTapAction: true,
          ),
        );
      } finally {
        semantics.dispose();
      }

      await tester.tapAt(tester.getTopLeft(cardSurface) + const Offset(20, 20));
      await tester.pumpAndSettle();

      expect(find.byType(ReportTrackingScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Report Tracking explains Awaiting Confirmation at 90 percent', (
    tester,
  ) async {
    final reports = ReportCrudService.instance;
    final previousReports = reports.reports.value;
    addTearDown(() => reports.reports.value = previousReports);
    reports.reports.value = const [
      CivicReport(
        id: 'pending-approval-tracking-report',
        referenceNumber: 'CV-2026-PENDING',
        title: 'Road drainage repair',
        location: 'Community Road',
        timeLabel: 'Just now',
        status: ReportStatus.pendingApproval,
        progressNotes: 'Cleared the first drain and checked the outlet.',
      ),
    ];

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const ReportTrackingScreen(
          reportId: 'pending-approval-tracking-report',
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Awaiting Confirmation'), findsWidgets);
    expect(find.text('90%'), findsOneWidget);
    expect(
      find.text('Cleared the first drain and checked the outlet.'),
      findsOneWidget,
    );
    expect(
      find.text(
        'The team finished the work and submitted it. A municipal officer is '
        'confirming it before the report closes.',
      ),
      findsOneWidget,
    );
    expect(find.text('Report not found'), findsNothing);
  });

  testWidgets('guest profile offers account creation instead of editing', (
    tester,
  ) async {
    final profileService = ProfileCrudService.instance;
    final originalProfile = profileService.profile.value;
    addTearDown(() => profileService.createProfile(originalProfile));
    await profileService.createProfile(
      const CitizenProfile(
        id: 'guest-profile',
        fullName: 'Guest',
        email: '',
        phone: '',
        primaryLocation: '',
        isGuest: true,
      ),
    );

    tester.view.physicalSize = const Size(428, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        routes: {'/registration': (_) => const RegistrationScreen()},
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () =>
                  Navigator.of(context).push(citizenProfileTabRoute(context)),
              child: const Text('Open Profile'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open Profile'));
    await tester.pumpAndSettle();

    expect(find.text('Browsing as guest'), findsOneWidget);
    expect(find.text('Guest'), findsNWidgets(2));
    expect(find.byType(ProfileEditButton), findsNothing);
    // No fake phone row or standing for a guest, and App Lock is
    // explicitly unavailable rather than offered.
    expect(find.text('Phone number'), findsNothing);
    expect(find.text('Your reporting standing'), findsNothing);
    expect(find.text('Unavailable for guests'), findsOneWidget);
    expect(find.textContaining('stay with you on any device'), findsOneWidget);
    final createAccount = find.widgetWithText(FilledButton, 'Create Account');
    expect(createAccount, findsOneWidget);

    await tester.tap(createAccount);
    await tester.pumpAndSettle();

    expect(find.byType(RegistrationScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('registered citizen profile retains the edit control', (
    tester,
  ) async {
    final profileService = ProfileCrudService.instance;
    final originalProfile = profileService.profile.value;
    addTearDown(() => profileService.createProfile(originalProfile));
    await profileService.createProfile(
      const CitizenProfile(
        id: 'registered-profile',
        fullName: 'Ama Mensah',
        email: '',
        phone: '0240000000',
        primaryLocation: '',
      ),
    );

    await tester.pumpWidget(
      MaterialApp(theme: AppTheme.light, home: const CitizenProfileScreen()),
    );
    await tester.pump();

    expect(find.byType(ProfileEditButton), findsOneWidget);
    expect(find.text('Create Account'), findsNothing);
    expect(find.text('0240000000'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(ProfileHeaderCard),
        matching: find.byType(ProfileEditButton),
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('citizen profile editor contains only a validated name field', (
    tester,
  ) async {
    final profileService = ProfileCrudService.instance;
    final originalProfile = profileService.profile.value;
    addTearDown(() => profileService.createProfile(originalProfile));
    await profileService.createProfile(
      const CitizenProfile(
        id: 'profile-editor',
        fullName: 'Ama Mensah',
        email: '',
        phone: '0240000000',
        primaryLocation: '',
      ),
    );

    await tester.pumpWidget(
      MaterialApp(theme: AppTheme.light, home: const CitizenProfileScreen()),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byType(ProfileEditButton));
    await tester.pumpAndSettle();

    expect(find.text('Edit profile'), findsOneWidget);
    expect(find.widgetWithText(TextField, 'Full name'), findsOneWidget);
    // The sheet holds only the editable name — never the phone.
    expect(
      find.descendant(
        of: find.byType(BottomSheet),
        matching: find.textContaining('Phone'),
      ),
      findsNothing,
    );
    expect(
      find.descendant(
        of: find.byType(BottomSheet),
        matching: find.byType(TextField),
      ),
      findsOneWidget,
    );

    await tester.enterText(find.byType(TextField), '');
    await tester.pump();
    await tester.tap(find.text('Save changes'));
    await tester.pumpAndSettle();

    expect(find.text('Full name is required.'), findsOneWidget);
    expect(find.text('Edit profile'), findsOneWidget);
    expect(profileService.profile.value.fullName, 'Ama Mensah');
    expect(profileService.profile.value.phone, '0240000000');

    // Cancel closes without saving.
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Edit profile'), findsNothing);
    expect(profileService.profile.value.fullName, 'Ama Mensah');
  });

  testWidgets(
    'citizen profile save failure keeps the sheet open with the entered name',
    (tester) async {
      final profileService = ProfileCrudService.instance;
      final originalProfile = profileService.profile.value;
      addTearDown(() => profileService.createProfile(originalProfile));
      await profileService.createProfile(
        const CitizenProfile(
          id: 'profile-save-failure',
          fullName: 'Ama Mensah',
          email: '',
          phone: '0240000000',
          primaryLocation: '',
        ),
      );

      await tester.pumpWidget(
        MaterialApp(theme: AppTheme.light, home: const CitizenProfileScreen()),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byType(ProfileEditButton));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Ama Owusu');
      await tester.pump();
      // No signed-in Firebase session exists under test, so the real save
      // path fails exactly as an unreachable API would.
      await tester.tap(find.text('Save changes'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.textContaining('could not confirm'), findsOneWidget);
      expect(find.text('Edit profile'), findsOneWidget);
      expect(find.widgetWithText(TextField, 'Ama Owusu'), findsOneWidget);
      expect(profileService.profile.value.fullName, 'Ama Mensah');
      expect(find.text('Profile saved successfully'), findsNothing);
    },
  );

  testWidgets('Nearby Reports preference stays compact and explains on help', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await AppCacheService.instance.initialize();

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const Scaffold(body: NearbySecondingPreferenceRow()),
      ),
    );
    await tester.pump();

    expect(find.text('Nearby Reports'), findsOneWidget);
    expect(
      find.text(
        "Show a card when you're near an unconfirmed report you could help verify",
      ),
      findsNothing,
    );

    await tester.tap(find.byTooltip('About Nearby Reports'));
    await tester.pumpAndSettle();

    expect(
      find.text(
        'Shows one nearby report you can help confirm when you open the dashboard. Your location is not tracked in the background.\n\n'
        'Checking for an existing report when you file one always happens, and uses the pin you place for the issue, not your location.',
      ),
      findsOneWidget,
    );
    expect(find.byType(GlassDialogBackdrop), findsOneWidget);
    expect(find.text('Close'), findsOneWidget);
  });

  testWidgets(
    'nearby confirmation shows one card and never resurfaces a dismissed report',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      await AppCacheService.instance.initialize();
      tester.view.physicalSize = const Size(428, 1800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final location = _FakeLocationService(
        LocationAccessResult(
          status: LocationAccessStatus.ready,
          position: _position(5.6, -0.2),
        ),
      );
      Future<List<NearbySecondingReport>> load(_, _) async => _nearbyReports;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: CitizenDashboardScreen(
            locationService: location,
            nearbySecondingLoader: load,
          ),
        ),
      );
      await tester.pump();
      await tester.pump();

      expect(find.byType(NearbySecondingCard), findsOneWidget);
      expect(find.text('Broken streetlight'), findsOneWidget);
      expect(find.text('Blocked drain'), findsNothing);

      await tester.tap(find.text('Not sure'));
      await tester.pump();
      expect(find.byType(NearbySecondingCard), findsNothing);
      expect(AppCacheService.instance.secondingSeenIds, contains('nearby-1'));

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: CitizenDashboardScreen(
            key: const ValueKey('reopened-dashboard'),
            locationService: location,
            nearbySecondingLoader: load,
          ),
        ),
      );
      await tester.pump();
      await tester.pump();

      expect(find.byType(NearbySecondingCard), findsOneWidget);
      expect(find.text('Broken streetlight'), findsNothing);
      expect(find.text('Blocked drain'), findsOneWidget);
    },
  );

  testWidgets('confirm seconds the report once and remembers it locally', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await AppCacheService.instance.initialize();
    tester.view.physicalSize = const Size(428, 1800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final confirmed = <String>[];
    Future<List<NearbySecondingReport>> load(_, _) async => _nearbyReports;
    Future<void> confirm(String id) async => confirmed.add(id);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: CitizenDashboardScreen(
          locationService: _FakeLocationService(
            LocationAccessResult(
              status: LocationAccessStatus.ready,
              position: _position(5.6, -0.2),
            ),
          ),
          nearbySecondingLoader: load,
          nearbySecondingConfirmer: confirm,
        ),
      ),
    );
    await tester.pump();
    await tester.pump();

    await tester.tap(find.text("Confirm it's still there"));
    await tester.pump();
    await tester.pump();

    expect(confirmed, ['nearby-1']);
    expect(AppCacheService.instance.secondingSeenIds, contains('nearby-1'));
    expect(find.byType(NearbySecondingCard), findsNothing);
    expect(find.text('Thanks for confirming this report.'), findsOneWidget);
  });

  testWidgets(
    'failed nearby confirmation stays available for retry and is not remembered',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      await AppCacheService.instance.initialize();
      tester.view.physicalSize = const Size(428, 1800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: CitizenDashboardScreen(
            locationService: _FakeLocationService(
              LocationAccessResult(
                status: LocationAccessStatus.ready,
                position: _position(5.6, -0.2),
              ),
            ),
            nearbySecondingLoader: (_, _) async => _nearbyReports,
            nearbySecondingConfirmer: (_) async =>
                throw Exception('network unavailable'),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();

      await tester.tap(find.text("Confirm it's still there"));
      await tester.pump();
      await tester.pump();

      expect(find.byType(NearbySecondingCard), findsOneWidget);
      expect(AppCacheService.instance.secondingSeenIds, isEmpty);
      expect(find.text('Could not confirm this report.'), findsOneWidget);
    },
  );

  testWidgets(
    'photo source flags stay aligned when the first photo is removed',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(428, 2600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: PhotoUploadScreen(
            initialPhotos: [XFile('a.jpg'), XFile('b.jpg'), XFile('c.jpg')],
            initialPhotoIsFromCamera: const [true, false, true],
          ),
        ),
      );
      await tester.pump();

      final firstPhoto = find.byKey(const ValueKey('photo-a.jpg-camera'));
      expect(firstPhoto, findsOneWidget);
      expect(find.byKey(const ValueKey('photo-b.jpg-gallery')), findsOneWidget);
      expect(find.byKey(const ValueKey('photo-c.jpg-camera')), findsOneWidget);

      await tester.tap(
        find.descendant(of: firstPhoto, matching: find.byIcon(AppIcons.close)),
      );
      await tester.pump();

      expect(firstPhoto, findsNothing);
      expect(find.byKey(const ValueKey('photo-b.jpg-gallery')), findsOneWidget);
      expect(find.byKey(const ValueKey('photo-c.jpg-camera')), findsOneWidget);
      expect(find.text('2 / 5 photos'), findsOneWidget);
    },
  );

  testWidgets('review warns when live submission GPS is over 300m from pin', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(428, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: ReviewReportScreen(
          reportLatitude: 5.6,
          reportLongitude: -0.2,
          locationService: _FakeLocationService(
            LocationAccessResult(
              status: LocationAccessStatus.ready,
              position: _position(5.604, -0.2),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.textContaining('from the pinned issue'), findsOneWidget);
    expect(find.text('Submit Report'), findsOneWidget);
  });

  testWidgets('review omits discrepancy warning within 300m of pin', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(428, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: ReviewReportScreen(
          reportLatitude: 5.6,
          reportLongitude: -0.2,
          locationService: _FakeLocationService(
            LocationAccessResult(
              status: LocationAccessStatus.ready,
              position: _position(5.6001, -0.2),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.textContaining('from the pinned issue'), findsNothing);
    expect(find.text('Submit Report'), findsOneWidget);
  });

  testWidgets(
    'Citizen Dashboard shows the signed-in citizen and quick actions',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: const CitizenDashboardScreen(),
        ),
      );
      await tester.pump();

      expect(find.text('${timeBasedGreeting()}, Citizen'), findsOneWidget);
      expect(find.text('Report a Community Issue'), findsOneWidget);
      expect(find.text('Report Now'), findsOneWidget);
    },
  );

  testWidgets(
    'Citizen routes connect dashboard, reports, create, photos, review, '
    'submitted, tracking, alerts, and profile',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(428, 2600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      Future<void> pumpRoute(String routeName) async {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
        await tester.pumpWidget(app.CivicVoiceApp(initialRoute: routeName));
        await tester.pumpAndSettle();
      }

      await tester.pumpWidget(
        const app.CivicVoiceApp(initialRoute: app.AppRoutes.citizenDashboard),
      );
      await tester.pump();

      expect(find.text('${timeBasedGreeting()}, Citizen'), findsOneWidget);

      await tester.tap(find.text('View My Reports').first);
      await tester.pumpAndSettle();

      expect(find.text('My Reports'), findsWidgets);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();

      await tester.pumpWidget(
        const app.CivicVoiceApp(initialRoute: app.AppRoutes.citizenDashboard),
      );
      await tester.pump();

      await tester.tap(find.text('Report Now').first);
      await tester.pumpAndSettle();

      expect(find.text('Create Report'), findsOneWidget);
      expect(find.text('Continue to Photos'), findsOneWidget);

      await pumpRoute(app.AppRoutes.citizenPhotoUpload);

      expect(find.text('Upload Photos'), findsOneWidget);
      expect(
        find.text('At least 2 photos required as evidence — 2 more needed.'),
        findsOneWidget,
      );

      await pumpRoute(app.AppRoutes.citizenReviewReport);

      expect(find.text('Review Report'), findsOneWidget);
      expect(find.text('Submit Report'), findsOneWidget);

      await pumpRoute(app.AppRoutes.citizenReportSubmitted);

      expect(find.text('Submission confirmation unavailable'), findsOneWidget);
      expect(find.text('Reference number unavailable'), findsOneWidget);
      expect(find.text('Track My Report'), findsNothing);
      expect(find.text('Review Estimate'), findsNothing);
      expect(find.text('Within 24-48 hours'), findsNothing);
      expect(find.textContaining('Estimated:'), findsNothing);
      expect(find.text('Pending initial validation'), findsNothing);

      await pumpRoute(
        '${app.AppRoutes.citizenReportTracking}?reportId=missing',
      );

      expect(find.text('Track Report'), findsOneWidget);
      expect(find.text('Report not found'), findsOneWidget);

      await pumpRoute(app.AppRoutes.citizenAlerts);

      expect(find.text('Alerts'), findsOneWidget);

      await pumpRoute(app.AppRoutes.citizenProfile);

      expect(find.text('Profile'), findsWidgets);
      expect(find.text('Citizen'), findsWidgets);
    },
  );

  testWidgets(
    'Report Tracking: tapping an evidence photo opens the full-screen '
    'viewer with a working Share button',
    (WidgetTester tester) async {
      const report = CivicReport(
        id: 'evidence-test-report',
        title: 'Broken streetlight',
        location: '12 Independence Ave',
        timeLabel: '2h ago',
        status: ReportStatus.submitted,
        photoPaths: ['fake/streetlight.jpg'],
      );
      ReportCrudService.instance.reports.value = [report];
      addTearDown(() => ReportCrudService.instance.reports.value = []);

      tester.view.physicalSize = const Size(428, 2600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: const ReportTrackingScreen(reportId: 'evidence-test-report'),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(EvidenceImageViewer), findsNothing);

      final evidenceTile = find.byKey(
        const ValueKey('evidence-photo-fake/streetlight.jpg'),
      );
      for (var i = 0; i < 8 && evidenceTile.evaluate().isEmpty; i++) {
        await tester.drag(find.byType(ListView), const Offset(0, -500));
        await tester.pump();
      }
      await tester.tap(evidenceTile);
      await tester.pumpAndSettle();

      expect(find.byType(EvidenceImageViewer), findsOneWidget);
      expect(find.byTooltip('Close'), findsOneWidget);
      expect(find.byTooltip('Share'), findsOneWidget);

      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();

      expect(find.byType(EvidenceImageViewer), findsNothing);
    },
  );
}
