import 'dart:async';

import 'package:civic_voice/features/ministry/screens/ministry_reports_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:civic_voice/core/theme/app_theme.dart';
import 'package:civic_voice/features/ministry/screens/ministry_analytics_screen.dart';
import 'package:civic_voice/features/ministry/widgets/ministry_tab_page.dart';
import 'package:civic_voice/widgets/report_rows.dart';
import 'ministry_review_fixtures.dart';

void main() {
  testWidgets('Reports pull refresh failure remains visible and retryable', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: MinistryReportsScreen(
          data: reviewDirectory().reportOverview,
          onRefresh: () async => throw StateError('Fixture network failure'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.dragFrom(const Offset(150, 300), const Offset(0, 400));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Unable to Load Reports'), findsNothing);
    expect(find.text("Couldn't refresh. Showing saved data."), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
  });
  testWidgets(
    'Analytics retry handles failed refresh without an uncaught error',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: MinistryAnalyticsScreen(
            state: MinistryPageState.error,
            onRefresh: () async => throw StateError('Fixture offline'),
          ),
        ),
      );
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text("Couldn't load analytics"), findsOneWidget);
    },
  );
  testWidgets('Analytics accepts authoritative recovery on the same route', (
    tester,
  ) async {
    Future<void> show(MinistryPageState state) => tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: MinistryAnalyticsScreen(
          state: state,
          reports: reviewDirectory().reports,
          asOf: reviewNow,
        ),
      ),
    );
    await show(MinistryPageState.error);
    await tester.pumpAndSettle();
    expect(find.text("Couldn't load analytics"), findsOneWidget);
    await show(MinistryPageState.loaded);
    await tester.pumpAndSettle();
    expect(find.text("Couldn't load analytics"), findsNothing);
    expect(find.text('Reports by day'), findsOneWidget);
  });

  testWidgets(
    'Analytics keeps filters through failed retry until parent recovery',
    (tester) async {
      var state = MinistryPageState.loaded;
      var failRefresh = true;
      final recovered = Completer<void>();
      late StateSetter updateParent;
      final reports = reviewDirectory().reports;

      await tester.pumpWidget(
        StatefulBuilder(
          builder: (context, setState) {
            updateParent = setState;
            return MaterialApp(
              theme: AppTheme.light,
              home: MinistryAnalyticsScreen(
                state: state,
                reports: reports,
                asOf: DateTime.utc(2027, 10),
                onRefresh: () async {
                  if (failRefresh) throw StateError('Fixture unavailable');
                  await recovered.future;
                  updateParent(() => state = MinistryPageState.loaded);
                },
              ),
            );
          },
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('All time'));
      await tester.pumpAndSettle();
      updateParent(() => state = MinistryPageState.error);
      await tester.pumpAndSettle();
      expect(find.text("Couldn't load analytics"), findsOneWidget);

      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(find.text("Couldn't load analytics"), findsOneWidget);
      failRefresh = false;
      await tester.tap(find.text('Try again'));
      await tester.pump();

      expect(find.text("Couldn't load analytics"), findsOneWidget);
      recovered.complete();
      await tester.pumpAndSettle();

      expect(find.text("Couldn't load analytics"), findsNothing);
      expect(
        find.text('Reports every 4 weeks', skipOffstage: false),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Reports keeps filters through failed retry until parent recovery',
    (tester) async {
      var state = MinistryReportsViewState.loaded;
      var failRefresh = true;
      final recovered = Completer<void>();
      late StateSetter updateParent;
      final data = reviewDirectory().reportOverview;

      await tester.pumpWidget(
        StatefulBuilder(
          builder: (context, setState) {
            updateParent = setState;
            return MaterialApp(
              theme: AppTheme.light,
              home: MinistryReportsScreen(
                initialState: state,
                data: data,
                onRefresh: () async {
                  if (failRefresh) throw StateError('Fixture unavailable');
                  await recovered.future;
                  updateParent(() => state = MinistryReportsViewState.loaded);
                },
              ),
            );
          },
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Resolved 1'));
      await tester.pumpAndSettle();
      updateParent(() => state = MinistryReportsViewState.error);
      await tester.pumpAndSettle();
      expect(find.text('Unable to Load Reports'), findsOneWidget);

      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(find.text('Unable to Load Reports'), findsOneWidget);
      failRefresh = false;
      await tester.tap(find.text('Try again'));
      await tester.pump();

      expect(find.text('Unable to Load Reports'), findsOneWidget);
      recovered.complete();
      await tester.pumpAndSettle();

      expect(find.text('Unable to Load Reports'), findsNothing);
      expect(find.byType(ReportRow), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
