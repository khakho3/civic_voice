import 'package:civic_voice/core/theme/app_theme.dart';
import 'package:civic_voice/features/citizen/models/civic_report.dart';
import 'package:civic_voice/features/citizen/models/dashboard_view_state.dart';
import 'package:civic_voice/features/citizen/screens/citizen_dashboard_screen.dart';
import 'package:civic_voice/features/citizen/widgets/nearby_seconding_card.dart';
import 'package:civic_voice/features/citizen/widgets/near_you_section.dart';
import 'package:civic_voice/features/citizen/services/report_crud_service.dart';
import 'package:civic_voice/widgets/breathing_dot.dart';
import 'package:civic_voice/widgets/quick_actions.dart';
import 'package:civic_voice/widgets/recent_reports_card.dart';
import 'package:civic_voice/widgets/stat_cell.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

final _now = DateTime(2027, 1, 4, 12);

CivicReport _report(
  String id,
  ReportStatus status, {
  String title = 'Blocked drain',
}) => CivicReport(
  id: id,
  title: title,
  category: 'Drainage',
  location: 'Third street, behind the market',
  timeLabel: 'Today',
  submittedAt: _now.subtract(const Duration(hours: 5)),
  status: status,
);

Future<void> _pumpCard(
  WidgetTester tester,
  List<CivicReport> reports, {
  double width = 360,
  double text = 1,
  ValueChanged<CivicReport>? onOpen,
  String? reference,
  bool canCreate = true,
}) => tester.pumpWidget(
  MaterialApp(
    theme: AppTheme.light,
    home: MediaQuery(
      data: MediaQueryData(textScaler: TextScaler.linear(text)),
      child: Scaffold(
        body: SingleChildScrollView(
          child: Center(
            child: SizedBox(
              width: width,
              child: RecentReportsCard(
                reports: [
                  for (final report in reports)
                    RecentReport(
                      id: report.id,
                      title: report.title,
                      category: report.category,
                      status: report.status,
                      sentAt: report.submittedAt,
                      reference: reference,
                      onTap: () => onOpen?.call(report),
                    ),
                ],
                now: _now,
                onViewAll: () {},
                onCreateReport: canCreate ? () {} : null,
              ),
            ),
          ),
        ),
      ),
    ),
  ),
);

Future<void> _pumpHome(
  WidgetTester tester,
  List<CivicReport> reports, {
  Size size = const Size(375, 2400),
  double text = 1,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final previous = ReportCrudService.instance.reports.value;
  addTearDown(() => ReportCrudService.instance.reports.value = previous);
  ReportCrudService.instance.reports.value = reports;
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(text)),
        child: child!,
      ),
      home: CitizenDashboardScreen(
        initialState: reports.isEmpty
            ? DashboardViewState.empty
            : DashboardViewState.content,
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 600));
}

void main() {
  // The real font: the test one is wide enough to break every word.
  setUpAll(() async {
    final fonts = FontLoader(AppTypography.fontFamily);
    for (final weight in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
      fonts.addFont(rootBundle.load('assets/fonts/Inter-$weight.ttf'));
    }
    await fonts.load();
  });

  testWidgets('A recent report shows what it is, when and its status only', (
    tester,
  ) async {
    CivicReport? opened;
    await _pumpCard(tester, [
      _report('a', ReportStatus.resolved),
    ], onOpen: (report) => opened = report);

    expect(find.text('Blocked drain'), findsOneWidget);
    expect(find.text('Drainage · 5 hr ago'), findsOneWidget);
    expect(find.text('Resolved'), findsOneWidget);
    expect(find.textContaining('Third street'), findsNothing);

    await tester.tap(find.text('Blocked drain'));
    expect(opened?.id, 'a');
  });

  testWidgets('Home lists the three latest reports in one card', (
    tester,
  ) async {
    await _pumpCard(tester, [
      for (var i = 0; i < 5; i++)
        _report('$i', ReportStatus.submitted, title: 'Report $i'),
    ]);
    expect(find.text('Report 2'), findsOneWidget);
    expect(find.text('Report 3'), findsNothing);
    expect(find.text('View all'), findsOneWidget);
  });

  testWidgets('With no reports the card offers the first one', (tester) async {
    await _pumpCard(tester, const []);
    expect(find.text('No reports yet'), findsOneWidget);
    expect(find.text('Report Now'), findsOneWidget);
    expect(find.text('View all'), findsNothing);
  });

  testWidgets('Without a way to file one, the empty card has no button', (
    tester,
  ) async {
    await _pumpCard(tester, const [], canCreate: false);
    expect(find.text('No reports yet'), findsOneWidget);
    expect(find.byType(FilledButton), findsNothing);
  });

  testWidgets(
    'An officer also sees the reference, on its own line on a phone',
    (tester) async {
      final reports = [_report('a', ReportStatus.resolved)];
      await _pumpCard(tester, reports, reference: 'CV-2026-000123');
      expect(find.text('Drainage · 5 hr ago'), findsOneWidget);
      expect(find.text('CV-2026-000123'), findsOneWidget);

      await _pumpCard(tester, reports, reference: 'CV-2026-000123', width: 720);
      expect(find.text('Drainage · 5 hr ago · CV-2026-000123'), findsOneWidget);
    },
  );

  for (final (width, text) in [(280.0, 1.0), (300.0, 2.0)]) {
    testWidgets('Rows fit a $width wide card at ${text}x text', (tester) async {
      await _pumpCard(
        tester,
        [
          _report(
            'a',
            ReportStatus.underReview,
            title: 'Fallen tree blocking the main street by the school gate',
          ),
        ],
        width: width,
        text: text,
      );
      expect(tester.takeException(), isNull);
      // The badge goes under the text instead of squeezing it.
      final title = find.textContaining('Fallen tree');
      expect(
        tester.getTopLeft(find.textContaining('Review')).dy,
        greaterThan(tester.getBottomLeft(title).dy),
      );
    });
  }

  testWidgets('Home has the four actions, the totals and even gaps', (
    tester,
  ) async {
    await _pumpHome(tester, [
      _report('a', ReportStatus.resolved),
      _report('b', ReportStatus.inProgress),
      _report('c', ReportStatus.submitted),
    ]);
    final actions = tester.widget<QuickActions>(find.byType(QuickActions));
    expect(
      [for (final item in actions.items) item.label],
      ['Report Issue', 'My Reports', 'Nearby Reports', 'Alerts'],
    );
    final cells = tester.widgetList<StatCell>(find.byType(StatCell));
    expect(
      [for (final cell in cells) '${cell.label} ${cell.value}'],
      ['Submitted 3', 'In Review 1', 'Resolved 1'],
    );
    final totals = find.byKey(const ValueKey('citizen-home-totals'));
    expect(
      tester.getTopLeft(totals).dy -
          tester.getBottomLeft(find.byType(QuickActions)).dy,
      AppSpacing.lg,
    );
    expect(
      tester.getTopLeft(find.byType(RecentReportsCard)).dy -
          tester.getBottomLeft(totals).dy,
      AppSpacing.lg,
    );
  });

  for (final (width, text) in [(320.0, 1.0), (320.0, 2.0), (428.0, 1.0)]) {
    testWidgets('Totals keep whole words at $width and ${text}x text', (
      tester,
    ) async {
      await _pumpHome(
        tester,
        [_report('a', ReportStatus.submitted)],
        size: Size(width, 3600),
        text: text,
      );
      expect(tester.takeException(), isNull);
      // One line each: a word that broke would make its label taller.
      final totals = find.byKey(const ValueKey('citizen-home-totals'));
      double heightOf(String label) => tester
          .getSize(find.descendant(of: totals, matching: find.text(label)))
          .height;
      final style = Theme.of(tester.element(totals)).textTheme.bodySmall!;
      final line = style.fontSize! * (style.height ?? 1.2) * text;
      for (final label in ['Submitted', 'Resolved']) {
        expect(heightOf(label), lessThan(line * 1.5), reason: label);
      }
    });
  }

  testWidgets('The map dot reaches further when something is nearby', (
    tester,
  ) async {
    Future<BreathingDot> dot(List<NearbySecondingReport> reports) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(body: NearYouMap(reports: reports)),
        ),
      );
      return tester.widget<BreathingDot>(find.byType(BreathingDot));
    }

    final none = await dot(const []);
    final near = await dot(const [
      NearbySecondingReport(
        id: 'n',
        reference: 'CV-2027-000001',
        title: 'Broken streetlight',
        category: 'Street Lighting',
        distanceMeters: 80,
        seconderCount: 0,
        latitude: 5.6006,
        longitude: -0.2002,
      ),
    ]);
    expect(near.color, none.color);
    expect(near.reach, greaterThan(none.reach * 2));
    expect(near.breath, lessThan(none.breath));
    expect(near.halo.to, greaterThan(none.halo.to));
  });
}
