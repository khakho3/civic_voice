import 'dart:async';

import 'package:civic_voice/core/theme/app_theme.dart';
import 'package:civic_voice/features/admin/models/admin_overview.dart';
import 'package:civic_voice/features/admin/models/admin_system_settings_data.dart';
import 'package:civic_voice/features/admin/screens/admin_overview_screen.dart';
import 'package:civic_voice/features/admin/services/admin_resource.dart';
import 'package:civic_voice/features/ministry/screens/ministry_analytics_screen.dart';
import 'package:civic_voice/features/ministry/screens/ministry_report_insights_screen.dart';
import 'package:civic_voice/features/municipal/models/incoming_report.dart';
import 'package:civic_voice/models/gideon.dart';
import 'package:civic_voice/models/report_category.dart';
import 'package:civic_voice/models/report_status.dart';
import 'package:civic_voice/services/gideon_service.dart';
import 'package:civic_voice/services/kept_read.dart';
import 'package:civic_voice/widgets/gideon.dart';
import 'package:civic_voice/widgets/status_badge.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'admin_live_overview_test.dart' show overviewFixture;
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
Map<String, dynamic> _usage({
  String state = 'on',
  Object? calls = 1312,
  num spent = 0.42,
}) => {'state': state, 'calls': calls, 'spentUsd': spent, 'capUsd': 5};

GideonService _service({
  Future<Object?> Function()? category,
  Future<Object?> Function()? note,
  Future<Object?> Function()? summary,
}) => GideonService(
  token: () async => 'token',
  category: (_, _, _) => category!(),
  note: (_, _) => note!(),
  summary: (_) => summary!(),
  wait: const Duration(milliseconds: 50),
);

void main() {
  tearDown(GideonService.reset);

  Future<void> show(WidgetTester tester, Widget child) async {
    tester.view.physicalSize = const Size(412, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home:
            child is MinistryReportInsightsScreen ||
                child is AdminOverviewScreen
            ? child
            : Scaffold(body: child),
      ),
    );
    await tester.pumpAndSettle();
  }

  group('category', () {
    test('only an answer from Gideon counts', () async {
      Future<ReportCategory?> ask(Future<Object?> Function() answer) =>
          _service(category: answer).suggestCategory('Loose cable', '');
      expect(
        await ask(() async => {'category': 'Safety', 'source': 'GIDEON'}),
        ReportCategory.safety,
      );
      for (final answer in [
        () async => {'category': 'Safety', 'source': 'RULES'},
        () async => {'category': 'Dragons', 'source': 'GIDEON'},
        () async => 'nonsense',
        () async => null,
        () async => throw StateError('down'),
        () => Completer<Object?>().future,
      ]) {
        expect(await ask(answer), isNull);
      }
    });
    test('nobody signed in means nobody is asked', () async {
      final service = GideonService(
        token: () async => null,
        category: (_, _, _) => throw StateError('asked'),
      );
      expect(await service.suggestCategory('Loose cable', ''), isNull);
    });
  });

  test('anything the API does not promise counts as nothing', () {
    expect(
      gideonNote({
        'note': {'text': ' Look at this. ', 'createdAt': _at},
      }),
      'Look at this.',
    );
    for (final raw in <Object?>[
      null,
      {'note': null},
      {
        'note': {'text': '', 'createdAt': _at},
      },
      {
        'note': {'text': 'x' * 401, 'createdAt': _at},
      },
      {
        'note': {'text': 'Look', 'createdAt': 'soon'},
      },
    ]) {
      expect(gideonNote(raw), isNull);
    }
    expect(GideonSummary.parse(_summary())!.focus, hasLength(2));
    for (final focus in <Object?>[
      null,
      <String>[],
      ['a', 'b', 'c', 'd'],
      ['a', 3],
    ]) {
      expect(GideonSummary.parse(_summary(focus)), isNull);
    }
    expect(GideonUsage.parse(_usage(state: 'maybe')), isNull);
    expect(GideonUsage.parse(_usage(calls: null)), isNull);
  });

  test('use this month reads like the web', () {
    final usage = GideonUsage.parse(_usage())!;
    expect(usage.label, 'On');
    expect(usage.detail, r'$0.42 of $5.00 this month · 1,312 requests');
    expect(usage.warn, isFalse);
    expect(GideonUsage.parse(_usage(spent: 4))!.warn, isTrue);
    expect(GideonUsage.parse(_usage(state: 'limit', spent: 5.2))!.share, 1);
  });

  testWidgets("the officer's note shows, or takes no room", (tester) async {
    GideonService.instance = _service(
      note: () async => {
        'note': {'text': 'Look at this one first.', 'createdAt': _at},
      },
    );
    await show(tester, const GideonNote(reportId: 'one'));
    expect(find.text("Gideon's note"), findsOneWidget);
    expect(find.text('Look at this one first.'), findsOneWidget);

    GideonService.instance = _service(note: () async => throw StateError('x'));
    await show(
      tester,
      const GideonNote(reportId: 'two', padding: EdgeInsets.only(top: 16)),
    );
    expect(find.text("Gideon's note"), findsNothing);
    expect(tester.getSize(find.byType(GideonNote)).height, 0);
  });

  testWidgets('the summary says what it covers', (tester) async {
    await show(
      tester,
      GideonSummaryCard(summary: GideonSummary.parse(_summary())!),
    );
    expect(find.text('128 reports came in.'), findsOneWidget);
    expect(
      find.textContaining('Whole country, last 30 days · '),
      findsOneWidget,
    );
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
      GideonService.instance = _service(summary: () => answer.future);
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

    testWidgets('at once when Gideon is off', (tester) async {
      await open(tester);
      answer.complete(null);
      await tester.pump();
      await tester.pump();
      expect(figures, findsOneWidget);
      expect(find.text("Gideon's summary"), findsNothing);
      expect(find.text('Sent in the last 30 days'), findsOneWidget);
      await tester.tap(find.text('All time'));
      await tester.pumpAndSettle();
      expect(find.text('Every report sent so far'), findsOneWidget);
    });
  });

  testWidgets('the focus summary is read when it opens', (tester) async {
    var reads = 0;
    GideonService.instance = _service(
      summary: () async {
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
    expect(find.text('Suggested by Gideon'), findsOneWidget);
  });

  testWidgets('its notification opens it, and says when there is none', (
    tester,
  ) async {
    GideonService.instance = _service(summary: () async => {'summary': null});
    await show(
      tester,
      MinistryReportInsightsScreen(
        data: ministryReportInsightsFixture(),
        showFocus: true,
      ),
    );
    expect(
      find.text("Gideon's summary isn't available right now."),
      findsOneWidget,
    );
  });

  for (final superAdmin in [true, false]) {
    testWidgets('Admin Home, super admin $superAdmin', (tester) async {
      final resource = AdminResource<AdminOverview>(
        owner: () => 'fixture-admin',
        credential: () async => 'fixture',
        fetch: (_) async => {...overviewFixture(), 'gideon': _usage()},
        parse: AdminOverview.parse,
      );
      addTearDown(resource.dispose);
      var opened = 0;
      void nothing() {}
      await show(
        tester,
        AdminOverviewScreen(
          directory: resource,
          superAdmin: superAdmin,
          onUsers: nothing,
          onTeams: nothing,
          onActivity: nothing,
          onAlerts: nothing,
          onRoles: nothing,
          onSettings: () => opened++,
          onProfile: nothing,
          onNotifications: nothing,
        ),
      );
      final tile = find.byType(GideonUsageTile);
      expect(tile, superAdmin ? findsOneWidget : findsNothing);
      if (!superAdmin) return;
      await tester.ensureVisible(tile);
      await tester.tap(tile);
      expect(opened, 1);
    });
  }

  test('the switch follows the settings the API sends', () {
    const base = {
      'sessionTimeout': '30 minutes',
      'auditLogging': true,
      'allowNewAccountCreation': true,
    };
    expect(SystemSettingsData.fromApi(base).gideonSupported, isFalse);
    final on = SystemSettingsData.fromApi({...base, 'gideonEnabled': true});
    expect(on.gideonSupported && on.gideonEnabled, isTrue);
    expect(on.copyWith(gideonEnabled: false) == on, isFalse);
    expect(
      () => SystemSettingsData.fromApi({...base, 'gideonEnabled': 'yes'}),
      throwsFormatException,
    );
  });

  testWidgets("Under Review is web's burnt orange, not the warning brown", (
    tester,
  ) async {
    await show(
      tester,
      const ReportStatusBadge(status: ReportStatus.underReview),
    );
    expect(
      tester.widget<Text>(find.text('Under Review')).style!.color,
      const Color(0xFF92400E),
    );
  });
}
