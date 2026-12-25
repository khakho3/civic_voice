import 'package:civic_voice/core/theme/app_theme.dart';
import 'package:civic_voice/features/ministry/models/ministry_analytics_data.dart';
import 'package:civic_voice/features/ministry/models/municipal_performance_data.dart';
import 'package:civic_voice/features/ministry/screens/ministry_analytics_screen.dart';
import 'package:civic_voice/features/ministry/screens/ministry_municipal_performance_screen.dart';
import 'package:civic_voice/features/ministry/screens/ministry_municipality_detail_screen.dart';
import 'package:civic_voice/features/ministry/services/ministry_analytics.dart';
import 'package:civic_voice/features/ministry/widgets/ministry_scaffold.dart';
import 'package:civic_voice/features/ministry/widgets/ministry_tab_page.dart';
import 'package:civic_voice/features/ministry/widgets/region_picker_chip.dart';
import 'package:civic_voice/features/municipal/models/incoming_report.dart';
import 'package:civic_voice/models/region.dart';
import 'package:civic_voice/models/report_status.dart';
import 'package:civic_voice/widgets/ranked_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// A Wednesday.
final _now = DateTime.utc(2026, 12, 23, 12);

IncomingReportItem _report(
  DateTime sent, {
  Region region = Region.greaterAccra,
  ReportCategory category = ReportCategory.sanitation,
  ReportStatus status = ReportStatus.submitted,
  Duration? approvedAfter,
  Duration? reviewedAfter,
}) => IncomingReportItem(
  referenceId: 'CV-${sent.microsecondsSinceEpoch}',
  title: 'Sample report',
  description: '',
  locationLabel: '',
  category: category,
  status: approvedAfter == null ? status : ReportStatus.resolved,
  timeAgo: '',
  region: region,
  assembly: 'Sample',
  createdAt: sent,
  approvedAt: approvedAfter == null ? null : sent.add(approvedAfter),
  reviewedAt: reviewedAfter == null ? null : sent.add(reviewedAfter),
);

DateTime _ago(int days) => _now.subtract(Duration(days: days));

AssemblyArea _area(
  String name, {
  int quick = 0,
  int slow = 0,
  int open = 0,
  Region region = Region.greaterAccra,
  List<MinistryOfficerContact> officers = const [],
}) => assemblyArea(
  region: region,
  name: name,
  officers: officers,
  asOf: _now,
  reports: [
    for (var i = 0; i < quick; i++)
      _report(_ago(10), approvedAfter: const Duration(hours: 48)),
    for (var i = 0; i < slow; i++)
      _report(_ago(10), approvedAfter: const Duration(hours: 49)),
    for (var i = 0; i < open; i++) _report(_ago(3)),
  ],
);

void main() {
  group('rules', () {
    MinistryAnalyticsData month(List<IncomingReportItem> reports) =>
        ministryAnalytics(reports, period: AnalyticsPeriod.month, asOf: _now);

    test('a month is 30 whole days, compared with the 30 before', () {
      final data = month([
        _report(DateTime.utc(2026, 11, 24)),
        _report(_ago(1)),
        _report(_ago(2)),
        // The day before the period, and one in the future.
        _report(DateTime.utc(2026, 11, 23, 23, 59)),
        _report(DateTime.utc(2026, 11, 1)),
        _report(_now.add(const Duration(hours: 1))),
      ]);
      expect(data.totalReports, 3);
      expect(data.trendNote, 'Up 50% on the 30 days before');
      expect(data.trend.values, hasLength(4));
      expect(data.trend.labels, ['26 Nov', '10 Dec', 'Today']);
    });

    test('nothing before means no comparison, and no change says so', () {
      expect(month([_report(_ago(1))]).trendNote, isNull);
      expect(
        month([_report(_ago(1)), _report(_ago(40))]).trendNote,
        'Same as the 30 days before',
      );
    });

    test('the busiest day is named; two share it; three say nothing', () {
      // 22 Dec 2026 is a Tuesday.
      final one = month([_report(_ago(1)), _report(_ago(1)), _report(_ago(2))]);
      expect(one.dayNote, 'Busiest on Tuesdays');
      expect(one.busiestDay, 1);
      final two = month([_report(_ago(1)), _report(_ago(2))]);
      expect(two.dayNote, 'Busiest on Mondays and Tuesdays');
      expect(two.busiestDay, isNull);
      final three = month([
        for (final day in [1, 2, 3]) _report(_ago(day)),
      ]);
      expect(three.dayNote, isNull);
    });

    test('a long history is drawn every four weeks', () {
      MinistryAnalyticsData all(int days) => ministryAnalytics(
        [_report(_ago(days)), _report(_ago(1))],
        period: AnalyticsPeriod.all,
        asOf: _now,
      );
      expect(all(100).trendTitle, 'Reports per week');
      expect(all(100).trend.values.reduce((a, b) => a + b), 2);
      expect(all(300).trendTitle, 'Reports every 4 weeks');
      expect(all(300).trend.values, hasLength(11));
      expect(all(300).trend.values.reduce((a, b) => a + b), 2);
    });

    test('categories are shares of every report', () {
      final data = month([
        for (final category in [
          ReportCategory.safety,
          ReportCategory.sanitation,
          ReportCategory.sanitation,
        ])
          _report(_ago(1), category: category),
      ]);
      expect(data.categories, [
        (label: 'Sanitation', percent: 67),
        (label: 'Safety', percent: 33),
      ]);
      expect(data.categoryNote, 'Sanitation leads with 67%');
    });

    test('what became of the reports', () {
      final data = month([
        _report(_ago(5), approvedAfter: const Duration(hours: 1)),
        _report(_ago(5), status: ReportStatus.pendingApproval),
        _report(_ago(5), category: ReportCategory.safety),
      ]);
      expect(data.resolutionPercent, 33);
      expect(data.categoryRates, [
        (label: 'Sanitation', percent: 50),
        (label: 'Safety', percent: 0),
      ]);
      expect(data.statuses, hasLength(ReportStatus.values.length));
      expect(
        data.insight,
        '1 of 3 reports are resolved. 1 report is awaiting confirmation.',
      );
    });

    test('the last 7 days count first reviews and confirmed fixes', () {
      final data = municipalPerformance([
        _report(
          _ago(3),
          reviewedAfter: const Duration(hours: 10),
          approvedAfter: const Duration(hours: 60),
        ),
        _report(_ago(20), reviewedAfter: const Duration(hours: 23)),
        _report(_ago(1)),
      ], _now);
      expect(data.days.last, '23 Dec');
      expect(data.firstReviews, [0, 0, 0, 1, 0, 0, 0]);
      expect(data.confirmedFixes, [0, 0, 0, 0, 0, 0, 1]);
      expect(hoursLabel(data.firstReviewHours!), '16.5h');
      expect((data.resolutionPercent, data.quickRate, data.open), (33, 0, 2));
      final none = municipalPerformance(const [], _now);
      expect((none.firstReviewHours, none.resolutionPercent), (null, null));
    });

    test('a region leaves the others out', () {
      final data = ministryAnalytics(
        [_report(_ago(1)), _report(_ago(1), region: Region.volta)],
        period: AnalyticsPeriod.month,
        region: Region.volta,
        asOf: _now,
      );
      expect(data.totalReports, 1);
    });

    test('assemblies rank by the 48 hour rate, unrated ones last', () {
      final ranking = AssemblyRanking([
        _area('None yet', open: 2),
        _area('Slow', quick: 1, slow: 3),
        _area('Fast', quick: 3, slow: 1),
      ]);
      expect(ranking.areas.map((area) => area.name), [
        'Fast',
        'Slow',
        'None yet',
      ]);
      expect(ranking.best, 75);
      expect(ranking.note, 'Fast leads at 75%');
      expect(ranking.areas[0].isLow, isFalse);
      expect(ranking.areas[1].isLow, isTrue);
      expect(ranking.areas[2].isLow, isFalse);
      // Exactly half is not under half.
      expect(_area('Half', quick: 1, slow: 1).isLow, isFalse);
    });
  });

  Future<void> show(
    WidgetTester tester,
    Widget home, {
    double width = 390,
    double scale = 1,
    bool dark = false,
  }) async {
    tester.view.physicalSize = Size(width, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: dark ? AppTheme.dark : AppTheme.light,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: home,
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  }

  final reports = [
    _report(_ago(1)),
    _report(_ago(1)),
    _report(_ago(60), region: Region.volta),
  ];

  for (final (width, scale) in [(320.0, 2.0), (390.0, 1.0), (1440.0, 1.0)]) {
    testWidgets('Analytics shows all its charts at $width/$scale', (
      tester,
    ) async {
      await show(
        tester,
        MinistryAnalyticsScreen(reports: reports, asOf: _now),
        width: width,
        scale: scale,
        dark: scale == 2,
      );
      for (final title in [
        'Trend Insights',
        'Reports by day',
        'Reports per week',
        'Reports by category',
        'Resolution rate by category',
        'Report status',
      ]) {
        await tester.scrollUntilVisible(
          find.text(title),
          200,
          scrollable: find.byWidgetPredicate(
            (widget) =>
                widget is Scrollable &&
                widget.controller?.debugLabel == null &&
                widget.physics is AlwaysScrollableScrollPhysics,
          ),
        );
        expect(find.text(title), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    });
  }

  testWidgets('wide Analytics puts the first two charts side by side', (
    tester,
  ) async {
    await show(
      tester,
      MinistryAnalyticsScreen(reports: reports, asOf: _now),
      width: 1440,
    );
    final day = tester.getTopLeft(find.text('Reports by day'));
    final week = tester.getTopLeft(find.text('Reports per week'));
    expect(week.dy, day.dy);
    expect(week.dx, greaterThan(day.dx + 300));
  });

  testWidgets('a period without reports offers all time, every region', (
    tester,
  ) async {
    await show(
      tester,
      MinistryAnalyticsScreen(
        reports: [_report(_ago(60), region: Region.volta)],
        asOf: _now,
      ),
    );
    expect(find.text('No reports in this period'), findsOneWidget);
    await tester.tap(find.text('Show all time'));
    await tester.pumpAndSettle();
    expect(find.text('Reports by day'), findsOneWidget);
    expect(find.text('1 total'), findsOneWidget);
  });

  testWidgets('the region chip lists only regions with reports', (
    tester,
  ) async {
    await show(tester, MinistryAnalyticsScreen(reports: reports, asOf: _now));
    await tester.ensureVisible(find.text('All regions'));
    await tester.tap(find.text('All regions'));
    await tester.pumpAndSettle();
    expect(find.text(Region.ashanti.label), findsNothing);
    await tester.tap(find.text(Region.volta.label));
    await tester.pumpAndSettle();
    expect(find.text('No reports in this period'), findsOneWidget);
  });

  testWidgets('a phone ranks assemblies, ten first, and opens one', (
    tester,
  ) async {
    AssemblyArea? opened;
    await show(
      tester,
      MinistryMunicipalPerformanceScreen(
        areas: [
          _area('Fast assembly', quick: 3, slow: 1),
          _area('Slow assembly', quick: 1, slow: 3),
          for (var i = 0; i < 10; i++) _area('Assembly $i', open: 1),
        ],
        onOpenAssembly: (area) => opened = area,
      ),
    );
    expect(find.text('Fast assembly leads at 75%'), findsOneWidget);
    expect(find.byType(RankedBar), findsNWidgets(10));
    final bars = tester.widgetList<RankedBar>(find.byType(RankedBar)).toList();
    expect(bars[0].belowTarget, isFalse);
    expect(bars[1].belowTarget, isTrue);
    expect(find.text('None resolved yet'), findsNWidgets(8));

    await tester.tap(find.text('Show all 12'));
    await tester.pumpAndSettle();
    expect(find.byType(RankedBar), findsNWidgets(12));

    await tester.tap(find.text('Slow assembly'));
    expect(opened!.name, 'Slow assembly');
  });

  testWidgets('the ranking can be cut to the top ten or the ones in red', (
    tester,
  ) async {
    await show(
      tester,
      MinistryMunicipalPerformanceScreen(
        reports: reports,
        asOf: _now,
        areas: [
          _area('Fast assembly', quick: 3, slow: 1),
          _area('Slow assembly', quick: 1, slow: 3),
          _area('New assembly', open: 1),
        ],
      ),
      width: 1000,
    );
    await tester.tap(find.text('Needs attention'));
    await tester.pumpAndSettle();
    expect(find.byType(RankedBar), findsOneWidget);
    expect(find.text('Slow assembly'), findsWidgets);
    await tester.tap(find.text('Top 10'));
    await tester.pumpAndSettle();
    expect(find.byType(RankedBar), findsNWidgets(2));
    expect(find.text('New assembly'), findsNothing);
    // Nothing was reviewed in the last week.
    await tester.scrollUntilVisible(
      find.text('Efficiency trend'),
      200,
      scrollable: find
          .ancestor(
            of: find.byType(RankedBar).first,
            matching: find.byType(Scrollable),
          )
          .first,
    );
    expect(find.text('No data for this period'), findsOneWidget);
    await tester.ensureVisible(find.text('Resolution').last);
    await tester.tap(find.text('Resolution').last);
    await tester.pumpAndSettle();
    expect(find.text('Confirmed fixes · last 7 days'), findsOneWidget);
  });

  testWidgets('a wide screen shows the picked assembly beside the ranking', (
    tester,
  ) async {
    AssemblyArea? opened;
    await show(
      tester,
      MinistryMunicipalPerformanceScreen(
        reports: reports,
        areas: [
          _area('Fast assembly', quick: 3, slow: 1),
          _area('Slow assembly', quick: 1, slow: 3),
        ],
        onOpenAssembly: (area) => opened = area,
      ),
      width: 1440,
    );
    for (final label in [
      'Avg response',
      'Resolved within 48h',
      'Backlog',
      'Efficiency trend',
    ]) {
      expect(find.text(label), findsOneWidget);
    }
    expect(
      find.text('75% resolved within 48 h · 4 reports in the last 30 days'),
      findsOneWidget,
    );
    await tester.tap(find.text('Slow assembly'));
    await tester.pumpAndSettle();
    expect(opened, isNull);
    expect(find.textContaining('25% resolved within 48 h'), findsOneWidget);
    await tester.tap(find.text('View contacts'));
    expect(opened!.name, 'Slow assembly');
  });

  testWidgets('an assembly page has its figures and who to call', (
    tester,
  ) async {
    final area = assemblyArea(
      region: Region.volta,
      name: 'Sample Assembly',
      asOf: _now,
      reports: [
        _report(
          _ago(10),
          approvedAfter: const Duration(hours: 40),
          reviewedAfter: const Duration(hours: 16, minutes: 30),
        ),
        _report(_ago(2)),
      ],
      officers: const [
        MinistryOfficerContact(
          publicId: 'MUN-000001',
          name: 'Sample Officer',
          phone: '+233 24 555 0101',
        ),
      ],
    );
    for (final width in [320.0, 1440.0]) {
      await show(
        tester,
        MinistryMunicipalityDetailScreen(area: area),
        width: width,
      );
      expect(find.text('2 reports · 1 open · 50% resolved'), findsOneWidget);
      expect(find.text('First review after 16.5 h on average'), findsOneWidget);
      expect(find.text('Sample Officer'), findsOneWidget);
    }
    final figures = tester.getTopLeft(find.text(Region.volta.label));
    final officers = tester.getTopLeft(find.text('Municipal officers'));
    expect(officers.dx, greaterThan(figures.dx + 300));
  });

  testWidgets('an unknown assembly leads back to the list', (tester) async {
    var back = 0;
    await show(
      tester,
      MinistryMunicipalityDetailScreen(area: null, onSeeAll: () => back++),
    );
    expect(find.text('Municipality not found'), findsOneWidget);
    await tester.tap(find.text('See all municipalities'));
    expect(back, 1);
  });

  testWidgets('someone without access is told why, with nothing to press', (
    tester,
  ) async {
    await show(
      tester,
      const MinistryAnalyticsScreen(state: MinistryPageState.unauthorized),
    );
    expect(find.text('Ministry only'), findsOneWidget);
    expect(
      find.text('You need a Ministry account to see this.'),
      findsOneWidget,
    );
    expect(find.text('Try again'), findsNothing);
  });

  testWidgets('closing the region list keeps the region, All regions clears', (
    tester,
  ) async {
    await show(
      tester,
      MinistryMunicipalPerformanceScreen(
        asOf: _now,
        areas: [
          _area('Accra assembly', quick: 1),
          _area('Volta assembly', quick: 1, region: Region.volta),
        ],
      ),
    );
    final chip = find.byType(RegionPickerChip);
    Finder inSheet(String label) => find.descendant(
      of: find.byType(BottomSheet),
      matching: find.text(label),
    );
    await tester.tap(chip);
    await tester.pumpAndSettle();
    await tester.tap(inSheet(Region.volta.label));
    await tester.pumpAndSettle();
    expect(find.text('Volta assembly'), findsOneWidget);
    expect(find.text('Accra assembly'), findsNothing);

    await tester.tap(chip);
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Accra assembly'), findsNothing);

    await tester.tap(chip);
    await tester.pumpAndSettle();
    await tester.tap(inSheet('All regions'));
    await tester.pumpAndSettle();
    expect(find.text('Accra assembly'), findsOneWidget);
  });

  for (final analytics in [true, false]) {
    Widget screen({
      MinistryPageState state = MinistryPageState.loaded,
      Future<void> Function()? onRefresh,
      ValueChanged<MinistryTab>? onTab,
      VoidCallback? onProfile,
    }) => analytics
        ? MinistryAnalyticsScreen(
            state: state,
            onRefresh: onRefresh,
            onTabSelected: onTab,
            onProfileTap: onProfile,
          )
        : MinistryMunicipalPerformanceScreen(
            state: state,
            onRefresh: onRefresh,
            onTabSelected: onTab,
            onProfileTap: onProfile,
          );
    final name = analytics ? 'Analytics' : 'Municipalities';

    testWidgets('$name leads to the other tabs and the profile', (
      tester,
    ) async {
      MinistryTab? tab;
      var profile = false;
      await show(
        tester,
        screen(onTab: (value) => tab = value, onProfile: () => profile = true),
      );
      await tester.tap(find.text('Home'));
      await tester.pumpAndSettle();
      expect(tab, MinistryTab.dashboard);
      await tester.tap(find.byTooltip('Account options'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(PopupMenuItem<String>, 'Profile'));
      await tester.pumpAndSettle();
      expect(profile, isTrue);
    });

    testWidgets('$name offline says so, and Try again tries again', (
      tester,
    ) async {
      var tries = 0;
      await show(
        tester,
        screen(
          state: MinistryPageState.offline,
          onRefresh: () async => tries++,
        ),
      );
      expect(find.text("You're offline"), findsOneWidget);
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(tries, 1);
    });
  }
}
