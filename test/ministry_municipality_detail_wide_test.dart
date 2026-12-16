import 'package:civic_voice/core/theme/app_theme.dart';
import 'package:civic_voice/features/ministry/screens/ministry_municipality_detail_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'ministry_review_fixtures.dart' show reviewMunicipality;

void main() {
  Future<void> pumpAt(WidgetTester tester, double width) async {
    tester.view.physicalSize = Size(width, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const MinistryMunicipalityDetailScreen(
          municipality: reviewMunicipality,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('wide detail puts officer contacts beside the stats', (
    tester,
  ) async {
    await pumpAt(tester, 1440);
    expect(
      find.byKey(const ValueKey('ministry-municipality-detail-split')),
      findsOne,
    );
    final resolved = tester.getTopLeft(find.text('Resolved'));
    final officers = tester.getTopLeft(find.text('Municipal Officers'));
    expect(officers.dx, greaterThan(resolved.dx + 300));
    expect(tester.takeException(), isNull);
  });

  testWidgets('phone detail keeps one column', (tester) async {
    await pumpAt(tester, 428);
    expect(
      find.byKey(const ValueKey('ministry-municipality-detail-split')),
      findsNothing,
    );
  });
}
