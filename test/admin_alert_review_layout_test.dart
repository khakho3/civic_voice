import 'package:civic_voice/core/theme/app_theme.dart';
import 'package:civic_voice/features/admin/models/admin_overview.dart';
import 'package:civic_voice/features/admin/screens/admin_alerts_screen.dart';
import 'package:civic_voice/features/admin/services/admin_resource.dart';
import 'package:civic_voice/services/api_client.dart';
import 'package:civic_voice/services/app_cache_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'admin_live_overview_test.dart' show alertFixture;

const note = 'Checked the change with the assembly.';

AdminResource<AdminAlertDetail> detail(String id) =>
    AdminResource<AdminAlertDetail>(
      owner: () => 'fixture-admin',
      credential: () async => 'fixture',
      fetch: (_) async => {
        'alert': {...alertFixture(), 'id': id, 'title': 'Detail of $id'},
        'actions': [],
        'actionCount': 0,
      },
      parse: AdminAlertDetail.parse,
    );

AdminAlertsScreen screen(List<String> opened) => AdminAlertsScreen(
  resourceFactory: (_, _, _) => AdminResource<AdminAlertPage>(
    owner: () => 'fixture-admin',
    credential: () async => 'fixture',
    fetch: (_) async => {
      'alerts': [
        for (final id in ['one', 'two'])
          {...alertFixture(), 'id': id, 'title': 'Row $id'},
      ],
      'total': 2,
      'nextCursor': null,
    },
    parse: AdminAlertPage.parse,
  ),
  detailFactory: (id) {
    opened.add(id);
    return detail(id);
  },
);

String noteText(WidgetTester tester) =>
    tester.widget<TextField>(find.byType(TextField)).controller!.text;

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppCacheService.instance.initialize(accountId: 'alert-review-layout');
  });

  for (final dark in [false, true]) {
    testWidgets('wide alerts sit beside the review, notes kept dark=$dark', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1200, 850);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final opened = <String>[];
      await tester.pumpWidget(
        MaterialApp(
          theme: dark ? AppTheme.dark : AppTheme.light,
          home: screen(opened),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Pick an alert to review it.'), findsOneWidget);
      expect(opened, isEmpty);

      await tester.tap(find.text('Row one'));
      await tester.pumpAndSettle();
      expect(find.text('Detail of one'), findsOneWidget);
      expect(find.text('Row two'), findsOneWidget);
      expect(find.byType(AdminAlertReviewScreen), findsNothing);
      await tester.enterText(find.byType(TextField), note);
      await tester.pump();

      await tester.tap(find.text('Row two'));
      await tester.pumpAndSettle();
      expect(find.text('Detail of two'), findsOneWidget);
      expect(noteText(tester), isEmpty);

      await tester.tap(find.text('Row one'));
      await tester.pumpAndSettle();
      expect(noteText(tester), note);
      // One read per opened alert, not one per rebuild.
      expect(opened, ['one', 'two', 'one']);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('a phone opens the review as its own page', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final opened = <String>[];
    await tester.pumpWidget(
      MaterialApp(theme: AppTheme.light, home: screen(opened)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Row one'));
    await tester.pumpAndSettle();
    expect(find.byType(AdminAlertReviewScreen), findsOneWidget);
    expect(opened, ['one']);
  });

  testWidgets('the dialog quotes the note and a 409 says who won', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final resource = detail('one');
    addTearDown(resource.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: AdminAlertReviewScreen(
          id: 'one',
          resource: resource,
          save: (_, _, _, _) async =>
              throw const ApiException(message: 'Stale', statusCode: 409),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), note);
    await tester.pump();
    await tester.tap(find.text('Resolve'));
    await tester.pumpAndSettle();
    expect(find.text('“$note”'), findsOneWidget);
    expect(
      find.text('The alert moves to Resolved. An admin can reopen it later.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Resolve alert'));
    await tester.pumpAndSettle();
    expect(find.text('Someone else updated this alert'), findsOneWidget);
    expect(noteText(tester), note);
    await tester.tap(find.text('Reload alert'));
    await tester.pumpAndSettle();
    expect(find.text('Someone else updated this alert'), findsNothing);
    expect(noteText(tester), note);
    expect(tester.takeException(), isNull);
  });

  for (final width in [320.0, 412.0]) {
    testWidgets('review actions fit at double text size $width', (
      tester,
    ) async {
      tester.view.physicalSize = Size(width, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final resource = detail('one');
      addTearDown(resource.dispose);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(2)),
            child: child!,
          ),
          home: AdminAlertReviewScreen(id: 'one', resource: resource),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        tester.getTopLeft(find.text('Resolve')).dy,
        greaterThan(tester.getBottomLeft(find.text('Acknowledge')).dy),
      );
      expect(tester.takeException(), isNull);
    });
  }
}
