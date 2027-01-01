import 'package:civic_voice/core/theme/app_theme.dart';
import 'package:civic_voice/features/admin/widgets/public_pages_panel.dart';
import 'package:civic_voice/services/api_client.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeApi extends PublicPagesApi {
  final pages = {'CV-A': 'PUBLIC', 'CV-B': 'HIDDEN', 'CV-C': 'NONE'};
  final writes = <(String, bool, String)>[];
  bool broken = false, waiting = false;

  Map<String, dynamic> _row(String reference) => {
    'publicReference': reference,
    'title': 'Title $reference',
    'status': waiting ? 'SUBMITTED' : 'UNDER_REVIEW',
    'assembly': 'Kumasi',
    'page': pages[reference],
    'canHide': waiting && pages[reference] == 'NONE',
  };

  @override
  Future<Map<String, dynamic>> hidden() async => {
    'reports': [
      for (final entry in pages.entries)
        if (entry.value == 'HIDDEN') _row(entry.key),
    ],
  };

  @override
  Future<Map<String, dynamic>> find(String reference) async {
    if (broken)
      return {
        'report': {'publicReference': reference},
      };
    final key = reference.toUpperCase();
    if (!pages.containsKey(key)) {
      throw const ApiException(statusCode: 404, message: 'missing');
    }
    return {'report': _row(key)};
  }

  @override
  Future<Map<String, dynamic>> setHidden(
    String reference, {
    required bool hidden,
    required String reason,
  }) async {
    writes.add((reference, hidden, reason));
    pages[reference] = hidden ? 'HIDDEN' : 'PUBLIC';
    return {'report': _row(reference)};
  }
}

final _reference = find.byKey(const ValueKey('public-page-reference'));
final _reason = find.byKey(const ValueKey('public-page-reason'));
final _change = find.byKey(const ValueKey('public-page-change'));

Future<_FakeApi> _pump(WidgetTester tester, {double scale = 1}) async {
  tester.view.physicalSize = const Size(360, 1200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final api = _FakeApi();
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      home: MediaQuery.withClampedTextScaling(
        minScaleFactor: scale,
        maxScaleFactor: scale,
        child: Scaffold(
          body: SingleChildScrollView(child: PublicPagesPanel(api: api)),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return api;
}

Future<void> _find(WidgetTester tester, String reference) async {
  await tester.enterText(_reference, reference);
  await tester.testTextInput.receiveAction(TextInputAction.search);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('hides a page only after a reason and a confirmation', (
    tester,
  ) async {
    final api = await _pump(tester);
    await _find(tester, ' cv-a ');
    expect(find.text('Page is public'), findsOneWidget);
    expect(tester.widget<FilledButton>(_change).onPressed, isNull);
    await tester.enterText(_reason, 'Shows a phone number');
    await tester.pump();
    await tester.tap(_change);
    await tester.pumpAndSettle();
    expect(find.text('Hide this public page?'), findsOneWidget);
    expect(api.writes, isEmpty);
    await tester.tap(find.text('Hide page').last);
    await tester.pumpAndSettle();
    expect(api.writes, [('CV-A', true, 'Shows a phone number')]);
    expect(find.text('The page is hidden.'), findsOneWidget);
    expect(find.text('Page is hidden'), findsOneWidget);
  });

  testWidgets('lists hidden pages, opens one and shows it again', (
    tester,
  ) async {
    final api = await _pump(tester);
    await tester.tap(find.text('CV-B'));
    await tester.pumpAndSettle();
    await tester.enterText(_reason, 'Photo was replaced');
    await tester.pump();
    await tester.tap(_change);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Show again').last);
    await tester.pumpAndSettle();
    expect(api.writes, [('CV-B', false, 'Photo was replaced')]);
    expect(find.text('The page is public again.'), findsOneWidget);
    expect(find.text('Hidden now'), findsNothing);
  });

  testWidgets('says so when there is no such report, page or clear answer', (
    tester,
  ) async {
    final api = await _pump(tester, scale: 2);
    await _find(tester, 'CV-ZZZZ');
    expect(find.text('No report has this reference.'), findsOneWidget);
    await _find(tester, 'CV-C');
    expect(find.text('No public page'), findsOneWidget);
    expect(_change, findsNothing);
    api.broken = true;
    await _find(tester, 'CV-A');
    expect(
      find.text('The report could not be loaded. Try again.'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('hides a report that is still waiting for review', (
    tester,
  ) async {
    final api = await _pump(tester);
    api.waiting = true;
    await _find(tester, 'CV-C');
    await tester.enterText(_reason, 'Insults a neighbour');
    await tester.pump();
    await tester.tap(_change);
    await tester.pumpAndSettle();
    expect(find.text('Hide this report?'), findsOneWidget);
    expect(
      find.text('Other people no longer see it nearby. Officers still do.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Hide report').last);
    await tester.pumpAndSettle();
    expect(api.writes, [('CV-C', true, 'Insults a neighbour')]);
    expect(find.text('The report is hidden.'), findsOneWidget);
  });
}
