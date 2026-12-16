import 'package:civic_voice/features/admin/widgets/admin_card_grid.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _pump(WidgetTester tester, double width) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: width,
            child: AdminCardGrid(
              children: [
                for (var i = 0; i < 4; i++)
                  SizedBox(height: 40, child: Text('Card $i')),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('phones stack the cards', (tester) async {
    await _pump(tester, 390);
    expect(find.byKey(const ValueKey('admin-card-grid')), findsNothing);
    expect(
      tester.getTopLeft(find.text('Card 1')).dy,
      greaterThan(tester.getTopLeft(find.text('Card 0')).dy),
    );
  });

  testWidgets('880px and up puts two cards per row', (tester) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await _pump(tester, 900);
    expect(find.byKey(const ValueKey('admin-card-grid')), findsOneWidget);
    final a = tester.getTopLeft(find.text('Card 0'));
    final b = tester.getTopLeft(find.text('Card 1'));
    final c = tester.getTopLeft(find.text('Card 2'));
    expect(b.dy, a.dy);
    expect(b.dx, greaterThan(a.dx));
    expect(c.dy, greaterThan(a.dy));
  });

  testWidgets('1280px and up puts three cards per row', (tester) async {
    tester.view.physicalSize = const Size(1600, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await _pump(tester, 1300);
    final a = tester.getTopLeft(find.text('Card 0'));
    expect(tester.getTopLeft(find.text('Card 2')).dy, a.dy);
    expect(tester.getTopLeft(find.text('Card 3')).dy, greaterThan(a.dy));
  });
}
