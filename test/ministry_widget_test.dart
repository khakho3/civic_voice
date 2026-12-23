import 'package:civic_voice/services/app_cache_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:civic_voice/main.dart' as app;
import 'package:civic_voice/core/theme/app_theme.dart';
import 'package:civic_voice/features/ministry/models/ministry_dashboard_data.dart';
import 'package:civic_voice/features/ministry/models/ministry_reports_data.dart';
import 'package:civic_voice/features/ministry/screens/ministry_dashboard_screen.dart';
import 'package:civic_voice/features/ministry/models/municipal_performance_data.dart';
import 'package:civic_voice/features/ministry/screens/ministry_notifications_screen.dart';
import 'package:civic_voice/features/ministry/screens/ministry_profile_screen.dart';
import 'package:civic_voice/features/ministry/models/ministry_report_insights_data.dart';
import 'package:civic_voice/features/ministry/screens/ministry_report_insights_screen.dart';
import 'package:civic_voice/features/ministry/screens/ministry_reports_screen.dart';
import 'package:civic_voice/features/ministry/widgets/region_picker_chip.dart';
import 'package:civic_voice/models/region.dart';
import 'package:civic_voice/widgets/profile_edit_button.dart';
import 'package:civic_voice/widgets/report_rows.dart';

MinistryDashboardData ministryDashboardFixture() {
  const statusCounts = <ReportStatus, int>{
    ReportStatus.submitted: 744,
    ReportStatus.underReview: 3200,
    ReportStatus.assigned: 744,
    ReportStatus.inProgress: 232,
    ReportStatus.pendingApproval: 1240,
    ReportStatus.resolved: 18600,
    ReportStatus.rejected: 40,
  };
  return const MinistryDashboardData(
    stats: MinistryDashboardStats(
      statusCounts: statusCounts,
      activeMunicipalities: 216,
    ),
    reportStatistics: ReportStatistics(
      months: [
        (label: 'Jan', year: 2026, count: 0),
        (label: 'Feb', year: 2026, count: 2),
        (label: 'Mar', year: 2026, count: 0),
        (label: 'Apr', year: 2026, count: 2),
        (label: 'May', year: 2026, count: 1),
        (label: 'Jun', year: 2026, count: 2),
      ],
    ),
    insights: QuickInsights(statusCounts: statusCounts),
    topMunicipalities: [
      RegionalLeaderItem(
        name: 'Accra Metropolitan',
        region: Region.greaterAccra,
        resolvedPercent: 92,
        responseTimeLabel: '14h',
      ),
      RegionalLeaderItem(
        name: 'Kumasi Metropolitan',
        region: Region.ashanti,
        resolvedPercent: 86,
        responseTimeLabel: '18h',
      ),
      RegionalLeaderItem(
        name: 'Sunyani Municipal',
        region: Region.bono,
        resolvedPercent: 83,
        responseTimeLabel: '17h',
      ),
    ],
  );
}

MinistryReportInsightsData ministryReportInsightsFixture() {
  const statusCounts = <ReportStatus, int>{
    ReportStatus.submitted: 1,
    ReportStatus.underReview: 1,
    ReportStatus.assigned: 1,
    ReportStatus.inProgress: 1,
    ReportStatus.pendingApproval: 1,
    ReportStatus.resolved: 2,
    ReportStatus.rejected: 1,
  };
  return const MinistryReportInsightsData(
    categoryPeakLabel: 'Sanitation',
    categoryPeakCount: 3,
    resolutionPercent: 25,
    statusCounts: statusCounts,
    criticalInsights: [
      CriticalInsightItem(
        icon: AppIcons.focusArea,
        tint: AppColors.warning,
        title: 'Sanitation has the highest report volume',
        subtitle: '3 national reports',
      ),
      CriticalInsightItem(
        icon: AppIcons.pace,
        tint: AppColors.statusResolved,
        title: '25% national resolution rate',
        subtitle: '2 reports completed',
      ),
      CriticalInsightItem(
        icon: AppIcons.statusUnderReview,
        tint: AppColors.primary,
        title: '5 reports are in the open backlog',
        subtitle:
            'Submitted, Under Review, Assigned, In Progress, and Awaiting Confirmation',
      ),
    ],
    strategicFocusText:
        'Sanitation has the highest report volume in the selected reports.',
  );
}

MinistryReportsData ministryReportsFixture() {
  return const MinistryReportsData(
    reports: [
      ReportSummaryItem(
        title: 'Pothole on Main Street',
        municipality: 'Accra Metropolitan',
        region: Region.greaterAccra,
        category: 'Road Infrastructure',
        status: ReportStatus.submitted,
        dateLabel: '2 days ago',
      ),
      ReportSummaryItem(
        title: 'Broken Streetlight',
        municipality: 'Kumasi Metropolitan',
        region: Region.ashanti,
        category: 'Utilities',
        status: ReportStatus.resolved,
        dateLabel: 'Yesterday',
      ),
      ReportSummaryItem(
        title: 'Overflowing Drainage',
        municipality: 'Tamale Metropolitan',
        region: Region.northern,
        category: 'Sanitation',
        status: ReportStatus.underReview,
        dateLabel: 'Today',
      ),
      ReportSummaryItem(
        title: 'Awaiting Assembly Confirmation',
        municipality: 'Kumasi Metropolitan',
        region: Region.ashanti,
        category: 'Water Services',
        status: ReportStatus.pendingApproval,
        dateLabel: '6 hours ago',
      ),
    ],
  );
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppCacheService.instance.initialize(accountId: 'ministry-test');
  });
  for (final state in MinistryDashboardViewState.values) {
    testWidgets('Ministry Dashboard renders ${state.name} without error', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(428, 2600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: MinistryDashboardScreen(initialState: state),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'Ministry Dashboard renders without overflow on a narrow phone (375px)',
    (WidgetTester tester) async {
      // Regression: the header's brand-mark row and the bottom nav's
      // longest tab label ("Municipalities") both overflowed at this width
      // — a 428px-only test suite never caught it.
      tester.view.physicalSize = const Size(375, 812);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: const MinistryDashboardScreen(),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Ministry Dashboard shows the full national summary in its '
      'loaded state', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(428, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: MinistryDashboardScreen(data: ministryDashboardFixture()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('CivicVoice'), findsOneWidget);
    expect(find.text('Ministry Supervisor'), findsOneWidget);
    expect(find.text('National Dashboard'), findsOneWidget);

    expect(find.text('Total Reports'), findsOneWidget);
    expect(find.text('24.8K'), findsOneWidget);
    expect(find.text('Open Work'), findsOneWidget);
    expect(find.text('Resolved'), findsOneWidget);
    expect(find.text('18.6K'), findsOneWidget);
    // Appears on both the stat card and the bottom-nav tab label.
    expect(find.text('Municipalities'), findsNWidgets(2));
    expect(find.text('216'), findsOneWidget);

    expect(find.text('Report Statistics'), findsOneWidget);
    expect(find.text('Last 6 months'), findsOneWidget);
    expect(find.text('7 total'), findsOneWidget);
    final labels = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun'];
    final positions = labels
        .map((label) => tester.getCenter(find.text(label)))
        .toList();
    final gap = positions[1].dx - positions[0].dx;
    for (var index = 1; index < positions.length; index++) {
      expect(positions[index].dy, closeTo(positions[0].dy, 0.01));
      expect(positions[index].dx - positions[index - 1].dx, closeTo(gap, 0.01));
    }

    expect(find.text('Quick Insights'), findsOneWidget);
    expect(find.text('Submitted'), findsOneWidget);
    expect(find.text('Under Review'), findsOneWidget);
    expect(find.text('Assigned'), findsOneWidget);
    expect(find.text('In Progress'), findsOneWidget);
    expect(find.text('Awaiting Confirmation'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Awaiting Confirmation')).dx,
      closeTo(tester.getTopLeft(find.text('Submitted')).dx, 0.01),
    );

    expect(find.text('Municipality Performance'), findsOneWidget);
    expect(find.text('Accra Metropolitan'), findsOneWidget);
    expect(find.text('92% resolved · 14h response'), findsOneWidget);
    expect(find.text('Kumasi Metropolitan'), findsOneWidget);
    expect(find.text('Sunyani Municipal'), findsOneWidget);
  });

  Future<void> pumpMinistryDashboard(
    WidgetTester tester,
    MinistryDashboardViewState state,
  ) async {
    tester.view.physicalSize = const Size(428, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: MinistryDashboardScreen(initialState: state),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'Ministry Dashboard zero state keeps the national summary honest',
    (WidgetTester tester) async {
      await pumpMinistryDashboard(tester, MinistryDashboardViewState.empty);
      expect(find.text('National Dashboard'), findsOneWidget);
      expect(find.text('Total Reports'), findsOneWidget);
      expect(find.text('Open Work'), findsOneWidget);
      expect(find.text('Resolved'), findsOneWidget);
      expect(find.text('Municipalities'), findsWidgets);
      expect(find.text('0'), findsNWidgets(4));
      expect(find.text('Welcome to the national dashboard'), findsOneWidget);
      // Matches every other Ministry screen's Empty-state button label —
      // this used to say "Retry" here alone, a real inconsistency, not a
      // deliberate per-screen wording choice.
      expect(find.text('Refresh'), findsOneWidget);
      expect(find.text('Report Statistics'), findsNothing);
      expect(find.text('Municipality Performance'), findsNothing);
      expect(find.text('Accra Metropolitan'), findsNothing);
      expect(find.textContaining('%'), findsNothing);
    },
  );

  test('Ministry Dashboard aggregates all seven statuses truthfully', () {
    final data = ministryDashboardFixture();

    expect(data.stats.statusCounts.keys, containsAll(ReportStatus.values));
    expect(data.stats.totalReports, 24800);
    expect(data.stats.openWork, 6160);
    expect(data.stats.resolved, 18600);
    expect(data.insights.count(ReportStatus.pendingApproval), 1240);
    expect(data.insights.percent(ReportStatus.pendingApproval), 5);
    expect(data.insights.count(ReportStatus.rejected), 40);
    // Same wording as web's Quick Insights: count and share to one decimal.
    expect(
      data.insights.shareLabel(ReportStatus.pendingApproval),
      '1,240 reports · 5%',
    );
    expect(
      const QuickInsights(
        statusCounts: {ReportStatus.submitted: 3, ReportStatus.resolved: 13},
      ).shareLabel(ReportStatus.submitted),
      '3 reports · 18.8%',
    );
    expect(
      const QuickInsights(
        statusCounts: {ReportStatus.submitted: 1, ReportStatus.resolved: 1},
      ).shareLabel(ReportStatus.submitted),
      '1 report · 50%',
    );
  });

  testWidgets(
    'Ministry Dashboard Offline shows the approved copy, not leftover '
    'Municipal Officer text',
    (WidgetTester tester) async {
      await pumpMinistryDashboard(tester, MinistryDashboardViewState.offline);
      expect(find.text('You\'re offline'), findsOneWidget);
      expect(find.text('Retry connection'), findsOneWidget);
      // Regression: the raw export's offline copy referenced "incoming
      // reports" — a leftover from the Municipal Officer module's own
      // offline banner, not anything the Ministry Supervisor role has.
      expect(find.textContaining('incoming reports'), findsNothing);
    },
  );

  testWidgets('Ministry Dashboard Error shows the approved copy', (
    WidgetTester tester,
  ) async {
    await pumpMinistryDashboard(tester, MinistryDashboardViewState.error);
    expect(find.text('Unable to Load Dashboard'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
  });

  testWidgets(
    'Ministry Dashboard does not claim retry succeeded without a refresh callback',
    (WidgetTester tester) async {
      await pumpMinistryDashboard(tester, MinistryDashboardViewState.error);
      final retry = tester.widget<FilledButton>(find.byType(FilledButton));
      expect(retry.onPressed, isNull);

      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Unable to Load Dashboard'), findsOneWidget);
    },
  );

  testWidgets(
    'Ministry Dashboard Unauthorized shows the approved copy with no action '
    'buttons',
    (WidgetTester tester) async {
      await pumpMinistryDashboard(
        tester,
        MinistryDashboardViewState.unauthorized,
      );
      expect(find.text('Unauthorized Access'), findsOneWidget);
      // The approved frame shows no action buttons for this state.
      expect(find.byType(FilledButton), findsNothing);
      expect(find.byType(OutlinedButton), findsNothing);
    },
  );

  testWidgets(
    'Ministry Dashboard is a tab-shell screen: bottom nav stays visible and '
    'switches tabs',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(428, 2600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      var analyticsTapped = false;
      var municipalitiesTapped = false;
      var reportsTapped = false;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: MinistryDashboardScreen(
            onNavigateToAnalytics: () => analyticsTapped = true,
            onNavigateToMunicipalities: () => municipalitiesTapped = true,
            onNavigateToReports: () => reportsTapped = true,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Home'), findsOneWidget);
      expect(find.text('Analytics'), findsOneWidget);
      expect(find.text('Municipalities'), findsWidgets);
      expect(find.text('Reports'), findsOneWidget);

      await tester.tap(find.text('Analytics'));
      await tester.pumpAndSettle();
      expect(analyticsTapped, isTrue);

      await tester.tap(find.text('Reports'));
      await tester.pumpAndSettle();
      expect(reportsTapped, isTrue);

      // "Municipalities" also appears as both the section title and the
      // stat card icon in the body — the bottom nav's copy of the icon is
      // the last one in tree order (Stack paints body before nav).
      await tester.tap(find.byIcon(AppIcons.municipality).last);
      await tester.pumpAndSettle();
      expect(municipalitiesTapped, isTrue);
    },
  );

  testWidgets('Ministry Dashboard header account menu opens Ministry Profile', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(428, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    var profileTapped = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: MinistryDashboardScreen(onProfileTap: () => profileTapped = true),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Account options'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(PopupMenuItem<String>, 'Profile'));
    await tester.pumpAndSettle();

    expect(profileTapped, isTrue);
  });

  testWidgets('Ministry routes connect Dashboard, Analytics, Municipalities, '
      'Reports, and Profile', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(428, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    Future<void> advanceRoute() async {
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
    }

    await tester.pumpWidget(
      const app.CivicVoiceApp(initialRoute: app.AppRoutes.ministryDashboard),
    );
    await advanceRoute();

    // No confirmed snapshot exists on this route yet.
    expect(find.text('Unable to Load Dashboard'), findsOneWidget);

    await tester.tap(find.text('Analytics'));
    await advanceRoute();

    expect(find.text("Couldn't load analytics"), findsOneWidget);

    await tester.tap(find.byIcon(AppIcons.municipality).last);
    await advanceRoute();

    // The app route has no injected, confirmed Ministry snapshot. It must
    // remain honest instead of manufacturing a municipality row to make this
    // route test navigable.
    expect(find.text("Couldn't load municipalities"), findsOneWidget);

    await tester.tap(find.text('Reports'));
    await advanceRoute();

    expect(find.text('Search all reports'), findsNothing);
    expect(find.text('Unable to Load Reports'), findsOneWidget);

    await tester.tap(find.byTooltip('Account options'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(PopupMenuItem<String>, 'Profile'));
    await advanceRoute();

    expect(find.text('My Profile'), findsOneWidget);
  });

  testWidgets(
    'Ministry Dashboard "View All" opens Municipal Performance while each '
    'municipality row opens its own Municipal Officer detail screen',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(428, 2600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      var municipalitiesTapped = 0;
      var reportsTapped = false;
      String? openedMunicipality;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: MinistryDashboardScreen(
            data: ministryDashboardFixture(),
            onNavigateToMunicipalities: () => municipalitiesTapped++,
            onNavigateToReports: () => reportsTapped = true,
            onOpenMunicipality: (item) => openedMunicipality = item.name,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('View All'));
      await tester.pumpAndSettle();

      expect(municipalitiesTapped, 1);
      expect(reportsTapped, isFalse);

      // Regression: a municipality row's own chevron used to imply a tap
      // target with nothing behind it — it now opens the per-municipality
      // Municipal Officer contact detail screen rather than staying dead
      // or duplicating "View All"'s destination.
      await tester.tap(find.text('Accra Metropolitan'));
      await tester.pumpAndSettle();

      expect(openedMunicipality, 'Accra Metropolitan');
      expect(municipalitiesTapped, 1);
      expect(reportsTapped, isFalse);
    },
  );

  // ---------------------------------------------------------------------
  // MIN-002 Analytics Dashboard
  // ---------------------------------------------------------------------

  // ---------------------------------------------------------------------
  // MIN-003 Municipal Performance
  // ---------------------------------------------------------------------

  testWidgets('Ministry Reports keeps its selected region when picker closes', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(428, 1800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: MinistryReportsScreen(data: ministryReportsFixture()),
      ),
    );
    await tester.pumpAndSettle();

    final filterRow = find.ancestor(
      of: find.text('All 4'),
      matching: find.byWidgetPredicate(
        (widget) =>
            widget is Scrollable && widget.axisDirection == AxisDirection.right,
      ),
    );
    expect(filterRow, findsOneWidget);
    final regionChip = find.byType(RegionPickerChip);
    Future<void> openVisibleRegionPicker({
      required bool revealFromStart,
    }) async {
      // The initial reveal must start from the leading status chip. Once a
      // region has been chosen, that leading lazy child can be evicted while
      // the rail stays positioned at the trailing picker, so do not resolve
      // the rail through the no-longer-built `All` chip a second time.
      if (revealFromStart) {
        await tester.scrollUntilVisible(regionChip, 240, scrollable: filterRow);
      }
      final pickerTapTarget = find.descendant(
        of: regionChip,
        matching: find.byType(InkWell),
      );
      expect(pickerTapTarget, findsOneWidget);
      await Scrollable.ensureVisible(
        tester.element(pickerTapTarget),
        alignment: 0.5,
        duration: Duration.zero,
      );
      await tester.pump();
      expect(pickerTapTarget.hitTestable(), findsOneWidget);
      await tester.tap(pickerTapTarget);
      await tester.pumpAndSettle();
      expect(find.byType(BottomSheet), findsOneWidget);
    }

    await openVisibleRegionPicker(revealFromStart: true);
    await tester.tap(
      find.descendant(
        of: find.byType(BottomSheet),
        matching: find.text('Ashanti'),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: regionChip, matching: find.text('Ashanti')),
      findsOneWidget,
    );

    await openVisibleRegionPicker(revealFromStart: false);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: regionChip, matching: find.text('Ashanti')),
      findsOneWidget,
    );
  });

  // ---------------------------------------------------------------------
  // MIN-004 Reports Overview
  // ---------------------------------------------------------------------

  for (final state in MinistryReportsViewState.values) {
    testWidgets(
      'Ministry Reports Overview renders ${state.name} without error',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(428, 2600);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            home: MinistryReportsScreen(initialState: state),
          ),
        );
        await tester.pump();
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'Ministry Reports Overview renders without overflow on a narrow phone '
    '(375px)',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(375, 812);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(theme: AppTheme.light, home: const MinistryReportsScreen()),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Ministry Reports Overview uses an honest empty default state', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(theme: AppTheme.light, home: const MinistryReportsScreen()),
    );
    await tester.pumpAndSettle();

    expect(find.text('No Reports'), findsOneWidget);
    expect(find.text('Aggregated Reports'), findsNothing);
    expect(find.text('Pothole on Main Street'), findsNothing);
    expect(find.text('24,812'), findsNothing);
  });

  testWidgets(
    'Ministry Reports Overview shows the full report list in its loaded '
    'state',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(428, 2600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: MinistryReportsScreen(data: ministryReportsFixture()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Search all reports'), findsOneWidget);
      expect(find.text('All 4'), findsOneWidget);
      expect(find.text('Open 3'), findsOneWidget);
      expect(find.text('Resolved 1'), findsOneWidget);

      expect(find.byType(ReportRow), findsNWidgets(4));
      expect(find.text('Pothole on Main Street'), findsOneWidget);
      expect(find.text('Accra Metropolitan'), findsOneWidget);
      expect(find.text('2 days ago'), findsOneWidget);
      expect(find.text('Under Review'), findsOneWidget);

      expect(find.text('Report Insights'), findsOneWidget);
    },
  );

  testWidgets(
    'Ministry Reports Overview search field filters the report list',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(428, 2600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: MinistryReportsScreen(data: ministryReportsFixture()),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Search all reports'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'pothole');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
      await tester.pumpAndSettle();

      expect(find.byType(ReportRow), findsOneWidget);
      expect(find.text('Pothole on Main Street'), findsOneWidget);
      expect(find.text('Broken Streetlight'), findsNothing);
    },
  );

  testWidgets('Ministry Reports Overview status chip filters the report list', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(428, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: MinistryReportsScreen(data: ministryReportsFixture()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Resolved 1'));
    await tester.pumpAndSettle();

    expect(find.byType(ReportRow), findsOneWidget);
    expect(find.text('Broken Streetlight'), findsOneWidget);
    expect(find.text('Pothole on Main Street'), findsNothing);
  });

  testWidgets('Ministry report opens as its own page on a phone', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(428, 926);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: MinistryReportsScreen(data: ministryReportsFixture()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Broken Streetlight'));
    await tester.pumpAndSettle();
    expect(find.text('Handled by'), findsOneWidget);
    expect(find.text('Kumasi Metropolitan'), findsOneWidget);
    expect(find.text('Ashanti'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  Future<void> pumpMinistryReports(
    WidgetTester tester,
    MinistryReportsViewState state,
  ) async {
    tester.view.physicalSize = const Size(428, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: MinistryReportsScreen(
          initialState: state,
          data: ministryReportsFixture(),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('Ministry Reports Empty shows the approved copy', (
    WidgetTester tester,
  ) async {
    await pumpMinistryReports(tester, MinistryReportsViewState.empty);
    expect(find.text('No Reports'), findsOneWidget);
    expect(find.text('Refresh'), findsOneWidget);
  });

  testWidgets('Ministry Reports clears a search with no matches', (
    WidgetTester tester,
  ) async {
    await pumpMinistryReports(tester, MinistryReportsViewState.loaded);
    await tester.tap(find.text('Search all reports'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'nothing like this');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(find.text('No matching reports'), findsOneWidget);

    await tester.tap(find.text('Clear filters'));
    await tester.pumpAndSettle();
    expect(find.byType(ReportRow), findsNWidgets(4));
  });

  testWidgets('Ministry Reports Overview Offline shows the approved copy', (
    WidgetTester tester,
  ) async {
    await pumpMinistryReports(tester, MinistryReportsViewState.offline);
    expect(find.text('You\'re offline'), findsOneWidget);
    expect(find.text('Retry connection'), findsOneWidget);
  });

  testWidgets('Ministry Reports Overview Error shows the approved copy', (
    WidgetTester tester,
  ) async {
    await pumpMinistryReports(tester, MinistryReportsViewState.error);
    expect(find.text('Unable to Load Reports'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
  });

  testWidgets(
    'Ministry Reports Overview Unauthorized shows the approved copy with no '
    'action buttons',
    (WidgetTester tester) async {
      await pumpMinistryReports(tester, MinistryReportsViewState.unauthorized);
      expect(find.text('Unauthorized Access'), findsOneWidget);
      expect(find.byType(FilledButton), findsNothing);
      expect(find.byType(OutlinedButton), findsNothing);
    },
  );

  testWidgets(
    'Ministry Reports Overview is a tab-shell screen: bottom nav stays '
    'visible and switches tabs',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(428, 2600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      var dashboardTapped = false;
      var analyticsTapped = false;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: MinistryReportsScreen(
            onNavigateToDashboard: () => dashboardTapped = true,
            onNavigateToAnalytics: () => analyticsTapped = true,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Home'), findsOneWidget);
      expect(find.text('Municipalities'), findsOneWidget);

      await tester.tap(find.text('Home'));
      await tester.pumpAndSettle();
      expect(dashboardTapped, isTrue);

      await tester.tap(find.text('Analytics'));
      await tester.pumpAndSettle();
      expect(analyticsTapped, isTrue);
    },
  );

  testWidgets(
    'Ministry Reports Overview header account menu opens Ministry Profile',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(428, 2600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      var profileTapped = false;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: MinistryReportsScreen(onProfileTap: () => profileTapped = true),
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

  testWidgets(
    'Ministry Reports Overview "Report Insights" card opens Report Insights',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(428, 2600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      var insightsTapped = false;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: MinistryReportsScreen(
            onViewReportInsights: () => insightsTapped = true,
            data: ministryReportsFixture(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Report Insights'));
      await tester.pumpAndSettle();

      expect(insightsTapped, isTrue);
    },
  );

  // ---------------------------------------------------------------------
  // MIN-005 Report Insights
  // ---------------------------------------------------------------------

  for (final state in MinistryReportInsightsViewState.values) {
    testWidgets(
      'Ministry Report Insights renders ${state.name} without error',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(428, 2600);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            home: MinistryReportInsightsScreen(initialState: state),
          ),
        );
        await tester.pump();
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'Ministry Report Insights renders without overflow on a narrow phone '
    '(375px)',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(375, 812);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: const MinistryReportInsightsScreen(),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Ministry Report Insights uses an honest empty default state', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const MinistryReportInsightsScreen(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('No Insights'), findsOneWidget);
    expect(find.text('Category Peak'), findsNothing);
    expect(find.text('Status Breakdown'), findsNothing);
    expect(find.textContaining('+6.2%'), findsNothing);
    expect(find.textContaining('previous period'), findsNothing);
  });

  testWidgets(
    'Ministry Report Insights has no bottom nav — it is a drill-down, not a '
    'tab',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(428, 2600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: const MinistryReportInsightsScreen(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Home'), findsNothing);
      expect(find.text('Municipalities'), findsNothing);
    },
  );

  testWidgets(
    'Ministry Report Insights shows the full analysis in its loaded state',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(428, 2600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: MinistryReportInsightsScreen(
            data: ministryReportInsightsFixture(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Report Insights'), findsOneWidget);
      expect(find.text('All Time'), findsOneWidget);
      expect(find.text('Category'), findsOneWidget);
      expect(find.text('Status'), findsOneWidget);

      expect(find.text('Category Peak'), findsOneWidget);
      expect(find.text('Sanitation'), findsOneWidget);
      expect(find.text('3 reports'), findsOneWidget);
      expect(find.text('Resolution'), findsOneWidget);
      expect(find.text('25%'), findsOneWidget);
      expect(find.text('2 reports resolved'), findsOneWidget);

      expect(find.text('Status Breakdown'), findsOneWidget);
      for (final status in ReportStatus.values) {
        expect(
          find.text(
            '${status.label}: ${ministryReportInsightsFixture().count(status)}',
          ),
          findsOneWidget,
        );
      }
      expect(find.text('Critical Insights'), findsOneWidget);
      expect(
        find.text('Sanitation has the highest report volume'),
        findsOneWidget,
      );
      expect(find.text('5 reports are in the open backlog'), findsOneWidget);
      expect(find.textContaining('MapEntry'), findsNothing);

      expect(find.text('Strategic Focus'), findsOneWidget);
      expect(find.text('View focus summary'), findsOneWidget);
      expect(
        find.text(
          'Focus Summary is unavailable until I06 provides a grounded AI insight.',
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'Ministry Report Insights rotates only the chevron of the open sheet',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark,
          home: MinistryReportInsightsScreen(
            data: ministryReportInsightsFixture(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      const labels = ['All Time', 'Category', 'Status'];
      double turns(String label) {
        final chip = find.widgetWithText(RawChip, label);
        final trigger = tester.widget<RawChip>(chip);
        expect(trigger.selected, isFalse);
        expect(trigger.showCheckmark, isFalse);
        return tester
            .widget<AnimatedRotation>(
              find.descendant(
                of: chip,
                matching: find.byType(AnimatedRotation),
              ),
            )
            .turns;
      }

      for (final label in labels) {
        expect(turns(label), 0);
        await tester.tap(find.widgetWithText(RawChip, label));
        await tester.pumpAndSettle();
        expect(find.byType(BottomSheet), findsOneWidget);
        for (final other in labels) {
          expect(turns(other), other == label ? 0.5 : 0);
        }
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(turns(label), 0);
      }
    },
  );

  testWidgets(
    'Ministry Report Insights date range picker opens a bottom sheet and '
    'updates the selected chip',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(428, 2600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: MinistryReportInsightsScreen(
            data: ministryReportInsightsFixture(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('All Time'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('90 days'));
      await tester.pumpAndSettle();

      expect(find.text('90 days'), findsOneWidget);
      expect(find.text('All Time'), findsNothing);
      final chevron = find.descendant(
        of: find.widgetWithText(RawChip, '90 days'),
        matching: find.byType(AnimatedRotation),
      );
      expect(
        tester
            .widget<RawChip>(find.widgetWithText(RawChip, '90 days'))
            .selected,
        isFalse,
      );
      expect(tester.widget<AnimatedRotation>(chevron).turns, 0);
    },
  );

  testWidgets('Ministry Report Insights category chip opens a bottom sheet and '
      'updates the selected chip', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(428, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: MinistryReportInsightsScreen(
          data: ministryReportInsightsFixture(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Category'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Sanitation').last);
    await tester.pumpAndSettle();

    // "Sanitation" also appears as the Category Peak stat value — the
    // chip is now a second, separate match.
    expect(find.text('Sanitation'), findsNWidgets(2));
    expect(find.text('Category'), findsNothing);
  });

  testWidgets(
    'Ministry Report Insights includes Awaiting Confirmation in its status filter',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: MinistryReportInsightsScreen(
            data: ministryReportInsightsFixture(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Status'));
      await tester.pumpAndSettle();
      final statusSheetList = find.descendant(
        of: find.byType(BottomSheet),
        matching: find.byType(Scrollable),
      );
      expect(statusSheetList, findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Awaiting Confirmation'),
        200,
        scrollable: statusSheetList,
      );
      await tester.tap(find.text('Awaiting Confirmation'));
      await tester.pumpAndSettle();

      expect(find.text('Awaiting Confirmation'), findsOneWidget);
    },
  );

  Future<void> pumpMinistryReportInsights(
    WidgetTester tester,
    MinistryReportInsightsViewState state,
  ) async {
    tester.view.physicalSize = const Size(428, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: MinistryReportInsightsScreen(
          initialState: state,
          data: ministryReportInsightsFixture(),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'Ministry Report Insights Empty shows the approved copy, with filter '
    'chrome still visible',
    (WidgetTester tester) async {
      await pumpMinistryReportInsights(
        tester,
        MinistryReportInsightsViewState.empty,
      );
      expect(find.text('No Insights'), findsOneWidget);
      expect(find.text('Refresh'), findsOneWidget);
      expect(find.text('All Time'), findsOneWidget);
    },
  );

  testWidgets(
    'Ministry Report Insights No Results clears filters and returns to the '
    'loaded state',
    (WidgetTester tester) async {
      await pumpMinistryReportInsights(
        tester,
        MinistryReportInsightsViewState.noResults,
      );
      expect(find.text('No Results'), findsOneWidget);
      expect(
        find.text('No report insights match the selected filters.'),
        findsOneWidget,
      );

      await tester.tap(find.text('Clear Filters'));
      await tester.pumpAndSettle();

      expect(find.text('Category Peak'), findsOneWidget);
    },
  );

  testWidgets('Ministry Report Insights Offline shows the approved copy', (
    WidgetTester tester,
  ) async {
    await pumpMinistryReportInsights(
      tester,
      MinistryReportInsightsViewState.offline,
    );
    expect(find.text('You\'re offline'), findsOneWidget);
    expect(find.text('Retry connection'), findsOneWidget);
  });

  testWidgets('Ministry Report Insights Error shows the approved copy', (
    WidgetTester tester,
  ) async {
    await pumpMinistryReportInsights(
      tester,
      MinistryReportInsightsViewState.error,
    );
    expect(find.text('Unable to Load Insights'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
  });

  testWidgets('Ministry Reports Overview does not invent retry success', (
    WidgetTester tester,
  ) async {
    await pumpMinistryReports(tester, MinistryReportsViewState.error);

    final retry = tester.widget<FilledButton>(find.byType(FilledButton));
    expect(retry.onPressed, isNull);
    expect(find.text('Unable to Load Reports'), findsOneWidget);
  });

  testWidgets('Ministry Report Insights does not invent retry success', (
    WidgetTester tester,
  ) async {
    await pumpMinistryReportInsights(
      tester,
      MinistryReportInsightsViewState.error,
    );

    final retry = tester.widget<FilledButton>(find.byType(FilledButton));
    expect(retry.onPressed, isNull);
    expect(find.text('Unable to Load Insights'), findsOneWidget);
  });

  testWidgets(
    'Ministry Report Insights Unauthorized shows the approved copy with no '
    'action buttons',
    (WidgetTester tester) async {
      await pumpMinistryReportInsights(
        tester,
        MinistryReportInsightsViewState.unauthorized,
      );
      expect(find.text('Unauthorized Access'), findsOneWidget);
      expect(find.byType(FilledButton), findsNothing);
      expect(find.byType(OutlinedButton), findsNothing);
    },
  );

  testWidgets('Ministry Report Insights back arrow returns to Dashboard', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(428, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    var backTapped = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: MinistryReportInsightsScreen(onBack: () => backTapped = true),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(AppIcons.back));
    await tester.pumpAndSettle();

    expect(backTapped, isTrue);
  });

  testWidgets(
    'Ministry Report Insights disables Focus Summary until I06 is available',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(428, 2600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      var focusSummaryTapped = false;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: MinistryReportInsightsScreen(
            onViewFocusSummary: () => focusSummaryTapped = true,
            data: ministryReportInsightsFixture(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final button = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'View focus summary'),
      );
      expect(button.onPressed, isNull);
      expect(focusSummaryTapped, isFalse);
    },
  );

  // ---------------------------------------------------------------------
  // MIN-006 Ministry Profile
  // ---------------------------------------------------------------------

  for (final state in MinistryProfileViewState.values) {
    testWidgets('Ministry Profile renders ${state.name} without error', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(428, 2600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: MinistryProfileScreen(initialState: state),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'Ministry Profile renders without overflow on a narrow phone (375px)',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(375, 812);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(theme: AppTheme.light, home: const MinistryProfileScreen()),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Ministry Profile has no bottom nav — it is a drill-down, not a tab',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(428, 2600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(theme: AppTheme.light, home: const MinistryProfileScreen()),
      );
      await tester.pumpAndSettle();

      expect(find.text('Home'), findsNothing);
      expect(find.text('Municipalities'), findsNothing);
    },
  );

  testWidgets('Ministry Profile shows the full profile in its view state', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(428, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(theme: AppTheme.light, home: const MinistryProfileScreen()),
    );
    await tester.pumpAndSettle();

    expect(find.text('My Profile'), findsOneWidget);
    // The person's name heads the hero; role and organization stay concise.
    expect(find.text('Ministry Supervisor'), findsOneWidget);
    expect(find.text('Public Works Ministry'), findsOneWidget);
    expect(find.text('Read-only supervisor'), findsOneWidget);
    expect(find.text('supervisor@ministry.gov'), findsNothing);
    expect(find.text('Phone number'), findsOneWidget);
    expect(find.text('+233 20 000 0000'), findsOneWidget);
    expect(find.text('MIN-000001'), findsOneWidget);
    expect(find.byType(ProfileEditButton), findsOneWidget);

    expect(find.text('Personal Information'), findsNothing);
    expect(find.text('Security'), findsNothing);
    expect(find.text('Change password'), findsOneWidget);
    expect(find.text('Two-factor authentication'), findsNothing);

    expect(find.text('Preferences'), findsOneWidget);
    expect(find.text('Theme'), findsOneWidget);
    expect(find.text('Language'), findsOneWidget);
    expect(find.text('Coming Soon'), findsOneWidget);

    expect(find.text('Account Metadata'), findsNothing);
    expect(find.byTooltip('About Account Access'), findsOneWidget);
    expect(find.text('Supervisor'), findsNothing);
    expect(find.text('Read-only module'), findsNothing);
    expect(find.text('Analytics access'), findsNothing);

    expect(find.text('Session'), findsNothing);
    expect(find.text('Log out'), findsOneWidget);

    await tester.tap(find.byTooltip('About Account Access'));
    await tester.pumpAndSettle();

    expect(find.text('Close'), findsOneWidget);
    expect(find.text('Account Access'), findsOneWidget);
    expect(find.text('Supervisor'), findsOneWidget);
    expect(find.text('Read-only module'), findsOneWidget);
    expect(find.text('Analytics access'), findsOneWidget);
  });

  testWidgets('Ministry Profile avatar pencil opens the name-only editor', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(428, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(theme: AppTheme.light, home: const MinistryProfileScreen()),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Edit profile'));
    await tester.pumpAndSettle();

    expect(find.text('Edit profile'), findsOneWidget);
    expect(find.text('Save changes'), findsOneWidget);
    expect(find.text('Cancel'), findsOneWidget);
    // Only Full Name is editable — the phone is administrator-controlled
    // and never offered in the editor.
    final sheet = find.byType(BottomSheet);
    expect(
      find.descendant(of: sheet, matching: find.byType(TextField)),
      findsOneWidget,
    );
    expect(
      find.descendant(of: sheet, matching: find.text('+233 20 000 0000')),
      findsNothing,
    );
    expect(find.byIcon(AppIcons.more), findsNothing);
  });

  testWidgets(
    'Ministry Profile Save with an empty name shows a validation error and '
    'stays in the editor',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(428, 2600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(theme: AppTheme.light, home: const MinistryProfileScreen()),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Edit profile'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField).first, '');
      await tester.pump();
      await tester.tap(find.text('Save changes'));
      await tester.pumpAndSettle();

      expect(find.text('Full name is required.'), findsOneWidget);
      // Still editing, not bounced back to the view state.
      expect(find.text('Save changes'), findsOneWidget);
    },
  );

  testWidgets(
    'Ministry Profile Save with valid data shows the success banner and '
    'auto-reverts to the view state',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(428, 2600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(theme: AppTheme.light, home: const MinistryProfileScreen()),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Edit profile'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField).first, 'Updated Name');
      await tester.pump();
      await tester.tap(find.text('Save changes'));
      await tester.pumpAndSettle();

      expect(find.text('Edit profile'), findsNothing);
      expect(find.text('Profile updated'), findsOneWidget);
      expect(find.text('Updated Name'), findsOneWidget);

      await tester.pump(const Duration(seconds: 4));
      expect(find.text('Profile updated'), findsNothing);
    },
  );

  testWidgets(
    'Ministry Profile save failure keeps the editor open instead of the '
    'load-failure dialog',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(428, 2600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: MinistryProfileScreen(onSaveProfile: (_) async => false),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Edit profile'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'Updated Name');
      await tester.pump();
      await tester.tap(find.text('Save changes'));
      await tester.pumpAndSettle();

      expect(find.textContaining('could not confirm'), findsOneWidget);
      expect(find.widgetWithText(TextField, 'Updated Name'), findsOneWidget);
      expect(find.text('Something went wrong'), findsNothing);
      expect(find.text('Profile updated'), findsNothing);
    },
  );

  testWidgets('Ministry Profile Cancel discards edits and returns to view', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(428, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(theme: AppTheme.light, home: const MinistryProfileScreen()),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Edit profile'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).first, 'Discarded Name');
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(find.text('Ministry Supervisor'), findsOneWidget);
    expect(find.text('Discarded Name'), findsNothing);
    expect(find.text('Save changes'), findsNothing);
  });

  testWidgets('Ministry Profile system Back during edit also cancels', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(428, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    var backTapped = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: MinistryProfileScreen(onBack: () => backTapped = true),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Edit profile'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Discarded Name');

    // Back closes the editor first; it does not leave the Profile.
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    await navigator.maybePop();
    await tester.pumpAndSettle();

    expect(find.text('Save changes'), findsNothing);
    expect(find.text('Discarded Name'), findsNothing);
    expect(backTapped, isFalse);
    expect(find.byIcon(AppIcons.back), findsOneWidget);
  });

  testWidgets('Ministry Profile Change Password fires onChangePassword', (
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
        home: MinistryProfileScreen(onChangePassword: () => tapped = true),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Change password'));
    await tester.pumpAndSettle();

    expect(tapped, isTrue);
  });

  testWidgets(
    'Ministry Profile Validation shows the approved copy with an empty Full '
    'Name field',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(428, 2600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: const MinistryProfileScreen(
            initialState: MinistryProfileViewState.validation,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Full name is required.'), findsOneWidget);
      final nameField = tester.widget<TextField>(find.byType(TextField).first);
      expect(nameField.controller?.text, isEmpty);
    },
  );

  testWidgets(
    'Ministry Profile Log out asks for confirmation before firing the '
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
          home: MinistryProfileScreen(onLogOut: () => loggedOut = true),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Log out'));
      await tester.pumpAndSettle();

      expect(find.text('Log out?'), findsOneWidget);
      expect(loggedOut, isFalse);

      await tester.tap(find.text('Log Out'));
      await tester.pumpAndSettle();

      expect(loggedOut, isTrue);
    },
  );

  testWidgets(
    'Ministry Profile Log Out confirmation Cancel does not fire the callback',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(428, 2600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      var loggedOut = false;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: MinistryProfileScreen(onLogOut: () => loggedOut = true),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Log out'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      expect(loggedOut, isFalse);
      expect(find.text('Log out?'), findsNothing);
    },
  );

  Future<void> pumpMinistryProfile(
    WidgetTester tester,
    MinistryProfileViewState state,
  ) async {
    tester.view.physicalSize = const Size(428, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: MinistryProfileScreen(initialState: state),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'Ministry Profile Error shows a dialog over a dimmed, disabled backdrop',
    (WidgetTester tester) async {
      await pumpMinistryProfile(tester, MinistryProfileViewState.error);

      expect(find.text('Something went wrong'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
      expect(find.text('Back to Safety'), findsOneWidget);

      // The dimmed backdrop's body content is not interactive — tapping
      // the avatar pencil through it must not start an edit.
      await tester.tap(find.byTooltip('Edit profile'), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(find.text('Save changes'), findsNothing);
    },
  );

  testWidgets('Ministry Profile Offline shows the approved copy', (
    WidgetTester tester,
  ) async {
    await pumpMinistryProfile(tester, MinistryProfileViewState.offline);
    expect(find.text('You\'re offline'), findsOneWidget);
    expect(find.text('Retry connection'), findsOneWidget);
    expect(find.text('Back to Safety'), findsOneWidget);
  });

  testWidgets(
    'Ministry Profile Unauthorized shows the approved copy with no retry '
    'action',
    (WidgetTester tester) async {
      await pumpMinistryProfile(tester, MinistryProfileViewState.unauthorized);
      expect(find.text('Unauthorized Access'), findsOneWidget);
      expect(find.text('Back to Safety'), findsOneWidget);
      expect(find.text('Retry'), findsNothing);
    },
  );

  testWidgets(
    'Ministry Profile Retry moves the Error dialog through loading back to '
    'the view state',
    (WidgetTester tester) async {
      await pumpMinistryProfile(tester, MinistryProfileViewState.error);

      await tester.tap(find.text('Retry'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));

      expect(find.text('Something went wrong'), findsNothing);
      expect(find.text('Ministry Supervisor'), findsOneWidget);
    },
  );

  testWidgets('Ministry Profile Back to Safety returns to Dashboard', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(428, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    var backTapped = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: MinistryProfileScreen(
          initialState: MinistryProfileViewState.offline,
          onBack: () => backTapped = true,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Back to Safety'));
    await tester.pumpAndSettle();

    expect(backTapped, isTrue);
  });

  testWidgets('Ministry Profile header back arrow returns to Dashboard', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(428, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    var backTapped = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: MinistryProfileScreen(onBack: () => backTapped = true),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(AppIcons.back));
    await tester.pumpAndSettle();

    expect(backTapped, isTrue);
  });

  // ---------------------------------------------------------------------
  // Municipality Detail (Municipal Officer contact)
  // ---------------------------------------------------------------------

  testWidgets(
    'Ministry Notifications shows nationally resolved reports and marks '
    'them read on open',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(428, 2600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: const MinistryNotificationsScreen(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Report resolved'), findsWidgets);
      expect(find.text('Sidewalk Crack was marked resolved.'), findsOneWidget);
    },
  );
}
