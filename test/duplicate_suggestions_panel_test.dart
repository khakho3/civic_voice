import 'package:civic_voice/features/municipal/widgets/duplicate_suggestions_panel.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _row(
  String id,
  String ref,
  String title,
  String status, {
  int distance = 40,
  int days = 2,
  String? resolvedAt,
}) => {
  'id': id,
  'publicReference': ref,
  'title': title,
  'status': status,
  'distanceMeters': distance,
  'daysApart': days,
  'resolvedAt': ?resolvedAt,
  // Never shown, even if the API sent it by mistake.
  'citizen': {'fullName': 'Ama Mensah', 'phone': '+233200000001'},
};

Widget _host(Widget child) => MaterialApp(
  home: Scaffold(body: SingleChildScrollView(child: child)),
);

void main() {
  final rows = [
    _row(
      'orig',
      'CV-ORIG',
      'Blocked drain',
      'UNDER_REVIEW',
      distance: 62,
      days: 3,
    ),
    _row(
      'fixd',
      'CV-FIXD',
      'Drain choked',
      'RESOLVED',
      distance: 110,
      days: 20,
      resolvedAt: '2026-12-12T09:00:00.000Z',
    ),
    _row('gone', 'CV-GONE', 'Rejected one', 'REJECTED'),
  ];

  testWidgets('the reviewer can dismiss one and combine into another', (
    tester,
  ) async {
    final calls = <String>[];
    var combined = false;
    await tester.pumpWidget(
      _host(
        DuplicateSuggestionsPanel(
          reportId: 'mine',
          canAct: true,
          loader: (_) async => rows,
          dismiss: (id, other) async => calls.add('dismiss $id $other'),
          combine: (id, other) async => calls.add('combine $id $other'),
          onCombined: () => combined = true,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.text('CV-ORIG · 62 m apart · 3 days apart · Under Review'),
      findsOneWidget,
    );
    expect(
      find.textContaining('CV-FIXD · 110 m apart · 20 days apart · Fixed on'),
      findsOneWidget,
    );
    expect(find.text('Rejected one'), findsNothing);
    expect(find.textContaining('Ama'), findsNothing);
    expect(find.textContaining('+233'), findsNothing);

    await tester.tap(find.text('Different issue').last);
    await tester.pumpAndSettle();
    expect(calls, ['dismiss mine fixd']);
    expect(find.text('Drain choked'), findsNothing);

    await tester.tap(find.text('Same issue: combine'));
    await tester.pumpAndSettle();
    expect(find.text('Combine with CV-ORIG?'), findsOneWidget);
    await tester.tap(find.text('Combine'));
    await tester.pumpAndSettle();
    expect(calls.last, 'combine mine orig');
    expect(combined, isTrue);
  });

  testWidgets(
    'other officers see the list but cannot act; empty shows nothing',
    (tester) async {
      await tester.pumpWidget(
        _host(
          DuplicateSuggestionsPanel(
            reportId: 'mine',
            canAct: false,
            loader: (_) async => rows,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Blocked drain'), findsOneWidget);
      expect(find.text('Same issue: combine'), findsNothing);
      expect(find.text('Different issue'), findsNothing);

      await tester.pumpWidget(
        _host(
          DuplicateSuggestionsPanel(
            key: const ValueKey('empty'),
            reportId: 'other',
            canAct: true,
            loader: (_) async => const [],
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('duplicate-suggestions')), findsNothing);
    },
  );
}
