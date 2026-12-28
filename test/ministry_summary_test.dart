import 'dart:async';

import 'package:civic_voice/core/theme/app_theme.dart';
import 'package:civic_voice/features/ministry/screens/ministry_analytics_screen.dart';
import 'package:civic_voice/features/ministry/screens/ministry_report_insights_screen.dart';
import 'package:civic_voice/features/municipal/models/incoming_report.dart';
import 'package:civic_voice/models/ministry_summary.dart';
import 'package:civic_voice/models/report_status.dart';
import 'package:civic_voice/services/kept_read.dart';
import 'package:civic_voice/services/ministry_summary_service.dart';
import 'package:civic_voice/widgets/ministry_summary.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'ministry_widget_test.dart' show ministryReportInsightsFixture;

const _at = '2026-12-24T07:05:00.000Z';
Map<String, dynamic> _summary([
  Object? focus = const ['Start here.', 'Then here.'],
]) => {
  'summary': {
    'summary': '128 reports came in.',
    'focus': focus,
    'days': 30,
    'region': null,
    'createdAt': _at,
  },
};

void main() {
  tearDown(MinistrySummaryService.reset);

  Future<void> show(WidgetTester tester, Widget child) async {
    tester.view.physicalSize = const Size(412, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: child is MinistryReportInsightsScreen
            ? child
            : Scaffold(body: child),
      ),
    );
    await tester.pumpAndSettle();
  }

  test('a summary is read whole or not at all', () {
    expect(MinistrySummary.parse(_summary())!.focus, hasLength(2));
    for (final focus in <Object?>[
      null,
      <String>[],
      ['a', 'b', 'c', 'd'],
      ['a', 3],
    ]) {
      expect(MinistrySummary.parse(_summary(focus)), isNull);
    }
  });

  testWidgets('the summary says what it covers', (tester) async {
    await show(
      tester,
      MinistrySummaryCard(summary: MinistrySummary.parse(_summary())!),
    );
    expect(find.text('128 reports came in.'), findsOneWidget);
    expect(find.textContaining('Whole country · '), findsOneWidget);
  });

  group('Analytics opens once', () {
    final at = DateTime.utc(2026, 12, 24, 9);
    final page = MinistryAnalyticsScreen(
      asOf: at,
      reports: [
        IncomingReportItem(
          referenceId: 'CV-1',
          title: 'Sample report',
          description: '',
          locationLabel: '',
          category: ReportCategory.sanitation,
          status: ReportStatus.submitted,
          timeAgo: '',
          createdAt: at.subtract(const Duration(days: 2)),
        ),
      ],
    );
    final summary = find.text('128 reports came in.');
    final figures = find.text('Total reports');
    late Completer<Object?> answer;

    Future<void> open(WidgetTester tester) async {
      KeptRead.forgetAll();
      answer = Completer();
      MinistrySummaryService.instance = MinistrySummaryService(
        read: () => answer.future,
      );
      tester.view.physicalSize = const Size(412, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(theme: AppTheme.light, home: page));
      await tester.pump(const Duration(milliseconds: 300));
    }

    testWidgets('with a summary that is a moment behind', (tester) async {
      await open(tester);
      expect(figures, findsNothing);
      answer.complete(_summary());
      await tester.pump();
      await tester.pump();
      expect(summary, findsOneWidget);
      expect(figures, findsOneWidget);
      // Trend Insights first, then the figures, so both are on a phone's
      // first screen.
      double top(Finder finder) => tester.getTopLeft(finder).dy;
      expect(top(find.text('Trend Insights')), lessThan(top(figures)));
      expect(top(figures), lessThan(top(summary)));
    });

    testWidgets('without a slow one, which is there the next time', (
      tester,
    ) async {
      await open(tester);
      await tester.pump(const Duration(seconds: 1));
      expect(figures, findsOneWidget);
      answer.complete(_summary());
      await tester.pumpAndSettle();
      expect(summary, findsNothing);

      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(MaterialApp(theme: AppTheme.light, home: page));
      expect(summary, findsOneWidget);
      expect(figures, findsOneWidget);
    });

    testWidgets('at once when there is none', (tester) async {
      await open(tester);
      answer.complete(null);
      await tester.pump();
      await tester.pump();
      expect(figures, findsOneWidget);
      expect(find.text("National summary"), findsNothing);
      expect(find.text('Sent in the last 30 days'), findsOneWidget);
      await tester.tap(find.text('All time'));
      await tester.pumpAndSettle();
      expect(find.text('Every report sent so far'), findsOneWidget);
    });
  });

  testWidgets('the focus summary is read when it opens', (tester) async {
    var reads = 0;
    MinistrySummaryService.instance = MinistrySummaryService(
      read: () async {
        reads++;
        return _summary();
      },
    );
    await show(
      tester,
      MinistryReportInsightsScreen(data: ministryReportInsightsFixture()),
    );
    expect(reads, 0);
    await tester.ensureVisible(find.text('View focus summary'));
    await tester.tap(find.text('View focus summary'));
    await tester.pumpAndSettle();
    expect(reads, 1);
    expect(find.text('Focus summary'), findsOneWidget);
    expect(find.text('Start here.'), findsOneWidget);
    expect(find.textContaining('Gideon'), findsNothing);
  });

  testWidgets('its notification opens it, and says when there is none', (
    tester,
  ) async {
    MinistrySummaryService.instance = MinistrySummaryService(
      read: () async => {'summary': null},
    );
    await show(
      tester,
      MinistryReportInsightsScreen(
        data: ministryReportInsightsFixture(),
        showFocus: true,
      ),
    );
    expect(find.text("The summary isn't available right now."), findsOneWidget);
  });
}
